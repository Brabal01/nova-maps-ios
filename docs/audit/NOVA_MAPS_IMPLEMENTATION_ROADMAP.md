# Nova Maps — implementační roadmapa pro OpenCode

Výchozí větev `feature/v7-radar-engine-public-transport`, auditovaný SHA `2c4986238c68cc448ab7bd1f202dbeac0933c028`, verze `3.0.0 (48)`. V auditu nebyly implementovány změny. Tato roadmapa zadává budoucí práci. [Registr](NOVA_MAPS_ISSUE_REGISTER.md) · [UI specifikace](NOVA_MAPS_UI_UX_REDESIGN.md) · [Souborová matice](NOVA_MAPS_FILE_CHANGE_MATRIX.md)

## Pořadí a neměnné kontrakty

A → B → C → D → E → F → G → H → I → J → K. Důkaz o kritické jízdní nebo datové regresi má přednost před novou prezentací. Read-only příprava provider fixtures a physical test matrix může probíhat od A. Fáze H musí uzavřít TRANSIT-001 před prezentováním transit guidance jako spolehlivého, i když UI vstup ukazuje existující verzi. Matice tras se zavádí inkrementálně. Každý checkpoint má přesný SHA, build config, výsledek, data fixtures a rollback na předchozí view composition, podle zadání následného implementačního úkolu.

- Guardrails: zachovat aktivní accepted route při preview/failure/cancel úprav. Geometry a maneuvers držet od stejného providera, včetně zachování native Valhalla lanes. Apple route a nezávislá data se nesmí směšovat mimo povolený kontrakt.
- Radar mapa, souhlas a typy warning zůstávají nezávislé. Neznámý směr map-only; busy audio čeká dle platnosti.
- `LocalLibrary`, `RouteLibrary`, recovery stores a map settings klíče vyžadují kompatibilní čtení i rollback. Při pouhém přeskupení UI formát neměnit.
- Runtime provoz z reálného autorizovaného zdroje, žádné release fixtures. Globální režimy a regionální metadata, km/mi, CS/EN, RTL, LHT/RHT a cross-border.
- Native `MKPolylineRenderer` zůstává jediným driving rendererem. UI modul získává výpočetní snapshot, nezavádí vlastní route calculation.
- Fast auto na `feature/**` a `main`; manual Full jediný Verified. V implementaci nejdřív lokální kontroly a teprve pak schválený release běh.

## A — Foundation & Critical Fixes

**Cíl a ID** SEC-001, SEC-002, DATA-001, NAV-001 (charakterizace), TEST-001, PROVIDER-001.

1. Zajisti fixture kopie legacy/future/corrupted `LocalLibrary.loadInitialState`, `restoreBackup(id:)`, `RouteLibrary.loadInitialState`, `LibraryImportExport.previewImport/commitImport`, `RouteDraftRecoveryStore.read` a `NavigationSessionStore.read`. Seznam klíčů a data provenance ulož do testového kontraktu. Zachovat stávající view flows.
2. V `SettingsView.swift` u pickeru providera a v `MapSettings.swift` u hodnoty `searchProvider` migruj Google preference v Release. U `HybridPlaceSearchProvider` v `OpenDataPlaceProvider.swift` omez inicializaci a request paths experimentu včetně along-route; u `GooglePlaceDetailsService` a `PlaceDetailView` ověř legacy details. Preserve vs. migrate konkrétní pole podle zdroje a platných podmínek.
3. Připrav provider capability/terms tabulku jako kontrakt mimo SwiftUI. Zahrň endpoint, režimy, oblasti, allow/restrict, attribution, data freshness/timezone, online/cache, 429 a vlastníka. Zdokumentuj přesné request fields pro GPS a diagnostiku. Pro existující zdroje zachovej funkční API a odděl rate-limited/offline/unavailable.
4. Uzamkni `NavigationSession.requestRoute`, `cancelPendingRouteRequest`, `restore`, `stayAtWaypoint` a dopad `stopServices`. Přesný test failure active route, cancel and retry, user stays, pozdní návrat a boundary. Změnu architektury session ponech F.
5. Ověř schema, stale results a release reachability. Žádné menší kosmetické změny v této fázi.

