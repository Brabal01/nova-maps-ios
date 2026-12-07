# Nova Maps — souhrn pro OpenCode

**Větev** `feature/v7-radar-engine-public-transport` · **HEAD** `2c4986238c68cc448ab7bd1f202dbeac0933c028` · **datum** 2026-12-05 14:20:39 +01:00 · **aplikace** `3.0.0 (48)`, iOS 18+. Produkční kód naposledy změněn v `70c385a552c7d14ba3636ce34570ceeea3917b50`. Dvě předem rozpracované dokumentační změny zůstávají v pracovním stromu.

**Hodnocení 5,5/10** je průměr 116 bodů z 21 staticky hodnocených oblastí. Stabilita v provozu, výkon a připravenost na každodenní používání zůstávají bez skóre. **30 položek registru** zahrnuje 0 P0, 19 P1, 10 P2 a 1 P3. Zahrnuje chyby odvozené přímo ze zdroje, podmíněná rizika a návrhy podložené zdrojem.

## Co řešit nejdřív

| ID | Zjištění | Zadání |
|---|---|---|
| SEC-001 / PROVIDER-001 | Release nabízí neoficiální webové Google rozhraní a několik dalších služeb má provoz podmíněný limity, regionem či povolením. | Uzavřít Release Google cestu včetně detailů, migrovat preference, zachovat vlastní data. Kvalifikovat každý endpoint a dát uživateli čitelný stav dat. |
| DATA-001 | Places, Routes, favorites, historie, preference, drafts a recovery mají vlastní klíče a odlišný rozsah záloh. | Před změnami zamknout schema, import a recovery testy. Redesign přepojovat nad současnými formáty. |
| TRANSIT-001 / 002 | Hodiny mohou posunout potvrzený úsek i při GPS na původní zastávce. Pozdější změny spoje nejsou v aktivním trackeru průběžně doplněny. | Oddělit plánovaný a potvrzený postup. Aktualizovat aktivní trip omezeně a zobrazit stale, zmeškáno či změnu nástupiště. |
| UI-001 / 002 / 004 | Pracovní kontext ovládají souběžné sheets, mapa má rail i několik zkratek a guidance jedna View pro více režimů. | Jeden kořenový presentation state a spodní panel; režimové guidance scenes. |
| SEARCH-001 | U resolved výsledku už detail funguje jedním tapem. Po textovém dotazu s více výsledky se seznam programově zmenší. | Zobrazit výsledky v medium. Jeden tap dokončí selection, focus, pin, detail i cestu k plánování. |
| MAP-001 / 002 | Oddělené camera command cesty a explicitní průsvitný traffic fallback; dutá trasa v solid režimu neověřena. | Jednotný intent/generation a native MKPolylineRenderer. Zachovat výrazný solid default a fyzicky ověřit vykreslení. |

## Rozhodnutí, která mají přežít redesign

- **Mapa je Home.** Jeden kontextový spodní panel, jasná pata pro vyhledávání a recenter dole. Minimum pevných ovladačů, kompas a ostatní akce podle kontextu.
- **UI stav má vlastní presenter.** `PresentationState` a `SheetCoordinator` drží destination, modály a návrat. Kamera čte pravomoc a generaci, UIKit adaptér provede jeden příkaz. Doménové snapshoty se přesouvají bez přepisování algoritmů.
- **Chránit kvalitní části.** Same-provider geometry a maneuvers, native polyline, accepted route při editaci/reroute, lifecycle recovery, oddělený radar map consent a warnings, pending audio, map-only neznámý směr, walking koridor, ruční maneuver preview, persistence write protection a provenance transit výsledků.
- **Přesné tvrzení o dostupnosti.** Chybějící údaje mají explicitní stav. Traffic podklad není per-segment feed. GTFS-Realtime odjezd není poloha vozidla. Každý zdroj má release způsobilost a attribution.
- **Pořadí práce.** A ochrana dat, provider policy a baseline → B root/panel/design → C mapa → D search/detail → E plán → F auto/Free Drive → G chůze/kolo → H transit → I knihovna/nastavení → J QA → K release. Pokud se potvrdí kritická navigační chyba, opraví se před výměnou UI.

## Evidence a hranice

Windows neposkytl Xcode, iOS simulátor ani profilování. Auditu chybí nové screenshoty, měření FPS/RAM/CPU/GPU/baterie, VoiceOver na zařízení, kompletní iPhone 14 field acceptance a nezávislé ověření datových providerů ve všech regionech. Klíčové journeys a počty jsou statické nebo označené odhady. Zdrojový index obsahuje 515 kotev ovládání, některé prvky vznikají dynamicky nebo závisejí na SDK a dostupnosti.

Existující Fast run pro produkční SHA `70c385a…` úspěšně sestavil a zkontroloval balíček 48. Status je **UNVERIFIED — DEVICE TEST BUILD**, testy **NOT RUN** v Fast manifestu. Předchozí Full run pro kandidáta selhal na quality gate. Samostatný Full run build 48 byl při poslední kontrole v kroku Debug unit/UI. V rámci auditu nebyly spuštěny iOS testy, buildy ani vzdálené workflow. [Fast run](https://github.com/Brabal01/nova-maps-ios/actions/runs/47524038222) · [Existující SideStore IPA](https://github.com/Brabal01/nova-maps-ios/actions/runs/47524038222/artifacts/15934072050) · [Full run](https://github.com/Brabal01/nova-maps-ios/actions/runs/47524047249)

1. [Hlavní audit](NOVA_MAPS_MASTER_AUDIT.md) — architektura, funkce, providery, bezpečnost, testy a hodnocení.
2. [UI/UX redesign](NOVA_MAPS_UI_UX_REDESIGN.md) — obrazovky, ovládání, 16 cest, 14 wireframů a design systém.
3. [Registr problémů](NOVA_MAPS_ISSUE_REGISTER.md) — evidence, reprodukce, opravy a akceptace podle ID.
4. [Implementační roadmapa](NOVA_MAPS_IMPLEMENTATION_ROADMAP.md) — fáze A–K, checkpointy a rollback.
5. [Souborová matice změn](NOVA_MAPS_FILE_CHANGE_MATRIX.md) — existující/nové cesty, konkrétní práce a ověření.
