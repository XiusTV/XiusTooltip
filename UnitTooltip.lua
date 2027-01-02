--[[
    Xius Tooltip — Unit Tooltip, Classic Theme, Borders, Docked Bars & Anchor
    Clean-room implementation with strict secret-value guards and zero
    BackdropTemplate usage on GameTooltip.
]]

local addonName, ns = ...

local type = type
local pairs = pairs
local ipairs = ipairs
local pcall = pcall
local tostring = tostring
local tonumber = tonumber
local floor = math.floor
local max = math.max
local format = string.format
local match = string.match
local find = string.find
local gsub = string.gsub
local lower = string.lower

local Const = ns.Const
local State = ns.State
local Fn = ns.Fn
local GS = ns.GS
local Unit = ns.Unit

Unit.wrappedLines = Unit.wrappedLines or {}
Unit.mapZoneCache = Unit.mapZoneCache or {}
Unit.tipGen = Unit.tipGen or {}
Unit.bars = Unit.bars or {}

---------------------------------------------------------------------------
-- Tooltip Line Accessors & Loot Protection
---------------------------------------------------------------------------

local function getLeftLine(tooltip, index)
    if Fn.IsSecretTable(tooltip) then
        return nil
    end
    if type(tooltip.GetLeftLine) == "function" then
        local ok, line = pcall(tooltip.GetLeftLine, tooltip, index)
        if ok and type(line) == "table" and not Fn.IsSecret(line) then
            return line
        end
    end
    local name = type(tooltip.GetName) == "function" and tooltip:GetName()
    if type(name) == "string" and name ~= "" then
        local line = _G[name .. "TextLeft" .. index]
        if type(line) == "table" and not Fn.IsSecret(line) then
            return line
        end
    end
    return nil
end

local function getRightLine(tooltip, index)
    if Fn.IsSecretTable(tooltip) then
        return nil
    end
    if type(tooltip.GetRightLine) == "function" then
        local ok, line = pcall(tooltip.GetRightLine, tooltip, index)
        if ok and type(line) == "table" and not Fn.IsSecret(line) then
            return line
        end
    end
    local name = type(tooltip.GetName) == "function" and tooltip:GetName()
    if type(name) == "string" and name ~= "" then
        local line = _G[name .. "TextRight" .. index]
        if type(line) == "table" and not Fn.IsSecret(line) then
            return line
        end
    end
    return nil
end

local function getLineText(fs)
    if type(fs) ~= "table" or Fn.IsSecret(fs) or type(fs.GetText) ~= "function" then
        return nil
    end
    local ok, text = pcall(fs.GetText, fs)
    if not ok then
        return nil
    end
    return Fn.SafeString(text)
end

local function getLineColor(fs)
    if type(fs) ~= "table" or Fn.IsSecret(fs) or type(fs.GetTextColor) ~= "function" then
        return 1, 1, 1
    end
    local ok, r, g, b = pcall(fs.GetTextColor, fs)
    if ok then
        return Fn.SafeNumber(r, 1), Fn.SafeNumber(g, 1), Fn.SafeNumber(b, 1)
    end
    return 1, 1, 1
end

local function getNumLinesSafe(tooltip)
    if Fn.IsSecretTable(tooltip) or type(tooltip.NumLines) ~= "function" then
        return 0
    end
    local ok, n = pcall(tooltip.NumLines, tooltip)
    if ok then
        return Fn.SafeNumber(n, 0)
    end
    return 0
end

function Unit.IsLootTooltip(tooltip)
    if Fn.IsSecretTable(tooltip) then
        return true
    end
    if type(tooltip.GetOwner) == "function" then
        local okO, owner = pcall(tooltip.GetOwner, tooltip)
        if okO and type(owner) == "table" and not Fn.IsSecret(owner) then
            if owner.rollID ~= nil then
                return true
            end
            if type(owner.GetSlotIndex) == "function" and type(owner.GetItemSlotType) == "function" then
                return true
            end
            if type(owner.GetName) == "function" then
                local okN, oname = pcall(owner.GetName, owner)
                oname = okN and Fn.SafeString(oname)
                if oname and (find(oname, "LootFrame", 1, true)
                    or find(oname, "GroupLoot", 1, true)
                    or find(oname, "BonusRoll", 1, true)
                    or find(oname, "MasterLoot", 1, true)) then
                    return true
                end
            end
        end
    end
    return false
end

function Unit.BumpGen(tooltip)
    local gen = (Unit.tipGen[tooltip] or 0) + 1
    Unit.tipGen[tooltip] = gen
    return gen
end

---------------------------------------------------------------------------
-- Classic Theme & Secret-Safe NineSlice Border Coloring
---------------------------------------------------------------------------

local function applyNineSliceColors(tooltip, bg, border)
    local nsSlice = tooltip.NineSlice
    if type(nsSlice) == "table" and not Fn.IsSecret(nsSlice) then
        if bg and type(nsSlice.SetCenterColor) == "function" then
            pcall(nsSlice.SetCenterColor, nsSlice, bg.r, bg.g, bg.b, bg.a)
        end
        if border and type(nsSlice.SetBorderColor) == "function" then
            pcall(nsSlice.SetBorderColor, nsSlice, border.r, border.g, border.b, border.a)
        end
        return true
    end
    if not Fn.TooltipHasSecrets(tooltip) then
        if bg and type(tooltip.SetBackdropColor) == "function" then
            pcall(tooltip.SetBackdropColor, tooltip, bg.r, bg.g, bg.b, bg.a)
        end
        if border and type(tooltip.SetBackdropBorderColor) == "function" then
            pcall(tooltip.SetBackdropBorderColor, tooltip, border.r, border.g, border.b, border.a)
        end
    end
    return false
end

function Unit.ApplyTooltipChrome(tooltip, borderR, borderG, borderB)
    local db = Fn.EnsureDB()
    if not db.enabled or Fn.IsSecretTable(tooltip) then
        return
    end
    if type(tooltip.IsForbidden) == "function" then
        local okF, forbidden = pcall(tooltip.IsForbidden, tooltip)
        if not okF or forbidden == true then
            return
        end
    end
    if Unit.IsLootTooltip(tooltip) then
        return
    end

    local bg = Const.CLASSIC_BG
    local border = Const.CLASSIC_BORDER
    local core = _G.XiusCore
    if type(core) == "table" and type(core.GetThemeTokens) == "function" then
        local t = core:GetThemeTokens()
        Unit.themeBgPool = Unit.themeBgPool or {}
        Unit.themeBgPool[1], Unit.themeBgPool[2], Unit.themeBgPool[3], Unit.themeBgPool[4] = t.bgR, t.bgG, t.bgB, 0.94
        bg = Unit.themeBgPool
        Unit.themeBorderPool = Unit.themeBorderPool or {}
        Unit.themeBorderPool[1], Unit.themeBorderPool[2], Unit.themeBorderPool[3], Unit.themeBorderPool[4] = t.borderR, t.borderG, t.borderB, t.borderA
        border = Unit.themeBorderPool
    end
    if borderR and borderG and borderB then
        Unit.borderPool = Unit.borderPool or {}
        local bTbl = Unit.borderPool[tooltip]
        if not bTbl then
            bTbl = { r = borderR, g = borderG, b = borderB, a = 0.95 }
            Unit.borderPool[tooltip] = bTbl
        else
            bTbl.r, bTbl.g, bTbl.b, bTbl.a = borderR, borderG, borderB, 0.95
        end
        border = bTbl
    end

    Unit.activeBorder = Unit.activeBorder or {}
    Unit.activeBorder[tooltip] = border

    local gen = Unit.BumpGen(tooltip)
    applyNineSliceColors(tooltip, bg, border)

    if _G.C_Timer and _G.C_Timer.After then
        Unit.pendingChrome = Unit.pendingChrome or {}
        Unit.pendingChrome[tooltip] = gen
        if not Unit.chromeFlushFn then
            Unit.chromeFlushFn = function()
                Unit.chromeFlushArmed = false
                local pending = Unit.pendingChrome
                if not pending then
                    return
                end
                for tip, tipGen in pairs(pending) do
                    pending[tip] = nil
                    if Unit.tipGen[tip] == tipGen and type(tip.IsShown) == "function" then
                        local okS, shown = pcall(tip.IsShown, tip)
                        if okS and not Fn.IsSecret(shown) and shown then
                            local b = Unit.activeBorder and Unit.activeBorder[tip] or Const.CLASSIC_BORDER
                            applyNineSliceColors(tip, Const.CLASSIC_BG, b)
                        end
                    end
                end
            end
        end
        if not Unit.chromeFlushArmed then
            Unit.chromeFlushArmed = true
            _G.C_Timer.After(0, Unit.chromeFlushFn)
        end
    end
end

function Unit.ResetTooltipChrome(tooltip)
    local db = Fn.EnsureDB()
    if Fn.IsSecretTable(tooltip) or Unit.IsLootTooltip(tooltip) then
        return
    end
    Unit.activeBorder = Unit.activeBorder or {}
    Unit.activeBorder[tooltip] = nil
    Unit.BumpGen(tooltip)
    if db.enabled then
        applyNineSliceColors(tooltip, Const.CLASSIC_BG, Const.CLASSIC_BORDER)
    end