**Nové a odstraňované** Characteristics fixtures, menší privacy/inventory kontrakt a capability API, Release Google transport a UI entry pryč. **Závislosti** existující sample a povolení provideru. **Testy** PersistenceSafetyAndImport, V69LifecycleRecovery, standard app Release Smoke a stub pro dřívější Google preference. **Akceptace a checkpoint A** modely načtou předchozí stav, produkce nedosáhne webového Google, každý nově kvalifikovaný provider má evidence. **Rollback** UI a service policy lze vrátit na poslední kvalifikovaný build při zachování vlastní migrace uživatelských dat; disabled service se znovu aktivuje pouze s doloženým povolením. **Riziko** ztráta legacy labelů a feature reachability.

## B — UI Architecture & Design System

**Cíl a ID** UI-001, UI-003, ARCH-001, LOC-001.

1. V `AppCore/NovaMapsApp.swift` přidej composition root a DI. Doplň `Presentation/Root/PresentationState.swift`, `RootView.swift`, `SheetCoordinator.swift`. Implementuj stack action, `returnContext`, generation a jediný modal.
2. `ExplorerPresentation.resolvedState` adaptuj na nový root. `ExplorerView.explorer` a guidance `.sheet` začnou přijímat typed rozhraní přes adapter. Existing root zůstane funkční do migračních checkpointů.
3. Přesuň užitečné tokeny z `DesignSystem.swift` do `Tokens.swift`; sjednoť `PanelHost`, `PanelHeader`, `StatusBanner`. Využij `PanelDrag.canResize/detent` a `PanelHandle`. Implementuj safe area, scroll restoration, 44 pt hit areas, CS/EN a Reduce Motion/Transparency.
4. Migruj jako první jeden malý kontext, např. vrstvy nebo status. Udrž jediný source of truth pro focus/sheet.

**Nové a odstraňované** Root state, PanelHost a tokens; duplicitní modal state po ověření nahradit, stávající source APIs ponechat do migračního bodu. **Závislosti** A a testové double pro services. **Testy** ExplorerPresentation, reducer pro push/back/dismiss a sim AX5. **Akceptace** jednoznačné pořadí Back a nový root respektuje dismiss, keyboard, stale effects. **Checkpoint B/rollback** přepnutí composition root na původní host při nezměněných modelech. **Riziko** prezentační race a ztráta focusu.

## C — Main Map Experience

**Cíl a ID** UI-002, MAP-001, UI-003, PERF-001 (baseline).

1. V `ExplorerView` extrahuj browse a layer actions do `Presentation/Map/MapScreen.swift`, `MapControlsView.swift` a `MapLayersPanel.swift`. Použij stávající `MapEngine` a `MapCanvas`. Zachovej annotation selection, drop pin, měření, map style a labels.
2. `MapCameraCoordinator.claim/reset/isCurrent` převeď na CameraIntent, owner a generation. V `MapCanvas.updateUIView` ponech jedinou aplikaci intentu a adjust podle occlusion. Odliš mapové gesto, fit selection, recenter a preview.
3. Slouč `FloatingLayersPanel` a vrstvy v `SettingsView` přes stejnou destination. Použij `RadarLayerStore.configure` a `TransitLayerStore.configure` s aktuálním consent. iOS evidence pro landscape/recenter a attribution.
4. Publikuj míru mapové viditelnosti a baseline latency, touch matrix a V7 screenshot srovnání po skutečném renderu.

**Nové a odstraňované** Map screen/controls/layers, removal redundant layer overlay a style shortcuts po ověření. **Závislosti** B, MAP-001 musí pokračovat ve F. **Testy** V7LayerJourneyUITests, ExplorerSmoke a MapCamera arbiter testy. **Akceptace** Home má jednu primární search patu, jednu viditelnou polohu a jen kontextový kompas. Vrstvy mají jednu prezentaci s viditelným attribution a mapové gesto zůstane vlastníkem. **Checkpoint C/rollback** původní MapCanvas adapter i view přes root switch, settings hodnoty společné. **Riziko** ztráta pin selection a re-aplikace view regionu.

## D — Search & Place Experience

**Cíl a ID** SEARCH-001, SEARCH-002, SEC-001, UI-001.

1. Mapuj `SearchEngine.userEditedQuery/queryChanged/run/finalizeBatch` a `PlaceSelectionCoordinator.resolveSuggestion/bindBatch` do `SearchExperience` a `SearchPresentationModel`. Odděl text pole, committed batch a selection. Před zapsáním každého výsledku ověř generation/batch ID.
2. `ExplorerView.searchSuggestion/showSearchResultsOnMap/selectSearchPlace/pick` nahradí typed transition. Konkrétní výsledek → detail, více výsledků → medium. Jeden tap resolved položky řídí selection, keyboard, map highlight, detail a route CTA.
3. `HybridPlaceSearchProvider.suggest` v `OpenDataPlaceProvider.swift` deduplikuje dle bezpečné identity. Unikátní vstup category drží `SearchIntent` a nesmí běžet dvakrát přes onChange. V `PlaceDetailsPanel` zachovej kontakty/hodiny a způsobilá média. Přesuň call/share a provider details do kontextových secondary actions.
4. Zachovej Back na stejný viewport, selected result ID a scroll po detailu nebo plánování.

