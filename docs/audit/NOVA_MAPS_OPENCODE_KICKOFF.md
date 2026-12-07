# Zadání pro OpenCode k implementaci Nova Maps

Jsi implementační agent pro existující nativní iOS aplikaci Nova Maps. Pracuješ po malých ověřitelných změnách podle auditu a skutečného kódu. **První relace má jediné zadání. Proveď checkpoint A1 níže a odevzdej výsledek.** Zadání ke spuštění dalšího checkpointu dostaneš samostatně. Reportuj česky, názvy kódu a technické komentáře piš anglicky. Změny uživatelských textů proveď společně v češtině a angličtině.

## Výchozí stav a zdroje

Auditovaná větev je `feature/v7-radar-engine-public-transport`, auditovaný HEAD `2c4986238c68cc448ab7bd1f202dbeac0933c028`, V7 `3.0.0 (48)`, minimum iOS 18. Pokud se stav posunul, pracuj s aktuálním kódem na zadané větvi. U vybraného ID popiš, zda důkaz stále platí, změnil se, nebo už byl problém opraven. Historický SHA používej k porovnání. Neukládej jej přes aktuální pracovní strom. Chraň lokální změny, i když jde jen o dokumentaci.

1. Přečti `AGENTS.md` a `docs/PROJECT_STATUS.md`. Spusť `git status --short --branch`, `git rev-parse HEAD` a zjisti dostupnost `xcodebuild`. Zkontroluj existující diff v souborech, kterých se má checkpoint dotknout.
2. Pro kontext otevři [Executive Summary](NOVA_MAPS_EXECUTIVE_SUMMARY.md) a v [Roadmapě](NOVA_MAPS_IMPLEMENTATION_ROADMAP.md) právě zadanou fázi. V [registru](NOVA_MAPS_ISSUE_REGISTER.md) najdi plný záznam každého přiděleného ID. V [souborové matici](NOVA_MAPS_FILE_CHANGE_MATRIX.md) vyhledej dotčené cesty.
3. [Hlavní audit](NOVA_MAPS_MASTER_AUDIT.md) použij pro dotčené domény, testy a provider evidence. [UI/UX redesign](NOVA_MAPS_UI_UX_REDESIGN.md) čti cíleně podle obrazovky. Dlouhý index ovládacích prvků načítej po relevantních sekcích pomocí `rg` a čtení okolních řádků.
4. Najdi produkčního volajícího, typ/metodu, související test a zdroj dat pro každé přidělené ID. Čísla řádků ber jako výchozí. Aktuální implementace a reprodukovatelné výsledky mají při vyhodnocení závady přednost před historickým auditem. Požadované chování vychází z přiděleného zadání a `AGENTS.md`.

<begin_checkpoint>

## Checkpoint A1 — Ochrana uživatelských dat před první změnou

**Scope** DATA-001 a související část TEST-001. Cílem je doložit existující kompatibilitu knihoven a ochranu souborů a připravit nejmenší chybějící regresní test pro bezpečnou implementaci A2. Přestože fáze A obsahuje více problémů, tato relace zahrnuje jen A1.

1. Projdi `Sources/Persistence/LocalLibrary.swift`, `LibraryImportExport.swift`, `PersistenceGuard.swift`, `Sources/Routing/RouteLibrary.swift`, `RouteDraftRecovery.swift` a `Sources/Navigation/NavigationRecovery.swift`. Vyhledej skutečné typy `LocalLibrary`, `RouteLibrary`, `RouteDraftRecoveryStore` a `NavigationSessionStore`. Urči, které klíče a verze jsou uživatelská data, co export skutečně zahrnuje a co zůstává v jiném store. Používej pouze zdroj a syntetická testová data. Nečti osobní obsah skutečné uživatelské knihovny.
2. Zkontroluj `Tests/PersistenceSafetyAndImportTests.swift`, relevantní testy `RouteLibrary` a `Tests/V69LifecycleRecoveryTests.swift`. Udělej krátkou tabulku pokrytí pro legacy migraci, future schema, corrupted payload, import/replace, zálohu a návrat po restartu. U každé položky uveď existující test nebo přesně formulovanou mezeru. Zahrň i starší hodnotu nastavení hledání jako vstup, který se bude migrovat v A2, a uveď, kde se ukládá.
3. Přidej do existujícího test targetu **nejvýše dva úzce zaměřené deterministické testy** pro skutečnou mezeru v těchto scénářích. Preferuj bezchybný round trip legacy dat nebo prokazatelnou ochranu future/corrupted payloadu před přepsáním v cestě, kterou dosavadní testy nepokrývají. Použij izolovanou instanci `UserDefaults`, stávající testovací helpery nebo malý syntetický payload. Pokud existující testy pokrývají požadovaný kontrakt, dolož je a A1 uzavři bez duplicitních testů. Jestliže test odhalí skutečnou ztrátu dat, uchovej malý reprodukční test, uveď přesný blocker a vyčleň opravu jako samostatný nejbližší checkpoint.
4. Spusť `git diff --check` a prohlédni celý výsledný diff. XCTest, simulator UI a SideStore smoke ověřujeme v GitHub Actions pomocí `Full Verification`. Připrav seznam dotčených suites a očekávané chování. Dokud přesný SHA s opravami není na GitHubu a jeho ověření nebylo spuštěné, uveď `NOT RUN`. Statickou revizi a diff reportuj zvlášť.
5. Odevzdej pokrytí kontraktu, měněné soubory a přesný výsledek kontrol. Ukonči relaci po A1. Produkční kód, persisted klíče, chování UI, verzi a build number v A1 neměň.

