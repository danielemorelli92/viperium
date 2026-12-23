local _, addon = ...
local L = addon.L

-- Italian texts of the reputation guide. The steps follow the order of
-- ReputationGuide.lua; names of quests, items and NPCs stay as in the game.
L.reputations = "Reputazioni"
L.reputationNow = "Consigliate ora"
L.reputationLater = "Più avanti"
L.reputationComplete = "Completate"
L.reputationFromLevel = "Dal livello %d"
L.reputationUnknown = "Da iniziare"
L.reputationStandings =
    { "Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honored", "Revered", "Exalted" }
L.reputationProgress = "%s / %s"
L.reputationMissing = "%s punti a %s"
L.reputationSteps = "Cosa fare"
L.reputationRewards = "Ricompense"
L.reputationGuideTab = "Guida"
L.reputationRewardsTab = "Ricompense"
L.reputationMine = "Per me"
L.reputationEveryone = "Tutte"
L.reputationMineCount = "%d per te su %d"
L.reputationAllCount = "%d ricompense"
L.reputationAllRewards = "Vedi tutte (%d) ›"
L.reputationNothingMine = "Nessuna ricompensa per la tua classe e le tue professioni. Guarda in Tutte."
L.reputationReached = "Raggiunto"
L.reputationVersions = "Versioni per livello"
L.reputationOtherClass = "Non per la tua classe"
L.reputationOtherSkill = "Serve %s"
L.reputationUsable = "Adatta al tuo personaggio"
L.reputationBack = "Ricompense"
L.reputationRecipe = "Ricetta"
L.reputationConsumables = "Consumabili"
L.reputationNext = "Prossimo traguardo: %s"
L.reputationAll = "Hai raggiunto il massimo."
L.reputationNoRewards = "Nessun'altra ricompensa per te."
L.reputationGain = "+%d"
L.reputationTimes = "ancora %d volte circa"
L.reputationOnce = "una volta sola"
L.reputationStepLevel = "dal livello %d"
L.reputationStepFrom = "da %s"
L.reputationMap = "Mostra sulla mappa"
L.reputationVendor = "Venditore: %s"
L.reputationPvp = "PvP"
L.reputationItemLoading = "Oggetto in caricamento…"
L.reputationNeedSkill = "%s %d"
L.reputationNeedLevel = "livello %d"
L.reputationSkills = {
    [129] = "Primo Soccorso",
    [164] = "Forgiatura",
    [165] = "Conciatura",
    [171] = "Alchimia",
    [185] = "Cucina",
    [197] = "Sartoria",
    [202] = "Ingegneria",
    [333] = "Incantamento",
}
L.reputationBase = "Valori base: il gioco può mostrarne di diversi per bonus o aggiornamenti."

