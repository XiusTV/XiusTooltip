--[[
    Xius Tooltip — Options
    Registers Xius Tooltip inside XiusCore's /xius settings window using
    XiusUISettingsLib widgets so look, feel, and controls match the Xius suite.
]]

local addonName, ns = ...

local type = type
local pcall = pcall
local tonumber = tonumber
local CreateFrame = CreateFrame
local UIParent = UIParent

local Const = ns.Const
local State = ns.State
local Fn = ns.Fn
local Unit = ns.Unit
local Options = ns.Options

local SUB_TABS = {
    { id = "content", text = "Tooltip Content" },
    { id = "bars", text = "Bars & Position" },
}

local ANCHOR_ITEMS = {
    { value = "DEFAULT", text = "Default Corner" },
    { value = "CURSOR", text = "Follow Cursor" },
    { value = "CUSTOM", text = "Custom Anchor" },
}

local DISENCHANT_DISPLAY_ITEMS = {
    { value = "ALWAYS", text = "Always On" },
    { value = "SHIFT", text = "Hold Shift" },
    { value = "ALT", text = "Hold Alt" },
    { value = "CTRL", text = "Hold Ctrl" },
}

local fallbackFrame

local function DB()
    return Fn.EnsureDB()
end

local function SettingsLib()
    return _G.XiusCoreSettingsLib or _G.XiusUISettingsLib
end

local function CoreLoaded()
    if _G.XiusCore and _G.XiusCore.isCore then
        return true
    end
    if SettingsLib() then
        return true
    end
    if _G.C_AddOns and _G.C_AddOns.IsAddOnLoaded then
        local ok, loaded = pcall(_G.C_AddOns.IsAddOnLoaded, "XiusCore")
        if ok and loaded then
            return true
        end
    end
    return false
end

local function Apply()
    Fn.ApplyLive()
end

local function RefreshPage()
    local Lib = SettingsLib()
    local function Go()
        if Lib and Lib.ShowPage and Lib.page == "Tooltip" and Lib.frame and Lib.frame:IsShown() then
            Lib:ShowPage("Tooltip", true)
        elseif Lib and Lib.RefreshPage then
            Lib:RefreshPage()
        end
    end
    if _G.C_Timer and _G.C_Timer.After then
        _G.C_Timer.After(0, Go)
    else
        Go()
    end
end

function Options.RefreshIfOpen()
    local Lib = SettingsLib()
    if not Lib or not Lib.frame or not Lib.frame:IsShown() then
        return
    end
    if Lib.page ~= "Tooltip" then
        return
    end
    RefreshPage()
end

