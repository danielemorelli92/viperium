# Viperium per PC

L'app installa Viperium e lo tiene aggiornato. Resta vicino all'orologio e non disturba.

## Installazione

1. Scarica [Viperium-Installer.exe](https://github.com/danielemorelli92/viperium/releases/latest/download/Viperium-Installer.exe) e aprilo.
2. Windows può mostrare «PC protetto da Windows» con **Editore sconosciuto**. Succede perché l'app non ha un certificato a pagamento. Se l'hai scaricata dal link qui sopra, premi **Ulteriori informazioni**, poi **Esegui comunque**.
3. L'app cerca da sola World of Warcraft Forever. Se non lo trova, ti chiede la cartella «World of Warcraft».
4. Premi **Installa**. Se avevi già Viperium, i tuoi dati restano.
5. Chiudi pure la finestra. L'app parte con il PC, senza aprire finestre. Per riaprirla fai clic sulla sua icona vicino all'orologio.

Se esce una versione nuova mentre giochi, l'app la installa e ti avvisa: scrivi `/reload` quando ti è comodo.

## Che cosa fa

| Funzione | All'inizio | Note |
|---|---|---|
| Aggiornamenti automatici | attiva | Meglio lasciarla attiva. Quando esce una nuova versione dell'app, te la propone alla prossima apertura. |
| Copie di sicurezza | attiva | Le ultime 5 e una al giorno per 14 giorni. |
| Promemoria degli eventi | spenta | Avviso di Windows prima di un evento. |
| Chi è su Discord | attiva | Conosce già il server della gilda. Basta che la usi uno dei membri online: l'elenco arriva a tutti. |
| Eventi su Discord | spenta | Per **un solo** ufficiale. |
| Risposte da Discord | spenta | Per lo stesso ufficiale. Le risposte si confermano in gioco. |

L'elenco di Discord e il calendario passano tra gioco e app solo quando entri, esci o scrivi `/reload`: il gioco non permette altro.

## Collegare Discord

Serve chi amministra il server Discord.

- **Chi è su Discord.** In *Impostazioni server › Widget* attiva il widget del server. L'app conosce già l'ID. Il widget è pubblico: chi conosce l'ID vede i nomi di chi è online e i canali vocali aperti a tutti.
- **Eventi su Discord.** Nelle impostazioni del canale apri *Integrazioni › Webhook*, creane uno e incolla il suo indirizzo nell'app.
- **Risposte da Discord.** Nel [portale per sviluppatori](https://discord.com/developers/applications) crea un'applicazione, poi un bot, e invitalo con i permessi *Vedere il canale*, *Leggere la cronologia* e *Aggiungere reazioni*. Incolla il token nell'app.

Indirizzo del webhook e token restano nelle credenziali di Windows del tuo PC. Non scriverli in chat.

## Disinstallare

Apri l'app e premi **Disinstalla…**. Scegli se cancellare anche i dati salvati e se togliere anche l'app.
