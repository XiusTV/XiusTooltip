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
local gsub = string.gsub
local format = string.format
local setmetatable = setmetatable

local Const = ns.Const
local Fn = ns.Fn
local GS = ns.GS
local Unit = ns.Unit
local Item = ns.Item

---------------------------------------------------------------------------
-- Short Green Stats (Equip: / Enchanted:)
---------------------------------------------------------------------------

local SHORT_TIPS = {
    GameTooltip = true,
    ItemRefTooltip = true,
    ShoppingTooltip1 = true,
    ShoppingTooltip2 = true,
}

local SHORT_PATTERNS = {
    { "^Improves your chance to hit by ([%d%.]+)%%%.$", "+%1%% Hit" },
    { "^Improves your chance to hit with spells by ([%d%.]+)%%%.$", "+%1%% Spell Hit" },
    { "^Improves your chance to get a critical strike by ([%d%.]+)%%%.$", "+%1%% Crit" },
    { "^Improves your chance to get a critical strike with spells by ([%d%.]+)%%%.$", "+%1%% Spell Crit" },
    { "^Increases your chance to dodge an attack by ([%d%.]+)%%%.$", "+%1%% Dodge" },
    { "^Increases your chance to parry an attack by ([%d%.]+)%%%.$", "+%1%% Parry" },
    { "^Increases your chance to block attacks with a shield by ([%d%.]+)%%%.$", "+%1%% Block" },
    { "^Increases the block value of your shield by (%d+)%.$", "+%1 Block Value" },
    { "^Increased Defense %+(%d+)%.$", "+%1 Defense" },
    { "^Increases damage and healing done by magical spells and effects by up to (%d+)%.$", "+%1 Spell Power" },
    { "^Increases healing done by spells and effects by up to (%d+)%.$", "+%1 Healing" },
    { "^Increases damage done by ([A-Za-z]+) spells and effects by up to (%d+)%.$", "+%2 %1 Damage" },
    { "^Increases your attack speed by ([%d%.]+)%%%.$", "+%1%% Attack Speed" },
    { "^%+(%d+) Attack Power%.$", "+%1 Attack Power" },
    { "^%+(%d+) ranged Attack Power%.$", "+%1 Ranged AP" },
    { "^Restores (%d+) [Mm]ana per 5 sec%.$", "+%1 MP5" },
    { "^Restores (%d+) [Hh]ealth per 5 sec%.$", "+%1 HP5" },
    { "^Decreases the magical resistances of your spell targets by (%d+)%.$", "+%1 Spell Pen" },
    { "^Allows (%d+)%% of your Mana regeneration to continue while casting%.$", "%1%% Combat Regen" },
}

local function shortenStatLine(text)
    local body = match(text, "^Equip: (.+)$")
    local prefix = ""
    if not body then
        body = match(text, "^Enchanted: (.+)$")
        if body then
            prefix = "Enchanted: "
        end
    end
    if not body then
        return nil
    end
    for i = 1, #SHORT_PATTERNS do
        local pat = SHORT_PATTERNS[i]
        local out, count = gsub(body, pat[1], pat[2])
        if count and count > 0 then
            return prefix .. out
        end
    end
    return nil
end

local function shortenItemTooltip(tooltip)
    local db = Fn.EnsureDB()
    if not db.enabled or not db.shortGreenStats then
        return
    end
    if Fn.IsSecretTable(tooltip) then
        return
    end
    if type(tooltip.GetName) ~= "function" or type(tooltip.NumLines) ~= "function" then
        return
    end
    local okN, tname = pcall(tooltip.GetName, tooltip)
    tname = okN and Fn.SafeString(tname) or nil
    if not tname or not SHORT_TIPS[tname] then
        return
    end
    local okC, numLines = pcall(tooltip.NumLines, tooltip)
    numLines = okC and Fn.SafeNumber(numLines) or 0
    if not numLines or numLines <= 0 then
        return
    end
    local changed = false
    for i = 2, numLines do
        local fs = _G[tname .. "TextLeft" .. i]
        if fs and type(fs.GetText) == "function" and type(fs.SetText) == "function" then
            local okT, raw = pcall(fs.GetText, fs)
            local text = okT and Fn.SafeString(raw) or nil
            if text and not Fn.IsSecret(text) and (find(text, "^Equip: ") or find(text, "^Enchanted: ")) then
                local short = shortenStatLine(text)
                if short and short ~= text then
                    pcall(fs.SetText, fs, short)
                    changed = true
                end
            end
        end
    end
    if changed then
        pcall(tooltip.Show, tooltip)
    end
