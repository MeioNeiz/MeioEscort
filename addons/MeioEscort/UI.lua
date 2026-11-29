-- The escort check window: one row per escort with who has it, a ready line and Share; and a
-- tick, cross or ? beside each party frame for the top escort. Nothing here is protected,
-- but the ticks anchor to Blizzard's party frames, so they only move and show out of combat.
local _, ns = ...

local WIDTH, ROW, TOP = 340, 52, 30
local TICK = "Interface\\RaidFrame\\ReadyCheck-Ready"
local CROSS = "Interface\\RaidFrame\\ReadyCheck-NotReady"
local WAITING = "Interface\\RaidFrame\\ReadyCheck-Waiting"
local window
local rows = {}
local autoShown, dismissed, hidingByUs = false, nil, false

local function Icon(path) return "|T" .. path .. ":12|t" end

local function ClassName(m)
    local c = m.class and (C_ClassColor and C_ClassColor.GetClassColor(m.class)
        or RAID_CLASS_COLORS and RAID_CLASS_COLORS[m.class])
    if c and c.WrapTextInColorCode then return c:WrapTextInColorCode(m.name) end
    return m.name
end

-- marks line and ready line for one quest
local function Lines(q, members)
    if #members == 0 then return "", "|cff999999Not in a party|r", {} end
    local marks, lacks, unknown, far, offline = {}, {}, {}, {}, {}
    for _, m in ipairs(members) do
        local s = ns.State(m, q)
        if s == "yes" then
            marks[#marks + 1] = Icon(TICK) .. ClassName(m) .. (m.far and " |cff999999far|r" or "")
            if m.far then far[#far + 1] = m.name end
        elseif s == "no" then
            marks[#marks + 1] = Icon(CROSS) .. ClassName(m)
            lacks[#lacks + 1] = m.name
        elseif s == "offline" then
            marks[#marks + 1] = "|cff999999" .. m.name .. " offline|r"
            offline[#offline + 1] = m.name
        else
            marks[#marks + 1] = Icon(WAITING) .. ClassName(m) .. " |cffffd100?|r"
            unknown[#unknown + 1] = m.name
        end
    end
    local ready = {}
    if #lacks > 0 then ready[#ready + 1] = "|cffff8080Lacks it:|r " .. table.concat(lacks, ", ") end
    if #unknown > 0 then
        ready[#ready + 1] = "|cffffd100Can't tell:|r " .. table.concat(unknown, ", ")
    end
    if #ready == 0 then
        local line = "|cff80ff80Ready:|r " .. (#offline > 0 and "everyone online has it"
            or "everyone has it")
        if #far > 0 then line = line .. " |cff999999(" .. table.concat(far, ", ") .. " far)|r" end
        ready[1] = line
    end
    local ask = {}
    for _, n in ipairs(lacks) do ask[#ask + 1] = n end
    for _, n in ipairs(unknown) do ask[#ask + 1] = n end
    return table.concat(marks, "  "), table.concat(ready, "  "), ask
end

local WHY = { offered = " |cff999999offered to you|r", giver = " |cff999999your target|r" }

local function RowTooltip(self)
    if not self.q then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(ns.Name(self.q), 1, 1, 1)
    GameTooltip:AddLine("Escort: only players with the quest when it starts get credit",
        0.6, 0.6, 0.6, true)
    GameTooltip:AddLine(self.mine and "In your log" or "Not in your log", 1, 0.82, 0)
    if not ns.db.seesAll and not self.mine then
        GameTooltip:AddLine("? until the game shows it can see party members' other quests",
            0.6, 0.6, 0.6, true)
    end
    GameTooltip:Show()
end

local function NewRow(i)
    local r = CreateFrame("Frame", nil, window)
    r:SetSize(WIDTH - 28, ROW)
    r:SetPoint("TOPLEFT", 14, -TOP - (i - 1) * ROW)
    r:EnableMouse(true)
    r.name = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    r.name:SetPoint("TOPLEFT", 2, -4)
    r.name:SetPoint("RIGHT", -70, 0)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    r.marks = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.marks:SetPoint("TOPLEFT", 2, -21)
    r.marks:SetPoint("RIGHT", -2, 0)
    r.marks:SetJustifyH("LEFT")
    r.marks:SetWordWrap(false)
    r.ready = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.ready:SetPoint("TOPLEFT", 2, -36)
    r.ready:SetPoint("RIGHT", -2, 0)
    r.ready:SetJustifyH("LEFT")
    r.ready:SetWordWrap(false)
    r.share = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
    r.share:SetSize(64, 20)
    r.share:SetPoint("TOPRIGHT", 0, -1)
    r.share:SetText("Share")
    r.share:SetScript("OnClick", function(self) ns.Share(self:GetParent().q) end)
    r.share:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Share", 1, 1, 1)
        GameTooltip:AddLine("Offer it to your party: they get the game's share prompt",
            0.6, 0.6, 0.6, true)
        GameTooltip:Show()
    end)
    r.share:SetScript("OnLeave", GameTooltip_Hide)
    r.ask = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
    r.ask:SetSize(48, 20)
    r.ask:SetText("Ask")
    r.ask:SetScript("OnClick", function(self)
        local row = self:GetParent()
        ns.Ask(row.q, row.askNames or {})
    end)
    r.ask:SetScript("OnEnter", function(self)
        local row = self:GetParent()
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Ask", 1, 1, 1)
        GameTooltip:AddLine("Puts this in your party chat box; press Enter to send it:",
            0.6, 0.6, 0.6, true)
        GameTooltip:AddLine(ns.AskText(row.q, row.askNames or {}), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    r.ask:SetScript("OnLeave", GameTooltip_Hide)
    r.line = r:CreateTexture(nil, "BACKGROUND")
    r.line:SetPoint("BOTTOMLEFT", 0, 1)
    r.line:SetPoint("BOTTOMRIGHT", 0, 1)
    r.line:SetHeight(1)
    r.line:SetColorTexture(1, 1, 1, 0.08)
    r:SetScript("OnEnter", RowTooltip)
    r:SetScript("OnLeave", GameTooltip_Hide)
    rows[i] = r
    return r
end

function ns.Place()
    if not window then return end
    window:ClearAllPoints()
    local p = ns.db and ns.db.point
    if p then
        window:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    elseif QuestFrame and QuestFrame:IsShown() then
        window:SetPoint("TOPLEFT", QuestFrame, "TOPRIGHT", 4, 0)
    else
        window:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 260, -220)
    end
end

local function Build()
    if window then return end
    window = CreateFrame("Frame", "MeioEscortFrame", UIParent, "ButtonFrameTemplate")
    ButtonFrameTemplate_HidePortrait(window)
    if ButtonFrameTemplate_HideButtonBar then ButtonFrameTemplate_HideButtonBar(window) end
    if window.Inset then window.Inset:Hide() end
    if window.SetTitle then window:SetTitle("Escort check") end
    window:SetWidth(WIDTH)
    window:SetFrameStrata("MEDIUM")
    window:SetClampedToScreen(true)
    window:EnableMouse(true)
    window:SetMovable(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", window.StartMoving)
    window:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local p, _, rp, x, y = self:GetPoint()
        ns.db.point = { p, rp, math.floor(x + 0.5), math.floor(y + 0.5) }
    end)
    window:SetScript("OnHide", function()
        if not hidingByUs then dismissed = ns.Wanted() or "manual" end
        autoShown = false
        ns.Dirty()
    end)
    window.empty = window:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    window.empty:SetPoint("TOPLEFT", 16, -TOP - 6)
    window.empty:SetPoint("RIGHT", -16, 0)
    window.empty:SetJustifyH("LEFT")
    window.empty:SetText("No escort quest in your log. In a party, target an escort's giver "
        .. "or open its quest to see who has it.")
    window:Hide()
    tinsert(UISpecialFrames, "MeioEscortFrame")
    ns.window, ns.rows = window, rows
end

local function Draw()
    local quests, members = ns.Quests(), ns.Members()
    local fight = InCombatLockdown()
    for i, e in ipairs(quests) do
        local r = rows[i] or NewRow(i)
        r.q, r.mine = e.q, e.mine
        r.name:SetText(ns.Name(e.q) .. (WHY[e.why] or ""))
        local marks, ready, ask = Lines(e.q, members)
        r.marks:SetText(marks)
        r.ready:SetText(ready)
        r.askNames = ask
        local can = ns.CanShare(e.q)
        r.share:SetShown(can)
        r.share:SetEnabled(can and not fight)
        r.ask:SetShown(#ask > 0)
        r.ask:ClearAllPoints()
        r.ask:SetPoint("TOPRIGHT", can and -66 or 0, -1)
        local right = (can and 66 or 0) + (#ask > 0 and 50 or 0)
        r.name:SetPoint("RIGHT", right > 0 and -(right + 4) or -2, 0)
        r:Show()
    end
    for i = #quests + 1, #rows do
        rows[i]:Hide()
        rows[i].q = nil
    end
    window.empty:SetShown(#quests == 0)
    window:SetHeight(TOP + math.max(#quests, 1) * ROW + 14)
end

local function Hide()
    hidingByUs = true
    window:Hide()
    hidingByUs = false
end

------------------------------------------------------------------------------ party frames
local ticks = {}

local function UnitOf(f)
    if f.unit or f.fuiUnit then return f.unit or f.fuiUnit end
    return f.GetAttribute and ns.Read(f.GetAttribute, f, "unit")
end

-- FlareUI and MeioUI first: when on, they hide Blizzard's
local NAMES = { "FlareUI_Party%d", "MeioUI_Party%d", "PartyMemberFrame%d",
    "CompactPartyFrameMember%d" }

local function PartyFrameFor(unit)
    local list = {}
    for _, pattern in ipairs(NAMES) do
        for j = 1, 5 do list[#list + 1] = _G[pattern:format(j)] end
    end
    for j = 1, 4 do list[#list + 1] = PartyFrame and PartyFrame["MemberFrame" .. j] end
    for _, pf in ipairs(list) do
        if UnitOf(pf) == unit and pf:IsVisible() then return pf end
    end
end

local function Tick(i)
    local t = ticks[i]
    if t then return t end
    t = CreateFrame("Frame", nil, UIParent)
    t:SetSize(18, 18)
    t:SetFrameStrata("MEDIUM")
    t.icon = t:CreateTexture(nil, "OVERLAY")
    t.icon:SetAllPoints()
    t:Hide()
    ticks[i] = t
    return t
end

local function UpdateTicks(q)
    if InCombatLockdown() then return end
    local shown = {}
    if q and ns.db.frames then
        for _, m in ipairs(ns.Members()) do
            local pf = PartyFrameFor(m.unit)
            local s = ns.State(m, q)
            if pf and s ~= "offline" then
                local i = tonumber(m.unit:match("%d+"))
                local t = Tick(i)
                t:ClearAllPoints()
                t:SetPoint("LEFT", pf, "RIGHT", 2, 0)
                t:SetFrameLevel(pf:GetFrameLevel() + 5)
                t.icon:SetTexture(s == "yes" and TICK or s == "no" and CROSS or WAITING)
                t.q, t.state = q, s or "?"
                t:Show()
                shown[i] = true
            end
        end
    end
    for i, t in pairs(ticks) do
        if not shown[i] then t:Hide() end
    end
end
ns.ticks = ticks

------------------------------------------------------------------------------ refresh
function ns.Refresh()
    if not ns.db then return end
    Build()
    local want = ns.Wanted()
    if not want then dismissed = nil end
    if ns.db.auto and want and want ~= dismissed and not window:IsShown() then
        ns.Place()
        window:Show()
        autoShown = true
    elseif window:IsShown() and autoShown and not want then
        Hide()
    end
    if window:IsShown() then Draw() end
    local top = (window:IsShown() or want) and ns.Quests()[1]
    UpdateTicks(top and top.q)
end

function ns.Toggle()
    if not ns.db then return end
    Build()
    if window:IsShown() then
        window:Hide()
        return
    end
    ns.Place()
    window:Show()
    autoShown = false
    ns.Refresh()
end