L.reputationGuide = {
    [2587] = {
        summary = "Ricette per le professioni e cavalcatura, con le casse trovate in giro.",
        steps = {
            "Raccogli una Waylaid Crate mentre fai missioni e porta la Shipping Label a Dokimi, a ovest del Crocevia.",
            "You're Hired!: consegna 3 casse riempite. Riempile con il gruppo di materiali che ti costa meno.",
            "Special Deliveries: consegna 3 Craftsman's Writ ai clienti indicati nelle missioni.",
            "Compra le Forged Delivery Receipt (15 Favor), applicale alle casse vuote e consegnale a Dokimi.",
            "Fai ogni giorno i Craftsman's Writ: l'oggetto richiesto puoi crearlo, comprarlo o ordinarlo in gilda.",
        },
    },
    [470] = {
        summary = "Mantello, bracciali e gambali dal livello 20.",
        steps = {
            "Fai le missioni di Ratchet ed elimina i pirati sulla costa delle Savane.",
            "Mending Old Wounds: consegna 40 Linen Cloth e 4 Empty Vial, ripetibile.",
        },
    },
    [21] = {
        summary = "Guanti, anello e stivali dal livello 30.",
        steps = {
            "Fai le missioni di Booty Bay ed elimina i pirati Bloodsail lungo la costa.",
            "Traitor to the Bloodsail: consegna 40 Silk Cloth e 4 Red Dye, ripetibile.",
        },
    },
    [369] = {
        summary = "Bracciali, spalle ed elmo dal livello 40.",
        steps = {
            "Fai le missioni di Gadgetzan ed elimina i pirati di Tanaris.",
            "War at Sea: consegna 40 Mageweave Cloth e 4 Strong Flux, ripetibile.",
        },
    },
    [577] = {
        summary = "Equipaggiamento dal livello 50 e ninnoli utili a Honored.",
        steps = {
            "Fai le missioni di Everlook a Winterspring.",
            "Making Amends: consegna 40 Runecloth e 4 Coal, ripetibile.",
        },
    },
    [2827] = {
        summary = "Anello, guanti e gambali dal livello 40, solo con le missioni.",
        steps = {
            "Fai le missioni di Powderfuse Port, a partire da A Taste of the Sea.",
            "Dal 38 continua con Unfriendly Competition e la catena di Friz Frazzlespark (circa 100 punti l'una).",
        },
    },
    [889] = {
        summary = "Anelli, collana e arco dal Warsong Gulch.",
        steps = {
            "Gioca Warsong Gulch e consegna 1 Mark of Honor con Quell the Silverwing Usurpers.",
            "In partita porta le bandiere: ogni cattura vale 35 punti per tutta la squadra, 45 nel fine settimana dedicato.",
        },
    },
    [510] = {
        summary = "Ninnolo, cinture, stivali e spalle da Arathi Basin.",
        steps = {
            "Gioca Arathi Basin e consegna 1 Mark of Honor con Cut Arathor Supply Lines.",
            "Vinci le partite: 2.000 risorse valgono 100 punti, 130 nel fine settimana dedicato.",
        },
    },
    [2798] = {
        summary = "Ninnoli, anelli, mantello e armi dalle Darkspear Islands.",
        steps = {
            "Conflict at Darkspear Islands: consegna i primi 3 Mark of Honor. Una vittoria ne dà 3, una sconfitta 1.",
            "Continua a consegnare 3 Mark of Honor per volta.",
        },
    },
    [729] = {
        summary = "Cavalcatura e armi epiche dalla Alterac Valley.",
        steps = {
            "Gioca Alterac Valley: torri, cimiteri, miniere e luogotenenti danno reputazione, come le consegne.",
        },
    },
    [2787] = {
        summary = "Ricette di elmi e spalle a Friendly per chi ha 175 in una professione.",
        steps = {
            "Unstable Magic: prendi la missione da Nuara Tremorhoof e consegna 10 Mote of Unstable Magic.",
            "More Unstable Magic: consegna 5 Mote per volta, fino a Honored.",
        },
    },
    [576] = {
        summary = "Ricette per quasi tutte le professioni e un ninnolo a Exalted.",
        steps = {
            "Timbermaw Ally: parla con Grazle nel sud di Felwood. Non attaccare mai i Timbermaw.",
            "Elimina i Deadwood (5 punti l'uno fino a Revered) e consegna 5 Deadwood Headdress Feather per volta.",
            "Ad Azshara, dopo The Legashi Threat, consegna 5 Severed Legashi Horn per volta.",
            "A Winterspring, dopo Winterfall Activity, consegna 5 Winterfall Spirit Beads per volta.",
        },
    },
    [59] = {
        summary = "Ricette di alto livello per cinque professioni.",
        steps = {
            "Fai le missioni di Thorium Point a Searing Gorge: ognuna vale 100 punti o più.",
            "Consegna a Burninate 2 Incendosaur Scale e 1 Coal con 4 Iron Bar, 4 Kingsblood o 10 Heavy Leather.",
            "Consegna 4 Dark Iron Residue per volta: cadono dai Dark Iron di Blackrock Depths.",
            "Consegna a Lokhtos, a Blackrock Depths, 10 Dark Iron Ore per volta. I materiali di Molten Core valgono di più.",
        },
    },
    [529] = {
        summary = "Ricette a Honored e Revered, mantelli di resistenza per le incursioni.",
        steps = {
            "Argent Dawn Commission: prendi il ninnolo al Bulwark e tienilo addosso contro i non morti.",
            "Fai missioni ed elimina non morti nelle Terre Infette: 5 punti l'uno fino a Friendly.",
            "Consegna le Scourgestone e completa le missioni dei calderoni.",
            "Fai Scholomance e Stratholme: 25 punti per boss, 50 per quello finale, e molte Scourgestone.",
        },
    },
    [2747] = {
        summary = "Borsa da 18 posti a Honored, armi a Revered, ninnolo a Exalted.",
        steps = {
            "Balance Through Strength: elimina 9 Deadwood Den Guardian per Brerufa.",
            "Beads for Brerufa: consegna 8 Deadwood Tribal Beads per volta. Tienine 15 per la borsa.",
            "Sweetpaw Jam: porta 30 Bear Berries a Osi Mistpaw.",
        },
    },
    [609] = {
        summary = "Ricette con resistenza alla natura per sarti, fabbri e conciatori.",
        steps = {
            "Secret Communication: consegna 10 Encrypted Twilight Text a Bor Wildmane.",
            "Ve'han's Fall, al Monte Hyjal: vale anche per i Guardians of Hyjal.",
            "Elimina i cultisti Twilight di Silithus, circa 1 punto l'uno. Più in fretta con un gruppo.",
        },
    },
    [2765] = {
        summary = "Incantamenti e munizioni a Friendly, più pezzi artigianali equipaggiabili a Revered.",
        steps = {
            "The Dying God: segui le missioni del Monte Hyjal da Velician. In tutto valgono 650 punti.",
            "Entra a Hyjal Summit con la gilda: ogni nemico comune vale da 10 a 50 punti fino a Friendly.",
            "Continua con i boss di Hyjal Summit, 250 punti l'uno, ogni settimana.",
        },
    },
    [2819] = {
        summary = "Anelli da incursione per ogni ruolo e la chiave dell'ala finale.",
        steps = {
            "Entra a Barrow Deeps con la gilda: ogni nemico comune vale circa 20 punti fino a Friendly.",
            "Continua con i primi cinque boss, 700 punti l'uno. A Honored puoi forgiare il Brooch of the Wardens.",
            "Consegna la Unsullied Owl Statuette, se la trovi.",
        },
    },
    [2758] = {
        summary = "Ricette, mascotte e titolo dalla Zephras Isle (serve il pacchetto Skyborne).",
        steps = {
            "Fai la catena di Lotheluum Starbreeze a Valanaar.",
            "More Al'Aketh Ears: consegna 5 Al'Aketh Cultist's Ear per volta.",
        },
    },
}