**Nové a odstraňované** search/detail surfaces, redundantní Show/Expand flow a detail entry po ověření. **Závislosti** A/C, map batch data a keyless adapters. **Testy** V66SearchRecovery, V66CategorySearchUITests, 0/1/N/rapid query/429 a stejnojmenné pobočky. **Akceptace** jeden tap pro resolved row, retry zachová vstup, výsledky/piny z jedné committed batch, no duplicate call. **Checkpoint D/rollback** vyber starou View nad stejným `SearchEngine` a respektuj SEC-001. **Riziko** resurrection cancelled requests a ztráta Recent identities.

## E — Route Planning

**Cíl a ID** MAP-002 (preview), TRAFFIC-001, NAV-005 (capabilities), DATA-001 (draft).

1. V `RouteFlow.swift`, `RoutePlanningSession.swift`, `RoutePlannerPanel.swift` a `RoutePreviewViews.swift` urči accepted draft a in-flight revision. Extrahuj Routes presentation se stabilními Odkud/Kam/módem/draft ID. Ve `RoutePlanningEngine.calculate` zachovej leg schedule a provider-based geometry.
2. Převeď `RouteOverlayManager.alternate(at:in:)` a tap varianty na jeden route selection. Kompaktní Start jen pro validní variantu. Detail provider restrictions, preference a ETA.
3. V `TrafficRenderingEngine`, `RouteFlow` a `RouteOverlayManager.renderer` udrž solid default a explicitní fallback. Ověř pořadí casing/fill a viditelnost ve všech stylech. Zachovej directed matrix a gating pro visits v `ItineraryOptimizer.swift`, `ItineraryScheduler.swift`.
4. Volby pro share, save, reorder, undo, map pick a waypoint details přesunout, zachovat jejich draft transakce.

**Nové a odstraňované** Planner/Alternatives host, nahradit duplikáty fit/calculate controls. **Závislosti** C/D a availability z A. **Testy** RoutePlanningTests, RoutingArchitectureTests, V64DirectionsFlowUITests, V68TripPlanner, screenshot native line. **Akceptace** jasný active-mode a změna draftu nezamění validní routes, tap map i list shodný route ID, plná default čára. **Checkpoint E/rollback** vrátit planner composition při zachovaných formátech draft. **Riziko** preference cross-provider, zničený plot při selection.

## F — Automotive Navigation

**Cíl a ID** UI-004, NAV-001, NAV-002, NAV-003, MAP-001, MAP-002, TRAFFIC-001, RADAR-001, DIST-001 (počáteční field pass).

1. Z `NavigationScreen.topPanel/instructionPanel/floatingMapButtons/bottomPanel` extrahuj `DrivingGuidanceView` a `NavigationPresentationState`. Rozděl permanentní manévr/ETA/End, kontextové lane/sign/radar a sekundární Volby.
2. `NavigationSession` ponech facade. Přenášej `requestRoute`, `acceptOffer`, `applyRemainingOptimization`, `restore`, `stopServices` do testovatelné transakční a lifecycle části po jedné odpovědnosti. Definuj jednoho vlastníka a generaci. Zachovej pending optional edit.
3. Propoj `NavigationMap` s camera intent owner. `NavigationScreen.stepPreview/evaluateManeuverPreviewAutoReturn/follow/gesture` musí mít autoritu k manévru a chránit ruční camera bez přepnutí během jiného recognizeru.
4. Tvar `RoundaboutResolver.resolveDetails/countExitResult` a typed context zvlášť. `ManeuverLaneResolver`, `NavigationVoice.roadAlert`, `RadarLayerStore.configure` ověř na stejných snapshot datech a s explicitním pending audio.
5. Drive, walking, transit a Free Drive sdílejí lifecycle a fungující renderer. Free Drive nemá ETA a přestává na pozadí.