end

---------------------------------------------------------------------------
-- Herb & Ore Node Skill Requirement Line (World Object Tooltips)
---------------------------------------------------------------------------

local GATHER_NODES = {
    -- Herbalism
    ["Peacebloom"] = { "Herbalism", 1 },
    ["Silverleaf"] = { "Herbalism", 1 },
    ["Earthroot"] = { "Herbalism", 15 },
    ["Mageroyal"] = { "Herbalism", 50 },
    ["Briarthorn"] = { "Herbalism", 70 },
    ["Stranglekelp"] = { "Herbalism", 85 },
    ["Bruiseweed"] = { "Herbalism", 100 },
    ["Wild Steelbloom"] = { "Herbalism", 115 },
    ["Grave Moss"] = { "Herbalism", 120 },
    ["Kingsblood"] = { "Herbalism", 125 },
    ["Liferoot"] = { "Herbalism", 150 },
    ["Fadeleaf"] = { "Herbalism", 160 },
    ["Goldthorn"] = { "Herbalism", 170 },
    ["Khadgar's Whisker"] = { "Herbalism", 185 },
    ["Wintersbite"] = { "Herbalism", 195 },
    ["Firebloom"] = { "Herbalism", 205 },
    ["Purple Lotus"] = { "Herbalism", 210 },
    ["Arthas' Tears"] = { "Herbalism", 220 },
    ["Sungrass"] = { "Herbalism", 230 },
    ["Blindweed"] = { "Herbalism", 235 },
    ["Ghost Mushroom"] = { "Herbalism", 245 },
    ["Gromsblood"] = { "Herbalism", 250 },
    ["Golden Sansam"] = { "Herbalism", 260 },
    ["Dreamfoil"] = { "Herbalism", 270 },
    ["Mountain Silversage"] = { "Herbalism", 280 },
    ["Plaguebloom"] = { "Herbalism", 285 },
    ["Icecap"] = { "Herbalism", 290 },
    ["Black Lotus"] = { "Herbalism", 300 },
    -- Mining
    ["Copper Vein"] = { "Mining", 1 },
    ["Tin Vein"] = { "Mining", 65 },
    ["Incendicite Mineral Vein"] = { "Mining", 65 },
    ["Silver Vein"] = { "Mining", 75 },
    ["Ooze Covered Silver Vein"] = { "Mining", 75 },
    ["Lesser Bloodstone Deposit"] = { "Mining", 75 },
    ["Iron Deposit"] = { "Mining", 125 },
    ["Indurium Mineral Vein"] = { "Mining", 150 },
    ["Gold Vein"] = { "Mining", 155 },
    ["Ooze Covered Gold Vein"] = { "Mining", 155 },
    ["Mithril Deposit"] = { "Mining", 175 },
    ["Ooze Covered Mithril Deposit"] = { "Mining", 175 },
    ["Truesilver Deposit"] = { "Mining", 230 },
    ["Ooze Covered Truesilver Deposit"] = { "Mining", 230 },
    ["Dark Iron Deposit"] = { "Mining", 230 },
    ["Small Thorium Vein"] = { "Mining", 245 },
    ["Ooze Covered Thorium Vein"] = { "Mining", 245 },
    ["Rich Thorium Vein"] = { "Mining", 275 },
    ["Ooze Covered Rich Thorium Vein"] = { "Mining", 275 },
    ["Hakkari Thorium Vein"] = { "Mining", 275 },
}

local nodeDone = setmetatable({}, { __mode = "k" })