local function BuildContentTab(api, db)
    api:AddSection("Enable")
    api:AddCheckbox("Enable Xius Tooltip", function()
        return db.enabled ~= false
    end, function(value)
        db.enabled = value and true or false
        Apply()
    end, "Master switch for all Xius Tooltip enhancements, dark styling, and docked bars.")

    api:AddSection("Unit & Guild")
    api:AddCheckbox("Class-colored names & text", function()
        return db.classColorText ~= false
    end, function(value)
        db.classColorText = value and true or false
        Apply()
    end, "Colors player names, race/class text, and NPC names by class or reaction.")

    api:AddCheckbox("Class-colored unit border", function()
        return db.classColorBorder ~= false
    end, function(value)
        db.classColorBorder = value and true or false
        Apply()
    end, "Colors the tooltip border by player class or NPC reaction.")

    api:AddCheckbox("Show player title", function()
        return db.showTitle ~= false
    end, function(value)
        db.showTitle = value and true or false
        Apply()
    end, "Includes PvP/earned character titles on the player name line.")

    api:AddCheckbox("Show guild name", function()
        return db.showGuildName ~= false
    end, function(value)
        db.showGuildName = value and true or false
        Apply()
    end, "Displays <Guild Name> in classic green below the player's name.")

    api:AddCheckbox("Show guild rank", function()
        return db.showGuildRank ~= false
    end, function(value)
        db.showGuildRank = value and true or false
        Apply()
    end, "Appends the player's guild rank and numeric index (e.g. Member [Rank 5]) beside their guild name.")

    api:AddSection("Inspect & Context")
    api:AddCheckbox("Show target of target (Target:)", function()
        return db.showTargetOfTarget ~= false
    end, function(value)
        db.showTargetOfTarget = value and true or false
        Apply()
    end, "Shows who the hovered unit is currently targeting, highlighting You in yellow.")

    api:AddCheckbox("Show talents & dual-spec", function()
        return db.showTalents ~= false
    end, function(value)
        db.showTalents = value and true or false
        Apply()
    end, "Displays active and secondary specializations with tree point splits via throttled inspect.")

    api:AddCheckbox("Show player Gear Rating & average iLvl", function()
        return db.showGearRating ~= false
    end, function(value)
        db.showGearRating = value and true or false
        Apply()
    end, "Displays total Gear Rating and average equipped item level for inspected players and yourself.")

    api:AddCheckbox("Show kills to level on mob tooltips", function()
        return db.showKillsToLevel ~= false
    end, function(value)
        db.showKillsToLevel = value and true or false
        Apply()
    end, "Adds Kills to level from remaining XP and recent XP from that mob, or a level estimate.")

    api:AddCheckbox("Show zone / location", function()
        return db.showZone ~= false
    end, function(value)
        db.showZone = value and true or false
        Apply()
    end, "Shows the current zone for yourself and group members when available.")

    api:AddSection("Item Tooltips")
    api:AddCheckbox("Show item Gear Rating & iLvl", function()
        return db.showItemGearRating ~= false
    end, function(value)
        db.showItemGearRating = value and true or false
        Apply()
    end, "Adds Gear Rating and item level to equippable item tooltips (plus Hunter Rating for Hunters).")

    api:AddCheckbox("Item quality colored border", function()
        return db.itemQualityBorder ~= false
    end, function(value)
        db.itemQualityBorder = value and true or false
        Apply()
    end, "Tints the item tooltip border to match item rarity (Poor grey through Legendary orange).")

    api:AddCheckbox("Show disenchant value on item tooltips", function()
        return db.showDisenchantValue ~= false
    end, function(value)
        db.showDisenchantValue = value and true or false
        Apply()
    end, "Displays expected disenchant value and material breakdown on eligible equipment tooltips.")

    api:AddDropdown("Disenchant Value Display", DISENCHANT_DISPLAY_ITEMS, function()
        return db.disenchantDisplayMode or "ALWAYS"
    end, function(value)
        db.disenchantDisplayMode = value
        Apply()
    end, "Choose whether the disenchant material breakdown is Always On or shown only while holding Shift, Alt, or Ctrl.")

    api:AddCheckbox("Show herb & ore node skill", function()
        return db.showNodeSkill ~= false
    end, function(value)
        db.showNodeSkill = value and true or false
        Apply()
    end, "Appends required Herbalism/Mining skill and your current skill on world node tooltips.")

    api:AddCheckbox("Short green stats (Equip: / Enchanted:)", function()
        return db.shortGreenStats == true
    end, function(value)
        db.shortGreenStats = value and true or false
        Apply()
    end, "Condenses verbose Classic Equip: and Enchanted: stat lines (e.g. +1% Hit, +24 Spell Power) on item tooltips.")
end

local function BuildBarsTab(api, db)
    api:AddSection("Docked Status Bars")
    api:AddCheckbox("Show health bar", function()
        return db.showHealthBar ~= false
    end, function(value)
        db.showHealthBar = value and true or false
        Apply()
    end, "Displays a docked green health bar directly beneath GameTooltip.")

    api:AddCheckbox("Show power bar", function()
        return db.showPowerBar ~= false
    end, function(value)
        db.showPowerBar = value and true or false
        Apply()
    end, "Displays a docked Mana/Rage/Energy/Focus bar directly beneath the health bar.")

    api:AddCheckbox("Show bar text", function()
        return db.showBarText == true
    end, function(value)
        db.showBarText = value and true or false
        Apply()
    end, "Shows numeric current / max (pct%) values on the docked health and power bars when readable.")

    api:AddSection("Position & Layout")
    api:AddDropdown("Tooltip anchor mode", ANCHOR_ITEMS, function()
        return db.anchorMode or "DEFAULT"
    end, function(value)
        db.anchorMode = value
        if value == "CUSTOM" and Unit.SetMoverUnlocked and not db.customPos then
            Unit.SetMoverUnlocked(true)
        elseif value ~= "CUSTOM" and Unit.SetMoverUnlocked then
            Unit.SetMoverUnlocked(false)
        end
        Apply()
    end, "Choose Default Corner, Follow Cursor, or Custom Anchor (use Move Tooltip to place).")

    api:AddSlider("Max tooltip width", 260, 500, 10, function()
        local w = tonumber(db.maxTooltipWidth) or 340
        if w < 260 then w = 260 end
        if w > 500 then w = 500 end
        return w
    end, function(value)
        db.maxTooltipWidth = value
        Apply()
    end, "Maximum width in pixels before long tooltip lines automatically wrap.")

    api:AddSection("Actions")
    api:AddButtonGroup({
        gap = 6,
        buttons = {
            {
                text = "Move Tooltip",
                width = 120,
                onClick = function()
                    if Unit.SetMoverUnlocked then
                        Unit.SetMoverUnlocked(not State.moverUnlocked)
                    end
                end,
            },
            {
                text = "Reset Position",
                width = 120,
                onClick = function()
                    db.anchorMode = "DEFAULT"
                    if Unit.SetMoverUnlocked then
                        Unit.SetMoverUnlocked(false)
                    end
                    if Unit.ResetMoverPosition then
                        Unit.ResetMoverPosition()
                    end
                    Apply()
                    RefreshPage()
                end,
            },
            {
                text = "Reset Defaults",
                width = 120,
                onClick = function()
                    Fn.ResetAll()
                    if Unit.SetMoverUnlocked then
                        Unit.SetMoverUnlocked(false)
                    end
                    if Unit.ResetMoverPosition then
                        Unit.ResetMoverPosition()
                    end
                    RefreshPage()
                end,
            },
        },
    })
