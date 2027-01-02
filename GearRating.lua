--[[
    Xius Tooltip — Gear Rating, Average iLvl, Talents & Throttled Inspect Engine
    Clean-room implementation with strict secret-value guards.
]]

local addonName, ns = ...

local type = type
local pairs = pairs
local ipairs = ipairs
local pcall = pcall
local select = select
local tonumber = tonumber
local tostring = tostring
local floor = math.floor
local match = string.match
local sort = table.sort
local insert = table.insert
local remove = table.remove

local Fn = ns.Fn
local GS = ns.GS

local function InCombatLocked()
    if type(_G.InCombatLockdown) ~= "function" then
        return false
    end
    local ok, locked = pcall(_G.InCombatLockdown)
    if not ok or Fn.IsSecret(locked) then
        return true
    end
    return locked and true or false
end

---------------------------------------------------------------------------
-- Constants, Quality Bands, Slot Modifiers & Formulas
---------------------------------------------------------------------------

local BRACKET_SIZE = 1000
if Fn.IsClassicFamily() then
    BRACKET_SIZE = 200
elseif Fn.IsTBCFamily() then
    BRACKET_SIZE = 400
end

local MAX_SCORE = BRACKET_SIZE * 7
local SCALE_FACTOR = 1.8618
local ITEM_BAND_SCALE = 11.25

GS.BRACKET_SIZE = BRACKET_SIZE
GS.MAX_SCORE = MAX_SCORE

GS.QUALITY_BANDS = {
    [BRACKET_SIZE]     = { r = 0.50, g = 0.50, b = 0.50, label = "Trash" },
    [BRACKET_SIZE * 2] = { r = 1.00, g = 1.00, b = 1.00, label = "Common" },
    [BRACKET_SIZE * 3] = { r = 0.12, g = 0.81, b = 0.04, label = "Uncommon" },
    [BRACKET_SIZE * 4] = { r = 0.12, g = 0.40, b = 0.83, label = "Superior" },
    [BRACKET_SIZE * 5] = { r = 0.63, g = 0.20, b = 0.83, label = "Epic" },
    [BRACKET_SIZE * 6] = { r = 1.00, g = 0.63, b = 0.00, label = "Legendary" },
    [BRACKET_SIZE * 7] = { r = 0.92, g = 0.10, b = 0.10, label = "Artifact" },
}

GS.SLOT_TYPES = {
    INVTYPE_RELIC          = { mod = 0.3164, slot = 18, label = "Relic" },
    INVTYPE_TRINKET        = { mod = 0.5625, slot = 33, label = "Trinket" },
    INVTYPE_2HWEAPON       = { mod = 2.0000, slot = 16, label = "Two-Hand" },
    INVTYPE_WEAPONMAINHAND = { mod = 1.0000, slot = 16, label = "Main Hand" },
    INVTYPE_WEAPONOFFHAND  = { mod = 1.0000, slot = 17, label = "Off Hand" },
    INVTYPE_RANGED         = { mod = 0.3164, slot = 18, label = "Ranged" },
    INVTYPE_THROWN         = { mod = 0.3164, slot = 18, label = "Thrown" },
    INVTYPE_RANGEDRIGHT    = { mod = 0.3164, slot = 18, label = "Ranged" },
    INVTYPE_SHIELD         = { mod = 1.0000, slot = 17, label = "Shield" },
    INVTYPE_WEAPON         = { mod = 1.0000, slot = 36, label = "One-Hand" },
    INVTYPE_HOLDABLE       = { mod = 1.0000, slot = 17, label = "Held In Off-hand" },
    INVTYPE_HEAD           = { mod = 1.0000, slot = 1,  label = "Head" },
    INVTYPE_NECK           = { mod = 0.5625, slot = 2,  label = "Neck" },
    INVTYPE_SHOULDER       = { mod = 0.7500, slot = 3,  label = "Shoulder" },
    INVTYPE_CHEST          = { mod = 1.0000, slot = 5,  label = "Chest" },
    INVTYPE_ROBE           = { mod = 1.0000, slot = 5,  label = "Chest" },
    INVTYPE_WAIST          = { mod = 0.7500, slot = 6,  label = "Waist" },
    INVTYPE_LEGS           = { mod = 1.0000, slot = 7,  label = "Legs" },
    INVTYPE_FEET           = { mod = 0.7500, slot = 8,  label = "Feet" },
    INVTYPE_WRIST          = { mod = 0.5625, slot = 9,  label = "Wrist" },
    INVTYPE_HAND           = { mod = 0.7500, slot = 10, label = "Hands" },
    INVTYPE_FINGER         = { mod = 0.5625, slot = 31, label = "Finger" },
    INVTYPE_CLOAK          = { mod = 0.5625, slot = 15, label = "Back" },
    INVTYPE_BODY           = { mod = 0.0000, slot = 4,  label = "Shirt" },
}

