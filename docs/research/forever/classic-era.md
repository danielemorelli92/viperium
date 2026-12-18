# Differenze tra WoW Forever e WoW Classic Era

- Verifica: 18 dicembre 2026. **Classic = Classic Era** (il ramo permanente del gioco originale), non Anniversary, Season of Discovery, Hardcore o Retail. Il preset grafico «Classic» di Forever non cambia le regole del gioco. [Classic Era][era] · [Lancio Forever][launch].
- Stato: censimento per famiglie, non confronto esaustivo di ogni record. Le fonti del lancio descrivono il punto di partenza; per le modifiche successive vale la [cronologia](changelog/README.md).

| Area | Differenza documentata in Forever rispetto a Classic Era | Conseguenza per Viperium |
|---|---|---|
| Prodotto e progressione del mondo | Prodotto permanente parallelo, con partenza narrativa precedente a Molten Core e contenuti originali rielaborati; il percorso fino a 60 resta comune. [Lancio][launch] · [Roadmap][roadmap] | Non equiparare patch, date di sblocco o mappe; conservare fonte Forever e build. |
| Razze, fazioni e zone iniziali | Skyborne giocabili in entrambe le fazioni, avvio su Zephras Isle (1–12); nuove combinazioni razza/classe, fra cui Forsaken Paladin. [Guida iniziale][starter] · [Mondo e personaggi][world] | Non riutilizzare maschere Classic. Zephras Isle non copre il percorso iniziale universale Orda. |
| Identità e mondo sociale | Nome in due parti e mondo senza i tradizionali reami separati; account, regole sociali e visibilità non derivano dal nome esposto. [Lancio][launch] · [Ruleset][rules] | Non usare l'ultima parola come suffisso di reame, né dedurre l'identità dal solo nome: verificare le API. |
| Regole di gioco | Normal, PvP, RP e RP-PvP al lancio. La struttura Forever distingue ruleset, preferenze sociali e disponibilità del matchmaking; Hardcore era separato e non live al lancio. [Ruleset][rules] · [Annuncio Hardcore][hc] | Separare modalità e prodotto dall'ID di regione; non usare un risultato PTR come prova live. |
| Esplorazione e missioni | Nuove zone e storie, fra cui Riverglades, Mount Hyjal e Zephras Isle; introduzioni e percorsi rivisti anche in zone note. [Mondo e personaggi][world] · [Lancio][launch] | Fazione, requisiti, fase, coordinate, prerequisiti e ricompense vanno verificati in Forever, anche quando il nome coincide. |
| Classi e build | Restano le nove classi di partenza, ma abilità, build, talenti e razziali sono rielaborati. Le note progettuali descrivono un traguardo a 16 punti in aggiunta a quelli familiari e la doppia spec dal livello 40. [Deep dive Priest/Warrior][pw] · [Panoramica di lancio][new] | I pesi Classic e i vecchi ID sono solo ipotesi. La disponibilità della dual spec non prova che l'addon possa leggere ambedue le config. |
| Pet del Hunter e forme del Druido | Le famiglie dei pet del Hunter hanno capacità distintive e opzioni di movimento riviste; il deep dive documenta rielaborazioni dei ruoli del Druid. [Hunter e Druid][hd] | Non riutilizzare automaticamente coefficienti Classic; separare ruolo, forma attiva, build e perk. |
| Progressione Legacy | Sfide e Legacy Points condivisi a livello account, spesa per personaggio in professioni, avventura e raccolta/risorse. Al lancio, fino a 16 punti spendibili per personaggio. [Sistema Legacy][legacy] | Un risultato account-wide non è un completamento personale di quest, ricetta o accesso. |
| Camping | Un Basic Campfire è punto di sosta condiviso; oggetti realizzati dalle professioni aggiungono funzioni e benefici. [Camping][camp] | Distinguere il posizionamento di una postazione, la presenza effettiva e un requisito della ricetta. |
| Professioni | I campi possono ospitare postazioni come Alchemy Lab e Tanning Rack; nuovi oggetti da campo e progressione Legacy delle professioni. [Deep Dive][deep] · [Camping][camp] | Ricette, skill, materiali, vendor e fonti di raccolta si verificano in Forever; non importare guide Classic in blocco. |
| Commercio e reputazioni | Il sistema Legacy menziona Merchant’s Favor presso Durotar Supply and Logistics e Azeroth Commerce Authority. [Sistema Legacy][legacy] | Tenere distinte valute, fazioni, condizioni di acquisto e AH. Il dossier commerciale è già documentato nell'archivio. |
| Dungeon e accessi | Nuovi dungeon e rielaborazioni: le note beta citano City of Dalaran, Excavation Site: Wetlands e altri. L'omonimia non dimostra parità di accessi, livelli o loot. [Note beta][beta] | Affiancare le schede [accessi](../progression/attunements/access-matrix.md) e [loot](../progression/dungeons/loot-validation-71427.md); la beta non attesta lo stato live. |
| Raid | Prima apertura il 9 dicembre: Barrow Deeps (10), Hyjal Summit (20), Onyxia’s Lair (40). [Annuncio di apertura][raids] | Evitare calendario Classic e verificare separatamente gate fisico, attunement, prerequisito e reset regionale. |
| PvP / Battleground | Honor spendibile e Rank Points sono grandezze distinte. Darkspear Islands è un nuovo BG da 15 contro 15 per livelli 30–60; ricompense e reputazioni sono specifiche. [Progressione PvP][pvp] · [Darkspear Islands][bg] | Il guadagno Honor di un match non si ricava automaticamente da Rank Points, saldo o missioni stagionali. |
| Interfaccia e controllo | Design Classic/Modern configurabile, guida integrata degli obiettivi quest e supporto ufficiale gamepad. [Lancio][launch] · [Novità][new] | Non assumere che la stessa impostazione sia attiva su tutti i client. |
| Grafica e cosmetica | Modelli SD/HD, transmog con opzioni di visibilità, Barbershop e opzioni grafiche che non cambiano la progressione. [Lancio][launch] · [Roadmap][roadmap] | Il look visualizzato non è il link dell'oggetto davvero equipaggiato. |
| Gilda e Discord | Blizzard ha annunciato collegamento account e mirroring della chat di gilda in Forever e Retail. Non è un'esclusiva Forever né prova di un'API Lua per leggere le presenze Discord. [Annuncio][discord] | Riferimento per il backlog, non un'autorizzazione o una capacità disponibile all'addon. |
| API del client | Prodotto, TOC e build non equivalgono a Classic Era; il registro conserva separatamente i riscontri effettivi. [Registro build](../engineering/builds/forever-build-log.md) | Confrontare sorgenti e firme per prodotto/build; assenza nel changelog non dimostra compatibilità o incompatibilità. |

