--[[
    Xius Tooltip — Core
    Namespace, defaults, secret-value guards, color helpers, SavedVariables,
    XiusCore module registration, and /xtooltip / /xtt slash commands.
]]

local addonName, ns = ...

local type = type
local pairs = pairs
local pcall = pcall
local select = select
local tostring = tostring
local tonumber = tonumber
local floor = math.floor
local format = string.format
local lower = string.lower
local gsub = string.gsub
local match = string.match

ns.Const = ns.Const or {}
ns.State = ns.State or {}
ns.Fn = ns.Fn or {}
ns.GS = ns.GS or {}
ns.Unit = ns.Unit or {}
ns.Item = ns.Item or {}
ns.Disenchant = ns.Disenchant or {}
ns.Options = ns.Options or {}

local Const = ns.Const
local State = ns.State
local Fn = ns.Fn

Const.ADDON = addonName
Const.TITLE = "Xius Tooltip"
Const.VERSION = "1.2.2"
Const.PREFIX = "|cffFFD100Xius Tooltip:|r "
Const.WHITE = "Interface\\Buttons\\WHITE8X8"
Const.BAR_TEXTURE = "Interface\\TargetingFrame\\UI-TargetingFrame-BarFill"
Const.CLASSIC_BG = { r = 0.05, g = 0.05, b = 0.07, a = 0.92 }
Const.CLASSIC_BORDER = { r = 0.42, g = 0.42, b = 0.48, a = 0.95 }
Const.SHAMAN_BLUE = { r = 0.00, g = 0.44, b = 0.87 }

Const.QUALITY_FALLBACK = {
    [0] = { r = 0.62, g = 0.62, b = 0.62 },
    [1] = { r = 1.00, g = 1.00, b = 1.00 },
    [2] = { r = 0.12, g = 1.00, b = 0.00 },
    [3] = { r = 0.00, g = 0.44, b = 0.87 },
    [4] = { r = 0.64, g = 0.21, b = 0.93 },
    [5] = { r = 1.00, g = 0.50, b = 0.00 },
    [6] = { r = 0.90, g = 0.80, b = 0.50 },
    [7] = { r = 0.00, g = 0.80, b = 1.00 },
}

Const.DEFAULTS = {
    enabled = true,

    -- Unit tooltip content
    classColorText = true,
    showTitle = true,
    showGuildName = true,
    showGuildRank = true,
    showTargetOfTarget = true,
    showTalents = true,
    showGearRating = true,
    showZone = true,

    -- Positioning & layout
    anchorMode = "DEFAULT", -- "DEFAULT" | "CURSOR" | "CUSTOM"
    customPos = nil,
    maxTooltipWidth = 340,

    -- Item tooltip content & borders
    showItemGearRating = true,
    itemQualityBorder = true,
    showDisenchantValue = true,
    disenchantDisplayMode = "ALWAYS", -- "ALWAYS" | "SHIFT" | "ALT" | "CTRL"

    -- Borders & docked bars
    classColorBorder = true,
    showHealthBar = true,
    showPowerBar = true,
    showBarText = false,
}

State.db = nil
State.loaded = false
State.moverUnlocked = false

---------------------------------------------------------------------------
-- Client Detection & Secret Guards
---------------------------------------------------------------------------

function Fn.IsForeverClient()
    if _G.XiusCore and type(_G.XiusCore.IsForeverClient) == "function" then
        return _G.XiusCore:IsForeverClient()
    end
    local proj = _G.WOW_PROJECT_ID
    local camelot = _G.WOW_PROJECT_CAMELOT
    return proj ~= nil and camelot ~= nil and proj == camelot
end

function Fn.IsClassicFamily()
    if Fn.IsForeverClient() then
        return true
    end
    local proj = _G.WOW_PROJECT_ID
    if proj == 2 then
        return true
    end
    if type(_G.GetBuildInfo) == "function" then
        local ok, _, _, _, iface = pcall(_G.GetBuildInfo)
        if ok and type(iface) == "number" and iface < 20000 then
            return true
        end
    end
    return false
end

function Fn.IsTBCFamily()
    local proj = _G.WOW_PROJECT_ID
    if proj == 5 then
        return true
    end
    if type(_G.GetBuildInfo) == "function" then
        local ok, _, _, _, iface = pcall(_G.GetBuildInfo)
        if ok and type(iface) == "number" and iface >= 20000 and iface < 30000 then
            return true
        end
    end
    return false