end

---------------------------------------------------------------------------
-- Word-Wrap Long Tooltip Lines
---------------------------------------------------------------------------

function Unit.ResetWrappedLines(tooltip)
    local list = Unit.wrappedLines[tooltip]
    if type(list) ~= "table" then
        return
    end
    for i = 1, #list do
        local fs = list[i]
        if type(fs) == "table" and not Fn.IsSecret(fs) and type(fs.SetWidth) == "function" then
            pcall(fs.SetWidth, fs, 0)
        end
    end
    Unit.wrappedLines[tooltip] = nil
end

function Unit.WrapTooltipLines(tooltip)
    local db = Fn.EnsureDB()
    if not db.enabled or Fn.TooltipHasSecrets(tooltip) then
        return
    end
    local maxW = Fn.SafeNumber(db.maxTooltipWidth, 340)
    if maxW < 260 then maxW = 260 end
    if maxW > 500 then maxW = 500 end

    local count = getNumLinesSafe(tooltip)
    if count <= 0 then
        return
    end

    local wrapped = {}
    for i = 1, count do
        local left = getLeftLine(tooltip, i)
        if left and type(left.GetStringWidth) == "function" then
            local okW, sw = pcall(left.GetStringWidth, left)
            sw = okW and Fn.SafeNumber(sw)
            if sw and sw > maxW then
                if type(left.SetWordWrap) == "function" then
                    pcall(left.SetWordWrap, left, true)
                end
                if type(left.SetNonSpaceWrap) == "function" then
                    pcall(left.SetNonSpaceWrap, left, false)
                end
                if type(left.SetWidth) == "function" then
                    pcall(left.SetWidth, left, maxW)
                    wrapped[#wrapped + 1] = left
                end
            end
        end
    end
    Unit.wrappedLines[tooltip] = (#wrapped > 0) and wrapped or nil
end

---------------------------------------------------------------------------
-- Docked Health Bar & Power Bar (Plain StatusBars — No BackdropTemplate)
---------------------------------------------------------------------------

local function createFlatBar(name, parent)
    local bar = CreateFrame("StatusBar", name, parent)
    bar:SetStatusBarTexture(Const.BAR_TEXTURE)
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(1)
    bar:Hide()

    local bg = bar:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.05, 0.05, 0.07, 0.90)
    bar.bg = bg

    local topEdge = bar:CreateTexture(nil, "BORDER")
    topEdge:SetColorTexture(0.25, 0.25, 0.28, 0.95)
    topEdge:SetPoint("TOPLEFT", bar, "TOPLEFT", -1, 1)
    topEdge:SetPoint("TOPRIGHT", bar, "TOPRIGHT", 1, 1)
    topEdge:SetHeight(1)

    local botEdge = bar:CreateTexture(nil, "BORDER")
    botEdge:SetColorTexture(0.25, 0.25, 0.28, 0.95)
    botEdge:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", -1, -1)
    botEdge:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 1, -1)
    botEdge:SetHeight(1)

    local leftEdge = bar:CreateTexture(nil, "BORDER")
    leftEdge:SetColorTexture(0.25, 0.25, 0.28, 0.95)
    leftEdge:SetPoint("TOPLEFT", bar, "TOPLEFT", -1, 1)
    leftEdge:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", -1, -1)
    leftEdge:SetWidth(1)

    local rightEdge = bar:CreateTexture(nil, "BORDER")
    rightEdge:SetColorTexture(0.25, 0.25, 0.28, 0.95)
    rightEdge:SetPoint("TOPRIGHT", bar, "TOPRIGHT", 1, 1)
    rightEdge:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 1, -1)
    rightEdge:SetWidth(1)

    local textOverlay = CreateFrame("Frame", nil, bar)
    textOverlay:SetAllPoints(bar)
    textOverlay:SetFrameLevel((bar:GetFrameLevel() or 1) + 2)
    if type(textOverlay.SetClipsChildren) == "function" then
        textOverlay:SetClipsChildren(true)
    end
    bar.textOverlay = textOverlay

    local text = textOverlay:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    local fontPath = text:GetFont()
    text:SetFont(fontPath or "Fonts\\FRIZQT__.TTF", 10, "OUTLINE")
    text:SetTextColor(1, 1, 1, 1)
    text:SetPoint("LEFT", textOverlay, "LEFT", 4, 0)
    text:SetPoint("RIGHT", textOverlay, "RIGHT", -4, 0)
    text:SetJustifyH("CENTER")
    text:SetWordWrap(false)
    text:SetText("")
    text:Hide()
    bar.Text = text

    return bar
end

local function ensureBars()
    local gt = _G.GameTooltip
    if not gt then
        return nil
    end
    if not Unit.bars.health then
        Unit.bars.health = createFlatBar("XiusTooltipHealthBar", gt)
    end
    if not Unit.bars.power then
        Unit.bars.power = createFlatBar("XiusTooltipPowerBar", gt)
    end
    return Unit.bars.health, Unit.bars.power
end

local function suppressBlizzardStatusBar(suppress)
    local sb = _G.GameTooltipStatusBar
    if type(sb) ~= "table" or Fn.IsSecret(sb) then
        return
    end
    if suppress then
        pcall(sb.SetAlpha, sb, 0)
        pcall(sb.Hide, sb)
    else
        pcall(sb.SetAlpha, sb, 1)
    end
end

local function applyBottomPadding(tooltip)
    local db = Fn.EnsureDB()
    if not db.enabled or Fn.IsSecretTable(tooltip) or Fn.TooltipHasSecrets(tooltip) then
        return
    end
    if type(tooltip.SetPadding) == "function" then
        pcall(tooltip.SetPadding, tooltip, 0, 6, 0, 0)
    end
end

local function clearBottomPadding(tooltip)
    if Fn.IsSecretTable(tooltip) then
        return
    end
    if type(tooltip.ClearPadding) == "function" then
        pcall(tooltip.ClearPadding, tooltip)
    elseif type(tooltip.SetPadding) == "function" then
        pcall(tooltip.SetPadding, tooltip, 0, 0, 0, 0)
    end
end

-- NineSlice tooltip art extends a few pixels past GameTooltip's BOTTOM.
-- Keep docked bars below that visual edge so they do not cover the border.
local BAR_EDGE_GAP = 8
local BAR_STACK_GAP = 2
local BAR_TEXT_PAD = 12

local function safeFrameWidth(frame)
    if type(frame) ~= "table" or type(frame.GetWidth) ~= "function" then
        return nil
    end
    local ok, width = pcall(frame.GetWidth, frame)
    if not ok then
        return nil
    end
    return Fn.SafeNumber(width)
end

local function getBarTextWidth(bar)
    if not bar or not bar.Text or type(bar.Text.IsShown) ~= "function" then
        return 0
    end
    local okS, shown = pcall(bar.Text.IsShown, bar.Text)
    if not okS or Fn.IsSecret(shown) or not shown then
        return 0
    end
    local widthFn = bar.Text.GetUnboundedStringWidth or bar.Text.GetStringWidth
    if type(widthFn) ~= "function" then
        return 0
    end
    local okW, width = pcall(widthFn, bar.Text)
    if not okW then
        return 0
    end
    return Fn.SafeNumber(width, 0) or 0
end

local function clearBarMinWidth(tooltip)
    if not Unit.barMinWidthApplied then
        return
    end
    local restore = Unit.prevMinWidth or 0
    Unit.barMinWidthApplied = nil
    Unit.prevMinWidth = nil
    if Fn.IsSecretTable(tooltip) or type(tooltip.SetMinimumWidth) ~= "function" then
        return
    end
    pcall(tooltip.SetMinimumWidth, tooltip, restore, false)
end

local function fitTooltipToBarText(tooltip, hpBar, pwBar)
    local db = Fn.EnsureDB()
    if not db.enabled or not db.showBarText then
        return
    end
    if Fn.IsSecretTable(tooltip) or Fn.TooltipHasSecrets(tooltip) then
        return
    end
    local textW = max(getBarTextWidth(hpBar), getBarTextWidth(pwBar))
    if textW <= 0 then
        return
    end
    local need = textW + BAR_TEXT_PAD
    local tipW = safeFrameWidth(tooltip)
    if not tipW or need <= tipW + 0.5 then
        return
    end
    if type(tooltip.SetMinimumWidth) ~= "function" then
        return
    end
    if not Unit.barMinWidthApplied then
        local prev = 0
        if type(tooltip.GetMinimumWidth) == "function" then
            local okM, minW = pcall(tooltip.GetMinimumWidth, tooltip)
            prev = (okM and Fn.SafeNumber(minW, 0)) or 0
        end
        Unit.prevMinWidth = prev
        Unit.barMinWidthApplied = true
    end
    pcall(tooltip.SetMinimumWidth, tooltip, need, true)
    pcall(tooltip.Show, tooltip)
end

local function formatWithCommas(n)
    local str = tostring(floor(n + 0.5))
    while true do
        local nextStr, k = gsub(str, "^(-?%d+)(%d%d%d)", "%1,%2")
        str = nextStr
        if k == 0 then
            break
        end
    end
    return str