## Approfondimenti per classe

Usare le schede già presenti invece di aprire un secondo inventario degli stessi talenti: [Druid](../gear/classes/druid.md), [Hunter](../gear/classes/hunter.md), [Mage](../gear/classes/mage.md), [Paladin](../gear/classes/paladin.md), [Priest](../gear/classes/priest.md), [Rogue](../gear/classes/rogue.md), [Shaman](../gear/classes/shaman.md), [Warlock](../gear/classes/warlock.md) e [Warrior](../gear/classes/warrior.md). Una scheda di scoring o un'anteprima non è un censimento esaustivo di tutte le modifiche della classe.

## Cosa manca per un diff esaustivo

- Inventario riproducibile, per coppia di build **Forever ed Era**: razze/classi, mappe, quest, NPC, loot, ricette, valute/reputazioni, spell, talenti e API. Usare chiavi tipizzate e distinguere record rinominati, rimossi e aggiunti. Non equiparare gli ID senza verifica semantica.
- Il diff di tabelle pubbliche non vede ogni hotfix server o condizione di fase. Registrare assenze e conflitti, non colmarli con dati Classic.
- La matrice è generale; le proposte Viperium mantengono il perimetro di rilascio Orda. Nessuna espansione implicita dei dati runtime.

[era]: https://worldofwarcraft.blizzard.com/en-us/news/23666981
[launch]: https://worldofwarcraft.blizzard.com/en-us/news/24315820
[new]: https://worldofwarcraft.blizzard.com/en-gb/news/24315821
[roadmap]: https://worldofwarcraft.blizzard.com/en-us/news/24303862
[world]: https://worldofwarcraft.blizzard.com/en-gb/news/24304071
[starter]: https://worldofwarcraft.blizzard.com/en-us/news/24315280
[rules]: https://worldofwarcraft.blizzard.com/en-us/news/24302070
[pw]: https://worldofwarcraft.blizzard.com/en-us/news/24301514
[hd]: https://worldofwarcraft.blizzard.com/en-gb/news/24301515/world-of-warcraft-forever-class-deep-dives-hunter-and-druid
[legacy]: https://worldofwarcraft.blizzard.com/en-us/news/24307383
[camp]: https://worldofwarcraft.blizzard.com/en-us/news/24301516
[deep]: https://worldofwarcraft.blizzard.com/en-us/news/24303313
[beta]: https://us.forums.blizzard.com/en/wow/t/wow-forever-beta-development-notes-%E2%80%93-updated-november-2/2360696
[raids]: https://worldofwarcraft.blizzard.com/en-us/news/24320506/
[pvp]: https://worldofwarcraft.blizzard.com/en-us/news/24303316
[bg]: https://worldofwarcraft.blizzard.com/en-us/news/24307308/battle-for-the-darkspear-islands-in-world-of-warcraft-forever
[discord]: https://worldofwarcraft.blizzard.com/en-us/news/24316097
[hc]: https://news.blizzard.com/en-us/article/24319210/the-world-of-warcraft-forever-hardcore-ruleset-goes-live-february-4