GS.FORMULAS = {
    A = {
        [4] = { A = 91.4500, B = 0.6500 },
        [3] = { A = 81.3750, B = 0.8125 },
        [2] = { A = 73.0000, B = 1.0000 },
    },
    B = {
        [4] = { A = 26.0000, B = 1.2000 },
        [3] = { A = 0.7500,  B = 1.8000 },
        [2] = { A = 8.0000,  B = 2.0000 },
        [1] = { A = 0.0000,  B = 2.2500 },
    },
    C = {
        [4] = { A = 0.2500, B = 1.6275 },
    },
}

---------------------------------------------------------------------------
-- Inspect & Cache State
---------------------------------------------------------------------------

local INSPECT_THROTTLE = Fn.IsForeverClient() and 0.45 or 1.00
local INSPECT_TIMEOUT = Fn.IsForeverClient() and 1.50 or 3.00
local REJECT_COOLDOWN = 10.0
local CACHE_TTL = 300.0
local CACHE_MAX = 256
local QUEUE_MAX = 24
local ITEM_REQ_COOLDOWN = 2.0
local RETRY_DELAYS = { 0.15, 0.35, 0.65 }

GS.cache = {}          -- [guid] = { time, items = { [slot] = link }, talents = {...}, stale }
GS.queue = {}          -- { { guid, unit, priority } }
GS.pending = nil       -- { guid, unit, sentAt, retries, timer }
GS.lastInspectAt = 0
GS.cooldowns = {}      -- [guid] = expiresAt
GS.itemReqTimes = {}   -- [itemID] = lastTime
GS.selfTalentMemo = nil

local function nowTime()
    return type(_G.GetTime) == "function" and _G.GetTime() or 0
end

local function isPlayerGUID(guid)
    if type(guid) ~= "string" or Fn.IsSecret(guid) then
        return false
    end
    local cPlayer = _G.C_PlayerInfo
    if type(cPlayer) == "table" and type(cPlayer.GUIDIsPlayer) == "function" then
        local ok, isP = pcall(cPlayer.GUIDIsPlayer, guid)
        if ok and not Fn.IsSecret(isP) then
            return isP == true
        end
    end
    return match(guid, "^Player%-") ~= nil
end

function GS.RequestItemDataByID(itemID)
    itemID = Fn.SafeNumber(itemID)
    if not itemID or itemID <= 0 then
        return
    end
    local cItem = _G.C_Item
    local reqFn = type(cItem) == "table" and cItem.RequestLoadItemDataByID
    if type(reqFn) ~= "function" then
        return
    end
    local now = nowTime()
    local prev = GS.itemReqTimes[itemID]
    if prev and now >= prev and (now - prev) < ITEM_REQ_COOLDOWN then
        return
    end
    GS.itemReqCount = (GS.itemReqCount or 0) + (prev == nil and 1 or 0)
    if GS.itemReqCount > 256 then
        for k, t in pairs(GS.itemReqTimes) do
            if (now - t) >= ITEM_REQ_COOLDOWN then
                GS.itemReqTimes[k] = nil
                GS.itemReqCount = GS.itemReqCount - 1
            end
        end
        if GS.itemReqCount > 256 then
            wipe(GS.itemReqTimes)
            GS.itemReqCount = 1
        end
    end
    GS.itemReqTimes[itemID] = now
    pcall(reqFn, itemID)
end

---------------------------------------------------------------------------
-- Item & Player Gear Rating Calculations
---------------------------------------------------------------------------

function GS.GetScoreColor(score)
    score = tonumber(score)
    if not score or score <= 0 then
        return 0.50, 0.50, 0.50, "Trash"
    end
    if score > MAX_SCORE then
        score = MAX_SCORE
    end
    for i = 0, 6 do
        if score > (i * BRACKET_SIZE) and score <= ((i + 1) * BRACKET_SIZE) then
            local band = GS.QUALITY_BANDS[(i + 1) * BRACKET_SIZE]
            return band.r, band.g, band.b, band.label
        end
    end
    return 0.50, 0.50, 0.50, "Trash"
end

function GS.ScoreFromValues(itemLink, rarity, itemLevel, equipLoc, fallbackLink)
    if Fn.IsSecret(itemLink) or Fn.IsSecret(rarity) or Fn.IsSecret(itemLevel) or Fn.IsSecret(equipLoc) then
        return 0, 0, 0.50, 0.50, 0.50, nil
    end
    if not itemLink and fallbackLink and not Fn.IsSecret(fallbackLink) then
        local id = tonumber(match(fallbackLink, "item:(%d+)"))
        if id then
            GS.RequestItemDataByID(id)
        end
    end
    local slotInfo = equipLoc and GS.SLOT_TYPES[equipLoc]
    if not (itemLink and rarity and itemLevel and slotInfo) then
        return 0, 0, 0.50, 0.50, 0.50, nil
    end

    local qualScale = 1
    if rarity == 5 then
        qualScale = 1.3
        rarity = 4
    elseif rarity == 1 or rarity == 0 then
        qualScale = 0.005
        rarity = 2
    elseif rarity == 7 then
        rarity = 3
        itemLevel = 187.05
    end

    local formulaTbl
    if itemLevel < 100 and rarity == 4 then
        formulaTbl = GS.FORMULAS.C
    elseif itemLevel < 168 and rarity == 4 then
        formulaTbl = GS.FORMULAS.B
    elseif itemLevel < 148 and rarity == 3 then
        formulaTbl = GS.FORMULAS.B
    elseif itemLevel < 138 and rarity == 2 then
        formulaTbl = GS.FORMULAS.B
    elseif itemLevel <= 120 then
        formulaTbl = GS.FORMULAS.B
    else
        formulaTbl = GS.FORMULAS.A
    end

    if rarity >= 2 and rarity <= 4 and formulaTbl[rarity] then
        local entry = formulaTbl[rarity]
        local score = floor(((itemLevel - entry.A) / entry.B) * slotInfo.mod * SCALE_FACTOR * qualScale)
        local r, g, b = GS.GetScoreColor(score * ITEM_BAND_SCALE)
        if itemLevel == 187.05 then
            itemLevel = 0
        end
        if score < 0 then
            score = 0
            r, g, b = GS.GetScoreColor(1)
        end
        return score, itemLevel, r, g, b, equipLoc
    end

    return 0, 0, 0.50, 0.50, 0.50, nil