**Nové a odstraňované** Driving View, Guidance state, rozpad staré zásuvky; vlastní driving renderer se nevrací. **Závislosti** A/B/C/E, reálné provider provenance. **Testy** V68ManeuverPreviewRecovery, V69LifecycleRecovery, V7RadarEngine, roundabout/Lane cases, V68ActiveItinerary, GPX a iPhone lock/audio. **Akceptace** žádná ztráta accepted route u failed edits, výjezd a hlas se shodují, ETA a odchylka fungují ve field matrix. **Checkpoint F/rollback** přepnout režimové UI, zachovat kompatibilní doménový facade a accepted data. **Riziko** instrukce/voice, handoff routy a kamera.

## G — Walking & Cycling

**Cíl a ID** NAV-004, NAV-005, UI-004.

1. `WalkingGuidanceView` a `CyclingGuidanceView` přes `NavigationExperience`. V `NavigationMotion`, `NavigationProgress`, `RouteGeometryIndex` a `NavigationLocationProvider.configure` charakterizuj stávající prahy před změnou.
2. Odděl movement course, phone heading, compass a North up; GPS degraded stav musí popsat nejistotu. Pěší koridor zachová toleranci protějšího chodníku, test účelového odbočení a paused fix.
3. Ověř iOS 18 a iOS 26 kontrakty `CompositeRoutingProvider.providerOrder`, Apple cycling availability a Valhalla. Přidej stav net-supported/temporarily unavailable a bez override režimu.
4. Odliš layout a map symbols. Smoke pokrývá reálný výběr mode a start své varianty.

**Nové a odstraňované** Mode-specific views, odstranění automotive HUD controls tam, kde nemají význam. **Závislosti** F Nav facade a E routes. **Testy** V63PedestrianMapMatching, NavigationAccuracy, GPX walking/cycling a fyzický heading. **Akceptace** pěší solid line, žádná falsa cross-street odchylka u definovaných replay, cyklistické routing capability popsané pravdivě. **Checkpoint G/rollback** použít starý mode View s nezměněnými prahy, pokud regressions. **Riziko** rozladění reroute a rotace.

## H — Public Transport

**Cíl a ID** TRANSIT-001, TRANSIT-002, TRANSIT-003, PROVIDER-001, UI-004.

1. Pod `Routing/TransitousHTTP.swift`, `TransitousService.request`, `TransitousRoutingProvider.options` uplatni společný per-host budget, Retry-After a coalescing. Zachovej skutečný endpoint, attribution a metadata cache, stav freshness ukazuje timestamp.
2. `TransitNavigationTracker.evaluate`: plánovaný cursor může běžet s časem, accepted cursor se mění jen evidence/explicitní akcí. `NavigationSession` řídí refresh aktivního trip per service identity; cancel při End, background a změně service, čerstvý response nepotvrdí fyzický nástup.
3. `TransitExperience` zahrne plán a stop detail board; `TransitGuidanceView` zobrazí zmeškáno/jiné nástupiště, odchod, přestup a next step. `TransitJourneyTimeline`, `TransitTripDetailsView` a fixtures reuse.
4. Živý position adapter je následný, pouze po kvalifikaci zdroje a identity. Metro funguje s deklarovaným odhadem. Systémové Live Activities a standalone background notification nepřidávat v rámci redesignu bez schváleného product scope.

**Nové a odstraňované** request coordinator a evidence-based tracker; odstranit časový autopromote potvrzené trasy. **Závislosti** A/B/E a F state snapshots. **Testy** V7TransitFoundation, V7LayerJourney, scheduled/predicted/stale a 429, zmeškaný spoj, skip, cancelled, cross-timezone a 0 results. **Akceptace** důvěryhodné odjezdy a explicitní unknown, čerstvý spoj v aktivním foreground, žádné simulované vehicles v Release. **Checkpoint H/rollback** vypnutí bounded refresh a UI návrat na plánované zobrazení s explicitním stavem. **Riziko** rate budget, wrong trip match a změna stavu bez potvrzení.

## I — Knihovna, Settings a sekundární obrazovky

**Cíl a ID** DATA-001, DATA-002, UI-001, UI-002, SEC-002.

1. Nová `LibraryExperience` využije `SavedPlacesSheet`, `RouteLibraryView`, `TransitFavoritesView` a `LocalLibrary` bez úpravy storage contract. Samostatný Home/Work, kolekce, zálohování, routes/history.
2. `SettingsExperience` nahradí monolit `SettingsView` rozdělením Appearance and Units, Navigation, Data & Privacy, Advanced. Odkaz na jednu mapovou destination. `ParkedCarView`, `TripSummaryView` a recovery mají vlastní vstup a jedno Back.
3. Data a privacy: `LibraryImportExport.previewImport/commitImport` zachová fail-safe, změř import. Pokud times překračují gate, odděl čistou preview validaci od atomického commitu. Transparentní rozsah exportu, diagnostika redigovaná.