end

local function getSecretSvc()
    local cached = State.secretSvc
    if cached then
        return cached
    end
    local core = _G.XiusCore
    if type(core) == "table" and type(core.UseService) == "function" then
        cached = core:UseService("SecretValue")
        State.secretSvc = cached
    end
    return cached
end

---@secret-guard value is-secret
function Fn.IsSecret(value)
    local sv = getSecretSvc()
    if sv then
        return sv:IsSecret(value)
    end
    if type(value) == "nil" then
        return false
    end
    local isSecFn = _G.issecretvalue
    if type(isSecFn) == "function" then
        local ok, sec = pcall(isSecFn, value)
        if not ok or sec == true then
            return true
        end
    end
    local canAccFn = _G.canaccessvalue
    if type(canAccFn) == "function" then
        local ok, acc = pcall(canAccFn, value)
        if not ok or acc == false then
            return true
        end
    end
    return false
end

---@secret-guard tbl is-secret
function Fn.IsSecretTable(tbl)
    local sv = getSecretSvc()
    if sv then
        return sv:IsSecretTable(tbl)
    end
    if type(tbl) ~= "table" then
        return true
    end
    if Fn.IsSecret(tbl) then
        return true
    end
    local isSecTbl = _G.issecrettable
    if type(isSecTbl) == "function" then
        local ok, sec = pcall(isSecTbl, tbl)
        if not ok or sec == true then
            return true
        end
    end
    local canAccTbl = _G.canaccesstable
    if type(canAccTbl) == "function" then
        local ok, acc = pcall(canAccTbl, tbl)
        if not ok or acc == false then
            return true
        end
    end
    return false
end

function Fn.SafeString(value, fallback)
    local sv = getSecretSvc()
    if sv then
        return sv:SafeString(value, fallback)
    end
    if type(value) == "nil" or Fn.IsSecret(value) or type(value) ~= "string" then
        return fallback
    end
    return value
end

function Fn.SafeNumber(value, fallback)
    local sv = getSecretSvc()
    if sv then
        return sv:ReadableNumber(value, fallback)
    end
    if type(value) == "nil" or Fn.IsSecret(value) or type(value) ~= "number" then
        return fallback
    end
    return value
end

function Fn.SafeBool(value)
    local sv = getSecretSvc()
    if sv then
        return sv:ReadableBool(value, false)
    end
    if type(value) == "nil" or Fn.IsSecret(value) then
        return false
    end
    return value == true
end

function Fn.SafeEquals(a, b)
    local sv = getSecretSvc()
    if sv then
        return sv:SafeEquals(a, b)
    end
    if type(a) == "nil" or type(b) == "nil" then
        return false
    end
    if Fn.IsSecret(a) or Fn.IsSecret(b) then
        return false
    end
    return a == b
end

function Fn.SafeUnitIsUnit(u1, u2)
    if type(u1) ~= "string" or type(u2) ~= "string" then
        return false
    end
    if Fn.IsSecret(u1) or Fn.IsSecret(u2) or type(_G.UnitIsUnit) ~= "function" then
        return false
    end
    local secretsApi = _G.C_Secrets
    if type(secretsApi) == "table" and type(secretsApi.CanCompareUnitTokens) == "function" then
        local okPerm, permitted = pcall(secretsApi.CanCompareUnitTokens, u1, u2)
        if not okPerm or Fn.IsSecret(permitted) or permitted == false then
            return false
        end
    end
    local ok, same = pcall(_G.UnitIsUnit, u1, u2)
    if not ok or not canaccessvalue(same) then
        return false
    end
    return same == true
end

function Fn.SafeUnitGUID(unit)
    if type(unit) ~= "string" or Fn.IsSecret(unit) or type(_G.UnitGUID) ~= "function" then
        return nil
    end
    local ok, guid = pcall(_G.UnitGUID, unit)
    if ok then
        return Fn.SafeString(guid)
    end
    return nil
end

function Fn.SafeUnitExists(unit)
    if type(unit) ~= "string" or Fn.IsSecret(unit) or type(_G.UnitExists) ~= "function" then
        return false
    end
    local ok, exists = pcall(_G.UnitExists, unit)
    return ok and Fn.SafeBool(exists)
end