end

local function updateBarText(bar, unit, curVal, maxVal, showText, isPower, powerType)
    if not bar or not bar.Text then
        return
    end
    if not showText then
        bar.Text:SetText("")
        bar.Text:Hide()
        return
    end
    local c = Fn.SafeNumber(curVal)
    local m = Fn.SafeNumber(maxVal)
    if c and m and m > 0 then
        local pct = floor((c / m) * 100 + 0.5)
        bar.Text:SetText(format("%s / %s (%d%%)", formatWithCommas(c), formatWithCommas(m), pct))
        bar.Text:Show()
        return
    end
    if curVal ~= nil and maxVal ~= nil then
        local curDisp, maxDisp = curVal, maxVal
        if type(_G.AbbreviateNumbers) == "function" then
            local okC, ac = pcall(_G.AbbreviateNumbers, curVal)
            if okC and ac ~= nil then
                curDisp = ac
            end
            local okM, am = pcall(_G.AbbreviateNumbers, maxVal)
            if okM and am ~= nil then
                maxDisp = am
            end
        end
        local pctVal
        local curve = _G.CurveConstants and _G.CurveConstants.ScaleTo100
        if not isPower and type(_G.UnitHealthPercent) == "function" then
            local okP, p = pcall(_G.UnitHealthPercent, unit, true, curve)
            if okP and p then
                pctVal = p
            end
        elseif isPower and type(_G.UnitPowerPercent) == "function" then
            local okP, p = pcall(_G.UnitPowerPercent, unit, powerType, true, curve)
            if okP and p then
                pctVal = p
            end
        end
        local okText = false
        if pctVal then
            okText = pcall(bar.Text.SetFormattedText, bar.Text, "%s / %s (%d%%)", curDisp, maxDisp, pctVal)
        end
        if not okText then
            okText = pcall(bar.Text.SetFormattedText, bar.Text, "%s / %s", curDisp, maxDisp)
        end
        if okText then
            bar.Text:Show()
            return
        end
    end
    bar.Text:SetText("")
    bar.Text:Hide()
end

local function getPowerColor(unit)
    if type(_G.UnitPowerType) == "function" then
        local ok, pType, pToken = pcall(_G.UnitPowerType, unit)
        if ok then
            local token = Fn.SafeString(pToken)
            local pNum = Fn.SafeNumber(pType)
            local pbc = _G.PowerBarColor
            if type(pbc) == "table" then
                local c = (token and pbc[token]) or (pNum and pbc[pNum])
                if type(c) == "table" then
                    return c.r or 0, c.g or 0, c.b or 1, pNum
                end
            end
            return 0.0, 0.45, 0.95, pNum
        end
    end
    return 0.0, 0.45, 0.95, nil
end

local function updateDockedBars(unit)
    local db = Fn.EnsureDB()
    local gt = _G.GameTooltip
    local hpBar, pwBar = ensureBars()
    if not gt or not hpBar or not pwBar then
        return
    end

    if not db.enabled or (not db.showHealthBar and not db.showPowerBar) then
        hpBar:Hide()
        pwBar:Hide()
        suppressBlizzardStatusBar(false)
        return
    end

    suppressBlizzardStatusBar(true)

    if type(unit) ~= "string" or not Fn.SafeUnitExists(unit) then
        hpBar:Hide()
        pwBar:Hide()
        return
    end

    local barH = db.showBarText and 14 or 8
    local anchorY = -BAR_EDGE_GAP

    if db.showHealthBar then
        local okMax, maxHP = pcall(_G.UnitHealthMax, unit)
        local okCur, curHP = pcall(_G.UnitHealth, unit)
        if hpBar._xttAnchorY ~= anchorY or hpBar._xttBarH ~= barH or hpBar._xttGT ~= gt then
            hpBar:ClearAllPoints()
            hpBar:SetPoint("TOPLEFT", gt, "BOTTOMLEFT", 2, anchorY)
            hpBar:SetPoint("TOPRIGHT", gt, "BOTTOMRIGHT", -2, anchorY)
            hpBar:SetHeight(barH)
            hpBar:SetStatusBarColor(0.10, 0.80, 0.15)
            hpBar._xttAnchorY = anchorY
            hpBar._xttBarH = barH
            hpBar._xttGT = gt
            if hpBar.textOverlay then
                hpBar.textOverlay:SetFrameLevel((hpBar:GetFrameLevel() or 1) + 2)
            end
        end
        local safeMaxHP = okMax and Fn.SafeNumber(maxHP) or nil
        local safeCurHP = okCur and Fn.SafeNumber(curHP) or nil
        if safeMaxHP ~= nil and safeCurHP ~= nil then
            pcall(hpBar.SetMinMaxValues, hpBar, 0, safeMaxHP)
            pcall(hpBar.SetValue, hpBar, safeCurHP)
        end
        updateBarText(hpBar, unit, curHP, maxHP, db.showBarText, false, nil)
        if not hpBar:IsShown() then
            hpBar:Show()
        end
        anchorY = anchorY - barH - BAR_STACK_GAP
    else
        hpBar:Hide()
    end

    if db.showPowerBar then
        local okMaxP, maxP = pcall(_G.UnitPowerMax, unit)
        local okCurP, curP = pcall(_G.UnitPower, unit)
        local safeMaxP = okMaxP and Fn.SafeNumber(maxP)
        local hasPower = (safeMaxP == nil and okMaxP and maxP ~= nil) or (safeMaxP and safeMaxP > 0)
        if hasPower then
            local pr, pg, pb, pNum = getPowerColor(unit)
            if pwBar._xttAnchorY ~= anchorY or pwBar._xttBarH ~= barH or pwBar._xttGT ~= gt then
                pwBar:ClearAllPoints()
                pwBar:SetPoint("TOPLEFT", gt, "BOTTOMLEFT", 2, anchorY)
                pwBar:SetPoint("TOPRIGHT", gt, "BOTTOMRIGHT", -2, anchorY)
                pwBar:SetHeight(barH)
                pwBar._xttAnchorY = anchorY
                pwBar._xttBarH = barH
                pwBar._xttGT = gt
                if pwBar.textOverlay then
                    pwBar.textOverlay:SetFrameLevel((pwBar:GetFrameLevel() or 1) + 2)
                end
            end
            if pwBar._xttPR ~= pr or pwBar._xttPG ~= pg or pwBar._xttPB ~= pb then
                pwBar:SetStatusBarColor(pr, pg, pb)
                pwBar._xttPR, pwBar._xttPG, pwBar._xttPB = pr, pg, pb
            end
            local safeMaxP = okMaxP and Fn.SafeNumber(maxP) or nil
            local safeCurP = okCurP and Fn.SafeNumber(curP) or nil
            if safeMaxP ~= nil then
                pcall(pwBar.SetMinMaxValues, pwBar, 0, safeMaxP)
            end
            if safeCurP ~= nil then
                pcall(pwBar.SetValue, pwBar, safeCurP)
            end
            updateBarText(pwBar, unit, curP, maxP, db.showBarText, true, pNum)
            if not pwBar:IsShown() then
                pwBar:Show()
            end
        else
            pwBar:Hide()
        end
    else
        pwBar:Hide()
    end

    fitTooltipToBarText(gt, hpBar, pwBar)
end

local function stopBarTicker()
    if Unit.barTicker and Unit.barTicker.Cancel then
        Unit.barTicker:Cancel()
    end
    Unit.barTicker = nil
    Unit.activeUnit = nil
    Unit.activeGUID = nil
    if Unit.bars.health then
        Unit.bars.health:Hide()
    end
    if Unit.bars.power then
        Unit.bars.power:Hide()
    end
end

local function onBarTickerTick()
    local gt = _G.GameTooltip
    if not gt or not gt:IsShown() or not Unit.activeUnit then
        stopBarTicker()
        return
    end
    if not Fn.SafeUnitExists(Unit.activeUnit) then
        stopBarTicker()
        return
    end
    updateDockedBars(Unit.activeUnit)
end

local function startBarTicker(unit, guid)
    stopBarTicker()
    Unit.activeUnit = unit
    Unit.activeGUID = guid
    updateDockedBars(unit)

    local db = Fn.EnsureDB()
    if not db.enabled or (not db.showHealthBar and not db.showPowerBar) then
        return
    end
    if _G.C_Timer and _G.C_Timer.NewTicker then
        Unit.barTicker = _G.C_Timer.NewTicker(0.2, onBarTickerTick)
    end
end

---------------------------------------------------------------------------
-- Unit Resolution & Formatting Helpers
---------------------------------------------------------------------------

