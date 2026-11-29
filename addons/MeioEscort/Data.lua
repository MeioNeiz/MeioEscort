-- Escort and defend quests: everyone must have the quest when the NPC sets off.
-- Picked by hand from QuestieDB 1.1.4 (questFlags PARTY_ACCEPT with an escort or defend
-- objective, plus objectives saying escort / accompany / protect / lead / help escape);
-- giver NPC from its startedBy (0: started from an object or unknown).
-- [questID] = { giver NPC ID, name, faction "A" / "H" where one giver has both }
local _, ns = ...

ns.ESCORTS = {
    [155] = { 467, "The Defias Brotherhood" },
    [219] = { 349, "Missing In Action" },
    [309] = { 1379, "Protecting the Shipment" },
    [434] = { 7766, "The Attack!" },
    [435] = { 1978, "Escorting Erland" },
    [452] = { 2058, "Pyrewood Ambush" },
    [648] = { 7784, "Rescue OOX-17/TN!" },
    [660] = { 2713, "Hints of a New Plague?" },
    [665] = { 2768, "Sunken Treasure" },
    [667] = { 2610, "Death From Below" },
    [731] = { 2917, "The Absent Minded Prospector" },
    [836] = { 7806, "Rescue OOX-09/HL!" },
    [863] = { 3439, "The Escape" },
    [898] = { 3465, "Free From the Hold" },
    [938] = { 3568, "Mist" },
    [945] = { 3584, "Therylune's Escape" },
    [976] = { 4484, "Supplies to Auberdine" },
    [994] = { 3692, "Escape Through Force" },
    [995] = { 3692, "Escape Through Stealth" },
    [1144] = { 4508, "Willix the Importer" },
    [1222] = { 4880, "Stinky's Escape", "A" },
    [1270] = { 4880, "Stinky's Escape", "H" },
    [1273] = { 4983, "Questioning Reethe" },
    [1393] = { 5391, "Galen's Escape" },
    [1440] = { 5644, "Return to Vahlarriel" },
    [1560] = { 5955, "Tooga's Quest" },
    [1651] = { 6182, "The Tome of Valor" },
    [2078] = { 6667, "Gyromast's Revenge" },
    [2742] = { 7780, "Rin'ji is Trapped!" },
    [2767] = { 7807, "Rescue OOX-22/FE!" },
    [2845] = { 7774, "Wandering Shay" },
    [2904] = { 7850, "A Fine Mess" },
    [3367] = { 8284, "Suntara Stones" },
    [3382] = { 8380, "A Crew Under Fire" },
    [3525] = { 8516, "Extinguishing the Idol" },
    [3982] = { 9020, "What Is Going On?" },
    [4121] = { 9520, "Precarious Predicament" },
    [4245] = { 9623, "Chasing A-Me 01" },
    [4261] = { 9598, "Ancient Spirit" },
    [4265] = { 0, "Freed from the Hive" },
    [4322] = { 9023, "Jail Break!" },
    [4491] = { 9999, "A Little Help From My Friends" },
    [4770] = { 10427, "Homeward Bound" },
    [4901] = { 10300, "Guardians of the Altar" },
    [4904] = { 10646, "Free at Last" },
    [4966] = { 10638, "Protect Kanati Greycloud" },
    [5203] = { 11016, "Rescue From Jaedenar" },
    [5321] = { 11218, "The Sleeper Has Awakened" },
    [5713] = { 11711, "One Shot.  One Kill." },
    [5821] = { 11625, "Bodyguard for Hire" },
    [5943] = { 11626, "Gizelton Caravan" },
    [5944] = { 1842, "In Dreams" },
    [6132] = { 12277, "Get Me Out of Here!" },
    [6403] = { 12580, "The Great Masquerade" },
    [6482] = { 12818, "Freedom to Ruul" },
    [6523] = { 11856, "Protect Kaya" },
    [6544] = { 12858, "Torek's Assault" },
    [6641] = { 12717, "Vorsha the Lasher" },
    [8736] = { 11832, "The Nightmare Manifests" },
    -- Forever's own quests (QuestieDB has no PARTY_ACCEPT flag on them)
    [87491] = { 271481, "Spark of Freedom" },
    [91696] = { 244425, "Open Season" },
    [93125] = { 254040, "Going Home" },
    [93572] = { 7363, "To Serve The Draenei" },
    [93585] = { 255597, "This Light of Mine" },
    [94556] = { 258048, "Jom-jom's Escape" },
    [94969] = { 0, "Krol'dok No More!" },
    [95056] = { 0, "Krol'dok No More!" },
    [96204] = { 248755, "The Windshaper's Wrath" },
    [96811] = { 266508, "Escaping the Shadows" },
    [97331] = { 268992, "Zimmix's Great Escape" },
    [99435] = { 17804, "The Great Masquerade" },
}

-- [giver NPC ID] = { questID, ... }
ns.BY_GIVER = {}
for q, e in pairs(ns.ESCORTS) do
    if e[1] > 0 then
        local list = ns.BY_GIVER[e[1]] or {}
        list[#list + 1] = q
        table.sort(list)
        ns.BY_GIVER[e[1]] = list
    end
end