end

function GS.GetItemScoreFromInfo(info, fallbackLink)
    if type(info) ~= "table" then
        if fallbackLink and not Fn.IsSecret(fallbackLink) then
            local id = tonumber(match(fallbackLink, "item:(%d+)"))
            if id then
                GS.RequestItemDataByID(id)
            end
        end
        return 0, 0, 0.50, 0.50, 0.50, nil
    end
    return GS.ScoreFromValues(info.link, info.rarity, info.itemLevel, info.equipLoc, fallbackLink)
end

function GS.GetItemScore(itemLink)
    if not itemLink or Fn.IsSecret(itemLink) then
        return 0, 0, 0.50, 0.50, 0.50, nil
    end
    local info = Fn.SafeGetItemInfo(itemLink)
    return GS.GetItemScoreFromInfo(info, itemLink)
end

function GS.GetItemHunterRating(baseScore, equipLoc)
    if not baseScore or baseScore <= 0 or not equipLoc then
        return baseScore or 0
    end
    if equipLoc == "INVTYPE_2HWEAPON"
        or equipLoc == "INVTYPE_WEAPONMAINHAND"
        or equipLoc == "INVTYPE_WEAPONOFFHAND"
        or equipLoc == "INVTYPE_WEAPON"
        or equipLoc == "INVTYPE_HOLDABLE" then
        return floor(baseScore * 0.3164)
    elseif equipLoc == "INVTYPE_RANGEDRIGHT"
        or equipLoc == "INVTYPE_RANGED"
        or equipLoc == "INVTYPE_THROWN" then
        return floor(baseScore * 5.3224)
    end
    return baseScore
end

local function queueItemAsyncLoad(cbTbl, itemID)
    if not itemID or Fn.IsSecret(itemID) then
        return
    end
    if not cbTbl then
        GS.RequestItemDataByID(itemID)
        return
    end
    for i = 1, #cbTbl.items do
        if cbTbl.items[i] == itemID then
            return
        end
    end
    insert(cbTbl.items, itemID)
    local itemCls = _G.Item
    if type(itemCls) == "table" and type(itemCls.CreateFromItemID) == "function" then
        local okObj, itemObj = pcall(itemCls.CreateFromItemID, itemCls, itemID)
        if okObj and type(itemObj) == "table" and type(itemObj.ContinueOnItemLoad) == "function" then
            pcall(itemObj.ContinueOnItemLoad, itemObj, function()
                if cbTbl.completed then
                    return
                end
                for i = #cbTbl.items, 1, -1 do
                    if cbTbl.items[i] == itemID then
                        remove(cbTbl.items, i)
                    end
                end
                if #cbTbl.items == 0 and not cbTbl.completed then
                    cbTbl.completed = true
                    if type(cbTbl.onReady) == "function" then
                        cbTbl.onReady(cbTbl.guid)
                    end
                end
            end)
            return
        end
    end
    GS.RequestItemDataByID(itemID)
end

local function resolveSlotLink(unit, guid, slot, isSelf)
    if isSelf and type(_G.GetInventoryItemLink) == "function" then
        local ok, link = pcall(_G.GetInventoryItemLink, "player", slot)
        if ok then
            return Fn.SafeString(link)
        end
    end
    local entry = guid and GS.cache[guid]
    if entry and type(entry.items) == "table" then
        return Fn.SafeString(entry.items[slot])
    end
    if type(unit) == "string" and not Fn.IsSecret(unit) and type(_G.GetInventoryItemLink) == "function" then
        local ok, link = pcall(_G.GetInventoryItemLink, unit, slot)
        if ok then
            return Fn.SafeString(link)
        end
    end
    return nil
end

