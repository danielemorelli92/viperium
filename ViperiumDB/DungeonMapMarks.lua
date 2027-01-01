local _, addon = ...
-- What the maps of a dungeon guide add to the road of Seguimi: the places of the quests
-- where it is not the one of a step, and the doors that want a key. Only the dungeons
-- listed here show road and quests (Viperium/DungeonMapWays.lua).
--
-- quests: { quest, level of the walk, x, y, kind, text, name }, in pixels of the floor.
-- They replace what the steps say of that quest. Kinds: "take" for who can accept it,
-- "work" with the quest under way, "hand" once it is complete, "bring" handed in there as
-- soon as one has it. Without `text` the row says what the kind means; `name` is written
-- on the map where no token stands.
-- doors: { level, text of the token, key item }.

local west = {
    quests = {
        { 7481, "prison", 790, 128, "work", "cerca gli Skeletal Remains, accanto a Lydros" },
        { 7461, "balconies", 486, 352, "take", "dallo Shen'dralar Ancient, sul balcone est" },
        { 7461, "prison", 616, 156, "work", "uccidi Immol'thar, poi il principe" },
        { 7461, "balconies", 486, 352, "hand", "torna dallo Shen'dralar Ancient" },
        { 97182, "court", 336, 372, "work", "uccidi Tendris, poi dai il mangime allo spirito" },
        { 97182, "court", 336, 372, "hand", "allo spirito del cavallo, morto Tendris" },
    },
    doors = { { "court", "Prigione", 18249 } },
}
for _, entry in ipairs({
    { "Kildrath", 7498, 7499, 7500 },
    { "Mykos", 7501, 7502, 7503 },
    { "Javon", 7504, 7505, 7506 },
    { "Lydros", 7507 },
}) do
    for index = 2, #entry do
        table.insert(
            west.quests,
            { entry[index], "prison", 790, 128, "bring", "porta il libro a Lorekeeper " .. entry[1] }
        )
    end
end

addon.DungeonMapMarks = {
    direMaulEast = {},
    direMaulWest = west,
    direMaulNorth = {
        quests = {
            { 5518, "halls", 291, 374, "take", "da Knot Thimblejack" },
            { 5518, "halls", 224, 364, "work", "prendi l'Ogre Tannin dalla cesta" },
            { 5518, "halls", 291, 374, "hand", "da Knot: ti dà il travestimento" },
            { 5525, "halls", 291, 374, "take", "da Knot Thimblejack" },
            { 5525, "commons", 694, 508, "work", "prendi una Gordok Shackle Key dagli ogre" },
            { 5525, "halls", 291, 374, "hand", "libera Knot: lascia un baule" },
            { 5528, "commons", 612, 455, "take", "da Stomper Kreeg, vivo, dopo il re" },
            { 5528, "commons", 612, 455, "hand", "da Stomper Kreeg, vivo, dopo il re" },
            { 7703, "throne", 318, 326, "take", "da Captain Kromcrush, vivo, dopo il re" },
            { 7703, "throne", 318, 326, "hand", "consegna il Gauntlet a Captain Kromcrush" },
        },
    },
    blackrockDepths = {
        quests = {
            { 3981, "prison", 498, 581, "hand", "da Commander Gor'shak, nella cella" },
            { 3982, "prison", 498, 581, "take", "da Commander Gor'shak, nella cella" },
            { 3982, "prison", 498, 581, "work", "difendi Commander Gor'shak dalle guardie" },
            { 3982, "prison", 498, 581, "hand", "parla di nuovo con Commander Gor'shak" },
            { 4001, "prison", 498, 581, "take", "da Commander Gor'shak, nella cella" },
            { 4001, "prison", 526, 546, "work", "ascolta tutto il racconto di Kharan" },
            { 82062, "city", 569, 578, "take", "sulla sporgenza sotto il ponte: se ne va", "Traveler" },
            { 82062, "city", 569, 578, "bring", "sulla sporgenza sotto il ponte: se ne va", "Traveler" },
            { 4132, "garrison", 366, 554, "work", "uccidi General Angerforge" },
            { 4201, "tavern", 512, 422, "take", "da Mistress Nagmara, nella taverna", "Nagmara" },
            { 4201, "tavern", 512, 422, "bring", "portale tutto: apre anche la porta", "Nagmara" },
            { 4083, "throne", 537, 163, "take", "tocca lo Spectral Chalice, in questa sala" },
            { 4083, "throne", 537, 163, "bring", "porta tutto allo Spectral Chalice" },
            { 4003, "throne", 880, 58, "work", "uccidi l'imperatore. Moira deve restare viva" },
            { 4003, "throne", 926, 94, "hand", "parla con Princess Moira Bronzebeard" },
            { 4004, "throne", 926, 94, "take", "da Princess Moira Bronzebeard" },
        },
        doors = {
            { "prison", "Cancelli", 11000 },
            { "prison", "Garrison", 11000 },
            { "highway", "Cancelli", 11000 },
        },
    },
}