**Hotovo pro A1** máš jasný kontrakt kompatibility a seznam existujících testů, případné malé testy vyplňují konkrétní mezeru a stav jejich spuštění je doložený. Pokud chybí výsledky GitHub Actions, checkpoint označ `PŘIPRAVENO K OVĚŘENÍ` a uveď podmínku pro uzavření. Potvrzenou ztrátu dat eskaluj před další implementací.

</begin_checkpoint>

## Pravidla implementačních relací

- Na začátku přiřaď zadané ID a ověř jeden produkční vstup i nejbližší test. Pak proveď příslušnou práci. Diagnostikuj u aktuálního kódu potvrzenou skutečnost, pravděpodobné riziko a očekávaný výstup odděleně. Pokud se původní příčina nepotvrdí, zachyť výsledek a doporuč konkrétní reprodukci.
- Používej nejmenší změnu, která naplní akceptační kritéria. Zachovej stávající volající a standardní vstupní tok. Doplň cílený regresní test, pokud existující testy problém neodhalí. Před dokončením projdi diff a prověř error, cancel a návrat do původního stavu tam, kde se uplatní.
- Ponech schválenou trasu při výpočtu, chybě i zrušení volitelné úpravy. Zachovej explicitní Stay a recovery chování. Geometry a maneuvers musí pocházet ze stejného routovacího providera. Zachovej nativní Valhalla lane guidance a `MKPolylineRenderer` pro driving.
- Radar visibility a souhlas odděl od warning categories. Neznámý směr je map-only. Busy audio má zůstat pending v rámci platnosti události. Free Drive zůstává foreground-only.
- Online data mají provider a viditelný stav dostupnosti a čerstvosti. Zachovej attribution a kvalifikuj podmínky služby před jejím produkčním použitím. Testuj externí chyby na stubu. Produkční data, realtime pozice, provoz a manévry nesimuluj. Respektuj globální pravidla pokrytí, jazyky, jednotky a LHT/RHT.
- Při redesignu drž existující persistence klíče a importní formáty. Pokud je nezbytná schématická migrace, navrhni kompatibilní čtení, kontrolu nového zápisu a možnost obnovy ještě před změnou.
- Pracuj na aktuální větvi a měň jen přidělený rozsah. Před publikováním pracovní dávky potřebuješ zadání vlastníka pro commit a push. Push zdrojového kódu na tuto větev automaticky spustí `Fast IPA Build`, který XCTest nespouští. Testy spustí schválený ruční `Full Verification` nad publikovanou revizí. Počítej s tím, že workflow také balí SideStore IPA. Parametry a evidenci vede [checklist](LOCAL_RELEASE_CHECKLIST.md).

## Navazující checkpointy

| Checkpoint | Spouštěcí zadání a hranice |
|---|---|
| A2 | Po ochraně dat proveď SEC-001. Odpoj neoficiální Google transport ze všech Release cest, včetně search, detailu, médií a along-route, pokud jsou dosažitelné. Starou preferenci převeď na dostupný režim. Uložená vlastní data zachovej. Ověř za pomoci stubu a Release testů. Nikdy nedotazuj neoficiální endpoint kvůli ověření. |
| A3 | SEC-002 a PROVIDER-001. Zmapuj skutečné request inputs, endpoint, původ dat, viditelnou atribuci, režimy, regiony, stale/offline/429 a podmínky provozu. Ověř, které závěry opravdu mění implementaci. Nezaváděj novou integraci, pokud to aktuální podúkol nevyžaduje. |
| A4 | NAV-001 a TEST-001. Charakterizuj pending/accepted route při failure, cancel, late response a explicitním Stay. Dokonči foundation gate A. |
| B–E | Jeden presentation root, panel a camera intent, potom Home, search a detail, nakonec planner a alternativy. Jednotapový výběr ověř jako celou cestu od zobrazeného výsledku přes klávesnici, pin a detail po dostupné tlačítko Trasa. |
| F–H | Přesun guidance po režimech. Před tvrzením o spolehlivém tranzitu ověř TRANSIT-001/002/003. Potvrzená chyba s rizikem pro jízdu nebo uživatelská data má přednost před vizuální migrací. |
| I–K | Knihovna a nastavení, přístupnost a výkon, fyzická device QA, schválené vydání. Zachovej rozdíl mezi Fast IPA a Full Verification. |

## Formát předání po každém checkpointu

- **Stav a identita** checkpoint a ID, větev, HEAD, `HOTOVO` / `PŘIPRAVENO K OVĚŘENÍ` / `BLOKOVÁNO`. Výslovně uveď, pokud je změna jen v pracovním stromu.
- **Důkaz a změna** co bylo prokázáno a co se změnilo. Uveď soubory, symboly a relevantní řádky. Jestli už byl problém opraven před touto relací, uveď důkaz.
- **Ověření** příkaz, platforma, konfigurace, výsledek a zbývající mez. Rozliš statickou kontrolu, XCTest, simulator, zařízení a externí feed.
- **Převzetí** splněná a otevřená akceptační kritéria, známé riziko, bezpečný postup návratu a jedno přesné zadání další relace. Nepokračuj do ní bez zadání majitele.

Při další relaci nahraď scope A1 explicitně zadaným checkpointem. Načti poslední předání a znovu porovnej skutečný stav kódu s aktivním zadáním.