function GS.GetPlayerScore(unit, guid, onReady)
    if not guid and type(unit) == "string" then
        guid = Fn.SafeUnitGUID(unit)
    end
    if not guid or not isPlayerGUID(guid) then
        return 0, 0, 0.50, 0.50, 0.50
    end

    local playerGUID = Fn.SafeUnitGUID("player")
    local isSelf = Fn.SafeEquals(unit, "player")
        or Fn.SafeUnitIsUnit(unit, "player")
        or Fn.SafeEquals(guid, playerGUID)

    if not isSelf then
        local entry = GS.cache[guid]
        if not entry or type(entry.items) ~= "table" then
            return 0, 0, 0.50, 0.50, 0.50
        end
    end

    local classFile = nil
    if type(unit) == "string" and Fn.SafeUnitExists(unit) then
        local _, cf = Fn.SafeUnitClass(unit)
        classFile = cf
    end
    if not classFile and type(_G.GetPlayerInfoByGUID) == "function" then
        local okP, _, cf = pcall(_G.GetPlayerInfoByGUID, guid)
        if okP then
            classFile = Fn.SafeString(cf)
        end
    end

    local mhLink = resolveSlotLink(unit, guid, 16, isSelf)
    local ohLink = resolveSlotLink(unit, guid, 17, isSelf)
    local rangedLink = resolveSlotLink(unit, guid, 18, isSelf)

    local hunterMeleeWeight = 1
    if classFile == "HUNTER" and rangedLink then
        hunterMeleeWeight = 0.3164
    end

    local mhTitanGrip = 1
    local ohTitanGrip = 1
    if mhLink and ohLink then
        local mhInfo = Fn.SafeGetItemInfo(mhLink)
        local ohInfo = Fn.SafeGetItemInfo(ohLink)
        if mhInfo and mhInfo.equipLoc == "INVTYPE_2HWEAPON" then
            mhTitanGrip = 0.5
        end
        if ohInfo and ohInfo.equipLoc == "INVTYPE_2HWEAPON" then
            ohTitanGrip = 0.5
        end
    end

    local totalScore = 0
    local itemCount = 0
    local levelTotal = 0
    local isReady = true
    local cbTbl = (type(onReady) == "function") and { guid = guid, items = {}, onReady = onReady } or nil

    for slot = 1, 18 do
        if slot ~= 4 then
            local link = resolveSlotLink(unit, guid, slot, isSelf)
            if link then
                local info = Fn.SafeGetItemInfo(link)
                if info and info.link then
                    local slotScore, itemLevel = GS.GetItemScoreFromInfo(info, link)
                    if classFile == "HUNTER" then
                        if slot == 16 or slot == 17 then
                            slotScore = slotScore * hunterMeleeWeight
                        elseif slot == 18 then
                            slotScore = slotScore * 5.3224
                        end
                    end
                    if slot == 16 then
                        slotScore = slotScore * mhTitanGrip
                    elseif slot == 17 then
                        slotScore = slotScore * ohTitanGrip
                    end
                    totalScore = totalScore + slotScore
                    itemCount = itemCount + 1
                    levelTotal = levelTotal + (itemLevel or 0)
                else
                    isReady = false
                    local itemID = tonumber(match(link, "item:(%d+)"))
                    if itemID then
                        queueItemAsyncLoad(cbTbl, itemID)
                    end
                end
            end
        end
    end

    if isReady and totalScore > 0 and itemCount > 0 then
        local shown = floor(totalScore)
        if shown < 1 then
            shown = 1
        end
        local avgILvl = floor(levelTotal / itemCount)
        local r, g, b = GS.GetScoreColor(shown)
        return shown, avgILvl, r, g, b
    end

    return 0, 0, 0.50, 0.50, 0.50
end

---------------------------------------------------------------------------
-- Modern Talent & Dual-Spec Reader
---------------------------------------------------------------------------

local function readForeverConfig(configID)
    configID = Fn.SafeNumber(configID)
    if not configID then
        return nil
    end
    local cTraits = _G.C_Traits
    if type(cTraits) ~= "table"
        or type(cTraits.GetConfigInfo) ~= "function"
        or type(cTraits.GetGroupDisplayInfoByTreeID) ~= "function"
        or type(cTraits.GetGroupCurrencyInfo) ~= "function" then
        return nil
    end

    local okCfg, cfg = pcall(cTraits.GetConfigInfo, configID)
    if not okCfg or Fn.IsSecretTable(cfg) or Fn.IsSecretTable(cfg.treeIDs) then
        return nil
    end
    local treeID = Fn.SafeNumber(cfg.treeIDs[1])
    if not treeID then
        return nil
    end

    local okDisp, dispList = pcall(cTraits.GetGroupDisplayInfoByTreeID, treeID)
    if not okDisp or Fn.IsSecretTable(dispList) or #dispList == 0 then
        return nil
    end

    local trees = {}
    local groupIDs = {}
    for i = 1, #dispList do
        local d = dispList[i]
        if not Fn.IsSecretTable(d) then
            local gid = Fn.SafeNumber(d.traitNodeGroupID) or Fn.SafeNumber(d.groupID)
            if gid then
                insert(groupIDs, gid)
                insert(trees, {
                    groupID = gid,
                    order = Fn.SafeNumber(d.orderIndex, i),
                    name = Fn.SafeString(d.displayName) or Fn.SafeString(d.name) or ("Tree " .. i),
                    icon = Fn.SafeNumber(d.icon) or Fn.SafeString(d.icon),
                    points = 0,
                })
            end
        end
    end
    if #trees == 0 then
        return nil
    end
    sort(trees, function(a, b)
        return a.order < b.order
    end)

    local okCur, curInfos = pcall(cTraits.GetGroupCurrencyInfo, configID, groupIDs)
    if okCur and not Fn.IsSecretTable(curInfos) then
        local byGroup = {}
        for i = 1, #curInfos do
            local ci = curInfos[i]
            if not Fn.IsSecretTable(ci) then
                local gid = Fn.SafeNumber(ci.traitNodeGroupID)
                local spent = 0
                if not Fn.IsSecretTable(ci.currencyInfos) and not Fn.IsSecretTable(ci.currencyInfos[1]) then
                    spent = Fn.SafeNumber(ci.currencyInfos[1].spent)
                        or Fn.SafeNumber(ci.currencyInfos[1].spentInTree)
                        or 0
                end
                if gid then
                    byGroup[gid] = spent
                end
            end
        end
        for i = 1, #trees do
            trees[i].points = byGroup[trees[i].groupID] or 0
        end
    end

    return trees
