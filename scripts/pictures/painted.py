"""The wide pictures that are paintings, no longer scenes of this folder (DECISIONS.md, "Painted pictures").

A painting is 3 to 1 and the addon shows 6 to 1: of its height only half stays. For each texture, the
file of the painting and where the middle of that band is, as a share of the height from the top.
A third number is the share of the width cut away at the left, to bring closer a subject too far right; a fourth the
same at the right, for a subject that came out small.
The cards of professions and reputations have texts and bars on their lower half: there faces stand high.
"""

PAINTED = {
    # First group: raids and Blackrock.
    "CoverBlackrockDepths": ("gruppo-1/1-blackrock-depths.png", 0.45),
    "CoverOnyxiasLair": ("gruppo-1/2-onyxia.png", 0.46),
    "EventHunt": ("gruppo-1/3-caccia-ad-ashenvale.png", 0.455),
    "BannerCrafting": ("gruppo-1/4-fucina-di-orgrimmar.png", 0.455),
    "CoverBarrowDeeps": ("gruppo-1/5-barrow-deeps.png", 0.40),
    "CoverHyjalSummit": ("gruppo-1/6-hyjal-summit.png", 0.44),
    # The sign of the Horde painted over on the banners: these orcs fight it.
    "CoverUpperBlackrockSpire": ("gruppo-1/7-upper-blackrock-spire-ritoccata.png", 0.345),
    "CoverLowerBlackrockSpire": ("gruppo-1/8-lower-blackrock-spire-ritoccata.png", 0.37),
    # Second group: the dungeons of 50 to 60. The banners of the ogres too had the sign of the Horde.
    "CoverStratholme": ("gruppo-2/1-stratholme.png", 0.42),
    "CoverScholomance": ("gruppo-2/2-scholomance.png", 0.365),
    "CoverBlackmawHold": ("gruppo-2/3-blackmaw-hold.png", 0.455),
    "CoverShapersTerrace": ("gruppo-2/4-shapers-terrace.png", 0.47),
    "CoverDireMaulEast": ("gruppo-2/5-dire-maul-east.png", 0.53),
    "CoverDireMaulNorth": ("gruppo-2/6-dire-maul-north-ritoccata.png", 0.41),
    "CoverDireMaulWest": ("gruppo-2/7-dire-maul-west.png", 0.47),
    "CoverSunkenTemple": ("gruppo-2/8-sunken-temple.png", 0.37),
    # Third group: guild, events and professions.
    "GuildFire": ("gruppo-3/1-falo-dell-orda.png", 0.50),
    "BannerProgression": ("gruppo-3/2-cima-di-alterac.png", 0.42),
    "BannerTreasury": ("gruppo-3/3-tesoro-di-orgrimmar.png", 0.50),
    "EventDuel": ("gruppo-3/4-duello-a-orgrimmar.png", 0.55),
    "EventTrophy": ("gruppo-3/5-coppa-del-torneo.png", 0.44),
    "ProfAlchemy": ("gruppo-3/6-alchimista-di-undercity.png", 0.51),
    "ProfEnchanting": ("gruppo-3/7-incantatrice-troll.png", 0.53),
    "ProfMining": ("gruppo-3/8-vena-di-thorium.png", 0.535, 0.12),
    # Fourth group: the dungeons of 40 to 55.
    "CoverAlcazPrison": ("gruppo-4/1-alcaz-prison.png", 0.52),
    "CoverMaraudon": ("gruppo-4/2-maraudon.png", 0.5),
    "CoverZulfarrak": ("gruppo-4/3-zul-farrak.png", 0.49),
    "CoverKroldokStronghold": ("gruppo-4/4-kroldok-stronghold.png", 0.52),
    "CoverUldaman": ("gruppo-4/5-uldaman.png", 0.52),
    "CoverRazorfenDowns": ("gruppo-4/6-razorfen-downs.png", 0.465),
    "CoverCityOfDalaran": ("gruppo-4/7-city-of-dalaran.png", 0.49),
    "CoverRuinsOfLordaeron": ("gruppo-4/8-ruins-of-lordaeron.png", 0.315),
    # Fifth group: professions and reputations. The ship of Booty Bay had the sign of the Horde.
    "ProfFirstAid": ("gruppo-5/1-dottore-di-hammerfall.png", 0.56),
    "ProfFishing": ("gruppo-5/2-pesca-a-stranglethorn-ritoccata.png", 0.585),
    "ProfHerbalism": ("gruppo-5/3-black-lotus.png", 0.6, 0.08),
    "ProfLeather": ("gruppo-5/4-conciatore-di-thunder-bluff.png", 0.575),
    "ProfTailoring": ("gruppo-5/5-sartoria-di-orgrimmar.png", 0.51),
    "RepEverlook": ("gruppo-5/6-everlook.png", 0.655),
    "RepArgentDawn": ("gruppo-5/7-argent-dawn.png", 0.5, 0.14),
    "RepThorium": ("gruppo-5/8-thorium-brotherhood.png", 0.54),
    # Sixth group: reputations and battlegrounds.
    "RepTimbermaw": ("gruppo-6/1-timbermaw-hold.png", 0.5),
    "RepCenarion": ("gruppo-6/2-cenarion-circle.png", 0.515),
    "RepHyjal": ("gruppo-6/3-guardians-of-hyjal.png", 0.55),
    "RepWatchers": ("gruppo-6/4-the-watchers.png", 0.55),
    "RepWarsong": ("gruppo-6/5-warsong-outriders.png", 0.49),
    "RepDefilers": ("gruppo-6/6-the-defilers.png", 0.49),
    "RepFrostwolf": ("gruppo-6/7-frostwolf-clan.png", 0.53),
    "RepDarkspear": ("gruppo-6/8-darkspear.png", 0.535, 0.1),
    # Seventh group: reputations and ports. A ship at Ratchet, a neutral port, had the sign of the Horde.
    "RepEarthenRing": ("gruppo-7/1-earthen-ring.png", 0.52),
    "RepSupply": ("gruppo-7/2-durotar-supply.png", 0.58),
    "RepRatchet": ("gruppo-7/3-ratchet-ritoccata.png", 0.49, 0.12),
    "RepGadgetzan": ("gruppo-7/4-gadgetzan.png", 0.555),
    "RepBootyBay": ("gruppo-7/5-booty-bay.png", 0.55),
    "RepPowderfuse": ("gruppo-7/6-powderfuse-port.png", 0.505),
    "RepBarkskin": ("gruppo-7/7-barkskin-furbolg.png", 0.54, 0.12),
    "RepNightclaw": ("gruppo-7/8-nightclaw-druids.png", 0.59),
    # Eighth group: three clans, Scarlet Monastery and the Hall of Thanes.
    "RepRavasaur": ("gruppo-8/1-venomhide-ravasaur.png", 0.49),
    "RepGelkis": ("gruppo-8/2-gelkis-clan.png", 0.53),
    "RepMagram": ("gruppo-8/3-magram-clan.png", 0.53),
    "CoverScarletCathedral": ("gruppo-8/4-scarlet-cathedral.png", 0.505, 0.1),
    "CoverScarletLibrary": ("gruppo-8/5-scarlet-library.png", 0.5),
    "CoverScarletArmory": ("gruppo-8/6-scarlet-armory.png", 0.49),
    "CoverScarletGraveyard": ("gruppo-8/7-scarlet-graveyard.png", 0.46),
    "CoverHallOfThanes": ("gruppo-8/8-hall-of-thanes.png", 0.49),
    # Ninth group: dungeons from 17 to 30. The sleeping elf of Wailing Caverns had come out as a shapeless animal.
    "CoverGnomeregan": ("gruppo-9/1-gnomeregan.png", 0.445),
    "CoverRazorfenKraul": ("gruppo-9/2-razorfen-kraul.png", 0.565, 0.06),
    "CoverShadowfangKeep": ("gruppo-9/3-shadowfang-keep.png", 0.44),
    "CoverDeadmines": ("gruppo-9/4-deadmines.png", 0.47, 0.06),
    "CoverWailingCaverns": ("gruppo-9/5-wailing-caverns-ritoccata.png", 0.51),
    # Tenth group: dungeons from 13 to 30. The Dragonmaw and the cult under Orgrimmar had the sign of the Horde.
    "CoverBlackfathomDeeps": ("gruppo-10/1-blackfathom-deeps.png", 0.41),
    "CoverDrownedCity": ("gruppo-10/2-the-drowned-city.png", 0.45),
    "CoverExcavationWetlands": ("gruppo-10/3-excavation-site-wetlands-ritoccata.png", 0.53),
    "CoverStockade": ("gruppo-10/4-the-stockade.png", 0.47),
    "CoverRagefireChasm": ("gruppo-10/5-ragefire-chasm-ritoccata.png", 0.49),
    # The specializations of the professions: closer where the subject came out small.
    "SpecArmorsmith": ("specializzazioni/1-armorsmith.png", 0.56),
    "SpecWeaponsmith": ("specializzazioni/2-weaponsmith.png", 0.5, 0.1, 0.23),
    "SpecSwordsmith": ("specializzazioni/3-swordsmith.png", 0.49, 0.1),
    "SpecHammersmith": ("specializzazioni/4-hammersmith.png", 0.465, 0.15),
    "SpecAxesmith": ("specializzazioni/5-axesmith.png", 0.45, 0.05),
    "SpecDragonscale": ("specializzazioni/6-dragonscale-leatherworking.png", 0.52),
    "SpecElemental": ("specializzazioni/7-elemental-leatherworking.png", 0.52, 0.12),
    "SpecTribal": ("specializzazioni/8-tribal-leatherworking.png", 0.49),
    "SpecGnomish": ("specializzazioni/9-gnomish-engineering.png", 0.545, 0, 0.07),
    "SpecGoblin": ("specializzazioni/10-goblin-engineering.png", 0.5, 0.2),
}
