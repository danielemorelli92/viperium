# Testi per il Microsoft Store

Da copiare in Partner Center. La lingua della scheda è l'italiano; le note per chi certifica sono in inglese.

## Descrizione

Richiede World of Warcraft: Forever, da avere già installato sul PC, e serve ai membri di una gilda che usa l'addon Viperium.

Viperium installa l'addon Viperium e lo tiene aggiornato. L'app trova da sola la cartella del gioco, installa le nuove versioni appena escono e resta vicino all'orologio senza disturbare.

Puoi anche attivare:
• i promemoria di Windows prima degli eventi di gilda, anche a gioco chiuso;
• l'elenco di chi è nei canali vocali del server Discord della gilda, mostrato in gioco a te e alla gilda;
• per gli ufficiali, la pubblicazione degli eventi su Discord e la raccolta delle risposte.

Ogni funzione ha un interruttore. L'app scrive solo nella cartella degli addon e legge i file che il gioco salva: non legge la memoria del gioco e non gioca al posto tuo.

Viperium è un progetto gratuito di un appassionato. Non è affiliato a Blizzard Entertainment, Discord o Microsoft, né approvato da loro.

## Descrizione breve

Installa l'addon Viperium per World of Warcraft: Forever e lo tiene aggiornato. Con promemoria degli eventi di gilda ed elenco di chi è su Discord, se li attivi.

## Funzionalità del prodotto

- Trova la cartella del gioco e installa l'addon
- Installa da sola le nuove versioni dell'addon
- Avvisa prima degli eventi di gilda
- Mostra in gioco chi è nei canali vocali Discord, se lo attivi
- Resta in background e si disinstalla dalla sua finestra

## Termini di ricerca

viperium, addon, gilda, eventi di gilda, aggiornamento addon

## Notes for certification

The app has no account, no ads and no purchases. Its interface is in Italian. It installs and updates our own free addon (Lua text files and images, no executables) for the game World of Warcraft: Forever.

You do not need the game to test it:
1. Create the empty folder C:\World of Warcraft\_forever_
2. Open Viperium. It shows that folder under "Ho trovato il gioco qui" (I found the game here).
3. Press "Installa" (Install). The addon is downloaded from our GitHub releases, its signature is checked, and it is written to C:\World of Warcraft\_forever_\Interface\AddOns\Viperium
4. The main window opens. Each feature has its own switch. "Chi è su Discord" (who is on Discord) is off until the user turns it on; it reads the public widget of the guild's Discord server.
5. Closing the window leaves the app in the notification area. Right-click its icon and choose "Esci" to quit.
6. "Disinstalla…" (Uninstall) removes the addon.

The addon is installed only after the user presses "Installa". Automatic updates of the addon can be turned off with the first switch. The two features under "Per gli ufficiali" need a Discord webhook or bot of the user's own and are optional.

This app is a fan project, not affiliated with Blizzard Entertainment.

## Why the app needs runFullTrust

Viperium is a Win32 desktop app (Rust, Tauri and WebView2) packaged as MSIX. It needs full trust to write the addon in the game's folder, which the user chooses and which is outside the package; to read the calendar file that the game saves there; to find the game's folder in the registry; to see whether the game is running; and to stay in the notification area. It does not ask for administrator rights and does not read or change the game's process.