end

local function buildGroupEntry(trees, groupIndex)
    if type(trees) ~= "table" or #trees == 0 then
        return nil
    end
    local best = trees[1]
    for i = 2, #trees do
        if (trees[i].points or 0) > (best.points or 0) then
            best = trees[i]
        end
    end
    local p1 = trees[1] and trees[1].points or 0
    local p2 = trees[2] and trees[2].points or 0
    local p3 = trees[3] and trees[3].points or 0
    if (p1 + p2 + p3) == 0 then
        return nil
    end
    return {
        index = groupIndex,
        name = best.name,
        icon = best.icon,
        p1 = p1,
        p2 = p2,
        p3 = p3,
    }
end

local function getNumSpecGroupsSafe(isInspect)
    if type(_G.GetNumSpecGroups) == "function" then
        local ok, n = pcall(_G.GetNumSpecGroups, isInspect)
        n = ok and Fn.SafeNumber(n)
        if n then
            if n < 1 then return 1 end
            if n > 2 then return 2 end
            return n
        end
    end
    if type(_G.GetNumTalentGroups) == "function" then
        local ok, n = pcall(_G.GetNumTalentGroups, isInspect)
        n = ok and Fn.SafeNumber(n)
        if n then
            if n < 1 then return 1 end
            if n > 2 then return 2 end
            return n
        end
    end
    return 1
end

local function getActiveSpecGroupSafe(isInspect)
    local cSpec = _G.C_SpecializationInfo
    if type(cSpec) == "table" and type(cSpec.GetActiveSpecGroup) == "function" then
        local ok, g = pcall(cSpec.GetActiveSpecGroup, isInspect, false)
        g = ok and Fn.SafeNumber(g)
        if g and (g == 1 or g == 2) then
            return g
        end
    end
    if type(_G.GetActiveTalentGroup) == "function" then
        local ok, g = pcall(_G.GetActiveTalentGroup, isInspect)
        g = ok and Fn.SafeNumber(g)
        if g and (g == 1 or g == 2) then
            return g
        end
    end
    return 1
end

local function readClassicTalents(isInspect, groupIndex)
    if type(_G.GetNumTalentTabs) ~= "function" or type(_G.GetTalentTabInfo) ~= "function" then
        return nil
    end
    local okNum, numTabs = pcall(_G.GetNumTalentTabs, isInspect)
    numTabs = okNum and Fn.SafeNumber(numTabs)
    if not numTabs or numTabs <= 0 then
        return nil
    end
    local trees = {}
    for t = 1, 3 do
        if t <= numTabs then
            local okTab, id, name, _, icon, pts = pcall(_G.GetTalentTabInfo, t, isInspect, false, groupIndex)
            if okTab then
                local spent = Fn.SafeNumber(pts) or Fn.SafeNumber(id)
                local tabName = Fn.SafeString(name)
                if not tabName and type(id) == "string" then
                    tabName = id
                end
                trees[t] = {
                    name = tabName or ("Tree " .. t),
                    icon = Fn.SafeNumber(icon) or Fn.SafeString(icon),
                    points = spent or 0,
                }
            end
        end
    end
    return buildGroupEntry(trees, groupIndex)
end

local function readSelfTalents()
    local now = nowTime()
    local active = getActiveSpecGroupSafe(false)
    if GS.selfTalentMemo
        and (now - GS.selfTalentMemo.time) < 2.0
        and GS.selfTalentMemo.active == active then
        return GS.selfTalentMemo.data
    end

    local numGroups = getNumSpecGroupsSafe(false)
    local level = Fn.SafeUnitLevel("player")
    if level and level < 40 then
        numGroups = 1
    end

    local entries = {}
    local cSpec = _G.C_SpecializationInfo
    for g = 1, numGroups do
        local entry
        if type(cSpec) == "table" and type(cSpec.GetCombatConfigIDForSpecGroup) == "function" then
            local okId, cfgID = pcall(cSpec.GetCombatConfigIDForSpecGroup, g)
            if okId and cfgID then
                local trees = readForeverConfig(cfgID)
                entry = buildGroupEntry(trees, g)
            end
        end
        if not entry then
            entry = readClassicTalents(false, g)
        end
        if entry then
            insert(entries, entry)
        end
    end

    if #entries == 0 then
        return nil
    end
    local data = { active = active, entries = entries }
    GS.selfTalentMemo = { time = now, active = active, data = data }
    return data
