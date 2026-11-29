-- Escort ready check: who in your party has an escort quest before the NPC sets off, and
-- one click to share it. Every group read goes through ns.Read: unit info and quest answers
-- can be secret (instances, fights); a secret answer reads as nothing ("can't tell").
local _, ns = ...

ns.DEFAULTS = { auto = true, frames = true }
local TAG_ESCORT = 84 -- Enum.QuestTag.Escort
local MAX_ROWS = 6
local ACCEPT_FOR = 120 -- seconds the window stays wanted after you accept an escort

local function Say(msg) print("|cffb090ffMeioEscort:|r " .. msg) end
ns.Say = Say

------------------------------------------------------------------------------ secret values
local canaccess = canaccessvalue or function() return true end
local issecret = issecretvalue or function() return false end

local function Plain(v) return v == nil or (not issecret(v) and canaccess(v)) end

local function Pass(ok, ...)
    if not ok then return end
    if canaccessallvalues and select("#", ...) > 0 and not canaccessallvalues(...) then return end
    for i = 1, select("#", ...) do
        if not Plain((select(i, ...))) then return end
    end
    return ...
end

-- the one gate for group reads: an error or any secret return gives nothing
function ns.Read(fn, ...)
    if type(fn) ~= "function" then return end
    return Pass(pcall(fn, ...))
end
local Read = ns.Read

------------------------------------------------------------------------------ quests
local function InLog(q)
    local i = Read(C_QuestLog.GetLogIndexForQuestID, q)
    return type(i) == "number" and i > 0
end
ns.InLog = InLog

function ns.IsEscort(q)
    if type(q) ~= "number" or q <= 0 then return false end
    if ns.ESCORTS[q] then return true end
    local info = Read(C_QuestLog.GetQuestTagInfo, q)
    return type(info) == "table" and info.tagID == TAG_ESCORT
end

function ns.Name(q)
    local t = Read(C_QuestLog.GetTitleForQuestID, q)
    if type(t) == "string" and t ~= "" then return t end
    local e = ns.ESCORTS[q]
    return e and e[2] or ("Quest " .. q)
end

