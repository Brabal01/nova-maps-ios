# Nova Maps — Aurora UI

## Master prompt pro Antigravity Orchestrator

Převezmi [Nova Maps iOS](https://github.com/Brabal01/nova-maps-ios) jako seniorní iOS architekt a produktový designér. Dodej postupnou rekonstrukci celé existující aplikace podle tohoto zadání. Pracuj po milnících 0–12 v jedné implementační kampani. Po každém ověřitelném kroku pokračuj dalším, pokud jeho závislosti prošly. U skutečně blokované funkce zapiš přesně chybějící oprávnění, poskytovatele, rozhodnutí či hardware a pokračuj ve všech nezávislých částech. Závěrečný kandidát má být instalovatelná SideStore IPA s dohledatelným SHA, výsledky testů a návodem k ověření na iPhonu 14.

**První funkční priority v tomto pořadí**

1. Stabilizuj spodní lištu mapy a navigace. Plynulé tažení a klid po puštění v libovolné výšce jsou podmínky vydání.
2. Vrať pěší trase plnou modrou čáru a běžnou směrovou navigační šipku. Použij stejné pravidlo pro aktivní pěší přesuny MHD. Zachovej vizuální kompozici reference 09.
3. Rozšiř reálné předání cíle do Waze. Pro Waze data postupuj podle rozhodnutí v tomto dokumentu. Současně dodej pravdivé, praktické dopravní a radarové funkce dostupné v Nova Maps.
4. Dokonči Aurora UI napříč katalogem. Světlé předlohy jsou hlavní měřítko. Tmavá adaptace pokrývá stejný produkt. Hledání a MHD patří mezi hlavní uživatelské cesty a mají vlastní měřitelnou akceptaci.

Pravidla z `AGENTS.md` a prokazatelné kontrakty navigace, persistence, poskytovatelů a distribuce platí ve všech milnících. Tento prompt určuje aktuální vizuální a interakční směr. Pokud existující UI překáží, nahraď celý prezentační modul na jednom kontrolovaném rozhraní. Přepiš doménovou část pouze s důkazem vady, měřitelným přínosem a regresním krytím. Zachovej podklady uživatele a existující změny v jeho pracovních kopiích.

## A. Audit výchozího projektu

### Ověřená výchozí revize

Ke dni 6. prosince 2026 odpovídají lokální HEAD a vzdálený HEAD větve `feature/v7-radar-engine-public-transport` commitu `7bf6c4b6b91478430727ec39de1f01d7e9c7faa2`. `project.yml` nastavuje verzi `3.0.0 (52)` a iOS 18. Je zde jeden aplikační target pro iPhone, unit a UI test target a konfigurace Debug, SideStore a Full. `7c17871` zavedl přestavbu dle deseti referencí, horní kotvu panelu ve světlém hledání a screenshot testy. `7bf6c4b` upravil typ podtitulu vrstvy v `FloatingLayersPanel` po pádu předchozího arm64 buildu. Chyba `waitUntil` a izolace `@MainActor` z Full Verification buildu 51 už má opravu ve zdroji buildu 52. Při zahájení znovu zjisti stav skutečné vzdálené větve, pracovní kopie, posledního úspěšného sestavení a každého běhu pro přesné SHA. [Výchozí commit](https://github.com/Brabal01/nova-maps-ios/commit/7bf6c4b6b91478430727ec39de1f01d7e9c7faa2) · [Přestavba buildu 52](https://github.com/Brabal01/nova-maps-ios/commit/7c1787174f253c0cca2cdd6c5b321e4206b1dde2)

Fast IPA pro `7bf6c4b` byla úspěšná. Běh `47707225511`, artefakt `16011826577`, `NovaMaps-SideStore-Fast`, štítek **UNVERIFIED — DEVICE TEST BUILD**, automatické testy **NOT RUN** v tomto workflow. V odděleném běhu Full Verification `47707226228` pro stejné SHA byly při poslední kontrole kroky Debug unit/UI testů a Release smoke označené jako úspěšné. Běh ještě exportoval screenshoty a čekal na finální quality gate. Při převzetí aktualizuj přesný stav podle GitHub Actions a skutečného artefaktu. Fyzický iPhone nebyl součástí tohoto auditu. [Fast IPA ke stažení](https://github.com/Brabal01/nova-maps-ios/actions/runs/47707225511/artifacts/16011826577) · [Full Verification](https://github.com/Brabal01/nova-maps-ios/actions/runs/47707226228) · [Historický Full Verification buildu 51](https://github.com/Brabal01/nova-maps-ios/actions/runs/47688829370)

Otevři `AGENTS.md`, `README.md`, `ARCHITECTURE.md`, `HANDOVER.md`, `BUILD.md`, `TESTING.md`, `ROADMAP.md`, `CHANGELOG.md` a aktuální `docs/PROJECT_STATUS.md`. Kořenový `PROGRESS.md` v auditované revizi chybí. Historické předání je v `docs/audit/NOVA_MAPS_OPENCODE_PROGRESS.md`. Starší zápis převážně popisuje dřívější V7. Při rozporu uveď zdrojové soubory a přesné SHA. Pro V7 přečti `docs/V7_RADAR_ENGINE_PUBLIC_TRANSPORT.md`, `docs/RADAR_ENGINE_3_0.md`, `docs/PUBLIC_TRANSPORT_ARCHITECTURE.md`, `docs/V7_REGRESSION_RESOLUTION_REPORT.md`, `docs/V7_LICENSE_AND_TRANSIT_ELIGIBILITY.md`, `docs/V7_PUBLIC_TRANSPORT_READINESS.md`, `docs/design/NOVA_MAPS_DESIGN_SYSTEM.md` a `docs/design/V7_VISUAL_QA_REPORT.md`. Před úpravou jednotlivých oblastí pročti i `docs/DESIGN_SYSTEM.md`, `docs/UI_NAVIGATION_FLOW.md`, `docs/V3_2_VISUAL_DIRECTION.md`, `docs/ROUTING_ARCHITECTURE.md`, `docs/GLOBAL_ARCHITECTURE_POLICY.md`, `docs/DATA_LICENSING.md`, `docs/PEDESTRIAN_MAP_MATCHING.md` a `docs/V6_9_BACKGROUND_NAVIGATION_BATTERY_STABILITY.md`.

### Zjištění ve zdroji a rozhodnutí o rozsahu

| Oblast | Zjištěný stav | Rozhodnutí pro Aurora |
|---|---|---|
| Vizuální identita | `Sources/Design/DesignSystem.swift` má `NovaPalette`, styly materiálů, barvy a interakce. `NovaBrandChrome.swift` má čtyřcípou značku, závoj, sadu režimů, mapové ikony a záložky. `Sources/Presentation/DesignSystem/SharedComponents.swift` tvoří další prezentační vstup. | Zachovej čitelnou geometrii aktuální přestavby. Sjednoť zdroj tokenů, význam tlačítek, použití materiálů a kontrolu kontrastu. Nahraď barvy natvrdo. |
| Hlavní obrazovka | `ExplorerView.swift` koordinuje kameru, mapové vrstvy, hledání, směrování, dock, modály a návraty. Obsahuje horní světlý a spodní tmavý způsob zobrazení výsledků. `ExplorerPresentation.swift` a `SheetCoordinator.swift` už část kontextu oddělují. | Ponech jednu řídicí strukturu a rozděl vykreslování na menší obrazovky. Sjednoť chování obou kotev. Rozdílná kompozice podle motivu je záměr. |
| Panel | `InteractivePanel.swift:31–48` umí uložit mezivýšku. Řádky 76–84 a 114–162 spoléhají na dvě `GestureState`, offset scrollu převedený na Bool, souběžné gesto a přepočet začátku při puštění. `ExplorerView.swift` má dva vstupy a v `resize` nastavuje `freePanelPosition = nil`. `NavigationScreen.swift` má vlastní reset `freeDrawerPosition`. | Oprava skutečného chování vyžaduje reprodukci a jeden zdroj vlastnictví gesta i klidové polohy. Riziko dvojitého posunu, resetu a skoku je hypotéza ze statické kontroly. Závažnost potvrď na zařízení nebo simulátoru s videozáznamem a testem. |
| Pěší navigace | `RouteOverlayManager.swift:563` používá pro `.walking` dash `[1, 13]`. `NavigationMapPinView.configure(walking:)` v `NavigationMap.swift:334` používá figuru chodce a `rotate` u chůze vynucuje identitu. `V63NavigationAndRenderingTests.swift:26` má název o souvislé trase, ale aserce potvrzuje tečky. | Jde o potvrzený nesoulad s aktuálním zadáním. Změň renderer, pozici a test. Ověř i pěší etapy v MHD, zoom, přepočet a návrat z náhledu. |
| MapKit a kamera | `MapCanvas.swift`, `MapEngine.swift`, `MapCameraCoordinator.swift`, `NavigationMap.swift` a `NavigationGestureOwnership.swift` už mají rozhraní pro mapu, programové příkazy a ruční kameru. `RouteOverlayManager.swift` má nativní renderer a oddělené sady overlayů. | Ponech stabilní instanci v rámci každého vlastněného mapového kontextu. Předvídatelný přechod explorer → guidance může měnit hostitele. Překreslení panelu ani příchod GPS nesmí vytvořit další mapu. Zachovej ruční vlastnictví a selektivní změny overlayů. |
| Hledání | `SearchEngine.swift`, `SearchSubmission.swift`, `PlaceSearchProvider.swift`, `OpenDataPlaceProvider.swift`, `LocalSearchQuery.swift`, `SearchCameraController.swift` a `PlaceSelectionCoordinator.swift` řeší samostatný draft, generace, hybrid Apple/Photon, lokální položky a kameru. `PlaceDetailView.swift` má Look Around i odkaz do Waze. | Hlášenou slabou relevanci a zadrhávání diagnostikuj na konkrétních dotazech. Prověř řazení, průchod jedním tapem, klávesnici, záměnu pozdě dodané odpovědi a konflikty poskytovatelů. Google zůstává deaktivovaný bez schválené cesty. |
| Routing | `RoutePlanningSession.swift`, `RoutePlanningEngine.swift`, `RouteFlow.swift`, `CompositeRoutingProvider.swift` a provider adaptéry podporují více režimů, mezicíle a výpočet alternativ. | Zachovej validaci geometrie a jednu smlouvu pro trasu a manévry. Čas a alternativy vyhodnocuj podle módu a skutečných možností poskytovatele. |
| Automobilová navigace | `NavigationSession.swift`, `NavigationProgress.swift`, `RouteGeometryIndex.swift`, `NavigationMotion.swift`, `NavigationVoice.swift` i `ManeuverPreview.swift` pokrývají navigaci a obnovu. `LaneGuidanceStripView.swift`, `RoundaboutIconView.swift`, `HighwaySignboardView.swift` a `MotorwayAssistantView.swift` jsou existující prvky s podmíněným pokrytím. | Zachovej funkční engine, řízení jízdních pruhů a přepočet. Přepracuj hustotu HUD a sjednoť hierarchii aktuálního kroku, kroku „Poté“, upozornění a navigačního náhledu. |
| Dopravní data | `TrafficRenderingEngine.swift`, `GlobalTrafficProviders.swift`, `DrivingRoutePaint.swift`, `RoadAlert.swift` a `RadarLayerStore.swift` mají doménové hranice pro nezávislá data, atribuci a expiraci. Apple mapová doprava může být pouze vizuální. | Zachovej existující schválené zdroje, implementuj Waze předání a otestuj autorizovanou větev při splnění podmínek níže. Přesná data pro radarovou mapu, pokrytí i audio testuj odděleně. |
| Veřejná doprava | `TransitousRoutingProvider.swift`, `TransitousService.swift` a `TransitousHTTP.swift` pro plán, zastávky, odjezdy a trip detaily. Existují `TransitScheduleEditor.swift`, `TransitConnectionRow.swift`, `TransitJourneyTimeline.swift`, `TransitMapViews.swift`, `TransitTripDetailsView.swift`, `TransitNavigationView.swift` a `TransitNavigationTracker.swift`. | Dokonči čitelnost, porovnání, stavovou navigaci a absenci dat. Přístup k živým polohám vozidel, detail metra a systémová upozornění se posuzují po schopnostech a regionech. |
| Knihovna a nastavení | `LibraryExperience.swift`, `SavedPlacesView.swift`, `RouteLibraryView.swift`, `MapSettings.swift`, `SettingsView.swift` a `NavigationSettingsView.swift` pokrývají podstatnou část. `PersistenceGuard.swift`, `LocalLibrary.swift` a `LibraryImportExport.swift` nesou bezpečné ukládání a obnovu. | Sjednoť navigační shell, řádky nastavení a dostupná data. Pro vlastní kolekce a nové předvolby vyžádej minimální aditivní migraci. Proveď update z předchozí verze bez přepisu uživatelských dat. |
| Systém a vydání | `project.yml` deklaruje app a test targety. Existuje lokální navigační lifecycle. Auditovaná konfigurace nemá widget extension ani navigační CarPlay target. Fast již ignoruje `docs/**`, Markdown a `LICENSE`. Full je ruční. | Odděl systémové integrace od hlavního UI a SideStore cesty. Použij stávající CI, pokračuj stejným schématem a označ skutečný stav ověření. |

Ověřené závěry výše vznikly z lokálního kódu a čtení vzdálených metadat a veřejných zdrojů. Interakční příčiny panelu, subjektivní kvalita hledání, reálné regionální pokrytí, výkon, podpis a chování fyzického iPhonu vyžadují reprodukci v milnících. Stav obrazovek v katalogu je zdrojová inventura a není potvrzením úspěšného testu.

## B. Katalog a proveditelnost 80 obrazovek

Každá položka je dohledatelná kotva akceptace a jeden řádek závěrečného checklistu. Výchozí štítky pro build 52: **I** = implementováno ve zdroji, **Č** = částečně, **N** = neimplementováno nebo samostatná plocha nenalezena, **B** = blokováno pro aktuální konfiguraci, data nebo rozhodnutí projektu. **A** = proveditelné v hlavní IPA, **D** = podle skutečných dat, **S** = vyžaduje samostatnou systémovou/distribuční cestu, **V11** = odloženo projektovým pravidlem. U každé položky zaznamenej navíc a nezávisle stav **Otestováno** (test a výsledek) a **Připraveno pro fyzický test** (build a scénář). Třetí pole v řádcích funguje jako individuální akceptační scénář. Výchozí runtime status pro všechny řádky je **v tomto auditu neověřeno**. Před finálním vydáním vyplň u každé položky přesný stav. B položka dostává akceptační důkaz blokace a fallback, funkčně ji můžeš odškrtnout až po splnění všech podmínek.

### A — Automobilová navigace

| Hotovo | Obrazovka a baseline | Akceptace, existující vstup a proveditelnost | Otestováno | Připraveno pro fyzický test |
|---|---|---|---|---|
| ☐ | 01 Aktivní automobilová navigace **I** | **A** `NavigationScreen` a `NavigationSession`. R03/R08, plná trasa, stabilní směrová šipka, aktualizace ETA, ztlumení a návrat kamery během jízdy. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 02 Kruhový objezd **I** | **D** `RoundaboutResolver`, `RoundaboutIconView`. První/čtvrtý výjezd, opačný směr objezdu, zobrazené číslo pouze při autentickém údaji, geometrie jízdy odpovídá trase. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 03 Dálnice a směrové cedule **Č** | **D** `HighwaySignboardView`, `MotorwayAssistantView`. Cedule, číslo výjezdu a ref z typovaných zdrojů. Bez dat kompaktní standardní HUD. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 04 Jízdní pruhy včetně jízdy rovně **Č** | **D** `LaneGuidanceStripView`, `ManeuverLaneResolver`. Doporučený správný pruh, Valhalla native, neshoda skrytá. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 05 Radar, semafor a přejezd **Č** | **D** `RoadIntelligenceViews`, `RadarMapViews`. Samostatná oprávnění, radar na mapě i bez cíle, směr a čekající zvukové upozornění. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 06 Kolony a rychlejší trasa **Č** | **D** `TrafficRenderingEngine`, `NavigationSession`. Doložený zdroj zdržení, validní rychlejší nabídka a zachovaná přijatá trasa. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 07 Mezicíle během navigace **I** | **A** `NavigationStopEditor`, `NavigationInsertionPlanner`, `ActiveItinerarySchedule`. Přidat, přesunout, přeskočit, zrušit a bezpečně potvrdit. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 08 Free Drive **I** | **D** `NavigationSession`, `NavigationScreen`. Foreground bez cíle, relevantní rychlost, radar a bezpečný lifecycle. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 09 Příjezd a parkování **Č** | **D** `TripSummaryView`, `ParkingAssistant`. Parkování jen s pokrytím a skutečný dojezd bez falešné události. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 10 Náhled manévrů **I** | **A** `ManeuverPreview`, `ManeuverSwipe`, `NavigationMap`. Swipe, ruční kamera po gestu, explicitní návrat a chytrý návrat po změně aktivní etapy. | Nedoloženo pro toto ID | Čeká na kandidáta |

### B — MHD, vlaky a metro

| Hotovo | Obrazovka a baseline | Akceptace, existující vstup a proveditelnost | Otestováno | Připraveno pro fyzický test |
|---|---|---|---|---|
| ☐ | 11 Vyhledávání spojení a alternativy **I** | **D** `RoutePlannerPanel`, `TransitScheduleEditor`, `TransitConnectionRow`. Čas odjezdu/příjezdu, různá spojení na stejné geometrii, čitelná porovnání. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 12 Detail celé cesty **I** | **D** `TransitJourneyTimeline`, `TransitTripDetailsView`. Reálný průběh, směry, časy, zastávky, zdroj, pěší kroky a rezervy. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 13 Pěšky na zastávku **Č** | **D** `TransitNavigationView`, `TransitNavigationTracker`. Aktivní pěší etapa se souvislou čarou a šipkou, předání k nástupu. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 14 Zastávka a odjezdy **I** | **D** `TransitMapViews`, `TransitousService`. Board s live/plánem, zpoždění podle dat, nástupiště, filtr a uložit zastávku. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 15 Živé polohy vozidel **B** | **D** `TransitousService` a `TransitousHTTP` jsou vstupy pro schopnost. Vyžádej vhodný autorizovaný regionální `VehiclePositions` zdroj, freshness a test. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 16 Detail vozidla a jeho trasy **Č** | **D** `TransitTripDetailsView` má detail tripu. Konkrétní vozidlo a tracking až s důvěryhodnou identitou z feedu. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 17 Aktivní jízda MHD **Č** | **D** `TransitNavigationView`, `TransitNavigationTracker`. R04 a světlá varianta, stav jízdy, platná zastávka, ovladatelnost bez přesné GPS. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 18 Přestupy, výluky a alternativy **Č** | **D** `TransitousRoutingProvider`, `TransitJourneyTimeline`, `RoutePlanningSession`. Změna spojení, zrušení, skutečné zpoždění a stávající cesta při výpadku. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 19 Metro, nástupiště a východy **Č** | **D** `TransitTripDetailsView`, `TransitNavigationTracker`. Underground bez live fixu, správné nástupiště/východ pouze při věrohodných datech, ruční potvrzení. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 20 Výstup a dokončení **Č** | **A+D** `TransitNavigationTracker`, `TransitNavigationView`. Výzva jednou, spolehlivá aktualizace a zrušení, systémové povolení posoudit zvlášť. | Nedoloženo pro toto ID | Čeká na kandidáta |

### C — Pěší a cyklistická navigace

| Hotovo | Obrazovka a baseline | Akceptace, existující vstup a proveditelnost | Otestováno | Připraveno pro fyzický test |
|---|---|---|---|---|
| ☐ | 21 Plán pěší trasy **I** | **A+D** `RouteFlow`, `RoutePlannerPanel`. Validovaná trasa s časem, alternativou při podpoře a přepnutím módu. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 22 Aktivní pěší navigace **Č** | **A** `NavigationScreen`, `NavigationMap`, `RouteOverlayManager`. Souvislá modrá čára, živá navigační šipka, žádné pruhy či auto limit. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 23 Kompas a směrový kužel **Č** | **A** `UserLocationIndicator`, `NavigationMotion`. Ruční orientace a follow, přes 360°, postávání, starý heading, jedno odečtení mapy. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 24 Pěší zóny a parky **Č** | **A+D** `RouteGeometryIndex`, `NavigationProgress`. Opačný chodník a klikatá stezka bez falešných přepočtů, skutečná odchylka přepočítá. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 25 Bezbariérové alternativy a schody **N** | **D** `ValhallaRoutingProvider`, `RoutePlanningEngine`. Jen doložená metadata, odliš známé schody, neznámo a ověřené bezbariérové vedení. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 26 Konkrétní vstup do budovy **N** | **D** `PlaceDetailView`, `WaypointPlaceService`. Skutečný vchod a napojení do sítě při pokrytí, jinak obecný cíl s vysvětlením. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 27 Plán cyklistické trasy **I** | **A+D** `CompositeRoutingProvider`, `RouteFlow`. Oprávněný routing a konzistentní nastavení. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 28 Aktivní cyklistická navigace **I** | **A+D** `GuidanceModeViews`, `NavigationScreen`. Vlastní účelné údaje, recenter, reroute a režimové ikony. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 29 Výškový profil, převýšení a povrch **N** | **D** `ValhallaRoutingProvider`, `ItineraryModels`. Doložená zdrojová data po úsecích s rozlišením chybějících. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 30 Přístup nebo příjezd do cíle **Č** | **A+D** `TripSummaryView`, `NavigationSession`. Módový text a ikona, čistý návrat na mapu, reference cíle zachována. | Nedoloženo pro toto ID | Čeká na kandidáta |

### D — Vyhledávání a detaily míst

| Hotovo | Obrazovka a baseline | Akceptace, existující vstup a proveditelnost | Otestováno | Připraveno pro fyzický test |
|---|---|---|---|---|
| ☐ | 31 Výchozí hledání **I** | **A** `ExplorerView`, `SearchContents`. R10/R05, klávesnice, historie, editace a zrušení. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 32 Našeptávání adres a míst **I** | **A+D** `SearchEngine`, `PlaceSearchProvider`. Cancel, rychlé psaní, lokální položky, diakritika a provider výpadek. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 33 Výsledky v seznamu a mapě **I** | **A+D** `SearchMapMarkers`, `SearchContents`. Jeden batch, synchronní selekce, mapa i count odpovídá seznamu. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 34 Kategorie POI **I** | **A+D** `SearchIntent`, `SearchSubmission`. Tap = jeden commit, délka seznamu odpovídá skutečným datům. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 35 Detail restaurace/podniku **I** | **A+D** `PlaceDetailView`. Jeden tap, R06, fotky a hodiny podle přístupu, navigace a uložení. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 36 Detail adresy, památky či veřejného místa **I** | **A+D** `PlaceSelectionCoordinator`, `PlaceDetailView`. Úplné adresy, sdílení/kopie, vrácení fokusu do seznamu. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 37 Fotografie, recenze a hodiny **Č** | **D** `PlaceEnrichmentService`, `VerifiedPlaceHoursStore`. Photo provenance, platné hodiny a rating/recenze pouze po ověření práv. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 38 Hledání podél trasy **I** | **A+D** `AlongRouteSearch`, `NavigationPlaceActionSheet`. Nikdy neztratí aktivní guidance a marker koridoru. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 39 Hledat v oblasti a filtrovat **Č** | **A+D** `SearchViewport`, `SearchCameraController`. Explicitní commit, žádné nevyžádané fitnutí po pan, použitelné filtry. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 40 Apple Look Around **I** | **D** `PlaceDetailView`. Look Around ve skutečném pokrytí, loading/cancel a klidný stav bez scény. | Nedoloženo pro toto ID | Čeká na kandidáta |

### E — Nastavení a personalizace

| Hotovo | Obrazovka a baseline | Akceptace, existující vstup a proveditelnost | Otestováno | Připraveno pro fyzický test |
|---|---|---|---|---|
| ☐ | 41 Hlavní nastavení **I** | **A** `SettingsView`. R07, jasné skupiny, společný shell a dostupný návrat. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 42 Vzhled aplikace a motivy **I** | **A** `MapSettings`, `NovaMapsApp`. Světlý/tmavý/systémový, přechod bez resetu výběru. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 43 Vzhled mapy a vrstvy **I** | **A+D** `MapControls`, `MapCanvas`. Standard, satelit, hybrid, 2D/3D, zachovaná atribuce a mapa. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 44 Poskytovatelé dat **I** | **D** `SettingsView`, `MapSettings`. Funkční předvolby, pokrytí, zdroj a vysvětlení fallbacku. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 45 Nastavení auta **I** | **A+D** `NavigationSettingsView`, `NavigationSettings`. Skutečné placené úseky, trajekty, rychlá trasa a zoom podle provideru. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 46 Nastavení chůze a kola **Č** | **A+D** `NavigationSettings`, `SettingsView`. Funkční orientace a režimová doporučení, schopnosti podle route provideru. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 47 Nastavení veřejné dopravy **Č** | **A+D** `TransitRoutePreferencesView`, `TransitousService`. Aktivní filtry, časové volby, oblíbené a chování při zpoždění. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 48 Hlasová navigace a zvuky **I** | **A** `NavigationVoice`, `NavigationSettingsView`. Jazyk/hlas, mix, přerušení a ruční mute s okamžitým efektem. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 49 Radary, limity a varování **I** | **A+D** `RadarLayerStore`, `NavigationRoadIntelligence`. Vrstvy a varování nezávisle, diagnostika a regionální limity. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 50 Soukromí, oprávnění, záloha a info **Č** | **A** `SettingsView`, `PersistenceGuard`. Oprávnění, import/export, skutečné verze, atribuce, privacy a redigovaná diagnostika. | Nedoloženo pro toto ID | Čeká na kandidáta |

### F — Uložená místa, historie a kolekce

| Hotovo | Obrazovka a baseline | Akceptace, existující vstup a proveditelnost | Otestováno | Připraveno pro fyzický test |
|---|---|---|---|---|
| ☐ | 51 Hlavní uložená místa **I** | **A** `LibraryExperience`, `SavedPlacesView`. Přístup z Home a Nastavení, seznam/empty stav a návrat. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 52 Domov a práce **Č** | **A** `LocalLibrary`, `NovaHomeSheetContent`. Nastavit/upravit/odebrat, při běžné aktualizaci zachovat. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 53 Oblíbené položky **I** | **A** `LocalLibrary`, `SavedPlacesView`. Jednotná ikona a aktualizace se stejnou identitou ve všech plochách. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 54 Vlastní kolekce míst **N** | **A** `LocalLibrary` + existující safe persistence. Aditivní schéma, jedny položky s vazbami do více kolekcí, ověřený export. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 55 Detail kolekce s mapou **N** | **A** `LibraryExperience`, `MapCanvas`. Mapa a řádky ze stejného ID kolekce, editace a návrat. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 56 Přidání a úprava místa **I** | **A** `SavedPlacesView`, `PlaceDetailView`. Pojmenování, uložení, chyba bez ztráty dat. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 57 Historie dotazů a navštívených cílů **I** | **A** `LibraryExperience`, `LocalLibrary`. Každý typ samostatně, explicitní souhlas a operace mazání. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 58 Uložené a plánované trasy **I** | **A+D** `RouteLibrary`, `RouteLibraryView`. Otevřít, změnit a spočítat znovu bez neautorizované kopie provider geometrie. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 59 Import a export **I** | **A** `LibraryImportExport`, `RouteInterchange`. Náhled, validace, sloučit/nahradit a test staršího payloadu. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 60 Záloha a obnova **I** | **A** `PersistenceGuard`, `LocalLibrary`. Ochranný režim, ověření a rollback. Přežije update z reálného buildu. | Nedoloženo pro toto ID | Čeká na kandidáta |

### G — Systémová integrace iOS

| Hotovo | Obrazovka a baseline | Akceptace, existující vstup a proveditelnost | Otestováno | Připraveno pro fyzický test |
|---|---|---|---|---|
| ☐ | 61 Live Activity auto **B** | **S/V11** `project.yml`, `NavigationActivityState`. V11 + ActivityKit lifecycle, widget extension a skutečný podpis. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 62 Live Activity pěší **B** | **S/V11** Stejná systémová cesta. Ověřit prudkou změnu ETA, polohu na pozadí a ukončení. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 63 Live Activity MHD **B** | **S/V11** Ověřit aktualizaci fáze, odjezdu a zpoždění s reálnou distribucí a lifecycle. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 64 Dynamic Island kompaktní **B** | **S/V11** Aktivita se správným layoutem, potvrzení na modelu s Dynamic Island. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 65 Dynamic Island rozšířený **B** | **S/V11** Samostatná kompozice, deep link do guidance, skutečný podporovaný iPhone. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 66 Zamčená obrazovka s navigací **Č** | **S/V11** `NavigationLocationProvider`, `NavigationRecovery`. Otestuj stávající background guidance podle oprávnění. Vizuální Lock Screen surface až jako ActivityKit varianta. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 67 Widgety rychlých cílů **N** | **S** `LocalLibrary`, `project.yml`. Podepsaná extension, minimální sdílení, privacy, App Intent/deep link a ověření běhu. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 68 Widget odjezdů MHD **N** | **S+D** `TransitousService`, oblíbené zastávky. Ověřený refresh, freshness a distribuce, jasný stale fallback. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 69 CarPlay navigace **B** | **S** `project.yml`, `NavigationSession`. Schválený navigační entitlement, veřejná šablona, simulátor a reálné vozidlo. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 70 CarPlay dashboard **B** | **S** Vyřešený 69, odpovídající scéně/edici a platformě. Konkrétní schopnosti ze schváleného profilu. | Nedoloženo pro toto ID | Čeká na kandidáta |

### H — Onboarding a systémové/chybové stavy

| Hotovo | Obrazovka a baseline | Akceptace, existující vstup a proveditelnost | Otestováno | Připraveno pro fyzický test |
|---|---|---|---|---|
| ☐ | 71 Splash screen **Č** | **A** `Resources/Info.plist`, `NovaMapsApp`. Nativní launch, čistá Aurora a plynulé předání mapě. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 72 První spuštění **I** | **A** `NovaMapsApp`, `ExplorerView`. Po čisté instalaci viditelná použitelná mapa i bez polohy. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 73 Onboarding a představení **N** | **A** `NovaMapsApp`, `ExplorerPresentation`. Stručná volitelná pomoc, přeskočení a žádný trvalý blok mapy. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 74 Žádost o polohu **I** | **A** `LocationEngine`, `NavigationLocationProvider`. Not determined, denied, restricted, reduced accuracy, do Settings jen když vhodné. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 75 Načítání mapy a vyhledávání **Č** | **A** `MapCanvas`, `SearchContents`, `DesignSystem`. Stabilní výška skeletonu, obroušený přechod, VoiceOver status. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 76 Offline **Č** | **A** `Connectivity`, `SearchEngine`, mapové a transit části. Reálný offline stav, retry, knihovna dostupná v mezích dávky. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 77 Ztracená nebo nepřesná GPS **I** | **A** `NavigationProgress`, `NavigationScreen`. Jev vysvětlený, bez falešné rychlosti nebo resetu šipky, funkční návrat signálu. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 78 Přepočítávání trasy **I** | **A+D** `NavigationSession`, `NavigationScreen`. Zachovaná trasa, spolehlivý commit, toast/retry jen podle výsledku. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 79 Nedostupný provider nebo trasa **I** | **A+D** `RoutePlanningSession`, `RoutePlannerPanel`. Ověřený fallback, odliš offline/bez dat/bez trasy a klidný návrat. | Nedoloženo pro toto ID | Čeká na kandidáta |
| ☐ | 80 Dokončení cesty a souhrn **I** | **A+D** `TripSummaryView`, `TripSummary`. Konec lifecycle, skutečná délka/čas a snadný návrat. | Nedoloženo pro toto ID | Čeká na kandidáta |

## C. Navržená architektura a hranice přestavby

### Jeden vlastník pro každý druh stavu

| Stav | Vlastník a hranice |
|---|---|
| Aktuální uživatelská plocha a návrat | Rozšiř `ExplorerPresentation` a `SheetCoordinator`. Zaveď typovaný kontext pro mapu, editaci hledání, commit výsledků, místo, plán, vrstvy, knihovnu a nastavení. Návratový snapshot obsahuje selekci, dotaz, pozici/zoom, scroll, výšku a anchor panelu podle potřeby. Aktivní guidance vlastní `NavigationSession`. Jedna dostupná modální cesta v daném kontextu. |
| Panel a scroll | Prezentační hodnota vlastní interpretaci `contextID`, kotvy, limitů, klidové pozice, živého tahu a vlastníka interakce. Stav gesta je lokální. Události aktuálního scrollu, klávesnice a layoutu použij k přepočtu limitů a zachování polohy. Mapa dostává ustálený inset při věcných změnách. |
| Kamera a overlaye | `MapCameraCoordinator` / `NavigationCameraController` vykonají jednorázový příkaz se zdrojem, generací a prioritou. Ruční pan/zoom/rotation drží kameru až do explicitní nebo dle režimu doložené akce návratu. Aktualizuj identifikované overlaye/piny dávkou. Atribuce a překryv se řeší i na malém displeji. |
| Data hledání | `SearchEngine` vlastní draft a generace. Vyhledávací view čte malé odvozené stavy a posílá úmysl. Seznam, počet, markery a filtr vycházejí ze stejné identity potvrzeného batche. Rozpoznání typu dotazu a bezpečné slučování kandidátů lze izolovat jako čisté funkce. |
| Trasování a guidance | Trasa, leg, manévr a zdroj geometrie sdílejí kontrakt validace. `RoutePlanningSession` má návrh a výpočet. `NavigationSession` má přijatou trasu. Edity, rychlejší návrh a reroute se commitují atomicky v generation gate, UI zobrazuje důsledek. Neúspěšná nebo stará odpověď ponechá přijatou trasu i progress. |
| Region, pokrytí a provenience | Znovu použij existující datové typy. Kontrakt rozlišuje vypnuto, dostupné, částečně dostupné, zastaralé a nedostupné. Publikuj zdroj, čas, kvalitu a povolenou atribuci. Předvolba uživatele a reálná schopnost poskytovatele jsou samostatné hodnoty. |
| Persistence a oprávnění | Použij existující guard, export a migrační cestu. UI odečítá typovaný výsledek načtení. Poškozený payload přepne do ochranného režimu a umožní explicitní obnovu. Core Location, řeč, notifikace a případné extension mají vlastní public API a nejmenší potřebné oprávnění. |

Sdílený vzhled ukotvi v `DesignSystem.swift`, `NovaBrandChrome.swift` a stávajícím `SharedComponents.swift`. Odstraň duplicitní implementace postupně po migraci jejich volajících. Komponenty skládej z malých hodnotových viewport/HUD modelů. Mapu a UI aktualizuj na hlavním aktoru. Síť, dekódování, klasifikaci a velké importy dej mimo UI aktor podle existující izolace a hodnotových `Sendable` hranic. Každý callback má životní cyklus a cancellation. Zabraň navázání volně běžícího `Task` na zaniklý výběr, retain cycle koordinátoru nebo duplicitě polohových subscriberů. Throttling, dedup, sampling a redakci měř přes `NovaSignposts.swift` a existující testy. Zachovej kompilaci iOS 18 a stávající Swift režim, případnou migraci Swift režimu proveď v samostatném odůvodněném milníku.

Migrace probíhá po funkčních svislých řezech. Nejprve připoj nové tokeny, panel a owner flow k existujícímu enginu. Potom převeď Home, vyhledávací cestu, náhled, jednotlivé režimy guidance, nastavení, knihovnu a systémové stavy. Starý vstup odstraň až po ověření jeho normální cesty a návratů. Release nenese paralelní duplicitní rozhraní ani Debug fixture. Zachovej instalační identitu, archivaci, oprávnění, detaily persistovaných schémat a importy starších verzí.

Globální data směruj podle skutečné oblasti dotazu, výřezu nebo úseku trasy, ne podle nastaveného jazyka či první souřadnice celé cesty. Podporuj přechod mezi regiony během jedné trasy, bezpečné segmentování přes hranice datových a právních oblastí, změnu pravostranného a levostranného provozu, regionální značky, silniční identifikátory a místní jednotky. Zachovej správný lokální čas, Unicode a přirozené zobrazení RTL. Neznámé pokrytí způsobí srozumitelný stav vrstvy. Dosavadní povolené kombinace Apple, Valhalla, OSRM a Transitous reviduj po režimech. Tvar, manévry, časy a metadata nové trasy drž od stejného zdroje, nezávislé road/traffic overlaye zůstanou zdrojově označené. Mapové nebo POI odpovědi persistuj a sdílej jen v povoleném formátu. Offline režim ukáže skutečně dostupné lokální údaje bez slibu offline map, pokud je poskytovatel nedodává.

Nový poskytovatel má záznam o autorizaci pro verzi a distribuci, druzích požadavků, omezení provozu, coverage, attribution, retention, privacy a dlouhodobé údržbě. U stávajících providerů prověř aktuální podmínky a reálnou aktivaci ve zdroji. Implementace používá jediný omezený client per službu, cache se správnou identitou, TTL a velikostí, cancellation, backoff s omezením a respektováním Retry-After, případně schválenou fallback větev. Reaktivace dříve pozastavené integrace potřebuje objasnění důvodu pozastavení a samostatný důkaz, že odpadl. Koncový uživatel nemusí zadávat klíč ani platit za základní funkce.

## D. Vizuální a interakční specifikace

### Použij všech deset referencí

Otevři PNG v plném rozlišení. Ověř jejich skutečnou dostupnost z nové větve. V auditované kopii jsou podklady přítomné lokálně v `docs/design/references/owner-map-redesign/`. Zpřístupni je implementačnímu prostředí jako přílohy zadání nebo použij cestu ve sdíleném workspace a zachovej jejich původní názvy. Zaznamenej původ a souhlas před případným zveřejněním. Porovnávej jen obsah displeje. Rámeček, Dynamic Island, stavový řádek a domovský indikátor vykresluje systém. Olomouc, časy, rychlosti, počty, POI, fotografie a počasí v předlohách ilustrují layout. V Release patří na jejich místo platný obsah z oprávněného zdroje, lokálního výběru nebo srozumitelný stav bez pokrytí.

| Reference | Kompozice a povinné prvky |
|---|---|
| R01 – Home světlá | Aurora za logem, bílé hledání, velká mapa, pravá dvojice vrstvy/poloha, vodorovné režimy, bílý panel s oblíbenými, nedávnými a akcí oblasti. [Obrázek](../design/references/owner-map-redesign/01-home-map.png) |
| R02 – výběr trasy světlý | Zpět, dvě kapsle start/cíl a změna pořadí, výrazná vybraná trasa, alternativy s časovými kapslemi, reálně dostupné režimy, svislé karty a výrazné `Začít`. [Obrázek](../design/references/owner-map-redesign/02-route-preview.png) |
| R03 – jízda světlá | Modrý panel aktuálního kroku, pruhy a `Poté` podle dat, plná modrá trasa, šipka, rychlostní limit, bílá ETA karta. [Obrázek](../design/references/owner-map-redesign/03-driving-guidance.png) |
| R04 – MHD tmavá | Tyrkysová výzva, linka a odpočet, kontextový pás a detail, barevná trasa se zastávkami, výrazná nástupní zastávka, kompaktní časová osa. [Obrázek](../design/references/owner-map-redesign/04-transit-guidance-dark.png) |
| R05 – hledání tmavé | Syté pole s úzkými kategoriemi, mapa a vybraný pin s popiskem, navy spodní list s filtrem a miniaturami. [Obrázek](../design/references/owner-map-redesign/05-search-results-dark.png) |
| R06 – detail tmavý | Zachované pole a kategorie, fialové zvýraznění výběru, fokus na místě, spodní karta s galerií, adresou, hodinami, navigací, uložením a dostupnými podsekcemi. [Obrázek](../design/references/owner-map-redesign/06-place-detail-dark.png) |
| R07 – nastavení tmavé | Značka, zpět, velký titul, samostatné skupiny a oblou spodní navigaci. Mint pro aktivní ovladače. [Obrázek](../design/references/owner-map-redesign/07-settings-dark.png) |
| R08 – jízda tmavá | Cyanově modrý pokyn, tmavé pruhy, `Poté`, limit a rychlost vpravo, jasný koridor a navy ETA karta. [Obrázek](../design/references/owner-map-redesign/08-driving-guidance-dark.png) |
| R09 – chůze světlá | Stejná hierarchie a pastelová kompozice, velký pěší pokyn a ETA. Na mapě **plná čára a navigační šipka** podle aktuálního zadání. Z pokynu lze použít symbol chůze. Pás jízdních pruhů odpadá. [Obrázek](../design/references/owner-map-redesign/09-walking-guidance-light.png) |
| R10 – hledání světlé | Modré horní pole, vysoké bílé kategoriální dlaždice, oddělené nedávné dotazy a výsledky, mapa viditelná pod panelem, spodní úchyt. [Obrázek](../design/references/owner-map-redesign/10-search-results-light.png) |

Tmavý Home a preview používají rozložení R01 a R02 s inkoustovou paletou R04/R05/R08. Světlé nastavení a detail přebírají hierarchii R06/R07 a povrchy R01/R10. Světlá MHD používá strukturu R04 s bílými kartami a tyrkysovým akcentem. Tmavá chůze dostane stejnou souvislou čáru a šipku. Změnu motivu prováděj se zachovanou polohou, klávesnicí, dotazem, vybraným místem, trasou, stavem navigace a relativní výškou panelu.

### Tokeny a konstrukce Aurora UI

| Role | Světlý | Tmavý a pravidlo |
|---|---|---|
| Pozadí a hlavní povrch | Plátno `#F8F7FC`, čitelná karta `#FFFFFF`, vnitřní plocha `#F0F2FC` | `#0A1327`, hlavní `#14233F`, vnitřní `#192C4A`, omezené tonální okraje |
| Text | `#10132D`, sekundární `#505477` | `#F5F7FF`, sekundární `#B7C7E4`. Ověř kontrast proti reálnému podkladu |
| Akce a trasa | `#009FF5`, `#0055FF`, `#4438FF`, hlubší modrá pod bílým textem | Cyan `#19D5FF` na trase, gradient `#0066E8 → #3733D7` pod bílým textem, samostatná kontrastní obruba |
| Značka, závoj a cíl | Fialová `#A855F7`, růžová `#F9D5FA`, azurová `#C5F6FF`, pin `#FF1680` | Fialová `#8054E5` a cyan v závoji s navy základem. Růžový pin s kontrastní značkou |
| Stavy | Success `#00B86B`, Warning `#FF9500`, Danger `#FF3B30` jako akcenty | Mint `#39F4C4`, teplá oranžová a signální červená. Stav vždy také textem nebo symbolem |
| Navigace a karty | Modrofialové hlavní CTA, bílé panely, malé jemné stíny | Inkoustové panely, ohraničení v odvozeném odstínu, gradient jen v hlavních akcích a při okraji značky |

Vzorky přímo z referenčních PNG použij jako vizuální kotvy. R01 má světlý spodní panel mezi `#FCFCFE` a `#FFFFFF`, pole `#FAF9FE` a horní cyan `#9EE3FD`. R02 má na těle hlavní CTA sled `#0078FD → #0042FD → #4F41FB`. R03 má na modrém banneru `#017AFD → #044BFC → #4739FC` a matný světlý spodní povrch kolem `#FDFBFD`. Tmavá R04 používá akcent kolem `#51FCD2` a tmavý panel kolem `#292F5F`. R08 gradient banneru přechází z `#01C1F8` přes `#015EFC` do `#3E49FC`. V produkci uprav část pod textem podle kontrastního testu. Vzorky popisují vrstvy aplikace a značky, paletu poskytnutého mapového podkladu ponech v mezích jeho veřejného rozhraní.

Změř barevné plochy proti referencím při totožném vzhledu zařízení. Použij vypočtený kontrast minimálně 4,5:1 pro běžný text a 3:1 pro velký text a funkční obrysy. Akcent může sloužit jako dekorace za kontrastním podkladem. Typografie San Francisco podle systémové role. Orientačně značka 21–24 pt semibold, titul panelu 22–26 bold, seznam 16–17 semibold a metadata 13–15 regular, manévr 26–32 bold, vzdálenost 23–31 bold. Časy, rychlost a dojezdy používají tabulkové číslice. Dynamické velikosti používej od textových stylů a `@ScaledMetric` jen pro příslušnou geometrii. Dlouhé názvy ponech na dvou řádcích nebo rozbal po interakci. Číslo manévru, směr a akce musí přežít velké písmo i dlouhý překlad. Prvky VoiceOver mají český i anglický smysluplný název, roli a stav. Zkontroluj pořadí a řízení fokusu při otevření panelu.

Rozestupy vycházejí ze škály 4, 8, 12, 16, 20, 24 a 32 pt. Boční mezera běžně 12–16 pt. Jeden dotykový cíl aspoň 44 × 44 pt. Floating tlačítka kolem 48 pt, hledací pole 50–54 pt, hlavní CTA 52–56 pt. Rohy ploch 26–30 pt, karty 16–20 pt, pill plně zaoblený. Úchyt přibližně 32–36 × 4 pt s vlastním dostatečným hitem. Rytmus ikon a názvů je stabilní. Použij SF Symbols pro akce, vlastní čtyřcípou značku a vlastní druhové značky tam, kde systém nestačí. POI například oranžová jídlo, fialová káva/nákupy podle odlišného piktogramu, zelená park a modrá zastávka. Barva nikdy nenese informaci sama.

Měkký statický závoj vyrob ze dvou až tří gradientů v izolované horní vrstvě. Pohyb mapy a polohy jej neinvaliduje. Při Reduce Transparency použij plné Aurora povrchy. Increase Contrast posílí hrany a sekundární text. Reduce Motion zachová přímý tah, statický závoj a jednoduchý přechod bez přestřelení. Krátká běžná změna kontextu přibližně 180–240 ms, bez vícenásobného animování. Haptiku dej při potvrzení výběru, významné změně nebo výsledku, respektuj nastavení. Drag bez průběžného haptického cvakání. Podporovaný materiál použij selektivně na malé plovoucí prvky s iOS 18 fallbackem. Karty seznamu a hud mají čitelný stabilní podklad.

Sjednoť tokeny tématu, gradienty, typografii, spacing, haptiku, výstrahy, loading, skrytí textu při privacy a status bar. Sdílej základní akci, icon button, přepínač, kartu, toolbar, panel, přístupný segment, notice, empty a skeleton. Nad nimi skládej značku, search, map rail, place card, route card, transport selector, maneuver banner, lane strip, ETA panel, speedometer, transit timeline a setting row. Preferuj evoluci existujících `NovaPalette`, `NovaPrimaryActionStyle`, `NovaIconButton`, `NovaNotice`, `NovaBrandHeader`, `MapRightControlStack` a `TransportModePillRow`. Pojmenování Aurora je brand a rodina komponent. Každý skutečně nový typ potřebuje jeden jasný účel.

### Hlavní mapa a řízení kontextu

1. Horní safe area je nativní. Zleva čtyřcípý znak asi 27 pt a název. Pod ním jedna kapsle **Vyhledat** s lupou. Mikrofon jen s funkčním veřejným vstupem a odpovídajícím oprávněním, jinak je k dispozici systémové diktování klávesnice. Počasí zobraz až z povoleného zdroje s polohou a čerstvostí. Bez dat uvolni slot mapě.
2. Většinu obrazovky má živá mapa, s čitelným podkladem, zoomem, atribucí, piny a vlastní polohou. Ovladače vrstvy, poloha a podmíněný kompas vpravo jsou jeden společný sloupec, respektují dolní panel. Uživatel rozliší polohu, follow a návrat z ručního posunu. 2D/3D dej do vrstev, pokud mode HUD využije stávající funkční zkratku, zachovej jediný zřejmý způsob. Vrstva stylu je společná pro mapu a nastavení. Každá volba skutečně změní mapovou konfiguraci.
3. Na Home nad panelem zobraz `Navigovat`, `MHD`, `Kolo`, `Pěšky`. Na malé šířce nech vodorovný scroll bez kolize s panelem. Oblíbená místa jako vodorovné karty, nedávná jako nízké řádky, akce **Hledat v této oblasti** až při relevantním kontextu a posunu. Obsah, snímky a vzdálenosti mají skutečný původ. Chybějící foto nahraď kategoriální ikonou. Čas cesty zobraz až po skutečném nebo výslovně označeném odhadu.
4. Odliš mapu, editaci dotazu, potvrzené výsledky, detail, start/cíl, náhled, aktivní guidance a modální vrstvy. V Home, výsledcích a při guidance použij kontextový mapový panel. Čtyři hlavní záložky Mapa, Hledat, Uložená místa, Nastavení z R07 dej do skutečného shellu na nemapových kořenech. Do detailu trasy a aktivní guidance nepatří trvalá druhá spodní lišta. Každý návrat obnoví předchozí kontext a mapu.
5. Styly Standardní, Satelitní a Hybrid jen podle existující podpory. Náhled 3D reflektuje skutečné naklonění a podporovaný styl. Doprava, zastávky, kamera/radary a body zájmu mají stav, krátkou legendu a atribuci. Stav po výpadku odliš od vypnuté vrstvy. Směrový kužel a přesnost vážou se na skutečná data polohy. Vybraná značka se slučuje se seznamem a fokusem. Při hustých POI zvaž clustering podle zoomu a omezení počtu viewport markerů s pravidly mapového poskytovatele.
6. Změna motivu, rozměrů a dlouhý český text nesmí zablokovat mapová tlačítka ani zakrýt atribuci. Seznam má konzistentní tap na řádek pro detail, vlastní přístupnou akci pro navigaci a viditelný vybraný stav. Rychlé akce realizuj jedním tapem, citlivé akce s odůvodněným potvrzením. Odstraň ozdobné titulky a duplicity navigace.
7. Praktické mapové novinky připoj k těmto skutečným vstupům. Vrstvy mají detail pokrytí v aktuálním výřezu se zdrojem, stářím a CTA podle reálného stavu. Oblíbená zastávka z Home otevře odjezdy a volitelně plán z aktuální polohy. Kolekce mapových míst se dají prohlížet na mapě podle stabilního identifikátoru. Při navigaci nabídni kontextové hledání paliva, jídla či parkování podél platné trasy s doloženou odbočkou, pokud ji umí provider vypočítat. Při ztrátě dat zůstane funkční základní cesta bez těchto doplňků.

### P0. Přepiš interakci spodní lišty podle této smlouvy

1. Nahrávej baseline v obou kotvách a pod klávesnicí. Do Debug signpostu zapisuj context, stav touch, owner, offset scrollu, výšku před/po, layout reason a počet map updates. Příklad reprodukce: pomalu zvedni Home z minima do 43 %, pusť, odroluj seznam, zkus stáhnout z obsahu a otevři hledání s klávesnicí. Do logu nedávej osobní obsah.
2. Jeden vlastník s fázemi idle, resolving, dragging panel, scrolling, cancelled. Finger-down/rozpoznání zakotví prezentovanou výšku, kotvu, touch origin a context. Dominantní osa řeší vodorovné carousel a swipe manévru v jejich hranicích, úchyt rezervuje pouze svislý drag a klikací řádky si u malého pohybu udrží tap. Gesto mapy funguje v mapě mimo hit region panelu. Souhra se systémovým back-swipe zůstává.
3. Přímý pohyb výšky odpovídá svislé dráze prstu od referenčního okamžiku v rozsahu min/max. U horní kotvy invertuj směr a přemísti affordance. Při několika shodných detentech nebo min = max nedělej záporný či neplatný frame. Klik zbývající obsah při určité výšce deterministicky odkrývá. Předvolby slouží explicitním klávesovým, tlačítkovým a VoiceOver akcím. Výšku po dragu neposouvej podle nejbližší předvolby, predikce rychlosti ani popup stavu. Klidová poloha se rovná poslední skutečně zobrazené výšce ve stejném layoutu. Jediná atomická transakce dokončí drag, vyhodnotí content režim a zveřejní settled inset.
4. Uvnitř seznamu dej za běžného pohybu prioritu scrollu. Při tahu směrem ke sbalení po dosažení začátku seznamu může přebytek převzít panel. Převzetí používá aktuální offset včetně insetů, tolerance bounce a rezervovaného směru. Resetuj referenci translace v okamžiku předání, takže spotřebovaný pohyb se už neaplikuje. Odděl vědomé roztažení z úchytu od scrollu navrchu. Změnu směru po převzetí zpracuj bez souběžného scrollu, s nulovým skokem. U krátkého obsahu je úchyt vždy funkční. Použij jeden SwiftUI koordinátor nebo malý veřejný UIKit recognizer u scroll view, pokud SwiftUI konkrétní trajektorii opakovaně selhává. Zachovej nativní scroll a bounce mimo rezervované gesto.
5. Změna výšky klávesnice, safe area, orientace, textu nebo kotvy omezí rozsah a přepočte stav jedním zdrojem layoutu. Během tahu rebase na právě zobrazenou hranu, případně korektně ukonči gesto, pokud se mezitím změnil kontext. Při návratu ke kontextu obnov výšku, pozici scrollu a volbu. Programový příkaz má identitu a konkrétní důvod. Běžný příchod výsledků mění obsah bez resetu výšky. Zrušení, background, přerušení dotyku a změna stránky ponechají konzistentní poslední commit v příslušném kontextu.
6. V `InteractivePanel.swift` drž aktualizaci výšky lokálně, bez animace každého ticku nebo obnovy `MKMapView`. Změň integraci `ExplorerView.swift`, `ExplorerPresentation.swift`, `MapControls.swift` a `NavigationScreen.swift`. Přepočítej vůli mapových ovladačů levným lokálním layoutem, mapovou kameru znovu fituj jen na oprávněném příkazu. Při spuštění navigation a změně fáze Transit nepřeskakuj mezi více souběžnými ownery.
7. Přidej přístupné `Zvětšit panel`, `Zmenšit panel` nebo adjustable actions s dohodnutými kroky. Aktivní guidance ponechá nejdůležitější pokyn, vozidlo a primární akce čitelné. Dlouhý obsah zpřístupni scrollem. Klávesnice má jediný owner insetu, dotaz i lupa zůstanou dostupné po návratu.
8. Akceptace při stabilní geometrii: uvolnění na 17, 43 a 71 % rozsahu skončí do 2 pt od měřené poslední hrany. Náhodné kombinace po 20 cyklech bez změny kontextu neakumulují odchylku. Re-grab za maximálně jeden render frame naváže na aktuální pozici. Kamera bez identity resetu. Ověř pomalý/rychlý/reverzní drag, bounce, dlouhý i nulový scroll, předání na hraně, multi-touch, pinching mapy, klepnutí do průchozí zóny, horizontální carousely, interaktivní Dismiss keyboard, změnu jazyka/velikosti písma, tmavý režim, rotaci mapy, změnu orientace pokud podporovaná, návrat z pozadí a VoiceOver. Zachyť video i instrumentaci na simulátoru a fyzickém iPhonu 14. Odděl pozorované zadrhnutí od výkonnostního předpokladu.

### Vyhledávání a detail místa

1. Výchozí R10 sestava je horní gradientové pole, pět dostupných kategoriálních dlaždic, karta nedávných dotazů, potvrzené výsledky a stále použitelná mapa dole. Horizontální scroll řádku kategorií při nedostatku místa. Tmavá R05 sestava používá menší kapsle, větší mapu a spodní panel. Jeden search state, dva layouty. V režimu psaní zobraz relevantní lokální položky a návrhy s typem. Po commitu udrž text, zobraz počet ze skutečného batche, výsledky a filtry, zrušení snadno vrátí předchozí kontext.
2. U `SearchEngine` a `SearchSubmission` jasně odliš editaci, výběr suggestion, odeslání textu, kategorii a `Hledat v této oblasti`. Kategorie nebo CTA vyvolá jednu committed akci. Programová změna zobrazovaného textu ani otevření detailu nespustí autocomplete. Same-identity vedlejší provider bez důkazu nových výsledků nezmění výřez. Cancel a monotonní generation pro autocomplete, commit, filtr, detail i návrat. Pozdní odpovědi nesmí přepsat uživatelův poslední záměr. Našeptávání použije odměřený debouncing, vstupní limity podle schopnosti a cache s regionem, providerem a locale.
3. Normalizuj whitespace, hledání s diakritikou i bez včetně uložených dat, jazyk a souřadnice se správnými desetinnými oddělovači. Zachovej původní zobrazení názvu. Při řazení skóruj exaktní adresu a město, typ, shodu názvu, explicitní oblast, rozsah mapy a relevantní vzdálenost. Priorita zadané lokality převáží implicitní polohu. Sloučení preferuje prokazatelnou společnou identitu nebo přiměřeně shodný název, typ, adresu a přiměřenou blízkost. Dvě sousední pobočky, různé vchody nebo zastávky s různými směry musí zůstat různé. Připoj metriku počtu requestů, latence a duplicit bez záznamu dotazu samotného.
4. Výsledky používají identická data v kartě a pinu. Tap okamžitě vybere stabilní ID, skryje klávesnici, otevře kompaktní detail a posune mapu jen podle aktivního vlastníka kamery do čitelné části viewportu. Výběr výsledku bez přesné polohy vyřeší cancellable detail požadavek s viditelným mezistavem a možností návratu. Po návratu zachovej dotaz, filtr, scroll a kameru. Hledání podél trasy používá stávající `AlongRouteSearch.swift`, zdrojový koridor a oddělené výsledky se skutečnou odbočkou jen při výpočtu. Současný přijatý průběh navigace pokračuje.
5. Viditelné řádky mají jméno, typ, adresní doplněk a validní vzdálenost s jasným původem, volitelně thumbnail, stav otevření a rating pouze z povoleného zdroje. Detail R06/R01 má nahoře název a typ, galerie jen pokud existují obrázky s původem, adresa, hodiny, dostupné telefon/web, sdílení/kopírování, `Navigovat`, `Uložit`, Look Around pokud pokrytí. `Recenze` a `Fotky` zobraz jen s daty a dovoleným zobrazením. Řádek může mít okamžitou navigaci s jasně pojmenovanou ikonou. Při nedostupnosti fotek, hodin či rozšíření zůstávají základní údaje čitelné.
6. Zvlášť načítání, žádné výsledky, offline, timeout, 429 a částečný výsledek. Offline lokální základ udrží historii a knihovnu. Retry přidá stejný commit s omezením volání a zachová ruční výřez. Ověř v češtině a angličtině, s diakritikou, souřadnicemi, dotazem bez polohy, po rychlé editaci/mazání, s RTL/Unicode dotazy, po změně oblasti a z aktivní trasy. Historie ukládá potvrzenou akci, řádek návrhu během psaní ji sám nevytváří.
7. Apple dotazy, Photon a OSM zapoj pouze stávající bezpečnou hybridní cestou. Viz doložená attributions, dedup a omezení. Neaktivuj neoficiální Google transport. Oprávněný doplněk smí vzniknout samostatně při schváleném přístupu uživatele a bez povinného klíče pro hlavní aplikaci. [MapKit](https://developer.apple.com/documentation/mapkit) · [Photon a pravidla demo instance](https://github.com/komoot/photon) · [OpenStreetMap attribution](https://www.openstreetmap.org/copyright)

### Náhled trasy a automobilová navigace

1. Pod značku dej tlačítko **Zpět**, dvojici start/cíl s odlišným symbolem a jedním swap control. Mezicíle rozevírej v editoru, swap invaliduje rozpracovaný výpočet a respektuje nastavení. Na mapě veď primární cestu plně sytě modře, alternativy v levanduli s vlastním časem a případným dashed style, pokud je čitelný rozdíl. Tapy na mapové kapsle i karty vybírají stejný ID. Na překryvu se zachová aktivní volba. Trasa s výpočtem, partial a chyba mají odlišný stav. Při nové alternativě zůstaň na zvoleném módu a rozumném výřezu.
2. Spodní panel náhledu dle R02 má titulek, cíl, uložení a vertikální karty s módem, časem, vzdáleností, výběrem a doloženým rozdílem mezi trasami. `Nejrychlejší` odvoď z porovnatelných časů. `Menší zdržení` používej s ověřeným údajem. Jedna hlavní CTA **Začít**, ukáže čekání na potřebnou polohu nebo vysvětlí nabídku přepočtu. Pěší, cyklo, MHD a auto mají vlastní dostupné parametry. Plánování zachová cestu po návratu z detailu, režim změní okamžitě zabarvení a staré async výsledky zneplatní.
3. V aktivním autě pod logo dej modrou gradientovou kartu podobnou R03/R08 se symbolem cca 32–44 pt, dvěma řádky pokynu vlevo a oddělenou vzdáleností vpravo. Pod ní samostatný lane strip s vybraným pruhem a kompaktní řádek **Poté**. Velikost banneru ve standardu přibližně 76–92 pt. Pás pruhů zobraz pouze s ověřenou polohou, směrem, pořadím a doporučením, včetně jízdy rovně. Výjezd z kruhového objezdu přímo v ikoně a zrcadlení dle průjezdu a regionu. Při nejistém čísle zůstane správný obecný kruhový objezd. Cedule dálnic, ref a nájezdy jen z povolených ověřených informací, Valhalla refs se neberou z `exit_name_elements`. Zachovej současný nativní `turn_lanes`.
4. Vpravo rychlostní limit a odděleně skutečně dostupná rychlost. Nadcházející limit jen se zdrojem, směrem a jistotou. Vypni stale speed/HUD údaje při podmínce kvality GPS. Poskytnutý číselný limit má čitelný symbol a jednotku dle regionu nebo uživatele. Mapa pod nimi zobrazuje souvislý silný koridor plus obrubu, aktuální šipku, případnou pozici cíle, názvy aktuální/další ulice a jemně ztlumenou projetou cestu. Používej nativní `MKPolylineRenderer` pro plný fill a casing. Při segmentovaném traffic přebarvi celý fill daného úseku, zachovej hladké spoje a origin provider. Apple mapová doprava zůstává oddělená od strukturovaných traffic úseků a jejich ETA. Povolený transparentní fallback má souvislý střed a čitelný dojezd.
5. Horizontální swipe banneru pro další/předchozí krok má jiného vlastníka než gesture panelu. Preview drž ruční pan, zoom a rotaci přes ukončení gesta. Rychlé swipe posloupnosti uplatní poslední request. Automatický návrat jen dle doložené hranice aktuálního kroku, prioritní události nebo explicitní akce. Prompty a hlas popisují reálný aktivní manévr a přežijí náhled. Udržuj čitelný režim 2D/3D, automatický zoom, interpolaci a recenter bez třepetání a bez přebírání ručního výřezu.
6. Dole ETA karta s časem, vzdáleností, příjezdem, vypnutím hlasu a akcí zpět do follow/detail dle stavu. Komfortní zkratka k ukončení a kontextové možnosti. Mezicíle, rychlejší alternativy a přepočet zobraz jako nezávislé návrhy běžící nad přijatou trasou. V pozadí odpoví stávající schválené recovery. Free Drive zůstává foreground-only a funguje bez cíle v přesném rozsahu oprávnění. Audio odděl maneuvery a nižší priority, žádný tichý keep-alive. Při příjezdu zobraz doloženou dobu, konec guidance a dostupné parkování s atribucí. Příjezd k nesprávnému cíli při rychlém přepočtu je regresní test.

### Pěší a cyklistická navigace

1. V `RouteOverlayManager.swift` převeď aktivní `.walking` na solid line s modrým plným jádrem, zaobleným završením a odpovídajícím obrubovým kontrastem. Oba průchody mají prázdný nebo nil dash pattern. Aktivní pěší etapa v `NavigationScreen.swift` a `TransitNavigationView.swift` napojí stejnou sémantiku, v plánu lze pěší část odlišit odstínem, symbolem a názvem. Ověř i standardní, imagery, světlý a tmavý styl. Aktualizuj předchozí opačnou aserci v `Tests/V63NavigationAndRenderingTests.swift` a záznamy v `UITests/RedesignJourneyTests.swift`. Přesný screenshot gate kontroluje, že čára zůstává souvislá.
2. V `NavigationMap.swift` použij vlastní nativní navigační šipku sdílenou s driving badge s pěším stylem. Mimo aktivní guidance může pozice zůstat tečkou. Šipka při chůzi reaguje na ověřený heading nebo stabilní course s hysterézí, filtr přes 0/360°, a jen jednou odečte rotaci mapy. Při nespolehlivém headingu drž poslední ověřený směr nebo zřetelně neutrální stav. Směrový kužel telefonu odliš od vypočteného směru pohybu, respektuj landscape a nepřesné heading. Postávající uživatel může otáčet telefonem, animace šipky nesmí omylem měnit jeho pozici ani spouštět přepočet.
3. R09 horní karta používá pěší pokyn a `Poté` podle reálného kroku. Pruhy, rychlostní limit a automobilové cedule se v tomto módu nezobrazují. Náklon a orientace mají dostupnou volbu a čitelný kompas. Použij přesnost GPS odvozující map matching, chůzi po opačném chodníku, pomalý start, park, hustou zástavbu, falešné skoky a skutečné konzistentní odchylky se samostatnou politikou reroute. Usazený heading, course a map-camera měř zvlášť. Neukončuj trasu z netrvalého přiblížení k cíli přes jiný leg.
4. Přístupnost, schody, povrch, vchod a výškový profil označ podle dostupnosti strukturovaného zdroje. Vchod musí být identifikovaný bod přístupný ze skutečné trasy. Bez ověřeného přístupu použij dostupné obecné navigování k cíli a transparentní popis. V cyklo režimu ukaž reálná cyklo data, převýšení jen při měřených nebo doložených modelových hodnotách s kvalitou a zdrojem. Preferuj existující Valhalla a schválený provider pro každé omezení. Nedělej z neznámé bezbariérovosti zaručenou vlastnost. Příjezd/příchod má vlastní typ a návratovou cestu.

### Veřejná doprava inspirovaná přehledností jízdních řádů

1. Režimy používej systematicky. Pěší přesun modrošedý s ikonou chůze, autobus modrý/tyrkysový, tramvaj fialová, trolejbus odlišná modrozelená s označením, vlak tmavě modrý/indigo, metro výrazné fialové nebo linková barva. Konkrétní barvu linky z feedu použij v identifikátoru, segmentu mapy a timeline se zajištěným kontrastem. Při kolizi barev použij popisek a symbol. Odlišení druhu je samostatné od zpoždění.
2. Nad alternativami dej časové tlačítko **Teď / Odjezd / Příjezd**, otevři kompaktní nativní editor data, hodiny a minuty. Potvrzení **Použít** provede přesně jeden plán požadavek. Zrušení zachová minulou hodnotu. Zobraz datum i čas u cesty přes půlnoc a kontext časového pásma u přeshraniční. Zachovej čas pro návrat z detailu a filtr relevantních prostředků. Filtry s jedním commitem, žádné opakované volání při každém překreslení.
3. Každé spojení ukáže start a příjezd, délku, počet přestupů, očekávanou chůzi, typy linek a cílové směry na první pohled. Sdílej časové měřítko alternativ, ale použitelnou minimální šířku jednotlivých druhů řeš legendou a VoiceOver souhrnem. Nabídni seřazení podle nejdřívějšího příjezdu/odjezdu podle zvoleného času, přestupů a délky chůze, pokud údaje existují. Při dotyku vykresli právě vybranou variantu. Dva různé odjezdy na shodné geometrii zůstanou dvě varianty. Přechod módu odmítne opožděné odpovědi z jiného režimu.
4. Detail nabízí timeline se skutečnými pěšími částmi, nástupem, mezizastávkami, výstupem, přestupní rezervou, směrem, nástupištěm a upozorněním na výluku, pokud jsou dostupné. Zastávky mají oblíbené, live/plánovaný board, směr, filtr druhu a stale status. Font a časová struktura fungují i na úzkém telefonu. Jedno tap otevře detail zastávky z mapy a zobrazí její řádek na mapě. V noci převzít R04. Příjezd vozidla k nástupu a příjezd uživatele do cíle pojmenuj odlišně.
5. Aktivní stav odděl `Dojděte na zastávku`, `Nastupte na linku`, `Jedete`, `Přestup`, `Vystupte`, `Dojděte do cíle` a `Dokončeno`. V horní kartě typ, číslo/linka, cíl/směr a čas/další věcná akce. Context strip ukáže čas, zastávky a **Detail trasy**. Zachovej jasný návrat a jednoduchou akci potvrdit, pokud automatická detekce není spolehlivá. Aktivní výběr jiného módu vytvoří návrh nebo vyžádá zřejmé potvrzení ukončení. Transit není automaticky zrušen při přejetí banneru.
6. Aktivní MHD při výpadku GPS vede podle potvrzené etapy, pořadí zastávek a doloženého času v kombinaci s přípustnou ruční akcí. Plánovaný, realtime, stale, odhad nebo nedostupný stav je na billboardu i timeline zřetelný. Předpověď odjezdu ani interpolaci neprezentuj jako změřenou polohu. Výstupní výzva je idempotentní per leg/stop, reaguje na zpoždění a nezávisí jen na původním času. In-app výzva je základ. Systémová notifikace potřebuje povolení, lifecycle test, zrušení neplatných plánů a reálnou možnost plánovat.
7. `TransitousHTTP` a `TransitousService` ponech jako centralizovaný kontakt s API, pacing, TTL, cache a atribuci. Dodrž `docs/V7_LICENSE_AND_TRANSIT_ELIGIBILITY.md`, identifikuj aplikaci a public contact, používej stabilní povolené prostředí. Ověř nízký nekomerční provoz, podmínky agregovaného provozu a konkrétních feedů. GTFS Schedule je plán, GTFS-RT `TripUpdates`, `ServiceAlerts` a `VehiclePositions` jsou různé schopnosti. `vehiclePosition` v cizí ukázkové mapě se nepovažuje za potvrzené veřejné API pro Nova Maps. Nový adaptér ověř podle kontraktu, oprávnění, kvót, regionu, timestampu a schema identit agency/trip/route/vehicle. Nedostupnost živých vozidel nezablokuje časový plán a boardy. Cache a retry závisí na freshness a smlouvě, při opuštění obrazovky nebo backgroundu zastav polling. Nouzové chování testuj offline. [Transitous API a podmínky](https://transitous.org/api/) · [Transitous dokumentace](https://transitous.org/doc/) · [GTFS Schedule](https://gtfs.org/documentation/schedule/reference/) · [GTFS Realtime](https://gtfs.org/documentation/realtime/reference/)

### Waze, doprava a radary

Zachovej dvě samostatné produktové funkce. **Otevřít ve Waze** je explicitní akce předání cíle. **Dopravní upozornění v Nova Maps** používají schválené Nova Maps adaptéry se jménem zdroje. Přítomnost Waze deep linku nepřidává Waze živou dopravu nebo radary k routingu Nova Maps.

- Audit Kite pro iOS a jeho sdíleného zdroje je na commitu `41e9a1629f90d509b6bab75d22a884ab19261eac`. Jde o Kotlin multiplatform společný s Androidem včetně iOS `WKWebView` hostitele. Přímý převod by převzal GPL-3.0 kód a cestu spoléhající na nedokumentované rozhraní a obcházení přístupu. Nova Maps je MIT a uživatel výslovně vyžaduje autorizovaný přístup. Port této cesty a použití tajných interních endpointů, simulace zařízení nebo účtů se z rozsahu vyřazují. Možné samostatné rozhodnutí ke sdílenému kódu vyžaduje prověření práv ke konkrétnímu souboru, vyhovující licenci nebo výslovné povolení držitele práv, dopad na licenci kombinované distribuce a samostatné povolení Waze pro data. Licence zdrojového kódu sama přístup k datům neuděluje. [Kite commit](https://github.com/MatteoFX1/kite-maps/tree/41e9a1629f90d509b6bab75d22a884ab19261eac) · [GPL-3.0 v Kite](https://github.com/MatteoFX1/kite-maps/blob/41e9a1629f90d509b6bab75d22a884ab19261eac/LICENSE) · [Audit v repozitáři](../WAZE_INTEGRATION.md)
- Využij už existující `PlaceDetailView.wazeURL(for:)`. Odděl validovaný společný builder a používej jej v detailu, automobilovém náhledu, uloženém cíli a kontextovém menu aktivní jízdy tam, kde to má smysl. URL přes `URLComponents`, schválená základna `https://waze.com/ul`, explicitně požadovaný cíl a případný statický `utm_source`. Ověř ISO desetinnou tečku, pořadí souřadnic a přípustný rozsah, otevření aplikace, webový fallback, odmítnutí systému a návrat. Nepředávej polohu uživatele, jeho historii ani vlastní geometrii. U mezicílů jasně popiš předání jediného cíle. Waze počítá svou vlastní trasu. Aktivní lokální navigaci zachovej při návratu a ukonči ji jen na explicitní volbu. [Dokumentace Waze Deep Links](https://developers.google.com/waze/deeplinks)
- In-app Waze provider přidej až s doloženým právem příslušného partnera na zobrazení, územím, formátem, autorizací, TTL, atribucí a případným smluvním omezením distribuce. Pokud podmínka chybí, fyzicky funkční handoff doruč v hlavním buildu a stav provideru označ příslušným důvodem. Waze for Cities má schvalované organizace a schválený výdej dat. Public partner upload slouží opačnému směru. Dokumentace uvádí konec podpory Transport SDK 1. listopadu 2026 a Navigation Connect má vlastní podmínky, Cloud a souhlas. Jeho dostupnost sama nezaručuje Waze veřejný datový feed nebo právo k zobrazování dat v Nova Maps. [Waze for Cities](https://www.waze.com/wazeforcities/) · [Partnerský Waze feed](https://support.google.com/waze/partners/answer/13458165) · [Transport SDK](https://developers.google.com/waze/intro-transport) · [Navigation Connect](https://developers.google.com/maps/documentation/navigation/connect/setup-overview-requirements)
- Přístup k dokumentovanému feedu s doloženým schválením využije `RoadAlertProvider`, oddělený parser a `RoadAlertStore`. Nejdřív dohodni bezpečné uložení a distribuci partnerova tajemství, nikdy embedded ve veřejné IPA, repozitáři nebo logu. Provider má opt-in, omezenou oblast a dobu, pravidla atribuce, locale, stale/offline stav, 429/backoff, generace a bezpečný decode. Data různého původu neslévej podle blízkosti. `police` zůstává report, radar je jen dokumentovaná kamerová kategorie. I bez schválení plně doruč Nova Maps dopravní a radarové rozhraní nad současnými oprávněnými zdroji.
- Radar consent a viditelnost mapové vrstvy jsou nezávislé na varovných kategoriích a zvuku. Mapa radary zobrazuje při patřičném consentu i bez trasy. Zákaz či omezení regionu určí globální policy a prokazatelné zdroje. Směr neznámý → mapa bez směrového audio varování. Přístupnost ikony a detailu informuje o stacionárním, úsekovém či mobilním typu, směru, limitu, stáří a zdroji podle dat. Aktivní varování má správný směr, koridor, kvalitu, dedup a prioritu. Obsazené audio zůstává pending. Ověř expiraci, rychlé A–B–A přepnutí, povolení vrstvy s vypnutým zvukem, Free Drive bez trasy, paralelní komunikace a změnu jurisdikce.

### Knihovna, Nastavení, iOS a systémové stavy

- Knihovna má sekce Místa, Trasy a Historie, nahoře funkční přístup k Domov/Práce a oblíbeným. Kolekce pokryjí vlastní pojmenování, metadata a detail s filtrovanou mapou. Přidání/úprava přejde typované ID z detailu, hledání nebo mapového pinu. Z databáze nebo exportu migruj stabilní ID a verzi schématu. Import má preview mimo hlavní aktor, validaci velikosti, počtu, typu, souřadnic a verze, slučování podle doložené identity i výslovnou volbu nahradit. Před destrukcí vezmi konzistentní zálohu. Ověř transakční obnovu, poškozený payload bez mazání, iCloud nebo files jen přes autorizovanou veřejnou cestu. Export a obnovení mají srozumitelný post-state.
- Nastavení podle R07 sdílí navigaci, dopravu, mapu, vzhled, jednotky a soukromí jako rozpoznatelné skupiny. Doplň MHD a pěší/cyklo předvolby, poskytovatele, oprávnění, import/export, zálohování, diagnostiku, verzi a zdroje. Přepínač pro placené úseky, trajekty, rychlejší trasu, zoom, hlas a jednotky musí měnit skutečný relevantní stav i na cestě. Předvolba bez podpory pro vybraného providera vysvětlí omezení. Motiv světlý/tmavý/systémový naváže na přečtené staré preference. 2D/3D je skutečný mód kamery. Přepnutí provideru vyjasní pokrytí a novou viditelnost. Migrace nemaže existující volby. Lokalizace EN a CS ve stejném commitu, kód a technická dokumentace anglicky.
- Pro `Live Activity`, Dynamic Island, Lock Screen, widgety, App Intents a CarPlay prověř skutečné Xcode targets, embedding, systémovou dostupnost, entitlements, App Groups, background lifecycle a certifikáty. ActivityKit vyžaduje widget extension. Projekt definuje V11 pro Live Activities a Dynamic Island. Tento milník připraví kontrakt a rozhodnutí k V11, bez přesunu do SideStore vydání. CarPlay navigace/dashboard potřebují odpovídající schválený entitlement od Apple, podpis a reálný test. Hlavní IPA musí zůstat použitelná bez nových special entitlements. Quick destinations a odjezdový widget proveď pouze ve skutečně podporované distribuci. Na denním releasu se ukážou pouze funkční a dostupné prvky. Separate opt-in variantu otestuj přes zvolený podpis, SideStore i skutečnou kombinaci LiveContainer a extension, pokud se má deklarovat. iPhone 14 ověří přinejlepším podporované prvky včetně Lock Screen, Dynamic Island otestuj na vhodném modelu a native UI. [ActivityKit](https://developer.apple.com/documentation/activitykit/displaying-live-data-with-live-activities) · [WidgetKit](https://developer.apple.com/documentation/widgetkit) · [CarPlay a entitlement](https://developer.apple.com/carplay/) · [SideStore](https://sidestore.io/) · [LiveContainer](https://github.com/LiveContainer/LiveContainer)
- Splash je nativní launch surface odpovídající barvám. První spuštění ukáže mapu rychle. Onboarding je přeskočitelný, krátký a kontextový. Lokalizační systémový požadavek až pro akci, která jej potřebuje. Denied/restricted/reduced accuracy/signal loss mají důvod a smysluplnou akci. Loading omez na danou sekci se stabilní výškou. Offline, GPS nejistota, přepočet a výpadek providera se projevují kompaktně s posledním platným kontextem, stavem čerstvosti a skutečnou další akcí. Navádění nesmí stát kvůli dekorativní úloze. Dokončení cesty ukáže ověřitelné údaje, volitelný návrh parkování, uložení a bezpečný návrat do mapy.

### Implementační plán v 13 milnících

Vytvoř předem pořadí akceptačních záběrů a kritické cesty. Vyber jednoho vlastníka sdíleného panelu, tématu, map bridge, projektu a zdrojové lokalizace, pokud Orchestrator používá paralelní pracovníky. Pracovníci používají oddělené patche nebo worktrees. Každý milník má dev build, konkrétní důkaz a zápis `AURORA_PROGRESS.md`. P0 panel a pěší opravu můžeš vydat v časném kandidátovi po M2 a příslušné části M6. Kroky mají závislosti po částech, závěrečné sjednocení je povinné.

#### M0 — Audit a baseline

- **Cíl** — Reprodukovat stav buildu 52 nebo doloženého novějšího SHA a zachytit rozdíly proti přiloženým referencím.
- **Úkoly** — Zkontroluj git, build metadata, všechny produkční vstupy, navigační jádro a concurrency, providers, CI a poslední test výsledky. Projdi 80 řádků, screen flow, duplicity, stopery a performance. Reprodukuj panel, walking, hledání a MHD, shromáždi anonymní signposty a výchozí baseline.
- **Existující soubory** — `AGENTS.md`, `ARCHITECTURE.md`, `README.md`, `HANDOVER.md`, `docs/PROJECT_STATUS.md`, `docs/audit/NOVA_MAPS_OPENCODE_PROGRESS.md`, `project.yml`, `.github/workflows/fast-ipa.yml`, `.github/workflows/full-verification.yml`, `UITests/RedesignJourneyTests.swift`.
- **Nové komponenty** — Žádný runtime typ. Baseline tabulka, první screenshoty a zápis reprodukcí.
- **Závislosti** — Původní obrázky, verzovaný zdroj, Xcode/macOS pro lokální nebo cloud build, GitHub metadata.
- **Rizika** — Staré docs, neaktuální CI, záměna screenshotu fixture za live zdroj a zastaralé lokální změny.
- **Akceptace** — Každý závěr má soubor a důkaz nebo stav „neověřeno“. Jasně izoluj skutečný první blocker.
- **Testy** — Cold open, search → pin → preview → drive/walk/transit, vrstvy bez trasy, 3 výšky panelu, návrat z pozadí, knihovna.
- **Ověření** — Zveřejni baseline matici, SHA, běhy a log/test report. Ulož snímky stejného viewportu a locale v obou motivech.
- **Pokračování** — Výchozí SHA, referenční geometrie, repro a rozsah jsou známé. Stará chyba CI se přenese do backlogu s ownerem, pokud nezabraňuje ověřit nezávislou část.

#### M1 — Aurora Design System

- **Cíl** — Jeden design system s přesným světlým režimem a plnohodnotnou tmavou adaptací.
- **Úkoly** — Zmapuj hard-coded barvy a typy. Zaveď tokeny a náhrady po normálních vstupech. Sjednoť tlačítka, panely, karty, notice, typografii, SF ikony, haptiku, stav, safe area a materiál fallback. Udrž EN/CS.
- **Existující soubory** — `Sources/Design/DesignSystem.swift`, `Sources/Design/NovaBrandChrome.swift`, `Sources/Presentation/DesignSystem/SharedComponents.swift`, `Sources/AppCore/NovaMapsApp.swift`, `Resources/cs.lproj/Localizable.strings`, `Resources/en.lproj/Localizable.strings`.
- **Nové komponenty** — Semantické tokeny Aurora v existujícím design layeru. Sdílený adaptive CTA, notice, action pill a vzor dostupnosti. Nové typy jen pro neexistující role.
- **Závislosti** — M0 geometrie, vizuální role a dostupnost veřejného SDK.
- **Rizika** — Duplikace palet, nízký kontrast uvnitř gradientu, stíny a animace mimo rozpočet, nekonzistentní adaptace.
- **Akceptace** — Hlavní tokeny a komponenty v obou motivech, kontrast, tap 44 pt, rozsah Dynamic Type, dostupné VoiceOver názvy.
- **Testy** — Přepnutí motivu ze všech celků, iOS 18 fallback, velké písmo, Reduce Motion, Reduce Transparency, Increase Contrast.
- **Ověření** — Spektrální a screenshot porovnání R01/R03/R06/R08/R10 na jedné stabilní QA konfiguraci, měření kontrastu.
- **Pokračování** — Tokeny a jejich názvy stabilní pro připojení Home a HUD. Release ukládá existující theme volbu.

#### M2 — Hlavní mapa, spodní panel a navigační shell

- **Cíl** — Map-first R01 a bezchybný kontinuální panel v obou kotvách i ETA kontextu.
- **Úkoly** — Implementuj smlouvu P0 z tohoto promptu, přístupné předvolby, nový render split rootu, pravé ovladače, vrstvy, quick destinations a konzistentní návraty. Vytvoř regresi pro skutečně pozorovanou chybu.
- **Existující soubory** — `Sources/Design/InteractivePanel.swift`, `ExplorerView.swift`, `ExplorerPresentation.swift`, `SheetCoordinator.swift`, `MapControls.swift`, `NovaBrandChrome.swift`, `NavigationScreen.swift` ve `Sources/Design`. `Sources/Map/MapCanvas.swift`, `MapEngine.swift`, `MapCameraCoordinator.swift`, `NavigationGestureOwnership.swift` ve `Sources/Map`.
- **Nové komponenty** — Jeden stavový model tahu a malý kontextový snapshot. Samostatný pan coordinator jen s odůvodněním reprodukcí.
- **Závislosti** — M0 reprodukce, M1 tokeny. M6 P0 walking lze ověřovat nezávisle.
- **Rizika** — Dvojitý scroll/panel, reset na přestavbě, skok klávesnice, nesprávné map edge insets, rychlé střídání gest.
- **Akceptace** — Stabilní 17/43/71 %, 2 pt limit, 20 cyklů, panel nezakryje kritickou akci, nulová rekreace mapy pouze z tahu, funkční alternativa VoiceOver.
- **Testy** — Přidej repro unit state testy a UI gestový scénář k `Tests/V63NavigationAndRenderingTests.swift` a `UITests/RedesignJourneyTests.swift`. Projdi ScrollView, horní/dolní kotvu, klávesnici, picker, nav, landscape pokud podporovaný, malý telefon a opakované pan/zoom.
- **Ověření** — R01 screenshot, zpomalené video drag→release→regrab, Time Profiler/Animation Hitches a skutečný iPhone 14 záznam.
- **Pokračování** — Žádná známá regresní cesta v ownership. Fyzický stav může čekat na zařízení, musí být zřetelně zapsaný jako otevřený gate kandidáta.

#### M3 — Vyhledávání a detail místa, 31–40

- **Cíl** — R10/R05/R06, rychlý deterministický průchod od dotazu k přesnému výběru a navigaci.
- **Úkoly** — Zlepši intent, relevance, safe dedup a single commit, ověř hybrid, vyřeš focus, viewport, jeden tap, filtry, opětovné hledání v oblasti, Look Around, legitimní údaje a návraty. Pro Waze handoff už v tomto milníku připoj detail a validovaný builder z M5.
- **Existující soubory** — `Sources/Search/SearchEngine.swift`, `SearchSubmission.swift`, `SearchIntent.swift`, `PlaceSearchProvider.swift`, `OpenDataPlaceProvider.swift`, `LocalSearchQuery.swift`, `SearchCameraController.swift`, `PlaceSelectionCoordinator.swift` ve `Sources/Search`. `Sources/Design/SearchContents.swift`, `PlaceDetailView.swift`, `RouteWaypointEditor.swift`, `Sources/Map/SearchMapMarkers.swift`, `Sources/Routing/AlongRouteSearch.swift`.
- **Nové komponenty** — Jedna společná výsledková karta, view state committed batch, čistý normalizer/ranker pouze pokud stávající typ nestačí.
- **Závislosti** — M1/M2, povolení stávajících providerů a timeouts.
- **Rizika** — Stale result, cross-city relevance, ztracené pobočky, tajné získávání údajů, zacyklení focus a mapy.
- **Akceptace** — Jedno klepnutí do detailu, synchronní pin, správná klávesnice, žádný vedlejší request změnou titulku, evidence relevance a dedup.
- **Testy** — `Tests/SearchJourneyTests.swift`, `Build50SearchIntegrityTests.swift` ve `Tests`, `UITests/V66CategorySearchUITests.swift`, `RedesignJourneyTests.swift` ve `UITests`. Adresa a město, diakritické varianty, POI, souřadnice, provider 429, race a přesná pobočka.
- **Ověření** — R05/R06/R10, měření latence lokálního výběru a výsledků odděleně, count requestů, offline a permissions UI.
- **Pokračování** — Normální vstupy do trasy a knihovny berou stejnou validovanou selekci, výsledky mohou bezpečně napájet M4.

#### M4 — Plánování tras a alternativy

- **Cíl** — R02 a jedna konzistentní cesta pro plán auta, chůze, kola a MHD.
- **Úkoly** — Přestav top fields, seznam alternativ, mapové časové bubliny, výběr, waypointy, route preferences, return, časový UI editor a potvrzení zahájení. Udrž reálnou geometrii a zdroj shodný s manévry. Zviditelni dostupné modality.
- **Existující soubory** — `Sources/Design/RouteFlow.swift`, `RoutePlannerPanel.swift`, `RoutePreviewViews.swift`, `RouteWaypointEditor.swift` ve `Sources/Design`. `Sources/Routing/RoutePlanningEngine.swift`, `RoutePlanningSession.swift`, `CompositeRoutingProvider.swift`, `ItineraryModels.swift` ve `Sources/Routing`. `Sources/Map/RouteOverlayManager.swift`, `ETABubbleLayout.swift` ve `Sources/Map`.
- **Nové komponenty** — Sdílený řádek alternativy podle módu a model přiřazení mapové bubliny stabilnímu ID.
- **Závislosti** — M1/M2, funkční selekce z M3. M7 přidá hlubší transit průchod.
- **Rizika** — Režimová race, přepis ručního výřezu, záměna stejné geometrie za stejné spojení, smíchání směrových pokynů.
- **Akceptace** — Start/cíl/swap, 4 módy, stejné alternate ID v mapě a na kartě, vybraný mód nezačne startem staršího výsledku.
- **Testy** — `Tests/RoutePlanningTests.swift`, `RoutingArchitectureTests.swift` ve `Tests`, `UITests/RoutePlannerSmokeTests.swift`. Doplnění waypointu, data přes půlnoc, stav bez polohy a křížení dvou alternativ.
- **Ověření** — R02 a tmavá adaptace, provider evidence, reálný nízkoobjemový smoke podle povolené trasy.
- **Pokračování** — Guidance dostává pouze plně validovaný vybraný routing, neúspěšná změna neinvaliduje přijatou cestu.

#### M5 — Automobilová navigace, 01–10, doprava a Waze

- **Cíl** — R03/R08, čitelná a plná guidance, radarová vrstva i bez trasy a spolehlivý Waze handoff.
- **Úkoly** — Řeš HUD, sloupec limit/rychlost, pruhy, výjezdy, dálnici, alert priority, model preview a ETA. Zachovej automatický zoom, recenter, relevantní background, runtime audio. Přidej validovaný externí cíl, využij stávající road alert seam, provider připoj jen se schválením.
- **Existující soubory** — `Sources/Design/NavigationScreen.swift`, `LaneGuidanceStripView.swift`, `RoundaboutIconView.swift`, `HighwaySignboardView.swift`, `RadarMapViews.swift`, `PlaceDetailView.swift` ve `Sources/Design`. `Sources/Navigation/NavigationSession.swift`, `NavigationVoice.swift`, `NavigationRecovery.swift` ve `Sources/Navigation`. `Sources/RoadIntelligence/RoadAlert.swift`, `RadarLayerStore.swift`; `Sources/Map/DrivingRoutePaint.swift`, `TrafficRenderingEngine.swift` ve `Sources/Map`.
- **Nové komponenty** — Typovaný maneuver/alert HUD, rychlostní stack/ETA adaptace, jeden validated Waze handoff, volitelný autorizovaný provider pouze dle pravidel výše.
- **Závislosti** — M1/M2/M4, existující navigační kontrakty, ověřená regionální pravidla.
- **Rizika** — Chybný manévr nebo akustické potlačení, nepotvrzený feed, falešná kamera, starý radar či busy audio consumování, chybná cloud-backend zátěž.
- **Akceptace** — Plný koridor, správné kumulativní pokyny a rychlosti, map-only neznámý směr, 2D/3D a preview owner, případ Waze na fyzickém telefonu, přesná atribuce.
- **Testy** — `Tests/V67LaneGuidanceTests.swift`, `V7RadarEngineTests.swift`, `Build50RadarIntegrityTests.swift`, `Build50FeaturesTests.swift` ve `Tests`, `UITests/V68ManeuverPreviewUITests.swift`, `V7LayerJourneyUITests.swift` ve `UITests`. LHD/RHD, radar A–B–A, normální/iOS fallback link, muted/busy audio, closures a reroute.
- **Ověření** — R03/R08, GPS replay pro maneuvery a kamery, praktický iPhone ověřovací záznam a reálné otevření Waze.
- **Pokračování** — P0 safety a přesné data mají důkaz. Partnerský provider může zůstat blokovaný s konkrétním rozhodnutím a hlavní chování se vydává po splnění vlastních gate.

#### M6 — Pěší a cyklistická navigace, 21–30

- **Cíl** — R09 se souvislou čarou a skutečnou šipkou, vlastní walking a cyklo UX.
- **Úkoly** — Souvislá čára a kontrastní casing, navigační šipka, heading, cone, kompas a orientace. Ověř toleranci pomalého pohybu, vchod, reroute, cyklo údaje a podmíněnou topografii.
- **Existující soubory** — `Sources/Map/NavigationMap.swift`, `RouteOverlayManager.swift`, `UserLocationIndicator.swift` ve `Sources/Map`, `Sources/Design/NavigationScreen.swift`, `TransitNavigationView.swift` ve `Sources/Design`, `Sources/Presentation/Guidance/GuidanceModeViews.swift`, `Sources/Navigation/NavigationMotion.swift`, `NavigationProgress.swift` ve `Sources/Navigation`, `Sources/Location/LocationEngine.swift`.
- **Nové komponenty** — Sdílený směrový badge s walking variantou a zobrazovací model skutečných pěších/cyklo polí dle potřeby.
- **Závislosti** — P0 marker a renderer lze udělat po M0. Celý M6 navazuje na M1/M2/M4.
- **Rizika** — Směr dvakrát otočený, odlišný stav na mapovém režimu, reroute na opačném chodníku, slib bezbariérovosti z neznámých údajů.
- **Akceptace** — Žádné dashes na aktivní pěší cestě, šipka reaguje bez skoků, žádný lane strip ani auto limit, offline případy a přepočet fungují.
- **Testy** — `Tests/V63NavigationAndRenderingTests.swift`, `V63PedestrianMapMatchingTests.swift`, `NavigationAccuracyTests.swift` ve `Tests`, `UITests/RedesignJourneyTests.swift`. Časová replay na rohu, 360°, park, tunel, odchylka.
- **Ověření** — R09 a dark, vizuální důkaz souvislého segmentu, validace kamerového vstupu, reálná chůze na iPhonu 14.
- **Pokračování** — Sdílený pěší overlay a krok stabilní pro M7.

#### M7 — Veřejná doprava, 11–20

- **Cíl** — Srozumitelné plánování podle odjezdu nebo příjezdu a průběh cesty od dveří ke dveřím.
- **Úkoly** — Vylepši alternativy, společný timeline, route modes, stop board, detaily, oblíbené, přestup, metro, zpoždění, modality, výstup a live metadata. Odděleně audituj a připoj způsobilý regionální vehicle source. Zastav background polling a hlídej generace.
- **Existující soubory** — `Sources/Design/TransitScheduleEditor.swift`, `TransitConnectionRow.swift`, `TransitModeBadge.swift`, `TransitJourneyTimeline.swift`, `TransitMapViews.swift`, `TransitTripDetailsView.swift`, `TransitNavigationView.swift`, `TransitRoutePreferencesView.swift` ve `Sources/Design`. `Sources/Routing/TransitousRoutingProvider.swift`, `TransitousService.swift`, `TransitousHTTP.swift` ve `Sources/Routing`. `Sources/Navigation/TransitNavigationTracker.swift`.
- **Nové komponenty** — Společný view model fáze a čerstvosti údajů, legendy typů a služby vehicle data podle potvrzené schopnosti.
- **Závislosti** — M2, M4, P0 z M6, živý/legitimní endpoint a feed licenční schopnosti pro každou oblast.
- **Rizika** — Rozdílné časové zóny, záměna plánu a skutečnosti, provider rate limit, signál metra, nevhodné zobrazení linkové barvy nebo falešný živý marker.
- **Akceptace** — Časový commit jednou, čitelná alternativa v každém módu, správná validita zpoždění a data, ETA příjezdu vozidla versus cíle, žádné imaginární vozidlo.
- **Testy** — `Tests/V7TransitFoundationTests.swift`, `RoutePlanningTests.swift` ve `Tests`, `UITests/V7LayerJourneyUITests.swift`, `V8EndToEndJourneyTests.swift` ve `UITests`. Přes půlnoc a hranice, cancellation, stale, výpadek GPS, chůze a ruční přestup.
- **Ověření** — R04 světlá/tmavá, jeden lehký real smoke v pokryté a případně různých jurisdikcích s povoleným provozem. Offline fixtures pouze v Debug. Dolož timestamp/atribuci.
- **Pokračování** — Plně projitelný základ i bez vozidel, device checklist zahrne přestup a silné/dostupné reálné pokrytí.

#### M8 — Knihovna a bezpečné ukládání, 51–60

- **Cíl** — Kompaktní rodina Knihovna se zachovanými daty v updatu.
- **Úkoly** — Místa, Domov, Práce, oblíbené, kolekce a mapa, historie, trasy, validovaný import/export, záloha a obnovy. Navrhni aditivní verzování a práci s poškozeným payloadem. Propoj s Home, detail a nastavení.
- **Existující soubory** — `Sources/Presentation/Library/LibraryExperience.swift`, `Sources/Design/SavedPlacesView.swift`, `RouteLibraryView.swift` ve `Sources/Design`, `Sources/Persistence/LocalLibrary.swift`, `PersistenceGuard.swift`, `LibraryImportExport.swift` ve `Sources/Persistence`, `Sources/Routing/RouteLibrary.swift`, `RouteInterchange.swift` ve `Sources/Routing`.
- **Nové komponenty** — Kolekce a přiřazení ID, detail kolekce s mapou, sdílený import review.
- **Závislosti** — M1–M4 podle vstupu, audit formátů minulých buildů.
- **Rizika** — Stejné jméno s jiným ID, přetečení importu, duplicitní záznam, schopnost rollbacku po výpadku, ztráta uživatelské volby.
- **Akceptace** — Stejná data a identita po updatu, merge/replace po validaci, záloha před změnou, žádné automatické mazání, oprávněný export.
- **Testy** — `Tests/PersistenceSafetyAndImportTests.swift`, `SettingsAndLibraryTests.swift`, `RouteLibraryAndSpatialTests.swift` ve `Tests`. Legacy payload, poškození, limit, odmítnutí, rollback, restore a fyzický update bez smazání.
- **Ověření** — Screenshot knihovny, serializované anonymní očekávané schéma, report z instalace přes stávající aplikaci.
- **Pokračování** — Změna schématu prochází staršími payloady, materiály pro rollout schématu a obnovu jsou doložené.

#### M9 — Nastavení, 41–50

- **Cíl** — R07 v obou motivech se skutečnými ovládacími prvky a konzistentním shell.
- **Úkoly** — Rozděl navigaci, dopravu, mapu, režimy, hlas, jednotky, vzhled, soukromí, oprávnění, poskytovatele, export, verzi a diagnostiku. Projdi každý toggle end-to-end.
- **Existující soubory** — `Sources/Design/SettingsView.swift`, `NavigationSettingsView.swift`, `TransitRoutePreferencesView.swift`, `MapControls.swift` ve `Sources/Design`. `Sources/Settings/MapSettings.swift`, `Sources/Navigation/NavigationSettings.swift`, `Sources/AppCore/NovaMapsApp.swift`.
- **Nové komponenty** — Sdílený grouped section, settings row a capability row s pravdivým proč.
- **Závislosti** — M1/M2, reálné modely M5–M8.
- **Rizika** — Efekt nastavení mimo kameru, bezuspořádaný restart data, hard-coded jednotky, nefunkční přepínač pro omezeného providera.
- **Akceptace** — Změna je hned čitelná, po relaunch přetrvá, vazba na dostupnost a ochrana uživatelských dat jsou prokázané.
- **Testy** — `Tests/SettingsAndLibraryTests.swift`, `UITests/RedesignJourneyTests.swift`, `InterfaceJourneyTests.swift` ve `UITests`. Vzhled live, radar toggle nezávislý na warnings, přepnutí jazyka/mi/km, návrat z Nastavení.
- **Ověření** — R07 a light screenshoty, kontrola per-row skutečného handleru, práh u velkého písma.
- **Pokračování** — Všechny skutečné přepínače mají napojení a žádná módová funkce neztratí svou preference.

#### M10 — První použití a systémové/chybové stavy, 71–80

- **Cíl** — Užitečná aplikace i bez povolení, dat, sítě či GPS signálu.
- **Úkoly** — Nativní launch, onboarding, location recovery, lokální empty/error/loading, data čerstvost, reroute, konec cesty. Napoj akcí retry a návrat bez destrukce.
- **Existující soubory** — `Resources/Info.plist`, `Sources/AppCore/NovaMapsApp.swift`, `Connectivity.swift` ve `Sources/AppCore`, `Sources/Location/LocationEngine.swift`, `Sources/Design/ExplorerView.swift`, `NavigationRecoveryView.swift`, `TripSummaryView.swift` ve `Sources/Design`, `Sources/Navigation/NavigationRecovery.swift`, `NavigationLocationProvider.swift` ve `Sources/Navigation`.
- **Nové komponenty** — Jedna rodina chyby/loading/empty, volitelný onboarding a příslušný návratový kontext.
- **Závislosti** — M1, M2, typované chyby a stavové vlastníky M3–M9.
- **Rizika** — Dvojitá žádost o polohu, těžký splash, přepsání recovery, záměna přepočtu za nav konec, nové privacy údaje.
- **Akceptace** — Čitelný další krok a zachovaný platný kontext při všech výpadcích. Launch bez nové nepotřebné permission.
- **Testy** — `UITests/ExplorerSmokeTests.swift`, `ReleaseSmokeTests.swift` ve `UITests`, `Tests/V69LifecycleRecoveryTests.swift`, `V69ResourcePolicyTests.swift` ve `Tests`. Čistá instalace, denial, relaunch, lock a recall, offline a stale.
- **Ověření** — Průchod s iOS oprávněními, device background/foreground, screenshot každého systémového stavu s reálnou příčinou nebo označeným Debug scénářem.
- **Pokračování** — Release smoke a recovery bez regresí, každá chyba má ownera a správně linkovanou akci.

#### M11 — Systémové integrace, 61–70

- **Cíl** — Doložit přesně dostupné systémové funkce a připravit povolenou distribuční cestu.
- **Úkoly** — Zmapuj widget targets, App Intents, ActivityKit, app group, background, side-loading, podpis, CarPlay grant a dashboard. Zpracuj návrh development/approved build. Implementuj pouze funkci s potvrzeným pracovním targetem, SDK, oprávněním a podpisem a v rámci V11 policy. Stávající background navigaci ověř.
- **Existující soubory** — `project.yml`, `Resources/Info.plist`, `Sources/Navigation/NavigationActivityState.swift`, `NavigationLocationProvider.swift`, `NavigationRecovery.swift` ve `Sources/Navigation`, `BUILD.md`, `docs/V6_9_BACKGROUND_NAVIGATION_BATTERY_STABILITY.md`.
- **Nové komponenty** — Při splnění podmínek separátní extension target s malými snapshoty a jeho úzký App Intent/deep link. Zatím capability matrix a ADR.
- **Závislosti** — Majitel a systémový podpis, dostupný model zařízení, skutečná distribuce, scope V11, per-provider oprávnění, M5/M7 lifecycle.
- **Rizika** — SideStore ztratí instalovatelnost, LiveContainer nepřenese extension, sada CarPlay entitlements nesouhlasí s identity týmu, widget unikne k citlivému údaji.
- **Akceptace** — Každá položka má důkaz nebo přesný blokátor. Hlavní SideStore přežije bez zvláštních systémových oprávnění. Žádné deklarované funkce pouze z Debug preview.
- **Testy** — iPhone 14 lock screen/lifecycle, simulátor vhodného Dynamic Island, instalace SideStore a LiveContainer pouze pro deklarovanou funkci, CarPlay simulator a oprávněné zařízení/vozidlo.
- **Ověření** — Export seznamu entitlements a konfigurace v artefaktu, screenshoty po skutečné systémové instalaci, schvalovací evidence bez tajemství.
- **Pokračování** — Bezpečný hlavní release může jít dál při dokumentované blokaci odložených integrací. Otevřený gating brání vydávání těchto integrací jako hotových.

#### M12 — Optimalizace, verifikace a vydání

- **Cíl** — Měřitelně plynulý, konzistentní a testovatelný kandidát.
- **Úkoly** — Projdi celé checklisty, zkontroluj runtime memory/lifecycle, oprávnění a providers, srovnání s výchozím měřením z M0, čistá instalace i update. Dořeš regression gates. Zabal SideStore a vytvoř finální handover a důkazy.
- **Existující soubory** — `Sources/AppCore/NovaSignposts.swift`, `Tests/V7PerformanceAndStabilityTests.swift`, `Tests/RouteRenderingAndPerformanceTests.swift`, `UITests/V8EndToEndJourneyTests.swift`, `scripts/test-ios.sh`, `scripts/test-release-smoke.sh`, `scripts/build-ipa.sh`, `scripts/validate-ipa.py`, `scripts/export-screenshots.py`, `.github/workflows/fast-ipa.yml`, `.github/workflows/full-verification.yml`, `docs/PROJECT_STATUS.md`, `CHANGELOG.md`, `HANDOVER.md`.
- **Nové komponenty** — Žádný runtime redesign. Doplň chybějící QA harnessy pro potvrzené regrese, metriku a redigované logy.
- **Závislosti** — M0–M11 scope, macOS runner, Xcode, fyzické zařízení nebo jasný čekající device gate a síť pro povolené smoke.
- **Rizika** — Flaky testy, odlišný SHA v artefaktu, smíchání autorizovaného a produkčního režimu, nepřečtený první failure, znovupoužitý starý build number.
- **Akceptace** — Funkční hlavní cesty, aktuální úplné screenshoty, ověřený SHA, IPA a čestně uvedený stav testů a zařízení.
- **Testy** — Všechny případy níže a validace zabaleného artefaktu. Fast a Full mají každý vlastní evidenci.
- **Ověření** — Stáhni artefakt, ověř manifest, SHA-256, metadata bundle/build, CI log, instalaci a fyzické scénáře v reálném prostředí.
- **Pokračování** — Vydání kandidáta s přímým linkem, případně diagnostika a další cílená oprava. Akceptaci Android ani cizí maketa nesupluje.

### Testovací strategie a Git/IPA

#### Testuj průchody i regresní kontrakty

- **Unit a integrační**. Panel arithmetic, touch ownership, cancellation/rebase, normalizace a race v hledání, batch identity, parser času, časová pásma a DST, transit leg freshness a fallback, RadarStore a audio priority, typed lane/roundabout/signposts, map camera owner, bundle link format, safe import a migrace, lifecycle a recovery. Používej deterministické hodiny, replays a vzorky kontraktů. Žádné automatické volání do produkčních dat v pravidelném test suite.
- **UI a screenshot**. Použij `UITests/RedesignJourneyTests.swift` a existující standardní journey flows. U R01–R10 proveď párové porovnání s annotacemi pro značku, layout, mapový viewport, dolní panel, čitelnost, kotvu, obrázky a barvy. Použij stejnou kameru/zoom, EN/CS, locale a simulovaný stav pro stabilní repro. Zachyť obě schémata, malý iPhone, iPhone 14 a větší iPhone. Seznam 80 screen ID dostane reprezentativní screenshot nebo explicitní vysvětlení zdrojově podmíněného stavu, s otevřeným důkazem u blokovaných integrací. Tvrdý gate pro R09 čáru a šipku. Snímky doplň vizuální kontrolou a reálnou interakcí s obsahem.
- **Navigation end-to-end**. Recenter, ruční rotace/pan/pitch, map follow po ztrátě a návratu signálu, rychlá swipe manévru, automatický návrat v podporovaném stavu, špatná GPS, reroute, dálniční cedule, skutečný roundabout LHD/RHD, navádění na rovný i odbočovací pruh, mezicíl a návrat, rychlejší trasa, Free Drive bez cíle, pěší opačný chodník, cyklistické přepnutí, příjezd do cíle a parkování. Pokryj transaction fail, cancel, přechod do backgroundu a čistou obnovu.
- **Datové a offline**. Testy rozliší nulu výsledků a výpadek, throttling 429, změnu provideru, offline, timeout, obsah bez práv, dvě pobočky a navzájem soupeřící odpovědi. MHD zahrne více módů, různé dny, přestup, zrušený spoj, změnu nástupiště, starý RT stav, limity, žádné pokrytí, metro bez GPS a návrat. Použij minimální manuální live smoke dle autorizace a rozpočtu. Neaktivuj placený, anonymizací převlečený nebo klíč vyžadující zdroj v hlavní IPA.
- **Persist a update**. Instaluj přes fungující starší verzi bez mazání. Srovnej oblíbené, Home/Work, historii, routes, styl, units, consent, data export a nový počet. Prověř cancel během importu, poškozený payload, zálohu před replace, rollback, restore a slučování. Otevři release po smazání může pouze v rámci oddělené simulované nebo testovací čisté instalace. Fyzicky prováděný update má nejprve uživatelskou zálohu.
- **Výkon**. Na stejném fyzickém iPhonu 14 a sestavení zaznamenej OS, režim napájení, viewport, síť, temperature state a cestu. Měř M0 vs kandidát se stejnou trasou. Testuj cold/warm map start, 20 tahů panelu, 20 list scroll kroků, rychlé psaní, active guidance a dlouhý practical run alespoň 30 min. V Instruments zapisuj frame/hitches, hlavní aktor, map instance creation, overlay count, CPU, peak RSS, leaks, síť a background drain. Cíl pro běžný drag na iPhone 14 je plynulý rytmus 60 Hz. Jako první měřitelné prahy použij p95 nejvýše 20 ms v repeatable steady-state a nulový hitch nad 100 ms ve stabilní scéně. Dolož naměřené hodnoty i odchylky před označením gate. Metriky sítě a geokódování uváděj samostatně od reakce UI. Benchmark pro UI tap/přenos do panelu lokálně cíl do 100 ms, skutečný síťový detail může doběhnout se stavem. Další optimalizaci zdůvodni profilem. Ukaž, že dlouhá navigace nepřidává trvale další session, opakovaný overlay nebo nekonečný pole subscriberů.
- **Přístupnost a lokalizace**. EN/CS parity, čitelné DE/RTL nebo jiné reálné dlouhé hodnoty v mezinárodním obsahu, metrické/imperiální jednotky, přístupné ovládání panelu, ruce a dostupnost po hlasu, Dynamic Type až accessibility, contrast, Reduce Motion, Reduce Transparency a správný fokus VoiceOver. Otestuj skutečný strojový výklad času, jednotek a live/plánovaný stav.
- **Kandidát a release**. Release testy běží s produkčním výběrem poskytovatelů a se zakompilovanými produkčními načítacími stavy. Fyzický test potvrzuje navigaci a gesto na iPhonu 14. Testovací fixture zůstanou v test targetu nebo pod `#if DEBUG`, označené v Debug UI. Nelze vydávat Debug replay za živý coverage test. Full Verification, pokud skutečně prošla, uváděj odděleně od fyzických testů a od samostatné distribuční licence.

#### Git, Actions a SideStore výstup

1. Po ověření startu vytvoř `feature/aurora-ui-complete-redesign` z potvrzené V7 revize, případně navazující schválenou větev s dohledatelným parentem. Použij izolovanou pracovní kopii, pokud vlastník už něco upravuje, a známé V7 změny integruj se záznamem. Pravidlo V7 o zachování dosavadní větve znamená žádné přepsání historie V7 a žádnou změnu existujícího kandidáta bez kontroly. Novou větev pro Aurora tvoř pouze pro tento navazující rozsah.
2. Malé čitelné commity dle milníku, anglické zprávy, review diff a relevantní checks dříve než další build. Zachovej práci majitele, žádný reset/force push/změna podpisu main. Nevytvářej merge bez výslovného souhlasu. Kandidát V7 má své artefakty, Aurora novou skutečnou verzi/build number podle repozitáře. Stejné reprezentovatelné build metadata v `project.yml` a artefaktu. Zaznamenej verzovací rozhodnutí.
3. Použij automatický `.github/workflows/fast-ipa.yml` pro push softwaru do `feature/**` a `main`, případně dokumentovaný ruční běh. Dokumentační změny zůstávají pod existujícím `paths-ignore`. Věcné commity pushuj v testovatelných balících, revisions neduplikuj jen kvůli dokumentaci. Fast poskytuje `NovaMaps-SideStore-Fast` **UNVERIFIED — DEVICE TEST BUILD** a testy **NOT RUN**.
4. `.github/workflows/full-verification.yml` je ruční `workflow_dispatch` a jediná cesta k `NovaMaps-SideStore-Verified`. Běžný kompletní běh pro finální SHA vyžaduje unit, UI a Release smoke zapnuté, prázdný `test_filter`, vypnutý `guidance_smoke_only`. Ověř přesné současné workflow podmínky, artefakty a `.xcresult`. Volitelný `verify_full` zvol dle deklarované distribuční varianty. Targeted runs a selhání dokumentuj s výsledkem a následným fixem. Oprav první zjištěný blocker před retry. Přímý build po skutečném code diffu a lokální/supportované statické kontrole.
5. Poslední odpověď po implementaci musí obsahovat větev, commit SHA, verzi, build, typ evidovaného artefaktu, přímý odkaz na stažitelnou IPA nebo GitHub artefakt, ci běhy, SHA-256 z ověřené stažené IPA, postup instalace/aktualizace v SideStore, přehled testů a co čeká na fyzické ověření. Uvedený build nese práva, zdroje, attribution, Release smoke a neobsahuje Debug triggery. Pokud Full selže, zveřejni nejpřesnější dostupný UNVERIFIED kandidát a konkrétní důvod. Výsledky nelze přenášet mezi různými SHA bez nového běhu pro stejnou revizi. [Build instrukce](../../BUILD.md) · [Testování](../../TESTING.md) · [Fast workflow](../../.github/workflows/fast-ipa.yml) · [Full workflow](../../.github/workflows/full-verification.yml)

## E. Dokumentace a průběžné předání práce

Vytvoř nebo aktualizuj následující dokumenty v jediném zvoleném umístění pod `docs/design/aurora/`, s výjimkou existujících kořenových souborů. Tabulky navzájem odkazují na jediný zdroj údajů. Při dalším předání nový agent potřebuje pokračovat od rozpracovaného kroku bez prohledávání chatu. Technické projektové dokumenty a jejich nové pasáže piš anglicky.

| Dokument | Udržovaný obsah |
|---|---|
| `AURORA_DESIGN_SYSTEM.md` | Tokeny a contrast evidence, světlé/tmavé varianty, výměna komponent, typografie, layout, motion, haptika, přístupnost a iOS 18 gateway. |
| `AURORA_UI_SPECIFICATION.md` | Stavy a toky, gesta a ownership, jednotlivé reference i jejich odchylky se zdůvodněním, kompozice, mapové a poskytovatelské závislosti. |
| `AURORA_SCREEN_CATALOG.md` | 80 stabilních ID, owner, vstup, state, data, reference, surface, poslední změna, implementace a test status. |
| `AURORA_IMPLEMENTATION_PLAN.md` | M0–M12, cíle, soubory, závislosti, rizika, zodpovědnost, pořadí a rollout strategii. |
| `AURORA_ACCEPTANCE_CRITERIA.md` | Podmínky panelu, šipky, kreslení a dat, release gates, odpovědi a propojení na 80 položek. |
| `AURORA_TEST_PLAN.md` | Verze, zařízení, locale, step-by-step, test names a očekávání, metriky výkonu, debug/release, screenshot režimy, iOS 18 a fyzické role. |
| `AURORA_PROGRESS.md` | Datum, milestone, branch a SHA, záznam hotovo/čeká s vlastníkem, co se změnilo, odkaz na výsledky a artefakty, blocker, další krok a přesný reprodukční příkaz. |
| `HANDOVER.md` | Stručný aktuální stav, zvolená architektura, otevřená rozhodnutí a postup navázání pro Antigravity, Codex i OpenCode. |
| `CHANGELOG.md` a `docs/PROJECT_STATUS.md` | Uživatelské změny, provedená kontrola, review stav, build verze, odkazy ke stažení, známé limity a fyzický test status. |

Výchozí V7 předání zachovej jako historické. Přílohy znamenají povolené podklady uživatele, drž u nich původ, verzi a cestu. Nový test artifact nebo reprodukční log zveřejňuj beze skutečné souřadnice soukromé cesty, přístupových tokenů, dotazů, identifikátorů uživatele a zapisovaných osobních dat.

## F. Závěrečný checklist kandidáta

Za kompletní screen checklist použij jednotlivých 80 řádků oddílu B. U každého ulož předposlední a finální stav, ownera, důkaz, verzi, důvod absence a fyzický scénář do `AURORA_SCREEN_CATALOG.md`. Následující průřezové kontroly vyžadují vlastní důkaz.

- [ ] Všech deset podkladů ověřeno a srovnáno. Světlá geometrie vizuálně odpovídá R01/R02/R03/R09/R10, tmavá adaptace pokrývá R04–R08 a odpovídající verze dalších stavů. Čtyřcípé logo, pastelový závoj, sytá modrá, oblé světlé panely, barevné POI a stabilní typografie.
- [ ] Hlavní mapa žije, atribuce a safe areas viditelné, plovoucí controls bez překrytí, poloha a kompas fungují, layers a 2D/3D skutečně mění vykreslení. Osm reálných módových návratových cest ověřeno.
- [ ] Panel drží libovolnou mezivýšku a re-grab. Večer/den, horní/dolní kotva, scroll, klávesnice, VoiceOver, rotace mapy, pozadí a Dynamic Type bez skoků.
- [ ] Hledání je rychlé, přehledné a deduplikované, porovnání relevance na městech a dvou pobočkách. Commit dotazu/kategorie/oblasti právě jednou. Jeden tap otevře správný detail. Pin, filtr i počet ze stejné dávky.
- [ ] Rychlé cíle, nedávné dotazy, detail, `Navigovat`, uložit, sdílet, kopie, Look Around a provider metadata fungují v rozsahu dat. Chybějící foto, hodiny, recenze ani počasí nepřevléká výchozí demo.
- [ ] Čtyři režimy, alternativy, plánované časy, mezicíle a vypočtený dojezd prověřené. Přijatá navigace zůstane při optional editu, fallbacku a rychlé výměně výpočtu.
- [ ] Aktivní auto má plný fill, arrow, HUD a **Poté**, skutečné pruhy a pokyny pro kruhové objezdy, relevantní rychlost, provoz a audio. Žádné smíchání geometrií s cizím guidance providerem.
- [ ] **Chůze má souvislou čáru a navigační šipku** samostatně i na pěší části aktivní MHD. Kompas, heading cone, opožděná GPS, opačný chodník a reálná odchylka fungují ve všech na telefonu podporovaných stylech. Cyklo UI má doložené údaje.
- [ ] MHD barevně s ikonami odliší typy, ukáže číslo, směr, čas, transfer, chůzi, zpoždění a zastávky podle dat. Odjezd/Příjezd/Teď fungují, výstup se nespustí dvakrát, metru pomůže bezpečný stav bez přesné GPS. Vehicle feed má prokazatelné oprávnění nebo přesný blok.
- [ ] Waze předání funguje jako externí akce pro platný cíl. Pro přítomnost Waze dat v aplikaci existuje doložené oprávnění, jméno providera, atribuce a privacy kontrola, případně explicitní blok pro tuto schopnost. Žádné převzetí neoprávněné datové cesty.
- [ ] Radary vidět nezávisle na trase a audio se řídí směrem a prioritou. Busy alert zůstane pending v mezích freshness a trasa pokračuje. Oprávnění, region, znaménko směru, čas a mapové vrstvy ověřeny.
- [ ] Knihovna, trasy, historie, kolekce, záloha a restore projdou legacy update, limity a rollback. Žádná ztráta dat. Nastavení přepínači řídí skutečné chování. Diagnostika je anonymní.
- [ ] Onboarding, oprávnění, připojení, loading, stale, GPS, reroute, persistence error, provider error a dokončení mají skutečné akce a kontext. Background režimy odpovídají oprávnění a Free Drive je foreground-only.
- [ ] Aktivní pravidla system extensions doložena. V11, CarPlay a jiné blokované distribuce mají konkrétní stav. Hlavní SideStore nevyžaduje zvláštní entitlement a projde skutečnou instalací nebo má výslovně neprovedený device check.
- [ ] Localization EN/CS parity, dostupnost, iOS 18 fallback, globální regiony/LHD/RHD, jednotky a provider limits ověřeny. Licence dat, atribuce a publikační práva reference zdokumentovány.
- [ ] Test roots, screenshot pack, memory/performance profiling, CI/IPA výsledky a fyzický checklist mají záznam. Fast/Full/Device rozdíl je čitelný. Předání uvádí přímý link k IPA, místo downloadu a checksum pro konkrétní SHA.
- [ ] `AURORA_PROGRESS.md`, katalog, plán, test report, záznam chyb a změny v `HANDOVER.md` i `CHANGELOG.md` umožňují plynulé předání. Každý skutečně otevřený krok má nejmenší konkrétní další akci a požadované ověření.

Výsledkem má být použitelná Nova Maps se svou rozpoznatelnou Aurora identitou, funkčním a plynulým mapovým ovládáním, ověřeným navigačním jádrem, rychlým hledáním a přehledným plánováním cest. Dokonči zpracovatelný rozsah všech milníků v této kampani a konkrétní provider nebo distribuční bloky předej s přesnou evidencí.