end

local function probeInactiveInspectGroup(unit, inactiveGroup, templateTrees)
    local cSpec = _G.C_SpecializationInfo
    if type(cSpec) ~= "table" or type(cSpec.GetTalentInfo) ~= "function" then
        return nil
    end
    if type(templateTrees) ~= "table" or #templateTrees == 0 then
        return nil
    end

    local trees = {}
    for t = 1, #templateTrees do
        trees[t] = {
            name = templateTrees[t].name,
            icon = templateTrees[t].icon,
            points = 0,
        }
        for idx = 1, 40 do
            local okInfo, info = pcall(cSpec.GetTalentInfo, {
                specializationIndex = t,
                talentIndex = idx,
                isInspect = true,
                groupIndex = inactiveGroup,
                target = unit,
            })
            if not okInfo or type(info) ~= "table" or Fn.IsSecretTable(info) then
                break
            end
            ---@type any
            local tInfo = info
            local rank = Fn.SafeNumber(tInfo.rank, 0)
            if rank > 0 then
                trees[t].points = trees[t].points + rank
            end
        end
    end
    return buildGroupEntry(trees, inactiveGroup)
end

local function readInspectTalents(unit)
    local active = getActiveSpecGroupSafe(true)
    local numGroups = getNumSpecGroupsSafe(true)
    local entries = {}

    local cTraits = _G.C_Traits
    local consts = _G.Constants and _G.Constants.TraitConsts
    local inspectCfg = consts and consts.INSPECT_TRAIT_CONFIG_ID
    local templateTrees

    if type(cTraits) == "table" and type(cTraits.HasValidInspectData) == "function" and inspectCfg then
        local okValid, valid = pcall(cTraits.HasValidInspectData)
        if okValid and Fn.SafeBool(valid) then
            templateTrees = readForeverConfig(inspectCfg)
            local activeEntry = buildGroupEntry(templateTrees, active)
            if activeEntry then
                insert(entries, activeEntry)
            end
            if numGroups > 1 then
                local otherGroup = (active == 1) and 2 or 1
                local otherEntry = probeInactiveInspectGroup(unit, otherGroup, templateTrees)
                if otherEntry then
                    insert(entries, otherEntry)
                end
            end
        end
    end

    if #entries == 0 then
        for g = 1, numGroups do
            local entry = readClassicTalents(true, g)
            if entry then
                insert(entries, entry)
            end
        end
    end

    if #entries == 0 then
        return nil
    end
    return { active = active, entries = entries }
end

function GS.GetTalents(unit, guid)
    if not guid and type(unit) == "string" then
        guid = Fn.SafeUnitGUID(unit)
    end
    if not guid or not isPlayerGUID(guid) then
        return nil
    end
    local playerGUID = Fn.SafeUnitGUID("player")
    if Fn.SafeEquals(unit, "player")
        or Fn.SafeUnitIsUnit(unit, "player")
        or Fn.SafeEquals(guid, playerGUID) then
        return readSelfTalents()
    end
    local entry = GS.cache[guid]
    if entry then
        return entry.talents
    end
    return nil
end

---------------------------------------------------------------------------
-- Throttled Inspect Queue & Cache
---------------------------------------------------------------------------

local function pruneCacheIfNeeded()
    local count = 0
    for _ in pairs(GS.cache) do
        count = count + 1
    end
    if count <= CACHE_MAX then
        return
    end
    local oldestGuid, oldestTime
    for g, entry in pairs(GS.cache) do
        local t = entry.time or 0
        if not oldestTime or t < oldestTime then
            oldestTime = t
            oldestGuid = g
        end
    end
    if oldestGuid then
        GS.cache[oldestGuid] = nil
    end
end

local function unitForGUID(guid)
    for _, tok in ipairs({ "mouseover", "target", "focus" }) do
        if Fn.SafeEquals(Fn.SafeUnitGUID(tok), guid) then
            return tok
        end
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