function Fn.SafeUnitIsPlayer(unit)
    if type(unit) ~= "string" or Fn.IsSecret(unit) or type(_G.UnitIsPlayer) ~= "function" then
        return false
    end
    local ok, isPlayer = pcall(_G.UnitIsPlayer, unit)
    return ok and Fn.SafeBool(isPlayer)
end

function Fn.SafeUnitName(unit)
    if type(unit) ~= "string" or Fn.IsSecret(unit) or type(_G.UnitName) ~= "function" then
        return nil, nil
    end
    local ok, name, realm = pcall(_G.UnitName, unit)
    if not ok then
        return nil, nil
    end
    return Fn.SafeString(name), Fn.SafeString(realm)
end

function Fn.SafeUnitPVPName(unit)
    if type(unit) ~= "string" or Fn.IsSecret(unit) or type(_G.UnitPVPName) ~= "function" then
        return nil
    end
    local ok, pvpName = pcall(_G.UnitPVPName, unit)
    if ok then
        return Fn.SafeString(pvpName)
    end
    return nil
end

function Fn.SafeGetGuildInfo(unit)
    if type(unit) ~= "string" or Fn.IsSecret(unit) or type(_G.GetGuildInfo) ~= "function" then
        return nil, nil, nil
    end
    local ok, guildName, rankName, rankIndex = pcall(_G.GetGuildInfo, unit)
    if not ok then
        return nil, nil, nil
    end
    return Fn.SafeString(guildName), Fn.SafeString(rankName), Fn.SafeNumber(rankIndex)
end

function Fn.SafeUnitClass(unit)
    if type(unit) ~= "string" or Fn.IsSecret(unit) or type(_G.UnitClass) ~= "function" then
        return nil, nil
    end
    local ok, className, classFile = pcall(_G.UnitClass, unit)
    if not ok then
        return nil, nil
    end
    return Fn.SafeString(className), Fn.SafeString(classFile)
end

function Fn.SafeUnitRace(unit)
    if type(unit) ~= "string" or Fn.IsSecret(unit) or type(_G.UnitRace) ~= "function" then
        return nil
    end
    local ok, raceName = pcall(_G.UnitRace, unit)
    if ok then
        return Fn.SafeString(raceName)
    end
    return nil
end

function Fn.SafeUnitLevel(unit)
    if type(unit) ~= "string" or Fn.IsSecret(unit) or type(_G.UnitLevel) ~= "function" then
        return nil
    end
    local ok, level = pcall(_G.UnitLevel, unit)
    if ok then
        return Fn.SafeNumber(level)
    end
    return nil
end

local itemInfoCache = {}
local itemInfoCacheCount = 0

function Fn.SafeGetItemInfo(itemLink)
    if type(itemLink) == "nil" or Fn.IsSecret(itemLink) then
        return nil
    end
    local cacheKey = (type(itemLink) == "string" or type(itemLink) == "number") and itemLink or nil
    if cacheKey and itemInfoCache[cacheKey] then
        return itemInfoCache[cacheKey]
    end
    local cItem = _G.C_Item
    local fn = type(cItem) == "table" and type(cItem.GetItemInfo) == "function" and cItem.GetItemInfo or nil
    if type(fn) ~= "function" then
        return nil
    end
    local ok, r1, r2, r3, r4, r5, r6, r7, r8, r9 = pcall(fn, itemLink)
    if not ok then
        return nil
    end
    local entry = {
        name = Fn.SafeString(r1),
        link = Fn.SafeString(r2),
        rarity = Fn.SafeNumber(r3),
        itemLevel = Fn.SafeNumber(r4),
        equipLoc = Fn.SafeString(r9),
    }
    if cacheKey and entry.name then
        if itemInfoCacheCount >= 256 then
            itemInfoCache = {}
            itemInfoCacheCount = 0
        end
        itemInfoCache[cacheKey] = entry
        itemInfoCacheCount = itemInfoCacheCount + 1
    end
    return entry
end

function Fn.SafeGetTooltipUnit(tooltip)
    if Fn.IsSecretTable(tooltip) or type(tooltip.GetUnit) ~= "function" then
        return nil, nil
    end
    local ok, name, unit = pcall(tooltip.GetUnit, tooltip)
    if not ok then
        return nil, nil
    end
    return Fn.SafeString(name), Fn.SafeString(unit)
end