function Unit.KillsToLevel(unit)
    if Fn.IsSecret(unit) then return nil end
    local tracker = _G.XiusTracker
    if tracker and tracker.KillsToLevelLine then return tracker.KillsToLevelLine(unit, true) end
    if not unit or Fn.SafeUnitIsPlayer(unit) then
        return nil
    end
    if type(_G.UnitCanAttack) == "function" then
        local ok, can = pcall(_G.UnitCanAttack, "player", unit)
        if not ok or Fn.IsSecret(can) or not can then
            return nil
        end
    end
    local level = Fn.SafeUnitLevel("player")
    local maxLevel = 60
    if type(_G.GetMaxPlayerLevel) == "function" then
        local okMax, valMax = pcall(_G.GetMaxPlayerLevel)
        if okMax and not Fn.IsSecret(valMax) and type(valMax) == "number" and valMax > 0 then
            maxLevel = valMax
        end
    end
    if not level or level <= 0 or level >= maxLevel then
        return nil
    end
    local xpNow = Fn.SafeNumber(_G.UnitXP and _G.UnitXP("player"))
    local xpMax = Fn.SafeNumber(_G.UnitXPMax and _G.UnitXPMax("player"))
    if type(xpNow) ~= "number" or type(xpMax) ~= "number" or xpMax <= 0 or xpMax <= xpNow then
        return nil
    end
    local mob = Fn.SafeUnitLevel(unit)
    if not mob or mob <= 0 then
        return nil
    end
    if type(_G.UnitIsTrivial) == "function" then
        local okT, trivial = pcall(_G.UnitIsTrivial, unit)
        if not okT or Fn.IsSecret(trivial) or trivial == true then
            return nil
        end
    end
    if type(_G.GetQuestDifficultyColor) == "function" then
        local okC, color = pcall(_G.GetQuestDifficultyColor, mob)
        if okC and type(color) == "table" then
            if color.font == "QuestDifficulty_Trivial" then
                return nil
            end
            local trivial = type(_G.QuestDifficultyColors) == "table" and _G.QuestDifficultyColors["trivial"] or nil
            local tr = (type(trivial) == "table" and type(trivial.r) == "number") and trivial.r or 0.5
            local tg = (type(trivial) == "table" and type(trivial.g) == "number") and trivial.g or 0.5
            local tb = (type(trivial) == "table" and type(trivial.b) == "number") and trivial.b or 0.5
            if type(color.r) == "number" and type(color.g) == "number" and type(color.b) == "number" then
                if math.abs(color.r - tr) < 0.01 and math.abs(color.g - tg) < 0.01 and math.abs(color.b - tb) < 0.01 then
                    return nil
                end
            end
        end
    end
    local name = Fn.SafeUnitName(unit)
    local samples = _G.XiusTrackerKillXP
    local per = (type(samples) == "table" and type(name) == "string") and samples[name] or nil
    if type(per) ~= "number" or per <= 0 then
        per = level * 5 + 45
        if mob >= level then
            per = per * (1 + 0.05 * math.min(mob - level, 4))
        else
            per = per * math.max(0.1, 1 - (level - mob) * 0.1)
        end
        local class
        if type(_G.UnitClassification) == "function" then
            local ok, value = pcall(_G.UnitClassification, unit)
            class = ok and Fn.SafeString(value) or nil
        end
        if class == "elite" or class == "rareelite" or class == "worldboss" then
            per = per * 2
        end
        per = math.max(1, floor(per + 0.5))
    end
    if type(per) ~= "number" or per <= 0 then
        return nil
    end
    local left = xpMax - xpNow
    local rested = 0
    if type(_G.GetXPExhaustion) == "function" then
        local ok, value = pcall(_G.GetXPExhaustion)
        if ok and not Fn.IsSecret(value) and type(value) == "number" then
            rested = value
        end
    end
    if rested > 0 and rested * 2 >= left then
        return math.ceil(left / (per * 2))
    end
    if rested > 0 then
        return math.ceil(rested / per) + math.ceil((left - rested * 2) / per)
    end
    return math.ceil(left / per)
end

local function resolveUnitFromTooltip(tooltip, data)
    local guid = nil
    if type(data) == "table" and not Fn.IsSecretTable(data) then
        guid = Fn.SafeString(data.guid)
    end
    if guid and type(_G.UnitTokenFromGUID) == "function" then
        local okT, tok = pcall(_G.UnitTokenFromGUID, guid)
        tok = okT and Fn.SafeString(tok)
        if tok and Fn.SafeUnitExists(tok) then
            return tok, guid
        end
    end

    local _, ttUnit = Fn.SafeGetTooltipUnit(tooltip)
    if ttUnit and Fn.SafeUnitExists(ttUnit) then
        return ttUnit, guid or Fn.SafeUnitGUID(ttUnit)
    end

    if type(tooltip.GetOwner) == "function" then
        local okO, owner = pcall(tooltip.GetOwner, tooltip)
        if okO and type(owner) == "table" and not Fn.IsSecret(owner) then
            local oUnit = Fn.SafeString(owner.unit)
            if oUnit and Fn.SafeUnitExists(oUnit) then
                return oUnit, guid or Fn.SafeUnitGUID(oUnit)
            end
        end
    end

    if Fn.SafeUnitExists("mouseover") then
        return "mouseover", guid or Fn.SafeUnitGUID("mouseover")
    end

    return nil, guid
end

local function shiftLinesDown(tooltip, startIndex)
    local count = getNumLinesSafe(tooltip)
    if count < startIndex then
        return
    end
    tooltip:AddLine(" ")
    local newCount = getNumLinesSafe(tooltip)
    for i = newCount, startIndex + 1, -1 do
        local srcL = getLeftLine(tooltip, i - 1)
        local dstL = getLeftLine(tooltip, i)
        if srcL and dstL then
            local txt = getLineText(srcL) or ""
            local r, g, b = getLineColor(srcL)
            pcall(dstL.SetText, dstL, txt)
            pcall(dstL.SetTextColor, dstL, r, g, b)
            pcall(dstL.Show, dstL)
        end
        local srcR = getRightLine(tooltip, i - 1)
        local dstR = getRightLine(tooltip, i)
        if srcR and dstR then
            local rTxt = getLineText(srcR)
            if rTxt and rTxt ~= "" then
                local rr, rg, rb = getLineColor(srcR)
                pcall(dstR.SetText, dstR, rTxt)
                pcall(dstR.SetTextColor, dstR, rr, rg, rb)
                pcall(dstR.Show, dstR)
            else
                pcall(dstR.SetText, dstR, "")
                pcall(dstR.Hide, dstR)
            end
        end
    end
end

local function removeLineAt(tooltip, removeIndex)
    local count = getNumLinesSafe(tooltip)
    if count < removeIndex then
        return
    end
    for i = removeIndex, count - 1 do
        local srcL = getLeftLine(tooltip, i + 1)
        local dstL = getLeftLine(tooltip, i)
        if srcL and dstL then
            local txt = getLineText(srcL) or ""
            local r, g, b = getLineColor(srcL)
            pcall(dstL.SetText, dstL, txt)
            pcall(dstL.SetTextColor, dstL, r, g, b)
        end
        local srcR = getRightLine(tooltip, i + 1)
        local dstR = getRightLine(tooltip, i)
        if srcR and dstR then
            local rTxt = getLineText(srcR)
            if rTxt and rTxt ~= "" then
                local rr, rg, rb = getLineColor(srcR)
                pcall(dstR.SetText, dstR, rTxt)
                pcall(dstR.SetTextColor, dstR, rr, rg, rb)
                pcall(dstR.Show, dstR)
            else
                pcall(dstR.SetText, dstR, "")
                pcall(dstR.Hide, dstR)
            end
        end
    end
    local lastL = getLeftLine(tooltip, count)
    local lastR = getRightLine(tooltip, count)
    if lastL then
        pcall(lastL.SetText, lastL, "")
        pcall(lastL.Hide, lastL)
    end
    if lastR then
        pcall(lastR.SetText, lastR, "")
        pcall(lastR.Hide, lastR)
    end
end

local function stripTailLinesAfter(tooltip, keepIndex)
    local count = getNumLinesSafe(tooltip)
    for i = keepIndex + 1, count do
        local left = getLeftLine(tooltip, i)
        local right = getRightLine(tooltip, i)
        if left then
            pcall(left.SetText, left, "")
            pcall(left.Hide, left)
        end
        if right then
            pcall(right.SetText, right, "")
            pcall(right.Hide, right)
        end
    end
end

local function formatGuildLine(guildName, rankName, rankIndex, db)
    local text = Fn.WrapColor("<" .. guildName .. ">", 0.25, 1.00, 0.25)
    if db.showGuildRank and rankName and rankName ~= "" then
        if rankIndex ~= nil then
            text = text .. " " .. Fn.WrapColor(format("%s [Rank %d]", rankName, rankIndex + 1), 1, 1, 1)
        else
            text = text .. " " .. Fn.WrapColor(rankName, 1, 1, 1)
        end
    end
    return text
end

local function difficultyColorForLevel(level)
    if type(_G.GetQuestDifficultyColor) == "function" then
        local ok, c = pcall(_G.GetQuestDifficultyColor, level)
        if ok and type(c) == "table" then
            return c.r or 1, c.g or 1, c.b or 1
        end
    end
    return 1, 1, 1
end