function GS.CanInspectUnit(unit)
    if type(unit) ~= "string" or Fn.IsSecret(unit) or not Fn.SafeUnitExists(unit) then
        return false
    end
    if not Fn.SafeUnitIsPlayer(unit) or Fn.SafeUnitIsUnit(unit, "player") then
        return false
    end
    if InCombatLocked() then
        return false
    end
    if _G.InspectFrame and _G.InspectFrame.IsShown and _G.InspectFrame:IsShown() then
        return false
    end
    if type(_G.UnitIsConnected) == "function" then
        local okConn, conn = pcall(_G.UnitIsConnected, unit)
        if okConn and not Fn.SafeBool(conn) then
            return false
        end
    end
    local guid = Fn.SafeUnitGUID(unit)
    if not guid then
        return false
    end
    local cd = GS.cooldowns[guid]
    if cd and nowTime() < cd then
        return false
    end
    if type(_G.CanInspect) == "function" then
        local okCI, can = pcall(_G.CanInspect, unit)
        if okCI and Fn.SafeBool(can) then
            return true
        end
    end
    if type(_G.CheckInteractDistance) == "function" then
        local okDist, close = pcall(_G.CheckInteractDistance, unit, 1)
        if okDist and Fn.SafeBool(close) then
            return true
        end
    end
    return false
end

local function notifyUnitTooltip(guid)
    if ns.Unit and type(ns.Unit.OnInspectReady) == "function" then
        ns.Unit.OnInspectReady(guid)
    end
end

local function captureInspectSnapshot(unit, guid, attempt)
    if not unit or not Fn.SafeUnitExists(unit) or not Fn.SafeEquals(Fn.SafeUnitGUID(unit), guid) then
        return
    end
    local items = {}
    local linkCount = 0
    local missingLink = false
    local getLink = _G.GetInventoryItemLink
    local getTex = _G.GetInventoryItemTexture

    for slot = 1, 18 do
        if slot ~= 4 then
            local link
            if type(getLink) == "function" then
                local okL, rawL = pcall(getLink, unit, slot)
                if okL then
                    link = Fn.SafeString(rawL)
                end
            end
            if link then
                items[slot] = link
                linkCount = linkCount + 1
            elseif type(getTex) == "function" then
                local okT, tex = pcall(getTex, unit, slot)
                if okT and not Fn.IsSecret(tex) and tex ~= nil then
                    missingLink = true
                end
            end
        end
    end

    local talents = readInspectTalents(unit)
    local prev = GS.cache[guid]
    local isIncomplete = missingLink or (linkCount == 0 and Fn.IsForeverClient())

    if isIncomplete and attempt <= #RETRY_DELAYS and _G.C_Timer and _G.C_Timer.After then
        local delay = RETRY_DELAYS[attempt]
        _G.C_Timer.After(delay, function()
            local liveUnit = unitForGUID(guid) or unit
            captureInspectSnapshot(liveUnit, guid, attempt + 1)
        end)
        if not prev and talents then
            GS.cache[guid] = {
                time = nowTime(),
                items = {},
                talents = talents,
                stale = true,
            }
            notifyUnitTooltip(guid)
        end
        return
    end

    if linkCount > 0 or not prev then
        GS.cache[guid] = {
            time = nowTime(),
            items = (linkCount > 0) and items or (prev and prev.items or {}),
            talents = talents or (prev and prev.talents),
            stale = isIncomplete,
        }
        pruneCacheIfNeeded()
    elseif talents and prev then
        prev.talents = talents
        prev.time = nowTime()
    end

    notifyUnitTooltip(guid)
end

local function clearPending()
    if GS.pending and GS.pending.timer and GS.pending.timer.Cancel then
        GS.pending.timer:Cancel()
    end
    GS.pending = nil
    if GS.eventFrame then
        GS.eventFrame:UnregisterEvent("INSPECT_READY")
    end
end

local function processQueue()
    if GS.pending then
        if (nowTime() - GS.pending.sentAt) < INSPECT_TIMEOUT then
            return
        end
        clearPending()
    end
    if #GS.queue == 0 then
        return
    end
    if InCombatLocked() then
        return
    end
    local now = nowTime()
    if (now - GS.lastInspectAt) < INSPECT_THROTTLE then
        if _G.C_Timer and _G.C_Timer.After and not GS.wakeupScheduled then
            GS.wakeupScheduled = true
            _G.C_Timer.After(INSPECT_THROTTLE - (now - GS.lastInspectAt) + 0.02, function()
                GS.wakeupScheduled = false
                processQueue()
            end)
        end
        return
    end

    sort(GS.queue, function(a, b)
        return a.priority > b.priority
    end)

    while #GS.queue > 0 do
        local job = remove(GS.queue, 1)
        local liveUnit = Fn.SafeEquals(Fn.SafeUnitGUID(job.unit), job.guid) and job.unit or unitForGUID(job.guid)
        if liveUnit and GS.CanInspectUnit(liveUnit) and type(_G.NotifyInspect) == "function" then
            GS.lastInspectAt = nowTime()
            local timer
            if _G.C_Timer and _G.C_Timer.NewTimer then
                timer = _G.C_Timer.NewTimer(INSPECT_TIMEOUT, function()
                    if GS.pending and GS.pending.guid == job.guid then
                        GS.cooldowns[job.guid] = nowTime() + REJECT_COOLDOWN
                        clearPending()
                        processQueue()
                    end
                end)
            end
            GS.pending = {
                guid = job.guid,
                unit = liveUnit,
                sentAt = GS.lastInspectAt,
                timer = timer,
            }
            if GS.eventFrame then
                GS.eventFrame:RegisterEvent("INSPECT_READY")
            end
            local ok = pcall(_G.NotifyInspect, liveUnit)
            if not ok then
                GS.cooldowns[job.guid] = nowTime() + REJECT_COOLDOWN
                clearPending()
            else
                return
            end
        end
    end