function Fn.SafeGetTooltipItem(tooltip)
    if Fn.IsSecretTable(tooltip) or type(tooltip.GetItem) ~= "function" then
        return nil, nil
    end
    local ok, name, link = pcall(tooltip.GetItem, tooltip)
    if not ok then
        return nil, nil
    end
    return Fn.SafeString(name), Fn.SafeString(link)
end

function Fn.TooltipHasSecrets(tooltip)
    if Fn.IsSecretTable(tooltip) then
        return true
    end
    local core = _G.XiusCore
    if type(core) == "table" and type(core.TooltipHasSecrets) == "function" then
        local ok, sec = pcall(core.TooltipHasSecrets, core, tooltip)
        if ok and sec == true then
            return true
        end
    end
    if type(tooltip.HasSecretValues) == "function" then
        local ok, sec = pcall(tooltip.HasSecretValues, tooltip)
        if not ok or sec == true then
            return true
        end
    end
    if type(tooltip.IsForbidden) == "function" then
        local ok, forbidden = pcall(tooltip.IsForbidden, tooltip)
        if not ok or forbidden == true then
            return true
        end
    end
    return false
end

local RESTRICTED_KEYS = { "Combat", "Encounter" }

function Fn.IsRestrictedActive()
    local cra = _G.C_RestrictedActions
    if type(cra) ~= "table" or type(cra.IsAddOnRestrictionActive) ~= "function" then
        return false
    end
    local types = _G.Enum and _G.Enum.AddOnRestrictionType
    if type(types) ~= "table" then
        return false
    end
    for i = 1, #RESTRICTED_KEYS do
        local rType = types[RESTRICTED_KEYS[i]]
        if rType ~= nil then
            local ok, active = pcall(cra.IsAddOnRestrictionActive, rType)
            if ok and Fn.SafeBool(active) then
                return true
            end
        end
    end
    return false
end

---------------------------------------------------------------------------
-- Color & Formatting Helpers
---------------------------------------------------------------------------

function Fn.GetClassColor(classFile)
    if classFile == "SHAMAN" and Fn.IsClassicFamily() then
        return Const.SHAMAN_BLUE.r, Const.SHAMAN_BLUE.g, Const.SHAMAN_BLUE.b
    end
    local custom = _G.CUSTOM_CLASS_COLORS
    local raid = _G.RAID_CLASS_COLORS
    local tbl = (type(custom) == "table" and custom[classFile]) or (type(raid) == "table" and raid[classFile])
    if type(tbl) == "table" then
        return tbl.r or 1, tbl.g or 1, tbl.b or 1
    end
    return 1, 1, 1
end

function Fn.ColorHex(r, g, b)
    r = floor((Fn.SafeNumber(r, 1) * 255) + 0.5)
    g = floor((Fn.SafeNumber(g, 1) * 255) + 0.5)
    b = floor((Fn.SafeNumber(b, 1) * 255) + 0.5)
    if r < 0 then r = 0 elseif r > 255 then r = 255 end
    if g < 0 then g = 0 elseif g > 255 then g = 255 end
    if b < 0 then b = 0 elseif b > 255 then b = 255 end
    return format("|cff%02x%02x%02x", r, g, b)
end

function Fn.WrapColor(text, r, g, b)
    if not text or text == "" then
        return ""
    end
    return Fn.ColorHex(r, g, b) .. text .. "|r"
end

function Fn.GetReactionColor(unit)
    if type(unit) ~= "string" or Fn.IsSecret(unit) then
        return 1, 0.82, 0
    end
    if type(_G.UnitIsDeadOrGhost) == "function" then
        local okDead, dead = pcall(_G.UnitIsDeadOrGhost, unit)
        if okDead and Fn.SafeBool(dead) then
            return 0.55, 0.55, 0.55
        end
    end
    if type(_G.UnitIsTapDenied) == "function" then
        local okTap, tapped = pcall(_G.UnitIsTapDenied, unit)
        if okTap and Fn.SafeBool(tapped) then
            return 0.55, 0.55, 0.55
        end
    end
    if type(_G.UnitReaction) == "function" and type(_G.FACTION_BAR_COLORS) == "table" then
        local okR, reaction = pcall(_G.UnitReaction, unit, "player")
        reaction = okR and Fn.SafeNumber(reaction)
        if reaction and _G.FACTION_BAR_COLORS[reaction] then
            local c = _G.FACTION_BAR_COLORS[reaction]
            return c.r or 1, c.g or 0.82, c.b or 0
        end
    end
    if type(_G.UnitSelectionColor) == "function" then
        local okS, r, g, b = pcall(_G.UnitSelectionColor, unit)
        if okS then
            r = Fn.SafeNumber(r)
            g = Fn.SafeNumber(g)
            b = Fn.SafeNumber(b)
            if r and g and b then
                return r, g, b
            end
        end
    end
    return 1, 0.82, 0