local function isHostileToPlayer(unit)
    if type(_G.UnitIsEnemy) == "function" then
        local ok, enemy = pcall(_G.UnitIsEnemy, "player", unit)
        if ok and Fn.SafeBool(enemy) then
            return true
        end
    end
    if type(_G.UnitCanAttack) == "function" then
        local ok, atk = pcall(_G.UnitCanAttack, "player", unit)
        if ok and Fn.SafeBool(atk) then
            return true
        end
    end
    return false
end

local function formatTalentSpec(entry, cr, cg, cb, isInactive)
    local iconText = ""
    if entry.icon then
        iconText = format("|T%s:14:14:0:0:64:64:4:60:4:60|t ", tostring(entry.icon))
    end
    local nameText
    if isInactive then
        nameText = Fn.WrapColor(entry.name or "Talents", 0.55, 0.55, 0.55)
    else
        nameText = Fn.WrapColor(entry.name or "Talents", cr, cg, cb)
    end
    local ptsText = Fn.WrapColor(format("[%d/%d/%d]", entry.p1 or 0, entry.p2 or 0, entry.p3 or 0), 1, 1, 1)
    if isInactive then
        ptsText = Fn.WrapColor(format("[%d/%d/%d]", entry.p1 or 0, entry.p2 or 0, entry.p3 or 0), 0.72, 0.72, 0.72)
    end
    return iconText .. nameText .. " " .. ptsText
end

local function resolveGroupTokenFor(unit, guid)
    if Fn.SafeEquals(unit, "player") or find(unit, "^party%d+$") or find(unit, "^raid%d+$") then
        return unit
    end
    if not guid then
        return nil
    end
    if type(_G.IsInRaid) == "function" and _G.IsInRaid() then
        for i = 1, 40 do
            local tok = "raid" .. i
            if Fn.SafeEquals(Fn.SafeUnitGUID(tok), guid) then
                return tok
            end
        end
    elseif type(_G.IsInGroup) == "function" and _G.IsInGroup() then
        for i = 1, 4 do
            local tok = "party" .. i
            if Fn.SafeEquals(Fn.SafeUnitGUID(tok), guid) then
                return tok
            end
        end
    end
    return nil
end

Unit.CONTINENT_ZONE_NAMES = {
    ["Kalimdor"] = true,
    ["Eastern Kingdoms"] = true,
    ["Azeroth"] = true,
    ["Outland"] = true,
    ["Northrend"] = true,
}

local function isContinentOrWorldZone(zoneName, mapType)
    if mapType ~= nil then
        local uiMapType = _G.Enum and _G.Enum.UIMapType
        if type(uiMapType) == "table" then
            if mapType == uiMapType.Continent or mapType == uiMapType.World or mapType == uiMapType.Cosmic then
                return true
            end
        elseif mapType <= 2 then
            return true
        end
    end
    if type(zoneName) == "string" and Unit.CONTINENT_ZONE_NAMES[zoneName] then
        return true
    end
    return false
end

local function getLocalPlayerZone(inInstance)
    if inInstance then
        if type(_G.GetInstanceInfo) == "function" then
            local okI, instName = pcall(_G.GetInstanceInfo)
            instName = okI and Fn.SafeString(instName)
            if instName and instName ~= "" and not isContinentOrWorldZone(instName, nil) then
                return instName
            end
        end
    end
    local real = type(_G.GetRealZoneText) == "function" and Fn.SafeString(_G.GetRealZoneText())
    if real and real ~= "" and not isContinentOrWorldZone(real, nil) then
        return real
    end
    local sub = type(_G.GetSubZoneText) == "function" and Fn.SafeString(_G.GetSubZoneText())
    if sub and sub ~= "" and not isContinentOrWorldZone(sub, nil) then
        return sub
    end
    local zone = type(_G.GetZoneText) == "function" and Fn.SafeString(_G.GetZoneText())
    if zone and zone ~= "" then
        return zone
    end
    if real and real ~= "" then
        return real
    end
    if sub and sub ~= "" then
        return sub
    end
    return nil
end

local function getRaidRosterZone(unit, tok)
    if type(_G.GetRaidRosterInfo) ~= "function" then
        return nil
    end
    local raidIdx = nil
    if type(_G.UnitInRaid) == "function" then
        local okR, idx = pcall(_G.UnitInRaid, unit)
        raidIdx = okR and Fn.SafeNumber(idx)
    end
    if (not raidIdx or raidIdx <= 0) and type(tok) == "string" then
        raidIdx = tonumber(match(tok, "^raid(%d+)$"))
    end
    if not raidIdx or raidIdx <= 0 then
        return nil
    end
    local okInfo, _, _, _, _, _, _, zone = pcall(_G.GetRaidRosterInfo, raidIdx)
    if not okInfo then
        return nil
    end
    local safeZone = Fn.SafeString(zone)
    if safeZone and safeZone ~= "" then
        return safeZone
    end
    return nil
end

local function getGuildRosterZone(unit, guid)
    local core = _G.XiusCore
    local cache = core and core.UseService and core:UseService("GuildRosterCache")
    local roster = cache and cache.Get and cache:Get()
    if roster and roster.count > 0 then
        local row = roster.byGUID[Fn.SafeString(guid)]
        if not row then
            local name = Fn.SafeUnitName(unit)
            row = roster.byName[name] or roster.byShortName and roster.byShortName[name]
        end
        if row and row.zone and row.zone ~= "" then return row.zone end
        return nil
    end
    if type(_G.IsInGuild) ~= "function" or not Fn.SafeBool(_G.IsInGuild()) then
        return nil
    end
    if type(_G.GetNumGuildMembers) ~= "function" or type(_G.GetGuildRosterInfo) ~= "function" then
        return nil
    end
    local okNum, total = pcall(_G.GetNumGuildMembers)
    total = okNum and Fn.SafeNumber(total)
    if not total or total <= 0 then
        return nil
    end
    local unitName = nil
    if type(_G.UnitName) == "function" then
        local okN, n = pcall(_G.UnitName, unit)
        unitName = okN and Fn.SafeString(n)
    end
    for i = 1, total do
        local okG, fullName, _, _, _, _, zone, _, _, _, _, _, _, _, _, _, _, memberGUID = pcall(_G.GetGuildRosterInfo, i)
        if okG then
            local matched = false
            if guid and Fn.SafeEquals(Fn.SafeString(memberGUID), guid) then
                matched = true
            elseif unitName and unitName ~= "" then
                local gName = Fn.SafeString(fullName)
                if gName then
                    local shortName = match(gName, "^([^%-]+)") or gName
                    if shortName == unitName or gName == unitName then
                        matched = true
                    end
                end
            end
            if matched then
                local safeZone = Fn.SafeString(zone)
                if safeZone and safeZone ~= "" then
                    return safeZone
                end
                return nil
            end
        end
    end
    return nil
end

local function getMapZoneForToken(tok)
    local cMap = _G.C_Map
    if type(cMap) ~= "table" or type(cMap.GetBestMapForUnit) ~= "function" or type(cMap.GetMapInfo) ~= "function" then
        return nil, false
    end
    local okId, mapID = pcall(cMap.GetBestMapForUnit, tok)
    mapID = okId and Fn.SafeNumber(mapID)
    if not mapID or mapID <= 0 then
        return nil, false
    end
    local cached = Unit.mapZoneCache[mapID]
    if type(cached) == "table" then
        return cached.name, cached.isBroad
    end
    local okInfo, info = pcall(cMap.GetMapInfo, mapID)
    if okInfo and not Fn.IsSecretTable(info) then
        local zName = Fn.SafeString(info.name)
        local mapType = Fn.SafeNumber(info.mapType)
        if zName and zName ~= "" then
            local isBroad = isContinentOrWorldZone(zName, mapType)
            Unit.mapZoneCache[mapID] = { name = zName, isBroad = isBroad }
            return zName, isBroad
        end
    end
    return nil, false
end

local function resolvePlayerZone(unit, guid)
    local inInstance = false
    if type(_G.IsInInstance) == "function" then
        local okInst, inst = pcall(_G.IsInInstance)
        inInstance = okInst and Fn.SafeBool(inst)
    end

    if Fn.SafeUnitIsUnit(unit, "player") then
        return getLocalPlayerZone(inInstance)
    end
    if Fn.IsRestrictedActive() then
        return nil
    end

    local tok = resolveGroupTokenFor(unit, guid)
    local broadFallback = nil

    -- 1. Party / Raid roster data first
    if tok then
        local raidZone = getRaidRosterZone(unit, tok)
        if raidZone then
            if not isContinentOrWorldZone(raidZone, nil) then
                return raidZone
            end
            broadFallback = raidZone
        end
    end

    -- 2. Same-instance fallback for group members when player is inside an instance
    if tok and inInstance then
        local instZone = getLocalPlayerZone(true)
        if instZone and not isContinentOrWorldZone(instZone, nil) then
            if type(_G.UnitIsVisible) == "function" then
                local okVis, vis = pcall(_G.UnitIsVisible, tok)
                if okVis and Fn.SafeBool(vis) then
                    return instZone
                end
            end
            local mapName, mapIsBroad = getMapZoneForToken(tok)
            if mapName and not mapIsBroad then
                return mapName
            end
            return instZone
        end
    end

    -- 3. Map API with continent/world guard
    if tok then
        local mapName, mapIsBroad = getMapZoneForToken(tok)
        if mapName then
            if not mapIsBroad then
                return mapName
            end
            broadFallback = broadFallback or mapName
        end
    end

    -- 4. Guild roster fallback when outside the group (or if no specific group/map zone was found)
    local guildZone = getGuildRosterZone(unit, guid)
    if guildZone then
        if not isContinentOrWorldZone(guildZone, nil) then
            return guildZone
        end
        broadFallback = broadFallback or guildZone
    end

    return broadFallback