local function getPlayerGatherSkill(profName)
    local getNum = _G.GetNumSkillLines
    local getInfo = _G.GetSkillLineInfo
    if type(getNum) == "function" and type(getInfo) == "function" then
        local okN, n = pcall(getNum)
        n = okN and Fn.SafeNumber(n) or 0
        for i = 1, n do
            local okI, name, isHeader, _, rank = pcall(getInfo, i)
            if okI and not isHeader then
                local sName = Fn.SafeString(name)
                if sName == profName then
                    return Fn.SafeNumber(rank)
                end
            end
        end
    end
    return nil
end

local function applyNodeSkillLine(tooltip)
    local db = Fn.EnsureDB()
    if not db.enabled or db.showNodeSkill == false then
        return
    end
    if Fn.IsSecretTable(tooltip) or nodeDone[tooltip] then
        return
    end
    if _G.InCombatLockdown then
        local okC, locked = pcall(_G.InCombatLockdown)
        if okC and locked then
            return
        end
    end
    if type(tooltip.GetUnit) == "function" then
        local okU, u = pcall(tooltip.GetUnit, tooltip)
        if okU and u ~= nil then
            return
        end
    end
    if type(tooltip.GetItem) == "function" then
        local okI, itemName, itemLink = pcall(tooltip.GetItem, tooltip)
        if okI and (itemName ~= nil or itemLink ~= nil) then
            return
        end
    end
    local okN, tname = pcall(tooltip.GetName, tooltip)
    tname = okN and Fn.SafeString(tname) or "GameTooltip"
    local fs = _G[tname .. "TextLeft1"]
    if not fs or type(fs.GetText) ~= "function" then
        return
    end
    local okT, raw = pcall(fs.GetText, fs)
    local text = okT and Fn.SafeString(raw) or nil
    if not text or text == "" then
        return
    end
    local clean = gsub(text, "|c%x%x%x%x%x%x%x%x", "")
    clean = gsub(clean, "|r", "")
    clean = gsub(clean, "^%s+", "")
    clean = gsub(clean, "%s+$", "")
    local entry = GATHER_NODES[clean]
    if not entry then
        return
    end
    nodeDone[tooltip] = true
    local profName, reqSkill = entry[1], entry[2]
    local mySkill = getPlayerGatherSkill(profName)
    local left = profName .. " " .. tostring(reqSkill)
    if not mySkill then
        tooltip:AddLine(left, 0.62, 0.62, 0.62)
    else
        local meets = mySkill >= reqSkill
        local lr, lg, lb = meets and 0.30 or 1.0, meets and 1.0 or 0.30, 0.30
        tooltip:AddDoubleLine(left, format("(your skill: %d)", mySkill), lr, lg, lb, 1, 1, 1)
    end
    pcall(tooltip.Show, tooltip)
end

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
    if not db.enabled then
        return
    end
    shortenItemTooltip(tooltip)
    if shouldSkipItemTooltip(tooltip) then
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

    -- ShoppingTooltip1/2 short green stats support
    for _, shopName in pairs({ "ShoppingTooltip1", "ShoppingTooltip2" }) do
        local st = _G[shopName]
        if type(st) == "table" and type(st.HookScript) == "function" then
            if st:HasScript("OnTooltipSetItem") then
                st:HookScript("OnTooltipSetItem", function(self)
                    shortenItemTooltip(self)
                end)
            else
                st:HookScript("OnShow", function(self)
                    shortenItemTooltip(self)
                end)
            end
        end
    end

    -- Herb & Ore world-object node skill requirement hooks
    local gt = _G.GameTooltip
    if type(gt) == "table" and type(gt.HookScript) == "function" then
        gt:HookScript("OnShow", function(self)
            applyNodeSkillLine(self)
        end)
        gt:HookScript("OnTooltipCleared", function(self)
            nodeDone[self] = nil
        end)
        gt:HookScript("OnHide", function(self)
            nodeDone[self] = nil
        end)
    end
    local tdpObj = _G.TooltipDataProcessor
    local typesObj = _G.Enum and _G.Enum.TooltipDataType
    if type(tdpObj) == "table" and type(tdpObj.AddTooltipPostCall) == "function" and type(typesObj) == "table" and typesObj.Object then
        tdpObj.AddTooltipPostCall(typesObj.Object, function(tt)
            if tt == _G.GameTooltip then
                nodeDone[tt] = nil
                applyNodeSkillLine(tt)
            end
        end)
    end
end