end

function Fn.GetQualityColor(rarity)
    rarity = Fn.SafeNumber(rarity)
    if not rarity then
        return 1, 1, 1
    end
    local cItem = _G.C_Item
    if type(cItem) == "table" and type(cItem.GetItemQualityColor) == "function" then
        local ok, r, g, b = pcall(cItem.GetItemQualityColor, rarity)
        if ok then
            r = Fn.SafeNumber(r)
            g = Fn.SafeNumber(g)
            b = Fn.SafeNumber(b)
            if r and g and b then
                return r, g, b
            end
        end
    end
    local colors = _G.ITEM_QUALITY_COLORS
    if type(colors) == "table" and type(colors[rarity]) == "table" then
        local c = colors[rarity]
        return c.r or 1, c.g or 1, c.b or 1
    end
    local fb = Const.QUALITY_FALLBACK[rarity]
    if fb then
        return fb.r, fb.g, fb.b
    end
    return 1, 1, 1
end

function Fn.Print(msg)
    local chat = _G.DEFAULT_CHAT_FRAME
    if chat and chat.AddMessage then
        chat:AddMessage(Const.PREFIX .. tostring(msg))
    else
        print(Const.PREFIX .. tostring(msg))
    end
end

---------------------------------------------------------------------------
-- SavedVariables & Defaults
---------------------------------------------------------------------------

local function copyDefault(value)
    if type(value) ~= "table" then
        return value
    end
    local out = {}
    for k, v in pairs(value) do
        out[k] = copyDefault(v)
    end
    return out
end

function Fn.EnsureDB()
    if type(_G.XiusTooltipDB) ~= "table" then
        _G.XiusTooltipDB = {}
    end
    local db = _G.XiusTooltipDB
    db.showItemBreakdown = nil
    db.classicTheme = nil
    db.hideInCombat = nil
    db.detailedGuildRank = nil
    db.wordWrapLongLines = nil
    -- Migrate legacy XiusCore QoL disenchant setting once if unset in XiusTooltipDB
    if db.showDisenchantValue == nil then
        local coreDB = _G.XiusCoreDB
        if type(coreDB) == "table" and not Fn.IsSecretTable(coreDB) and type(coreDB.qol) == "table" and not Fn.IsSecretTable(coreDB.qol) then
            if coreDB.qol.disenchantValue ~= nil then
                db.showDisenchantValue = coreDB.qol.disenchantValue ~= false
            end
        end
    end
    for k, v in pairs(Const.DEFAULTS) do
        if db[k] == nil then
            db[k] = copyDefault(v)
        end
    end
    if db.disenchantDisplayMode ~= "ALWAYS" and db.disenchantDisplayMode ~= "SHIFT" and db.disenchantDisplayMode ~= "ALT" and db.disenchantDisplayMode ~= "CTRL" then
        db.disenchantDisplayMode = "ALWAYS"
    end
    if db.anchorMode ~= "DEFAULT" and db.anchorMode ~= "CURSOR" and db.anchorMode ~= "CUSTOM" then
        db.anchorMode = "DEFAULT"
    end
    local maxW = tonumber(db.maxTooltipWidth)
    if not maxW then
        db.maxTooltipWidth = 340
    elseif maxW < 260 then
        db.maxTooltipWidth = 260
    elseif maxW > 500 then
        db.maxTooltipWidth = 500
    end
    State.db = db
    ns.db = db
    return db
end

function Fn.ResetAll()
    local db = Fn.EnsureDB()
    for k in pairs(db) do
        if Const.DEFAULTS[k] == nil then
            db[k] = nil
        end
    end
    for k, v in pairs(Const.DEFAULTS) do
        db[k] = copyDefault(v)
    end
    db.customPos = nil
    Fn.ApplyLive()
end