end

function GS.RequestInspect(unit, priority)
    if not unit or Fn.IsSecret(unit) or not Fn.SafeUnitIsPlayer(unit) then
        return
    end
    if Fn.SafeUnitIsUnit(unit, "player") then
        return
    end
    local guid = Fn.SafeUnitGUID(unit)
    if not guid or not isPlayerGUID(guid) then
        return
    end

    local entry = GS.cache[guid]
    if entry and not entry.stale and (nowTime() - (entry.time or 0)) < CACHE_TTL then
        return
    end
    if not GS.CanInspectUnit(unit) then
        return
    end

    priority = priority or 1
    for i = 1, #GS.queue do
        if GS.queue[i].guid == guid then
            if priority > GS.queue[i].priority then
                GS.queue[i].priority = priority
                GS.queue[i].unit = unit
            end
            processQueue()
            return
        end
    end

    if #GS.queue >= QUEUE_MAX then
        remove(GS.queue, #GS.queue)
    end
    insert(GS.queue, { guid = guid, unit = unit, priority = priority })
    processQueue()
end

---------------------------------------------------------------------------
-- Initialization & Event Wiring
---------------------------------------------------------------------------

function GS.SyncInspectEvents()
    local f = GS.eventFrame
    if not f then
        return
    end
    local db = Fn.EnsureDB()
    local want = db and db.enabled and (db.showGearRating or db.showTalents)
    if want then
        f:RegisterEvent("UPDATE_MOUSEOVER_UNIT")
        f:RegisterEvent("PLAYER_TARGET_CHANGED")
        f:RegisterEvent("UNIT_INVENTORY_CHANGED")
        if GS.pending then
            f:RegisterEvent("INSPECT_READY")
        else
            f:UnregisterEvent("INSPECT_READY")
        end
        return
    end
    f:UnregisterEvent("UPDATE_MOUSEOVER_UNIT")
    f:UnregisterEvent("PLAYER_TARGET_CHANGED")
    f:UnregisterEvent("UNIT_INVENTORY_CHANGED")
    f:UnregisterEvent("INSPECT_READY")
end

function GS.Init()
    if GS.initialized then
        return
    end
    GS.initialized = true

    local f = CreateFrame("Frame")
    GS.eventFrame = f
    local combatRegistered = false
    local core = _G.XiusCore
    if type(core) == "table" and type(core.RegisterCallback) == "function" then
        core:RegisterCallback("XIUS_COMBAT_LEAVE", GS, processQueue)
        combatRegistered = true
    end
    if not combatRegistered then
        f:RegisterEvent("PLAYER_REGEN_ENABLED")
    end
    GS.SyncInspectEvents()

    f:SetScript("OnEvent", function(_, event, arg1)
        if event == "INSPECT_READY" then
            local guid = Fn.SafeString(arg1)
            if not guid then
                return
            end
            local unit
            if GS.pending and GS.pending.guid == guid then
                unit = GS.pending.unit
                clearPending()
            end
            unit = unit or unitForGUID(guid)
            if unit then
                captureInspectSnapshot(unit, guid, 1)
            end
            processQueue()
        elseif event == "UNIT_INVENTORY_CHANGED" then
            local unit = Fn.SafeString(arg1)
            if unit then
                if Fn.SafeUnitIsUnit(unit, "player") then
                    GS.selfTalentMemo = nil
                else
                    local guid = Fn.SafeUnitGUID(unit)
                    if guid and GS.cache[guid] then
                        GS.cache[guid].stale = true
                    end
                end
            end
        elseif event == "PLAYER_REGEN_ENABLED" then
            processQueue()
        elseif event == "UPDATE_MOUSEOVER_UNIT" then
            local db = Fn.EnsureDB()
            if db.enabled and (db.showGearRating or db.showTalents) and Fn.SafeUnitExists("mouseover") and Fn.SafeUnitIsPlayer("mouseover") then
                GS.RequestInspect("mouseover", 10)
            end
        elseif event == "PLAYER_TARGET_CHANGED" then
            local db = Fn.EnsureDB()
            if db.enabled and (db.showGearRating or db.showTalents) and Fn.SafeUnitExists("target") and Fn.SafeUnitIsPlayer("target") then
                GS.RequestInspect("target", 5)
            end
        end
    end)

    if type(_G.hooksecurefunc) == "function" and type(_G.InspectUnit) == "function" then
        _G.hooksecurefunc("InspectUnit", function(unit)
            local u = Fn.SafeString(unit)
            local guid = u and Fn.SafeUnitGUID(u)
            if guid and isPlayerGUID(guid) then
                GS.pending = {
                    guid = guid,
                    unit = u,
                    sentAt = nowTime(),
                }
                if GS.eventFrame then
                    GS.eventFrame:RegisterEvent("INSPECT_READY")
                end
            end
        end)
    end
end