end

function Options.Setup()
    if Options.ready then
        return
    end
    local Lib = SettingsLib()
    if not Lib or not Lib.RegisterModule then
        return
    end
    Lib:RegisterModule({
        id = "Tooltip",
        title = "Xius Tooltip",
        menuTitle = "Tooltip",
        group = "Utilities & System",
        order = 46,
        slashCommands = { "/xtooltip", "/xtt" },
        hidePageTitle = true,
        activeSubTab = "content",
        subTabs = SUB_TABS,
        defaults = Const.DEFAULTS,
        getDB = function()
            return DB()
        end,
        onResetDefaults = function()
            Fn.ResetAll()
        end,
        onUnlock = function(unlocked)
            if Unit.SetMoverUnlocked then
                Unit.SetMoverUnlocked(unlocked)
            end
        end,
        onUnlockFrames = function()
            if Unit.SetMoverUnlocked then
                Unit.SetMoverUnlocked(true)
            end
        end,
        buildContent = function(_, api, spec, tabId)
            local db = DB()
            if not db then
                api:AddNote("Xius Tooltip is still loading.")
                return
            end
            local subTab = tabId or (spec and spec.activeSubTab) or "content"
            if subTab == "bars" then
                BuildBarsTab(api, db)
            else
                BuildContentTab(api, db)
            end
        end,
    })
    Options.ready = true
end

local function EnsureFallback()
    if fallbackFrame then
        return fallbackFrame
    end
    local f = CreateFrame("Frame", "XiusTooltipFallbackOptions", UIParent)
    f:SetSize(340, 150)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:Hide()

    local bg = f:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.067, 0.075, 0.094, 0.95)

    local edge = f:CreateTexture(nil, "BORDER")
    edge:SetTexture(Const.WHITE)
    edge:SetVertexColor(1.0, 0.82, 0.0, 0.55)
    edge:SetPoint("TOPLEFT", 0, 0)
    edge:SetPoint("TOPRIGHT", 0, 0)
    edge:SetHeight(1)

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOP", 0, -14)
    title:SetTextColor(1.0, 0.82, 0.0)
    title:SetText("Xius Tooltip")

    local note = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    note:SetPoint("TOP", 0, -48)
    note:SetText("Enable XiusCore for full settings, or use /xtt move / /xtt reset.")

    local close = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    close:SetSize(80, 22)
    close:SetPoint("BOTTOM", 0, 16)
    close:SetText("Close")
    close:SetScript("OnClick", function()
        f:Hide()
    end)

    if _G.UISpecialFrames then
        _G.UISpecialFrames[#_G.UISpecialFrames + 1] = "XiusTooltipFallbackOptions"
    end
    fallbackFrame = f
    return f
end

function Options.Open(subTab)
    if CoreLoaded() then
        if not Options.ready then
            Options.Setup()
        end
        local Lib = SettingsLib()
        if Lib and Lib.OpenModule then
            Lib:OpenModule("Tooltip", subTab)
            return
        end
    end
    EnsureFallback():Show()
end

function Options.OnLoaded()
    if CoreLoaded() then
        Options.Setup()
    end
end

local waiter = CreateFrame("Frame")
waiter:RegisterEvent("ADDON_LOADED")
waiter:SetScript("OnEvent", function(self, _, name)
    if name == "XiusCore" or name == addonName then
        if CoreLoaded() then
            Options.Setup()
            self:UnregisterEvent("ADDON_LOADED")
        end
    end
end)
