-- Options panel: Esc > Options > AddOns > MeioEscort, or /meioescort settings.
local _, ns = ...

local category, layout

local function Checkbox(key, name, tip)
    local var = "MEIOESCORT_" .. key:upper()
    local setting = Settings.RegisterAddOnSetting(category, var, key, ns.db, Settings.VarType.Boolean,
        name, ns.DEFAULTS[key])
    Settings.CreateCheckbox(category, setting, tip)
    if Settings.SetOnValueChangedCallback then
        Settings.SetOnValueChangedCallback(var, function() ns.Dirty() end)
    end
end

local function Register()
    if category or not (Settings and Settings.RegisterVerticalLayoutCategory) then return end
    category, layout = Settings.RegisterVerticalLayoutCategory("MeioEscort")
    Checkbox("auto", "Open by itself", "In a party, the escort check opens when a giver offers "
        .. "you an escort, when you target an escort's giver, or after you accept one; it "
        .. "closes when you walk away. /meioescort auto on||off")
    Checkbox("frames", "Party frame ticks", "A tick, cross or ? beside each party frame: who "
        .. "has the escort at the top of the check. /meioescort frames on||off")
    if CreateSettingsButtonInitializer then
        layout:AddInitializer(CreateSettingsButtonInitializer("Window", "Open",
            function() ns.Toggle() end, "Who in your party has each escort (/meioescort).", true))
        layout:AddInitializer(CreateSettingsButtonInitializer("Position", "Reset position",
            function() SlashCmdList.MEIOESCORT("reset") end, "Beside the quest window, else "
            .. "right of the party frames (/meioescort reset).", true))
    end
    Settings.RegisterAddOnCategory(category)
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function()
    local ok, err = pcall(Register)
    if not ok then geterrorhandler()(err) end
end)

function ns.OpenSettings()
    if not category then return false end
    Settings.OpenToCategory(category:GetID())
    return true
end