end

local function stripColorMarkup(text)
    if type(text) ~= "string" then
        return ""
    end
    local clean = gsub(text, "|c%x%x%x%x%x%x%x%x", "")
    clean = gsub(clean, "|r", "")
    return match(clean, "^%s*(.-)%s*$") or clean
end

local function stripFrameSettingsLine(tooltip)
    if Fn.IsSecretTable(tooltip) or Fn.TooltipHasSecrets(tooltip) then
        return false
    end
    local count = getNumLinesSafe(tooltip)
    if count < 2 then
        return false
    end
    local blizzTag = Fn.SafeString(_G.UNIT_POPUP_RIGHT_CLICK)
    local blizzClean = blizzTag and lower(stripColorMarkup(blizzTag)) or nil
    local removed = false

    for i = 2, count do
        local left = getLeftLine(tooltip, i)
        local txt = left and getLineText(left)
        if txt and txt ~= "" then
            local plain = lower(stripColorMarkup(txt))
            local isMatch = (blizzClean and blizzClean ~= "" and plain == blizzClean)
                or find(plain, "right click for frame settings", 1, true) ~= nil
            if isMatch then
                pcall(left.SetText, left, "")
                pcall(left.Hide, left)
                local right = getRightLine(tooltip, i)
                if right then
                    pcall(right.SetText, right, "")
                    pcall(right.Hide, right)
                end
                if i > 2 then
                    local prevL = getLeftLine(tooltip, i - 1)
                    local prevR = getRightLine(tooltip, i - 1)
                    local prevLTxt = prevL and getLineText(prevL)
                    local prevRTxt = prevR and getLineText(prevR)
                    if (not prevLTxt or stripColorMarkup(prevLTxt) == "")
                        and (not prevRTxt or stripColorMarkup(prevRTxt) == "") then
                        if prevL then
                            pcall(prevL.SetText, prevL, "")
                            pcall(prevL.Hide, prevL)
                        end
                        if prevR then
                            pcall(prevR.SetText, prevR, "")
                            pcall(prevR.Hide, prevR)
                        end
                    end
                end
                removed = true
            end
        end
    end

    if removed and type(tooltip.IsShown) == "function" then
        local okS, shown = pcall(tooltip.IsShown, tooltip)
        if okS and shown and not Fn.TooltipHasSecrets(tooltip) then
            applyBottomPadding(tooltip)
            pcall(tooltip.Show, tooltip)
        end
    end
    return removed
end

local function formatTargetOfTarget(unit)
    -- Guard against appending Target-of-Target while GameTooltip is fading out
    -- after the cursor left a unit (prevents tooltip:Show() from canceling fade).
    if unit == "mouseover" and not Fn.SafeUnitExists("mouseover") then
        return nil
    end
    local targetTok = Fn.SafeUnitIsUnit(unit, "player") and "target" or (unit .. "target")
    if not Fn.SafeUnitExists(targetTok) then
        return nil
    end
    if Fn.SafeUnitIsUnit(targetTok, "player") then
        return Fn.WrapColor("You", 1, 1, 0)
    end
    local tName = Fn.SafeUnitName(targetTok)
    if not tName or tName == "" then
        return nil
    end
    if Fn.SafeUnitIsPlayer(targetTok) then
        local _, tClass = Fn.SafeUnitClass(targetTok)
        local r, g, b = Fn.GetClassColor(tClass)
        return Fn.WrapColor(tName, r, g, b)
    end
    local rr, rg, rb = Fn.GetReactionColor(targetTok)
    return Fn.WrapColor(tName, rr, rg, rb)
end

---------------------------------------------------------------------------
-- Core Unit Tooltip Renderer
---------------------------------------------------------------------------

local function renderUnitTooltip(tooltip, data)
    local db = Fn.EnsureDB()
    if not db.enabled or Fn.IsSecretTable(tooltip) then
        return
    end
    if _G.InCombatLockdown then
        local ok, locked = pcall(_G.InCombatLockdown)
        if ok and locked then
            return
        end
    end
    if tooltip ~= _G.GameTooltip then
        return
    end

    local unit, guid = resolveUnitFromTooltip(tooltip, data)
    if not unit or not Fn.SafeUnitExists(unit) then
        return
    end

    local isPlayer = Fn.SafeUnitIsPlayer(unit)
    local cr, cg, cb = 1, 0.82, 0
    local classFile = nil
    local className = nil

    if isPlayer then
        className, classFile = Fn.SafeUnitClass(unit)
        cr, cg, cb = Fn.GetClassColor(classFile)
    else
        cr, cg, cb = Fn.GetReactionColor(unit)
    end

    if db.classColorBorder then
        Unit.ApplyTooltipChrome(tooltip, cr, cg, cb)
    else
        Unit.ApplyTooltipChrome(tooltip, nil, nil, nil)
    end

    if Fn.TooltipHasSecrets(tooltip) then
        startBarTicker(unit, guid)
        return
    end

    local numLines = getNumLinesSafe(tooltip)
    if numLines >= 1 then
        -- Line 1: Player/NPC Name & Optional Title
        local line1 = getLeftLine(tooltip, 1)
        if line1 then
            if isPlayer then
                local plainName = Fn.SafeUnitName(unit)
                local displayName = plainName
                if db.showTitle then
                    local pvpName = Fn.SafeUnitPVPName(unit)
                    if pvpName and pvpName ~= "" then
                        displayName = pvpName
                    end
                end
                if displayName and displayName ~= "" then
                    if db.classColorText then
                        pcall(line1.SetText, line1, displayName)
                        pcall(line1.SetTextColor, line1, cr, cg, cb)
                    else
                        pcall(line1.SetText, line1, displayName)
                        pcall(line1.SetTextColor, line1, 1, 1, 1)
                    end
                end
            elseif db.classColorText then
                pcall(line1.SetTextColor, line1, cr, cg, cb)
            end
        end
    end

    if isPlayer and numLines >= 1 then
        -- Line 2: Guild Name / Rank / Detailed Rank
        local line2 = getLeftLine(tooltip, 2)
        local line2Text = line2 and getLineText(line2)
        local hasBlizzGuild = line2Text and match(line2Text, "^<[^>]+>") ~= nil

        local guildName, rankName, rankIndex = Fn.SafeGetGuildInfo(unit)
        if not guildName and hasBlizzGuild then
            guildName = match(line2Text, "^<([^>]+)>")
        end

        local levelLineIdx = hasBlizzGuild and 3 or 2
        if db.showGuildName and guildName and guildName ~= "" then
            local formattedGuild = formatGuildLine(guildName, rankName, rankIndex, db)
            if hasBlizzGuild and line2 then
                pcall(line2.SetText, line2, formattedGuild)
                pcall(line2.SetTextColor, line2, 1, 1, 1)
            else
                shiftLinesDown(tooltip, 2)
                local newLine2 = getLeftLine(tooltip, 2)
                if newLine2 then
                    pcall(newLine2.SetText, newLine2, formattedGuild)
                    pcall(newLine2.SetTextColor, newLine2, 1, 1, 1)
                    pcall(newLine2.Show, newLine2)
                end
                levelLineIdx = 3
            end
        elseif hasBlizzGuild then
            removeLineAt(tooltip, 2)
            levelLineIdx = 2
        end

        -- Level / Race / Class line
        local levelLine = getLeftLine(tooltip, levelLineIdx)
        if levelLine then
            local level = Fn.SafeUnitLevel(unit)
            local race = Fn.SafeUnitRace(unit) or ""
            local cName = className or ""
            if level ~= nil then
                local levelStr = (level <= 0) and "??" or tostring(level)
                local lr, lg, lb = 1, 1, 1
                if isHostileToPlayer(unit) then
                    local effLvl = (level <= 0) and ((Fn.SafeUnitLevel("player") or 60) + 10) or level
                    lr, lg, lb = difficultyColorForLevel(effLvl)
                end
                local levelPart = Fn.WrapColor("Level ", 1, 1, 1) .. Fn.WrapColor(levelStr, lr, lg, lb)
                local rcText = (race ~= "" and (race .. " ") or "") .. cName
                if db.classColorText then
                    rcText = Fn.WrapColor(rcText, cr, cg, cb)
                else
                    rcText = Fn.WrapColor(rcText, 1, 1, 1)
                end
                pcall(levelLine.SetText, levelLine, levelPart .. " " .. rcText)
                pcall(levelLine.SetTextColor, levelLine, 1, 1, 1)
            end
        end

        -- Drop stale trailing client lines on Forever players before appending fresh lines
        if Fn.IsForeverClient() then
            stripTailLinesAfter(tooltip, levelLineIdx)
        end

        -- Talents / Dual-Spec
        if db.showTalents then
            if not Fn.SafeUnitIsUnit(unit, "player") then
                GS.RequestInspect(unit, 10)
            end
            local tData = GS.GetTalents(unit, guid)
            if tData and type(tData.entries) == "table" and #tData.entries > 0 then
                local primary, secondary
                for i = 1, #tData.entries do
                    local e = tData.entries[i]
                    if e.index == tData.active then
                        primary = e
                    else
                        secondary = e
                    end
                end
                if not primary then
                    primary = tData.entries[1]
                    secondary = tData.entries[2]
                end
                if primary then
                    tooltip:AddDoubleLine("Talents:", formatTalentSpec(primary, cr, cg, cb, false), 1, 0.82, 0, 1, 1, 1)
                end
                if secondary then
                    tooltip:AddDoubleLine(" ", formatTalentSpec(secondary, cr, cg, cb, true), 1, 0.82, 0, 1, 1, 1)
                end
            end
        end

        -- Player Gear Rating & Average iLvl
        if db.showGearRating then
            if not Fn.SafeUnitIsUnit(unit, "player") then
                GS.RequestInspect(unit, 10)
            end
            local gs, avgILvl, gr, gg, gb = GS.GetPlayerScore(unit, guid, function(readyGUID)
                Unit.OnInspectReady(readyGUID)
            end)
            if gs and gs > 0 then
                tooltip:AddDoubleLine(
                    "Gear Rating: " .. gs,
                    "(iLvl: " .. avgILvl .. ")",
                    gr, gg, gb,
                    gr, gg, gb
                )
            end
        end

        -- Target of Target (before Zone so Zone stays at bottom)
        if db.showTargetOfTarget then
            local totText = formatTargetOfTarget(unit)
            if totText then
                tooltip:AddDoubleLine("Target:", totText, 1, 0.82, 0, 1, 1, 1)
            end
        end

        -- Zone / Location
        if db.showZone then
            local zoneName = resolvePlayerZone(unit, guid)
            if zoneName and zoneName ~= "" then
                tooltip:AddDoubleLine("Zone:", zoneName, 1, 0.82, 0, 1, 1, 1)
            end
        end
    else
        -- Target of Target (NPCs)
        if db.showTargetOfTarget then
            local totText = formatTargetOfTarget(unit)
            if totText then
                tooltip:AddDoubleLine("Target:", totText, 1, 0.82, 0, 1, 1, 1)
            end
        end
        if db.showKillsToLevel ~= false then
            local kills = Unit.KillsToLevel and Unit.KillsToLevel(unit)
            if kills then
                tooltip:AddLine("Kills to level: ~" .. kills, 0.85, 0.85, 0.85)
            end
        end
    end

    stripFrameSettingsLine(tooltip)
    Unit.WrapTooltipLines(tooltip)
    applyBottomPadding(tooltip)
    if unit ~= "mouseover" or Fn.SafeUnitExists("mouseover") then
        pcall(tooltip.Show, tooltip)
        startBarTicker(unit, guid)
    end
