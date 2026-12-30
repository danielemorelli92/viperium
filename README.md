# Viperium — pacchetto di progettazione 1.0

Il repository contiene la progettazione e l'addon («1.0» resta il nome storico del perimetro delle milestone). La versione è in [Viperium.toc](Viperium/Viperium.toc), le novità di ognuna in [CHANGELOG.md](CHANGELOG.md), i file dell'addon e il loro compito in [ARCHITECTURE.md](ARCHITECTURE.md). Il nome e il logo restano preliminari.

**Collaudo in gioco:** parti dalla [guida per i tester](docs/TESTER.md) (sessioni 0–5) e dal piano tecnico in [TESTING.md](TESTING.md#300-client-sessions).

Obiettivo: favorire la crescita reciproca dei membri di una gilda di World of Warcraft: Forever, in italiano, con suggerimenti utili e collaborazione volontaria. Nessun sistema punitivo, nessun server esterno, nessuna duplicazione del tracking sulla mappa di World of Tools.

## Come usare il pacchetto
1. Estrarre i file nella radice del futuro repository GitHub (preferibilmente privato durante lo sviluppo).
2. Aprire il repository in Codex e inviare il testo di `PROMPT.md`. `AGENTS.md` contiene le regole permanenti.
3. Eseguire la fase 0.1 e le verifiche in gioco prima di costruire gli altri moduli.
4. Non pubblicare finché i criteri di accettazione e i controlli di release non sono soddisfatti.

| Documento | Scopo |
|---|---|
| SPECIFICATION.md | Specifiche funzionali, requisiti e priorità |
| ARCHITECTURE.md | Architettura, sincronizzazione e dati |
| ROADMAP.md | Milestone e criteri di uscita |
| AGENTS.md | Istruzioni permanenti per gli agenti |
| REFERENCES.md | API, fonti, addon da studiare e verifiche richieste |
| TESTING.md | Piano di test e criteri di accettazione |
| docs/APP.md | Guida dell'app Viperium per PC, per i membri |
| docs/PRIVACY.md | Informativa sulla privacy dell'app per PC |
| docs/TESTER.md | Guida al collaudo in gioco per i tester |
| RELEASE.md | GitHub, distribuzione e aggiornamenti |
| PROMPT.md | Prompt iniziale per Codex |
| DECISIONS.md | Revisione, assunzioni e questioni aperte |
| assets/logo-concept.png | Ultimo concept geometrico quadrato senza testo, da validare per uso in gioco |

Le indicazioni confermate dal committente prevalgono sulle proposte dell'assistente. Le scelte marcate come proposte sono modificabili; le API candidate non costituiscono una promessa di compatibilità. Le fonti esterne vengono usate soltanto come riferimenti, non come codice da incorporare. I documenti sono in italiano per facilitare la revisione del committente; codice, identificatori e documentazione tecnica prodotta durante lo sviluppo saranno in inglese. I testi UI saranno in italiano.

## Sviluppo e verifica

Eseguire i comandi dalla radice del repository su Linux x86-64 o WSL.

```sh
bash scripts/check.sh
VIPERIUM_GUILD_HASH=<digest> python3 scripts/package.py --mode debug
# solo per prove locali, mai da distribuire:
python3 scripts/package.py --mode debug --unconfigured
```

L'hash si ottiene in gioco con `/vm hash`. Un pacchetto `--unconfigured` resta chiuso: per provarlo in gioco crealo con `VIPERIUM_GUILD_HASH`.

Le [istruzioni di sviluppo e installazione](docs/DEVELOPMENT.md) includono i passaggi per la futura prova con due client. La [matrice delle API Forever](docs/FOREVER-API.md) riporta le fonti e lo stato delle verifiche.