function Fn.ApplyLive()
    local db = Fn.EnsureDB()
    if ns.Unit and ns.Unit.ApplySettings then
        ns.Unit.ApplySettings(db)
    end
    if ns.Item and ns.Item.ApplySettings then
        ns.Item.ApplySettings(db)
    end
end

ns.Apply = function()
    Fn.ApplyLive()
end

ns.ApplySettings = function()
    Fn.ApplyLive()
end

ns.GetDB = function()
    return Fn.EnsureDB()
end

ns.ResetDefaults = function()
    Fn.ResetAll()
end

---------------------------------------------------------------------------
-- Slash Commands (/xtooltip, /xtt)
---------------------------------------------------------------------------

local function registerSlash()
    _G.SLASH_XIUSTOOLTIP1 = "/xtooltip"
    _G.SLASH_XIUSTOOLTIP2 = "/xtt"
    _G.SlashCmdList.XIUSTOOLTIP = function(msg)
        local cmd = lower((gsub(match(tostring(msg or ""), "^%s*(.-)%s*$") or "", "%s+", " ")))
        if cmd == "" or cmd == "config" or cmd == "options" then
            if ns.Options and ns.Options.Open then
                ns.Options.Open()
            end
        elseif cmd == "move" or cmd == "unlock" then
            if ns.Unit and ns.Unit.SetMoverUnlocked then
                ns.Unit.SetMoverUnlocked(not State.moverUnlocked)
            end
        elseif cmd == "lock" then
            if ns.Unit and ns.Unit.SetMoverUnlocked then
                ns.Unit.SetMoverUnlocked(false)
            end
        elseif cmd == "reset" then
            local db = Fn.EnsureDB()
            db.customPos = nil
            if db.anchorMode == "CUSTOM" then
                db.anchorMode = "DEFAULT"
            end
            if ns.Unit and ns.Unit.ResetMoverPosition then
                ns.Unit.ResetMoverPosition()
            end
            Fn.ApplyLive()
            Fn.Print("Tooltip position reset to default.")
        elseif cmd == "reset all" or cmd == "defaults" then
            Fn.ResetAll()
            if ns.Options and ns.Options.RefreshIfOpen then
                ns.Options.RefreshIfOpen()
            end
            Fn.Print("All settings restored to defaults.")
        else
            Fn.Print("Commands: /xtt (open settings), /xtt move, /xtt lock, /xtt reset, /xtt reset all")
        end
    end
end

---------------------------------------------------------------------------
-- Boot & XiusCore Registration
---------------------------------------------------------------------------

local function registerWithCore()
    if State.coreRegistered then
        return
    end
    local core = _G.XiusCore
    if type(core) == "table" and type(core.RegisterModule) == "function" then
        pcall(core.RegisterModule, core, "Tooltip", ns)
        State.coreRegistered = true
    end
end

local bootFrame = CreateFrame("Frame")
bootFrame:RegisterEvent("ADDON_LOADED")
bootFrame:RegisterEvent("PLAYER_LOGIN")
bootFrame:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 == addonName then
            Fn.EnsureDB()
            registerSlash()
            registerWithCore()
            if ns.GS and ns.GS.Init then
                ns.GS.Init()
            end
            if ns.Unit and ns.Unit.Init then
                ns.Unit.Init()
            end
            if ns.Item and ns.Item.Init then
                ns.Item.Init()
            end
            if ns.Disenchant and ns.Disenchant.Init then
                ns.Disenchant.Init()
            end
            if ns.Options and ns.Options.OnLoaded then
                ns.Options.OnLoaded()
            end
            State.loaded = true
            Fn.ApplyLive()
        elseif arg1 == "XiusCore" then
            registerWithCore()
            if ns.Unit and ns.Unit.RegisterMoverWithCore then
                ns.Unit.RegisterMoverWithCore()
            end
            if ns.Options and ns.Options.Setup then
                ns.Options.Setup()
            end
        end
    elseif event == "PLAYER_LOGIN" then
        registerWithCore()
        if ns.Unit and ns.Unit.RegisterMoverWithCore then
            ns.Unit.RegisterMoverWithCore()
        end
        if ns.Options and ns.Options.Setup then
            ns.Options.Setup()
        end
        Fn.ApplyLive()
        bootFrame:UnregisterEvent("PLAYER_LOGIN")
        if State.loaded and State.coreRegistered then
            bootFrame:UnregisterEvent("ADDON_LOADED")
        end
    end
end)