end

---------------------------------------------------------------------------
-- Inspect Refresh Coalescing
---------------------------------------------------------------------------

function Unit.OnInspectReady(guid)
    if not guid or not Unit.activeGUID or not Fn.SafeEquals(guid, Unit.activeGUID) then
        return
    end
    local gt = _G.GameTooltip
    if not gt or not gt:IsShown() then
        return
    end
    if Unit.refreshPending then
        return
    end
    Unit.refreshPending = true
    local function doRefresh()
        Unit.refreshPending = false
        if not gt:IsShown() or not Fn.SafeEquals(guid, Unit.activeGUID) then
            return
        end
        if type(gt.GetOwner) == "function" then
            local okO, owner = pcall(gt.GetOwner, gt)
            if okO and type(owner) == "table" and not Fn.IsSecret(owner) and owner.unit and type(_G.UnitFrame_UpdateTooltip) == "function" then
                pcall(_G.UnitFrame_UpdateTooltip, owner)
                return
            end
        end
        if type(gt.RefreshData) == "function" then
            pcall(gt.RefreshData, gt)
        elseif Unit.activeUnit and Fn.SafeUnitExists(Unit.activeUnit) then
            pcall(gt.SetUnit, gt, Unit.activeUnit)
        end
    end
    if _G.C_Timer and _G.C_Timer.After then
        _G.C_Timer.After(0.08, doRefresh)
    else
        doRefresh()
    end
end

---------------------------------------------------------------------------
-- Anchor Frame, XiusCore Mover & Positioning
---------------------------------------------------------------------------

local function ensureAnchorFrame()
    if Unit.anchorFrame then
        return Unit.anchorFrame
    end
    local f = CreateFrame("Frame", "XiusTooltipAnchorFrame", _G.UIParent)
    f:SetSize(184, 34)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(false)
    f:Hide()

    local bg = f:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.06, 0.06, 0.08, 0.90)

    local edgeColor = { 1.0, 0.82, 0.25, 0.95 }
    local top = f:CreateTexture(nil, "BORDER")
    top:SetColorTexture(edgeColor[1], edgeColor[2], edgeColor[3], edgeColor[4])
    top:SetPoint("TOPLEFT", 0, 0)
    top:SetPoint("TOPRIGHT", 0, 0)
    top:SetHeight(1)

    local bot = f:CreateTexture(nil, "BORDER")
    bot:SetColorTexture(edgeColor[1], edgeColor[2], edgeColor[3], edgeColor[4])
    bot:SetPoint("BOTTOMLEFT", 0, 0)
    bot:SetPoint("BOTTOMRIGHT", 0, 0)
    bot:SetHeight(1)

    local left = f:CreateTexture(nil, "BORDER")
    left:SetColorTexture(edgeColor[1], edgeColor[2], edgeColor[3], edgeColor[4])
    left:SetPoint("TOPLEFT", 0, 0)
    left:SetPoint("BOTTOMLEFT", 0, 0)
    left:SetWidth(1)

    local right = f:CreateTexture(nil, "BORDER")
    right:SetColorTexture(edgeColor[1], edgeColor[2], edgeColor[3], edgeColor[4])
    right:SetPoint("TOPRIGHT", 0, 0)
    right:SetPoint("BOTTOMRIGHT", 0, 0)
    right:SetWidth(1)

    local label = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetPoint("CENTER", 0, 0)
    label:SetTextColor(1.0, 0.82, 0.0)
    label:SetText("Xius Tooltip Anchor")


    Unit.anchorFrame = f
    Unit.ApplyAnchorPosition()
    return f
end

function Unit.ApplyAnchorPosition()
    local f = Unit.anchorFrame
    if not f then
        return
    end
    local mover = _G.XiusCore.Mover
    if mover:Defer("TooltipPosition", Unit.ApplyAnchorPosition) then return end
    if mover:Apply("TooltipAnchor") then return end
    local db = Fn.EnsureDB()
    f:ClearAllPoints()
    if type(db.customPos) == "table" and db.customPos.x and db.customPos.y then
        f:SetPoint(
            db.customPos.point or "BOTTOMRIGHT",
            _G.UIParent,
            db.customPos.relPoint or "BOTTOMRIGHT",
            db.customPos.x,
            db.customPos.y
        )
    else
        f:SetPoint("BOTTOMRIGHT", _G.UIParent, "BOTTOMRIGHT", -80, 140)
    end
end

function Unit.ResetMoverPosition()
    local db = Fn.EnsureDB()
    db.customPos = nil
    local core = _G.XiusCore
    if core and core.Movers and core.Movers.ClearSavedPosition then
        pcall(core.Movers.ClearSavedPosition, core.Movers, "TooltipAnchor")
    end
    Unit.ApplyAnchorPosition()
end

function Unit.SetMoverUnlocked(unlocked)
    if _G.XiusCore.Mover:Defer("TooltipVisibility", function() Unit.SetMoverUnlocked(unlocked) end) then return end
    local f = ensureAnchorFrame()
    State.moverUnlocked = unlocked and true or false
    if State.moverUnlocked then
        f:EnableMouse(true)
        f:Show()
    else
        f:EnableMouse(false)
        f:Hide()
    end
end

function Unit.RegisterMoverWithCore()
    if Unit.moverRegistered then
        return
    end
    local core = _G.XiusCore
    if type(core) ~= "table" or type(core.RegisterMover) ~= "function" then
        return
    end
    local mover = core.Mover
    if mover:Defer("TooltipRegistration", Unit.RegisterMoverWithCore) then return end
    local f = ensureAnchorFrame()
    mover:BindHUD("TooltipAnchor", f, {
        label = "Tooltip Anchor", legacyPos = Fn.EnsureDB().customPos or mover:LegacyTooltipPosition(),
        defaultPoint = "BOTTOMRIGHT", defaultRelativePoint = "BOTTOMRIGHT", defaultX = -80, defaultY = 140,
        canDrag = function() return State.moverUnlocked end,
        onReset = Unit.ResetMoverPosition,
        onSave = function(_, point, relPoint, x, y)
            local db = Fn.EnsureDB()
            db.customPos = { point = point, relPoint = relPoint, x = floor(x + 0.5), y = floor(y + 0.5) }
            db.anchorMode = "CUSTOM"
            if ns.Options and ns.Options.RefreshIfOpen then ns.Options.RefreshIfOpen() end
        end,
    })
    Unit.moverRegistered = true