local function LogEscorts()
    local out = {}
    for i = 1, Read(C_QuestLog.GetNumQuestLogEntries) or 0 do
        local info = Read(C_QuestLog.GetInfo, i)
        local q = type(info) == "table" and not info.isHeader and info.questID
        if q and ns.IsEscort(q) then out[#out + 1] = q end
    end
    return out
end

local function Done(q) return Read(C_QuestLog.IsQuestFlaggedCompleted, q) == true end

-- the player's faction may take it (only the two Stinky quests share a giver)
local function ForUs(q)
    local e = ns.ESCORTS[q]
    local side = e and e[3]
    if not side then return true end
    local mine = Read(UnitFactionGroup, "player")
    return not mine or mine:sub(1, 1) == side
end

local function TargetNPC()
    if not Read(UnitExists, "target") then return end
    local guid = Read(UnitGUID, "target")
    if type(guid) ~= "string" then return end
    local kind, _, _, _, _, id = strsplit("-", guid)
    if kind == "Creature" then return tonumber(id) end
end

-- your target's escorts you could still start or already have
local function GiverQuests()
    local out = {}
    local npc = TargetNPC()
    for _, q in ipairs(npc and ns.BY_GIVER[npc] or {}) do
        if ForUs(q) and (InLog(q) or not Done(q)) then out[#out + 1] = q end
    end
    return out
end

------------------------------------------------------------------------------ the party
-- { unit, name, class, online, far } for each other member of your party
function ns.Members()
    local out = {}
    local n = Read(GetNumSubgroupMembers) or 0
    for i = 1, math.min(n, 4) do
        local unit = "party" .. i
        local name = Read(UnitName, unit)
        if type(name) == "string" and name ~= "" and name ~= UNKNOWNOBJECT then
            local _, class = Read(UnitClass, unit)
            out[#out + 1] = { unit = unit, name = name, class = class,
                online = Read(UnitIsConnected, unit) ~= false,
                far = Read(UnitIsVisible, unit) == false }
        end
    end
    return out
end

-- The old quest log only asked IsUnitOnQuest about quests in your own log: a "no" for one you
-- don't have reads "can't tell" until the client once says "yes" for such a quest.
local function TrustNo(q) return InLog(q) or ns.db.seesAll end

-- "yes" | "no" | "offline" | nil (can't tell)
function ns.State(m, q)
    if not m.online then return "offline" end
    local on = Read(C_QuestLog.IsUnitOnQuest, m.unit, q)
    if on == true then
        if not ns.db.seesAll and not InLog(q) then ns.db.seesAll = true end
        return "yes"
    end
    if on == false and TrustNo(q) then return "no" end
end

------------------------------------------------------------------------------ what to show
ns.offered = nil  -- escort a giver shows in the quest frame right now
local acceptedAt = {} -- [questID] = GetTime() of your accept

-- { q, why = "offered" | "giver" | "log", mine } in that order, at most MAX_ROWS
function ns.Quests()
    local out, seen = {}, {}
    local function Add(q, why)
        if q and not seen[q] and #out < MAX_ROWS then
            seen[q] = true
            out[#out + 1] = { q = q, why = why, mine = InLog(q) }
        end
    end
    Add(ns.offered, "offered")
    for _, q in ipairs(GiverQuests()) do Add(q, "giver") end
    for _, q in ipairs(LogEscorts()) do Add(q, "log") end
    return out
end

-- why the window should open by itself now, as a key that changes with the reason
function ns.Wanted()
    if #ns.Members() == 0 then return nil end
    if ns.offered then return "offer:" .. ns.offered end
    local giver = GiverQuests()
    if #giver > 0 then return "giver:" .. table.concat(giver, ",") end
    local now = GetTime()
    for q, at in pairs(acceptedAt) do
        if now - at < ACCEPT_FOR and InLog(q) then return "accept:" .. q end
    end
end

function ns.CanShare(q)
    if not InLog(q) or not Read(C_QuestLog.IsPushableQuest, q) then return false end
    for _, m in ipairs(ns.Members()) do
        if m.online and ns.State(m, q) ~= "yes" then return true end
    end
    return false
end

-- QuestLogPushQuest shares the selected quest; Forever selects by quest ID, older clients by
-- log index
local function Select(q, index)
    if C_QuestLog.SetSelectedQuest then
        local before = C_QuestLog.GetSelectedQuest and C_QuestLog.GetSelectedQuest()
        C_QuestLog.SetSelectedQuest(q)
        return function() if before then C_QuestLog.SetSelectedQuest(before) end end
    end
    local before = GetQuestLogSelection and GetQuestLogSelection()
    if SelectQuestLogEntry then SelectQuestLogEntry(index) end
    return function()
        if SelectQuestLogEntry and before and before > 0 then SelectQuestLogEntry(before) end
    end
end

function ns.Share(q)
    if InCombatLockdown() then
        Say("can't share in a fight")
        return
    end
    local index = Read(C_QuestLog.GetLogIndexForQuestID, q)
    if not (type(index) == "number" and index > 0 and QuestLogPushQuest) then return end
    local restore = Select(q, index)
    local ok = not GetQuestLogPushable or GetQuestLogPushable()
    if ok then QuestLogPushQuest() end
    restore()
    if ok then
        Say(("offering %s to the party"):format(ns.Name(q)))
    else
        Say(("%s can't be shared"):format(ns.Name(q)))
    end
end

-- "Starting Missing In Action (escort): Bob, Kae, grab it first" into the party chat box;
-- the player sends it with Enter (never sent for them)
function ns.AskText(q, names)
    local text = ("Starting %s (escort)"):format(ns.Name(q))
    if #names > 0 then
        text = text .. ": " .. table.concat(names, ", ") .. ", grab it first"
    end
    if ns.CanShare(q) then text = text .. ". I can share it" end
    return text
end

function ns.Ask(q, names)
    local text = ns.AskText(q, names)
    local open = ChatFrameUtil and ChatFrameUtil.OpenChat
    local box = open and Read(open, "")
    if box and box.SetChatType and box.UpdateHeader then
        box:SetChatType(IsInRaid() and "RAID" or "PARTY")
        box:UpdateHeader()
        box:SetText(text)
    elseif ChatFrame_OpenChat then
        ChatFrame_OpenChat((IsInRaid() and "/ra " or "/p ") .. text)
    end
    return text
end

------------------------------------------------------------------------------ events
local pending = false
function ns.Dirty()
    if pending then return end
    pending = true
    C_Timer.After(0.1, function()
        pending = false
        if ns.Refresh then ns.Refresh() end
    end)
end

local f = CreateFrame("Frame")
ns.events = f
local EVENTS = { "PLAYER_LOGIN", "GROUP_ROSTER_UPDATE", "UNIT_QUEST_LOG_CHANGED",
    "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_DETAIL", "QUEST_FINISHED",
    "PLAYER_TARGET_CHANGED", "UNIT_CONNECTION", "PLAYER_REGEN_DISABLED",
    "PLAYER_REGEN_ENABLED" }
for _, e in ipairs(EVENTS) do f:RegisterEvent(e) end
f:SetScript("OnEvent", function(_, event, arg1, arg2)
    if event == "PLAYER_LOGIN" then
        MeioEscortDB = MeioEscortDB or {}
        ns.db = MeioEscortDB
        for k, v in pairs(ns.DEFAULTS) do
            if ns.db[k] == nil then ns.db[k] = v end
        end
        return
    end
    if not ns.db then return end
    if event == "QUEST_DETAIL" then
        local q = Read(GetQuestID)
        ns.offered = ns.IsEscort(q) and q or nil
    elseif event == "QUEST_FINISHED" then
        ns.offered = nil
    elseif event == "QUEST_ACCEPTED" then
        -- (questLogIndex, questID) on older clients, (questID) on newer ones
        local q = arg2 or arg1
        if ns.IsEscort(q) then acceptedAt[q] = GetTime() end
        if q == ns.offered then ns.offered = nil end
    end
    ns.Dirty()
end)

------------------------------------------------------------------------------ slash
local function OnOff(v) return v and "|cff80ff80on|r" or "|cffff8080off|r" end

local function Help()
    Say("who in your party has an escort quest, and one click to share it")
    print("  |cffffd100/meioescort|r - open the escort check")
    print(("  |cffffd100/meioescort auto on||off|r - open by itself near an escort in a party (now %s)")
        :format(ns.db.auto and "on" or "off"))
    print(("  |cffffd100/meioescort frames on||off|r - ticks on the party frames (now %s)")
        :format(ns.db.frames and "on" or "off"))
    print("  |cffffd100/meioescort reset|r - put the window back")
    print("  Settings: Esc > Options > AddOns > MeioEscort (|cffffd100/meioescort settings|r)")
end

local TOGGLES = { auto = "open by itself", frames = "party frame ticks" }

SLASH_MEIOESCORT1 = "/meioescort"
SLASH_MEIOESCORT2 = "/escort"
SlashCmdList.MEIOESCORT = function(msg)
    if not ns.db then return end
    local cmd, arg = (msg or ""):lower():match("^%s*(%S*)%s*(%S*)")
    if cmd == "" then
        ns.Toggle()
    elseif cmd == "help" or cmd == "?" then
        Help()
    elseif TOGGLES[cmd] then
        if arg == "on" then ns.db[cmd] = true
        elseif arg == "off" then ns.db[cmd] = false
        else ns.db[cmd] = not ns.db[cmd] end
        Say(("%s %s"):format(TOGGLES[cmd], OnOff(ns.db[cmd])))
        ns.Dirty()
    elseif cmd == "reset" then
        ns.db.point = nil
        ns.Place()
        Say("window back in place")
    elseif cmd == "settings" or cmd == "options" then
        if not (ns.OpenSettings and ns.OpenSettings()) then Help() end
    else
        Say(('unknown command "%s"'):format(cmd))
        Help()
    end
end

function MeioEscort_OnAddonCompartmentClick() ns.Toggle() end
