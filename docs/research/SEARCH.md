# Trovare una ricerca in Viperium

L'[indice dei documenti](index.json) copre questa cartella, non tutti i dati di WoW Forever o i contenuti privati conservati altrove. Le vecchie URL accorpate restano consultabili come rimandi; la ricerca apre la scheda canonica.

## Ricerca per nome, alias o ID

Dalla radice della repo, senza installare librerie:

```sh
python3 docs/research/search.py 'Fiera di Lunacupa'
python3 docs/research/search.py item:4265
python3 docs/research/search.py 'Weapon' --topic gear
python3 docs/research/search.py --json quest:99052
```

- **Exact ID / exact alias:** corrispondenza curata, con destinazione specifica. Non prova che la scheda confermi il fatto cercato: leggere build, evidenza e limiti.
- **Mention:** il testo o i metadati corrispondono. Un numero non tipizzato non dimostra l'identità di un oggetto, missione, NPC o spell. Il tipo va verificato nel testo.
- **Not found:** nessuna corrispondenza per quella ricerca nel catalogo. Provare il nome originale, una parola più corta o un ID, e togliere il filtro. Non equivale a «non esiste nel gioco». Il codice di uscita è 1; con `--json` il risultato ha `count: 0`.

Per gli agenti: leggere prima `lookup.concepts` in [index.json](index.json), poi una scheda e il suo ambito. `records` è il catalogo completo dei file; leggere `canonical` quando presente. La ricerca locale esamina i testi Markdown e JSON indicizzati anche se il termine non è tra gli alias curati.

## Aggiungere una ricerca senza duplicarla

1. Cercare prima nome, alias, ID e famiglia. Se esiste già una scheda canonica, aggiungere lì la prova o la distinzione di build; non riscrivere il medesimo fatto altrove.
2. Non fondere un dato nativo con un'osservazione, un test offline, un changelog o un'ipotesi. Conservare separatamente il contesto, le revisioni, gli esiti negativi e i disaccordi. Se un file viene accorpato, conservare un rimando e i suoi vecchi termini di ricerca.
3. Aggiornare `records` e, per i concetti ricercati spesso, un alias IT/EN o un ID tipizzato in `lookup.concepts`. Puntare all'ancora già esistente; non reintrodurre l'intera nota nell'indice.
4. Eseguire `python3 docs/research/search.py --check` e cercare almeno un ID, un alias e un risultato volutamente assente. Il controllo è locale: valida file, ancore e corrispondenze degli ID nei testi, non reinterroga i siti o il gioco.