end

local function onSetDefaultAnchor(tooltip, parent)
    if Fn.IsSecret(tooltip) or Fn.IsSecret(parent) or tooltip ~= _G.GameTooltip then return end
    if _G.InCombatLockdown and _G.InCombatLockdown() then
        _G.XiusCore.Mover:Defer("tooltip", function()
            if tooltip:IsShown() and tooltip:GetOwner() == parent then onSetDefaultAnchor(tooltip, parent) end
        end)
        return
    end
    local db = Fn.EnsureDB()
    if not db.enabled or tooltip ~= _G.GameTooltip then
        return
    end

    if db.anchorMode == "CURSOR" then
        local isActionOrBag = false
        if type(parent) == "table" and not Fn.IsSecret(parent) then
            if Fn.IsSecret(parent.action) or Fn.IsSecret(parent.spellId) then return end
            if parent.action ~= nil or parent.spellId ~= nil or type(parent.GetBagID) == "function" then
                isActionOrBag = true
            end
        end
        if not isActionOrBag then
            if type(tooltip.SetAnchorType) == "function" then
                pcall(tooltip.SetAnchorType, tooltip, "ANCHOR_CURSOR")
            else
                pcall(tooltip.SetOwner, tooltip, parent or _G.UIParent, "ANCHOR_CURSOR")
            end
            return
        end
    elseif db.anchorMode == "CUSTOM" then
        local anchor = ensureAnchorFrame()
        local saved = _G.XiusCore.Mover:GetSaved("TooltipAnchor")
        if saved then
            local pt, _, rp, x, y = anchor:GetPoint(1)
            if Fn.IsSecret(pt) or Fn.IsSecret(rp) or Fn.IsSecret(x) or Fn.IsSecret(y) then return end
            if pt ~= saved.point or rp ~= saved.relativePoint or x ~= saved.x or y ~= saved.y then
                _G.XiusCore.Mover:Apply("TooltipAnchor")
            end
        end
        local cx, cy = anchor:GetCenter()
        local px, py = _G.UIParent:GetCenter()
        if Fn.IsSecret(cx) or Fn.IsSecret(cy) or Fn.IsSecret(px) or Fn.IsSecret(py) then return end
        local vPoint = (cy and py and cy > py) and "TOP" or "BOTTOM"
        local hPoint = (cx and px and cx > px) and "RIGHT" or "LEFT"
        local tipPoint = vPoint .. hPoint
        pcall(tooltip.ClearAllPoints, tooltip)
        pcall(tooltip.SetPoint, tooltip, tipPoint, anchor, tipPoint, 0, 0)
        return
    end

    -- Default corner: nudge up slightly so docked HP/Power bars stay onscreen
    if db.showHealthBar or db.showPowerBar then
        local barBump = 0
        local barH = db.showBarText and 14 or 8
        if db.showHealthBar then barBump = barBump + barH + BAR_EDGE_GAP end
        if db.showPowerBar then barBump = barBump + barH + BAR_STACK_GAP end
        local offX = _G.CONTAINER_OFFSET_X or 0
        local offY = _G.CONTAINER_OFFSET_Y or 0
        pcall(tooltip.ClearAllPoints, tooltip)
        pcall(tooltip.SetPoint, tooltip, "BOTTOMRIGHT", _G.UIParent, "BOTTOMRIGHT", -offX - 13, offY + barBump)
    end
end

---------------------------------------------------------------------------
-- Apply Settings & Hook Initialization
---------------------------------------------------------------------------

function Unit.ApplySettings(db)
    db = db or Fn.EnsureDB()
    Unit.ApplyAnchorPosition()
    local gt = _G.GameTooltip
    if gt and not Fn.IsSecretTable(gt) then
        if db.enabled then
            applyNineSliceColors(gt, Const.CLASSIC_BG, Const.CLASSIC_BORDER)
        end
        if not db.showBarText then
            if Unit.bars.health and Unit.bars.health.Text then
                Unit.bars.health.Text:SetText("")
                Unit.bars.health.Text:Hide()
            end
            if Unit.bars.power and Unit.bars.power.Text then
                Unit.bars.power.Text:SetText("")
                Unit.bars.power.Text:Hide()
            end
        end
        if not db.enabled or (not db.showHealthBar and not db.showPowerBar) then
            stopBarTicker()
            suppressBlizzardStatusBar(false)
        elseif Unit.activeUnit and Fn.SafeUnitExists(Unit.activeUnit) and gt:IsShown() then
            updateDockedBars(Unit.activeUnit)
        end
    end
end

function Unit.Init()
    if Unit.initialized then
        return
    end
    Unit.initialized = true

    local gt = _G.GameTooltip
    if not gt then
        return
    end

    local core = _G.XiusCore
    local busRegistered = false
    if type(core) == "table" and type(core.AddUnitTooltipHandler) == "function" then
        core:AddUnitTooltipHandler("XiusTooltip", 100, renderUnitTooltip, { allowSecret = true, allowAnchorNone = true })
        busRegistered = true
    end

    if not busRegistered then
        local tdp = _G.TooltipDataProcessor
        local types = _G.Enum and _G.Enum.TooltipDataType
        if type(tdp) == "table" and type(tdp.AddTooltipPostCall) == "function" and type(types) == "table" and types.Unit then
            tdp.AddTooltipPostCall(types.Unit, function(tooltip, data)
                renderUnitTooltip(tooltip, data)
            end)
        elseif type(gt.HasScript) == "function" and gt:HasScript("OnTooltipSetUnit") then
            gt:HookScript("OnTooltipSetUnit", function(tooltip)
                renderUnitTooltip(tooltip, nil)
            end)
        end
    end

    gt:HookScript("OnShow", function(tooltip)
        local db = Fn.EnsureDB()
        if not db.enabled then
            return
        end
        if Unit.IsLootTooltip(tooltip) then
            return
        end
        local active = Unit.activeBorder and Unit.activeBorder[tooltip]
        local bg = Const.CLASSIC_BG
        local border = active or Const.CLASSIC_BORDER
        applyNineSliceColors(tooltip, bg, border)
        stripFrameSettingsLine(tooltip)
        Unit.WrapTooltipLines(tooltip)
        if Unit.activeUnit then
            applyBottomPadding(tooltip)
        end
    end)

    gt:HookScript("OnTooltipCleared", function(tooltip)
        clearBottomPadding(tooltip)
        clearBarMinWidth(tooltip)
        Unit.ResetWrappedLines(tooltip)
        Unit.ResetTooltipChrome(tooltip)
        stopBarTicker()
    end)

    gt:HookScript("OnHide", function(tooltip)
        clearBottomPadding(tooltip)
        clearBarMinWidth(tooltip)
        Unit.ResetWrappedLines(tooltip)
        Unit.ResetTooltipChrome(tooltip)
        stopBarTicker()
        -- Drop custom SetPoints so the next GameTooltip_SetDefaultAnchor cannot
        -- hit "anchor family connection" against GameTooltipDefaultContainer.
        local db = Fn.EnsureDB()
        if db and db.enabled and type(tooltip.ClearAllPoints) == "function" and not Fn.IsSecret(tooltip) then
            if core.Mover:Defer("tooltip", function()
                if not tooltip:IsShown() then pcall(tooltip.ClearAllPoints, tooltip) end
            end) then return end
            pcall(tooltip.ClearAllPoints, tooltip)
        end
    end)

    if _G.GameTooltipStatusBar and _G.GameTooltipStatusBar.HookScript then
        _G.GameTooltipStatusBar:HookScript("OnShow", function(sb)
            local db = Fn.EnsureDB()
            if db.enabled and (db.showHealthBar or db.showPowerBar) then
                suppressBlizzardStatusBar(true)
                pcall(sb.Hide, sb)
            end
        end)
    end

    if type(_G.hooksecurefunc) == "function" and type(_G.UnitFrame_UpdateTooltip) == "function" then
        _G.hooksecurefunc("UnitFrame_UpdateTooltip", function()
            local db = Fn.EnsureDB()
            if db.enabled and _G.GameTooltip then
                stripFrameSettingsLine(_G.GameTooltip)
            end
        end)
    end

    -- XiusCore clears leftover SetPoints before Blizzard's default-container
    -- SetPoint; this post-hook then applies CURSOR / CUSTOM / bar-bump anchors.
    if core and core.InstallTooltipAnchorGuard then
        pcall(core.InstallTooltipAnchorGuard, core)
    end
    local delegated = core.Mover:ClaimTooltip(onSetDefaultAnchor)
    if not delegated and type(_G.hooksecurefunc) == "function" and type(_G.GameTooltip_SetDefaultAnchor) == "function" then
        _G.hooksecurefunc("GameTooltip_SetDefaultAnchor", onSetDefaultAnchor)
    end

    Unit.RegisterMoverWithCore()
end
