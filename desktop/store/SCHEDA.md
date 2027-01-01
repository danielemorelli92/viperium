# Testi per il Microsoft Store

Da copiare in Partner Center. La lingua della scheda è l'italiano; le note per chi certifica sono in inglese.

## Descrizione

Richiede World of Warcraft: Forever, da avere già installato sul PC, e serve ai membri di una gilda che usa l'addon Viperium.

Viperium installa l'addon Viperium e lo tiene aggiornato. L'app trova automaticamente la cartella del gioco, installa le nuove versioni appena escono e resta vicino all'orologio senza disturbare.

La finestra mostra le novità, chi è in vocale e il prossimo evento. Contiene anche le guide di dungeon, raid e di tutte le classi, da leggere quando vuoi.

Puoi anche attivare:
• i promemoria di Windows prima degli eventi di gilda, anche a gioco chiuso;
• l'elenco di chi è nei canali vocali del server Discord della gilda, mostrato in gioco a te e alla gilda;
• l'accesso con Discord, per farti riconoscere nell'elenco: l'app legge solo il tuo nome e la tua iscrizione al server della gilda.

Ogni funzione ha un interruttore. L'app scrive solo nella cartella degli addon e legge i file che il gioco salva: non legge la memoria del gioco e non gioca al posto tuo.

Viperium è un progetto gratuito di un appassionato. Non è affiliato a Blizzard Entertainment, Discord o Microsoft, né approvato da loro.

## Descrizione breve

Installa l'addon Viperium per World of Warcraft: Forever, lo tiene aggiornato e contiene le guide di dungeon, raid e classi. Con promemoria degli eventi di gilda ed elenco di chi è su Discord, se li attivi.

## Funzionalità del prodotto

- Trova la cartella del gioco e installa l'addon
- Installa automaticamente le nuove versioni dell'addon
- Guide di dungeon, raid e di tutte le classi
- Avvisa prima degli eventi di gilda
- Mostra in gioco chi è nei canali vocali Discord, se lo attivi
- Ti riconosce nell'elenco, se accedi con Discord
- Resta in background e si disinstalla dalla sua finestra

## Novità di questa versione

- L'avviso sopra il gioco, quando l'addon si è aggiornato, ora è una riga sola: si chiude con la X e si spegne dalle Opzioni

## Termini di ricerca

viperium, addon, gilda, eventi di gilda, aggiornamento addon

## Notes for certification

The app has no account of its own, no ads and no purchases. Signing in with Discord is optional and no feature you need for the test requires it. Its interface is in Italian. It installs and updates our own free addon (Lua text files and images, no executables) for the game World of Warcraft: Forever.

You do not need the game to test it:
1. Create the empty folder C:\World of Warcraft\_forever_
2. Open Viperium. It shows that folder under "Gioco trovato" (game found).
3. Press "Installa" (Install). The addon is downloaded from our GitHub releases, its signature is checked, and it is written to C:\World of Warcraft\_forever_\Interface\AddOns\Viperium
4. The main window opens. Each feature has its own switch. In the page "Opzioni" (options), "Chi è su Discord" (who is on Discord) is off until the user turns it on; it reads the public widget of the guild's Discord server. In the page "Discord", "Accedi con Discord" (sign in with Discord) opens Discord's own page in the browser; the app asks only for the profile and the membership of the guild's server (scopes identify and guilds.members.read). An account that is not in that server sees "Non sei nel server della gilda" (you are not in the guild's server): this is expected. "Scollega" (disconnect), on the same page, revokes the permission.
5. Closing the window leaves the app in the notification area. Right-click its icon and choose "Esci" to quit.
6. "Disinstalla…" (Uninstall), in the page "Opzioni", removes the addon.

The pages "Dungeon e Raid" (dungeons and raids) and "Classi" (classes) are guides to read; they work without the game. Their pictures are our own drawings, not files of the game.

When the app installs a new version of the addon while the game is open, it shows a one-line notice at the top of the screen for 8 seconds, once for each version. It is a normal window of the app: it never takes the focus, it takes clicks only on its X, which closes it sooner, and nothing is added to the game. The switch "Avviso sopra il gioco", in the page "Opzioni", turns it off. You cannot see it without the game.

The addon is installed only after the user presses "Installa". Automatic updates of the addon can be turned off with the switch "Aggiorna l'addon automaticamente" of the first page.

This app is a fan project, not affiliated with Blizzard Entertainment.

## Why the app needs runFullTrust

The field takes 500 characters at most.

Viperium is a Win32 desktop app (Rust, Tauri, WebView2) packaged as MSIX. It needs full trust to write the addon in the game's folder, chosen by the user and outside the package; to read the calendar file the game saves there; to find that folder in the registry; to see whether the game is running and, after an update, in front; and to stay in the notification area. It does not ask for administrator rights and does not read or change the game's process.