**Nové a odstraňované** Library a Settings entry points, redundantní historie/controls a settings vrstvy až po migraci. **Závislosti** A/B/C a H pro transit favorites. **Testy** persistence safety, saved-place round-trip, Future schema write protection, archive cancel a localization parity. **Akceptace** upgrade i rollback zachovají ID, verze klíčů, pořadí a vlastnictví kolekcí. **Checkpoint I/rollback** použít starou knihovnu nad stejnými zdroji, rollback dat pouze bezpečnou zálohou po kontrole. **Riziko** migrace stop favorites a duplicate import.

## J — Performance & Quality Assurance

**Cíl a ID** PERF-001, TEST-001, UI-003, DIST-001, SEC-002, LOC-001.

1. Změř `NavigationScreen.redraw`, `RouteOverlayManager.update/reconcilePaths`, `MapCanvas.updateUIView`, `MapCameraCoordinator`, `SearchEngine` a import baseline v Release. Doplň os_signpost pouze do následné implementace. Začni cold/warm, recenter, high density POI, 3h journey a background/return.
2. Ověř route overlay identity, minimal invalidation a cancel/timeout. Limity stanovit podle baseline na iPhone 14; volba nav p95 a CPU/RAM metrik je podmínka benchmarku, ne naměřené číslo. CPU a RAM se nesmějí zhoršit mimo reprodukční toleranci proti referenci.
3. Zopakuj všech 16 journeys, CS/EN, Dynamic Type až AX5, VoiceOver, Reduce Motion/Transparency, Voice Control, portrait/landscape, 44 pt hit a 1-ruka. U textů ověř konfliktní duplicity a konzistenci terminologie mezi režimy. Do QA přidej screenshot, datum, SHA, runtime a device.
4. Spusť unit, UI, Release smoke, permission matrix, iPhone 14 nativní/SideStore/LiveContainer, GPS degraded, audio disconnect, lock a recovery. Report flake a skip odděleně podle prvního selhání a retry. Přímý live test provideru malý, neautomatizovaný, v rámci oprávnění.

**Nové a odstraňované** testovací scenarios, instruments session a regression evidence; produkční logy minimalizovat po výkonnostním měření. **Závislosti** všechny proudy A–I a macOS/iPhone. **Akceptace** žádná chyba v kritické matici, jasný přehled neověřených kombinací, přístupnost pro hlavní toky. **Checkpoint J/rollback** jednotlivá optimalizace reverzibilní při nezměněných datech, porovnat speed/quality s C/F baseline. **Riziko** nereprezentativní simulator a market data.

## K — Release & IPA

**Cíl a ID** BUILD-001, DIST-001, DOC-001 a otevřená P1 release blockers.

1. V `project.yml` zvyš build monotónně na schválené implementaci. `scripts/build-ipa.sh` a `validate-ipa.py`: runtime Debug fixture reachability, architektura, plists, minimální iOS, licence, audio a entitlement whitelist.
2. `.github/workflows/fast-ipa.yml` se spouští automaticky dle repo pravidla. `.github/workflows/full-verification.yml` spouštěj jen v rámci povolené implementační release kontroly. Verify test report, exact SHA, config, toolchain, first failure/retry a disjoint live check. Fast manifest testy NOT RUN, Full Verified až po quality gate.
3. `docs/PROJECT_STATUS.md`, `CHANGELOG.md` a `HANDOVER.md` jasně uveď vedle SHA simulator a fyzické zařízení, datum, mode, zamknutí, nepokryté regiony, nezměřenou distribuci. Dodat přímý odkaz na výsledný SideStore IPA.
4. Při regresi použij poslední **kvalifikovaný** build a nejbližší checkpoint s kompatibilními daty; vyřeš selhávající test nebo diagnostický krok před retry.

**Nové a odstraňované** žádné nové entitlement bez nezávislé potřeby, release evidence a stručný dokumentační index. **Testy** Release Smoke, arm64/package validation, CI Full, fyzický iPhone acceptance. **Akceptace** doložený podpis instalace a release status, exact SHA, přímá IPA, release notes, žádná vymyšlená evidence. **Checkpoint K/rollback** zachovat hash a poslední schválený artefakt, wire-up rychle revertovat v kompatibilním storage modelu. **Riziko** nesrovnatelný SHA, certifikát a App Store/SideStore/host environment.
