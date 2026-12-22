--[[
    Xius Tooltip — Item Tooltip Gear Rating, iLvl & Quality Borders
    Clean-room implementation with strict secret-value guards.
]]

local addonName, ns = ...

local type = type
local pairs = pairs
local pcall = pcall
local tonumber = tonumber
local tostring = tostring
local match = string.match
local find = string.find

local Const = ns.Const
local Fn = ns.Fn
local GS = ns.GS
local Unit = ns.Unit
local Item = ns.Item

local function shouldSkipItemTooltip(tooltip)
    if Fn.IsSecretTable(tooltip) then
        return true
    end
    if type(tooltip.IsForbidden) == "function" then
        local okF, forbidden = pcall(tooltip.IsForbidden, tooltip)
        if not okF or forbidden == true then
            return true
        end
    end
    if Unit.IsLootTooltip and Unit.IsLootTooltip(tooltip) then
        return true
    end
    if type(tooltip.GetName) == "function" then
        local okN, tname = pcall(tooltip.GetName, tooltip)
        tname = okN and Fn.SafeString(tname)
        if tname then
            if find(tname, "ShoppingTooltip", 1, true) then
                return true
            end
            if tname ~= "GameTooltip" and tname ~= "ItemRefTooltip" then
                return true
            end
        end
    end
    return false
end

local function resolveItemLink(tooltip, data)
    if type(data) == "table" and not Fn.IsSecretTable(data) then
        local hyperlink = Fn.SafeString(data.hyperlink)
        if hyperlink and hyperlink ~= "" then
            return hyperlink
        end
        local guid = Fn.SafeString(data.guid)
        local cItem = _G.C_Item
        if guid and type(cItem) == "table" and type(cItem.GetItemLinkByGUID) == "function" then
            local okL, link = pcall(cItem.GetItemLinkByGUID, guid)
            link = okL and Fn.SafeString(link)
            if link and link ~= "" then
                return link
            end
        end
    end
    local _, tipLink = Fn.SafeGetTooltipItem(tooltip)
    return tipLink
end

local function isEquippableSafe(link)
    local cItem = _G.C_Item
    if type(cItem) == "table" and type(cItem.IsEquippableItem) == "function" then
        local ok, eq = pcall(cItem.IsEquippableItem, link)
        if ok then
            return Fn.SafeBool(eq)
        end
    end
    return false
end

local function onItemTooltip(tooltip, data)
    local db = Fn.EnsureDB()
    if not db.enabled or shouldSkipItemTooltip(tooltip) then
        return
    end
    if Fn.TooltipHasSecrets(tooltip) then
        return
    end

    local link = resolveItemLink(tooltip, data)
    if not link or Fn.IsSecret(link) then
        return
    end

    local info = Fn.SafeGetItemInfo(link)
    if not info or not info.link then
        local itemID = tonumber(match(link, "item:(%d+)"))
        if itemID then
            GS.RequestItemDataByID(itemID)
        end
        return
    end

    if db.itemQualityBorder and info.rarity ~= nil then
        local qr, qg, qb = Fn.GetQualityColor(info.rarity)
        Unit.ApplyTooltipChrome(tooltip, qr, qg, qb)
    else
        Unit.ApplyTooltipChrome(tooltip, nil, nil, nil)
    end

    if not db.showItemGearRating then
        return
    end
    if not isEquippableSafe(link) then
        return
    end

    local score, ilvl, sr, sg, sb, equipLoc = GS.GetItemScoreFromInfo(info, link)
    if score and score > 0 then
        tooltip:AddDoubleLine(
            "Gear Rating: " .. score,
            "(iLvl: " .. (ilvl or 0) .. ")",
            sr, sg, sb,
            sr, sg, sb
        )
        local core = _G.XiusCore
        local _, playerClass
        if type(core) == "table" and type(core.GetUnitClass) == "function" then
            _, playerClass = core:GetUnitClass("player")
        else
            _, playerClass = Fn.SafeUnitClass("player")
        end
        if playerClass == "HUNTER" and equipLoc then
            local hs = GS.GetItemHunterRating(score, equipLoc)
            if hs ~= score then
                tooltip:AddDoubleLine("Hunter Rating:", tostring(hs), 0.67, 0.83, 0.45, 0.67, 0.83, 0.45)
            end
        end
    elseif (info.itemLevel or 0) > 1 then
        tooltip:AddLine("Item Level " .. info.itemLevel, 1, 1, 1)
    end

    if Unit.WrapTooltipLines then
        Unit.WrapTooltipLines(tooltip)
    end
end

function Item.ApplySettings(_)
    -- Settings apply on next hover cleanly.
end

function Item.Init()
    if Item.initialized then
        return
    end
    Item.initialized = true

    local core = _G.XiusCore
    if type(core) == "table" and type(core.AddItemTooltipHandler) == "function" then
        core:AddItemTooltipHandler("XiusTooltip", 100, onItemTooltip, { allowSecret = true, allowAnchorNone = true })
    else
        local tdp = _G.TooltipDataProcessor
        local types = _G.Enum and _G.Enum.TooltipDataType
        if type(tdp) == "table" and type(tdp.AddTooltipPostCall) == "function" and type(types) == "table" and types.Item then
            tdp.AddTooltipPostCall(types.Item, function(tooltip, data)
                onItemTooltip(tooltip, data)
            end)
        else
            for _, tipName in pairs({ "GameTooltip", "ItemRefTooltip" }) do
                local tip = _G[tipName]
                if type(tip) == "table" and type(tip.HasScript) == "function" and tip:HasScript("OnTooltipSetItem") then
                    tip:HookScript("OnTooltipSetItem", function(self)
                        onItemTooltip(self, nil)
                    end)
                end
            end
        end
    end

    local refTip = _G.ItemRefTooltip
    if type(refTip) == "table" and type(refTip.HookScript) == "function" then
        refTip:HookScript("OnShow", function(self)
            local db = Fn.EnsureDB()
            if not db.enabled or Unit.IsLootTooltip(self) then
                return
            end
            local active = Unit.activeBorder and Unit.activeBorder[self]
            if active then
                Unit.ApplyTooltipChrome(self, active.r, active.g, active.b)
            else
                Unit.ApplyTooltipChrome(self, nil, nil, nil)
            end
        end)
        refTip:HookScript("OnTooltipCleared", function(self)
            Unit.ResetWrappedLines(self)
            Unit.ResetTooltipChrome(self)
        end)
        refTip:HookScript("OnHide", function(self)
            Unit.ResetWrappedLines(self)
            Unit.ResetTooltipChrome(self)
        end)
    end
end
