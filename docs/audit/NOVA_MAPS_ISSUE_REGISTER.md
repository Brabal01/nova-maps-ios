# Nova Maps — registr problémů

Audit `2c4986238c68cc448ab7bd1f202dbeac0933c028`. Kotvy odpovídají auditovanému stromu. Reprodukční scénáře jsou zadání pro následné ověření. P0 vyžaduje doložený kritický dopad. V označuje vysokou jistotu statického závěru, S střední. Náročnost S je lokální změna, M zasahuje několik souborů a L více komponent.

| ID | Priorita | Problém | Jistota | Náročnost / riziko |
|---|---|---|---|---|
| SEC-001 | P1 | Experimentální Google v Release | V | M/vysoké |
| TRANSIT-001 | P1 | Čas sám přeskakuje úseky | V | S/vysoké |
| TRANSIT-002 | P1 | Aktivní cesta používá uložené časy | V | L/vysoké |
| TRANSIT-003 | P2 | Rozpočty Transitous mají oddělené vlastníky | V | M/střední |
| SEARCH-001 | P1 | Více výsledků schová seznam | V | M/střední |
| SEARCH-002 | P2 | Hybridní našeptávač deduplikuje podle názvu | V | S/střední |
| UI-001 | P1 | Nezávislé hostitele prezentace | V | L/vysoké |
| UI-002 | P1 | Příliš vstupů stejné úrovně na mapě | V | M/střední |
| UI-003 | P2 | Done u vrstev s 32bodovým obsahem | V | S/nízké |
| UI-004 | P1 | Složitá navigační hierarchie | V | L/vysoké |
| MAP-001 | P1 | Dvě implementace řízení kamery | S | L/vysoké |
| MAP-002 | P1 | Průsvitný koridor může připomínat dutou trasu | S | M/vysoké |
| ARCH-001 | P2 | ExplorerView a NavigationScreen kombinují UI a orchestrace | V | L/vysoké |
| NAV-001 | P2 | NavigationSession kumuluje odpovědnosti | V | L/vysoké |
| NAV-002 | P1 | Kruhové objezdy závisejí na datech | S | M/vysoké |
| NAV-003 | P1 | Silniční metadata nemají univerzální dostupnost | S | M/vysoké |
| NAV-004 | P1 | Tunel, opačný směr a chůze vyžadují profilové ověření | S | M/vysoké |
| NAV-005 | P2 | Cycling potřebuje kvalifikaci guidanci | V | M/střední |
| TRAFFIC-001 | P1 | Strukturovaná doprava má omezené pokrytí | V | M/vysoké |
| LOC-001 | P2 | České překlady mají konfliktní duplicitní klíče | V | S/střední |
| RADAR-001 | P1 | Radar závisí na směru, aktuálnosti a audiu | S | M/vysoké |
| DATA-001 | P1 | Záloha má omezený rozsah | V | M/vysoké |
| DATA-002 | P2 | Import dekóduje uživatelský archiv na prezentační cestě | S | M/střední |
| PERF-001 | P2 | Mapový update a redraw potřebují profil | S | M/střední |
| PROVIDER-001 | P1 | Veřejné demo služby nemají kvalifikovaný provozní profil | V | L/vysoké |
| SEC-002 | P1 | Sdílení polohy vyžaduje souhrnnou dokumentaci | V | M/střední |
| TEST-001 | P1 | Smoke a fixtures mají omezený důkaz | V | M/střední |
| BUILD-001 | P2 | Evidence je rozdělená mezi config, workflow a dokumentaci | V | S/nízké |
| DIST-001 | P1 | Lock a sideload lifecycle vyžadují fyzický důkaz | S | M/vysoké |
| DOC-001 | P3 | Historická a aktuální evidence se mísí | V | S/nízké |

## SEC-001 — Experimentální Google v Release

- **Priorita a kategorie** P1, SEC. **Stav ověření** Potvrzeno. **Jistota** V.
- **Soubor a řádek** [`Sources/Design/SettingsView.swift`](../../Sources/Design/SettingsView.swift#L750), ř. 750. **Třída / metoda nebo property** `SettingsView / PlaceProviderPreference.allCases`.
- **Související kotvy** `Search/OpenDataPlaceProvider.swift:458,503,571; Search/Google/GooglePlacesClient.swift:158,309`. Swift cesty bez kořenového adresáře jsou pod `Sources/`.
- **Současné chování, důkaz a příčina** Picker nabízí neoficiální webové rozhraní i v Release. Prověřená oficiální Places API vyžaduje autentizaci a billing.
- **Dopad na uživatele** Závislost na nezdokumentovaném rozhraní a neprokázaná oprávnění k použití služby.
- **Postup reprodukce** Na offline stubu zvol Google v Release a ověř, zda se inicializuje cesta webového klienta.
- **Očekávané chování a doporučená technická oprava** Vyřadit transport z Release včetně detailů a fotek, migrovat preference na hybrid, zachovat vlastní data.
- **Alternativa** Oficiální adaptér až po kvalifikaci financování a licence.
- **Náročnost a riziko opravy** M/vysoké. **Závislosti** DATA-001,PROVIDER-001. **Pořadí** Fáze A.
- **Akceptační kritéria** Release transport nelze aktivovat a historická místa zůstávají čitelná.
- **Potřebné testy** Release se starým defaults a saved pin.

## TRANSIT-001 — Čas sám přeskakuje úseky

- **Priorita a kategorie** P1, TRANSIT. **Stav ověření** Potvrzeno. **Jistota** V.
- **Soubor a řádek** [`Sources/Navigation/TransitNavigationTracker.swift`](../../Sources/Navigation/TransitNavigationTracker.swift#L24), ř. 24. **Třída / metoda nebo property** `TransitNavigationTracker.evaluate`.
- **Související kotvy** `Navigation/NavigationSession.swift:1739,1801; Design/TransitNavigationView.swift:82`. Swift cesty bez kořenového adresáře jsou pod `Sources/`.
- **Současné chování, důkaz a příčina** Časový while po end + 30 s posune activeIndex i při GPS na původní zastávce. Pozdější boarding stop může přeskočit několik úseků.
- **Dopad na uživatele** Pokyn může odkazovat na spoj, do kterého uživatel nenastoupil.
- **Postup reprodukce** Replay s nehybnou polohou, přesáhni plánovaný konec a opakuj bez GPS.
- **Očekávané chování a doporučená technická oprava** Oddělit plánovaný a potvrzený postup, přidat zmeškaný/nepotvrzený spoj a ruční potvrzení. Ruční krok respektovat do dalšího potvrzeného přechodu.
- **Alternativa** Ponechat manuální postup jako výchozí.
- **Náročnost a riziko opravy** S/vysoké. **Závislosti** TRANSIT-002,UI-004. **Pořadí** Fáze H.
- **Akceptační kritéria** Hodiny samy nezmění potvrzený úsek. Bez GPS je průběh odhad.
- **Potřebné testy** XCTest s řízeným časem, UI zmeškaný spoj a metro.

## TRANSIT-002 — Aktivní cesta používá uložené časy

- **Priorita a kategorie** P1, TRANSIT. **Stav ověření** Potvrzeno. **Jistota** V.
- **Soubor a řádek** [`Sources/Navigation/NavigationSession.swift`](../../Sources/Navigation/NavigationSession.swift#L1924), ř. 1924. **Třída / metoda nebo property** `NavigationSession / transitTracker`.
- **Související kotvy** `Navigation/NavigationSession.swift:1739,1801; Routing/TransitousService.swift:257`. Swift cesty bez kořenového adresáře jsou pod `Sources/`.
- **Současné chování, důkaz a příčina** Tracker vyhodnocuje neměnné legs z instalace trasy. Periodické vyhodnocení přepočte čas, aktivní službu znovu nedotazuje.
- **Dopad na uživatele** Pozdější odřeknutí a změna nástupiště nemusí dosáhnout aktivní navigace.
- **Postup reprodukce** Po Start podvrhni aktualizaci stejného trip ID a provozního dne na stubu.
- **Očekávané chování a doporučená technická oprava** Ohraničená foreground obnova aktivního trip podle service identity, freshness a dostupnosti. Zachovat cestu až do přijetí náhrady.
- **Alternativa** Ruční obnovení detailu do kvalifikace automatické obnovy.
- **Náročnost a riziko opravy** L/vysoké. **Závislosti** TRANSIT-003,PROVIDER-001. **Pořadí** Fáze H.
- **Akceptační kritéria** Zpoždění, odřeknutí a stáří zobrazené podle zdroje, bez falešné polohy.
- **Potřebné testy** Delayed/cancelled/skipped, 429, změna dne, no network.

## TRANSIT-003 — Rozpočty Transitous mají oddělené vlastníky

- **Priorita a kategorie** P2, TRANSIT. **Stav ověření** Potvrzeno. **Jistota** V.
- **Soubor a řádek** [`Sources/Routing/TransitousRoutingProvider.swift`](../../Sources/Routing/TransitousRoutingProvider.swift#L29), ř. 29. **Třída / metoda nebo property** `TransitousRoutingProvider.options`.
- **Související kotvy** `Routing/TransitousService.swift:144,312; Routing/TransitousHTTP.swift:16`. Swift cesty bez kořenového adresáře jsou pod `Sources/`.
- **Současné chování, důkaz a příčina** Plánování má rozpočet v instanci, metadata vlastní backoff. Chybí koordinace celé instalace.
- **Dopad na uživatele** Nezávislé požadavky mapy, plánu a detailu. Per-device limity nezajišťují agregovaný provoz.
- **Postup reprodukce** Stub: plán a metadata z více cest, vlož 429 a spočítej požadavky.
- **Očekávané chování a doporučená technická oprava** Sdílený actor pro host, endpoint budget, Retry-After a coalescing; zachovat TTL.
- **Alternativa** Pouze uživatelem vyvolaný provoz do kvalifikace.
- **Náročnost a riziko opravy** M/střední. **Závislosti** PROVIDER-001. **Pořadí** Fáze H.
- **Akceptační kritéria** Shodná souběžná žádost se sloučí a klient respektuje backoff.
- **Potřebné testy** Clock stub, request count, cancellation, multi-surface.

## SEARCH-001 — Více výsledků schová seznam

- **Priorita a kategorie** P1, SEARCH. **Stav ověření** Potvrzeno. **Jistota** V.
- **Soubor a řádek** [`Sources/Design/ExplorerView.swift`](../../Sources/Design/ExplorerView.swift#L1314), ř. 1314. **Třída / metoda nebo property** `ExplorerView.showSearchResultsOnMap`.
- **Související kotvy** `Design/ExplorerView.swift:1405,1421; Design/SearchContents.swift; Search/PlaceSelectionCoordinator.swift`. Swift cesty bez kořenového adresáře jsou pod `Sources/`.
- **Současné chování, důkaz a příčina** Více výsledků volí compact. Selection resolved položky již zavírá klávesnici a otevírá detail.
- **Dopad na uživatele** Po hledání je nutné objevit gesto, souhrn nebo pin.
- **Postup reprodukce** Odešli text s více výsledky, vyber druhý a vrať se.
- **Očekávané chování a doporučená technická oprava** Střední seznam s výběrem na jeden tap. Back obnoví query, batch, scroll a viewport.
- **Alternativa** První čitelné výsledky v kompaktu při nízké výšce.
- **Náročnost a riziko opravy** M/střední. **Závislosti** UI-001,MAP-001. **Pořadí** Fáze D.
- **Akceptační kritéria** Jeden tap zavře klávesnici, zvýrazní pin, otevře detail a ukáže Trasa.
- **Potřebné testy** UI 0/1/N, dokončení mimo pořadí a Back.

## SEARCH-002 — Hybridní našeptávač deduplikuje podle názvu

- **Priorita a kategorie** P2, SEARCH. **Stav ověření** Potvrzeno. **Jistota** V.
- **Soubor a řádek** [`Sources/Search/OpenDataPlaceProvider.swift`](../../Sources/Search/OpenDataPlaceProvider.swift#L461), ř. 461. **Třída / metoda nebo property** `HybridPlaceSearchProvider.suggest`.
- **Související kotvy** `Search/SearchEngine.swift:153,406`. Swift cesty bez kořenového adresáře jsou pod `Sources/`.
- **Současné chování, důkaz a příčina** seenTitles obsahuje lowercased Apple názvy; stejnojmenný Photon návrh s jinou adresou se ztratí.
- **Dopad na uživatele** Pobočky a stejnojmenné ulice mohou zmizet.
- **Postup reprodukce** Stub dva různé adresní výsledky stejného názvu a jeden pravý duplikát.
- **Očekávané chování a doporučená technická oprava** Source ID nebo normalizovaný název s adresním kontextem, u resolved výsledků vzdálenost a typ.
- **Alternativa** Bez adresního kontextu zobrazit odlišné označené zdroje.
- **Náročnost a riziko opravy** S/střední. **Závislosti** SEARCH-001. **Pořadí** Fáze D.
- **Akceptační kritéria** Různé adresy zůstanou a skutečný duplikát se spojí.
- **Potřebné testy** CS/EN, Tokyo, diakritika, RTL a chybějící adresa.

## UI-001 — Nezávislé hostitele prezentace

- **Priorita a kategorie** P1, UI. **Stav ověření** Potvrzená struktura. **Jistota** V.
- **Soubor a řádek** [`Sources/Design/ExplorerView.swift`](../../Sources/Design/ExplorerView.swift#L445), ř. 445. **Třída / metoda nebo property** `ExplorerView.explorer / panelContent`.
- **Související kotvy** `Design/ExplorerView.swift:469–502,586–635; Design/ExplorerPresentation.swift; Design/NavigationScreen.swift:269,302`. Swift cesty bez kořenového adresáře jsou pod `Sources/`.
- **Současné chování, důkaz a příčina** InteractivePanel, presentation.sheet, radar a transit selections, radar settings a recovery mají vlastní vstupy.
- **Dopad na uživatele** Rozdílný návrat, focus a riziko soupeřících prezentací.
- **Postup reprodukce** Při editaci trasy doruč recovery a hned zvol marker vrstvy. Zaznamenej frame a Back.
- **Očekávané chování a doporučená technická oprava** Jeden kontextový stack a jeden volitelný systémový modal destination, explicitní návratový kontext.
- **Alternativa** Postupně adaptovat nynější enumy bez výměny všech hostitelů.
- **Náročnost a riziko opravy** L/vysoké. **Závislosti** ARCH-001,MAP-001. **Pořadí** Fáze B.
- **Akceptační kritéria** Jediná autorita prezentace, návrat obnoví mapu, query i draft.
- **Potřebné testy** Reducer, SwiftUI journey a interrupted animation.

## UI-002 — Příliš vstupů stejné úrovně na mapě

- **Priorita a kategorie** P1, UI. **Stav ověření** Potvrzená struktura. **Jistota** V.
- **Soubor a řádek** [`Sources/Design/MapControls.swift`](../../Sources/Design/MapControls.swift#L149), ř. 149. **Třída / metoda nebo property** `MapControls / FloatingLayersPanel`.
- **Související kotvy** `Design/SettingsView.swift:406; Design/ExplorerView.swift:644–774`. Swift cesty bez kořenového adresáře jsou pod `Sources/`.
- **Současné chování, důkaz a příčina** Rail obsahuje vrstvy, pitch a polohu; vrstvy mají další nastavení. Home nese Settings, Routes, Saved places, Free Drive a kategorie.
- **Dopad na uživatele** Hledání a návrat k poloze mají slabou prioritu, překryvy zmenšují mapu.
- **Postup reprodukce** Porovnej první obrazovku a otevři vrstvy i Settings, změř krytí mapy.
- **Očekávané chování a doporučená technická oprava** Mapa s jedním spodním hledáním, recenter a kontextovým kompasem. Vrstvy v jediném panelu.
- **Alternativa** Krátké iOS menu pro několik jednoduchých voleb.
- **Náročnost a riziko opravy** M/střední. **Závislosti** UI-001,UI-003. **Pořadí** Fáze C.
- **Akceptační kritéria** Vrstvy mají jednu interaktivní lokaci, přístupnost zachována na AX5.
- **Potřebné testy** Snapshoty, měření plochy a journey.

## UI-003 — Done u vrstev s 32bodovým obsahem

- **Priorita a kategorie** P2, UI. **Stav ověření** Potvrzen záměr layoutu. **Jistota** V.
- **Soubor a řádek** [`Sources/Design/MapControls.swift`](../../Sources/Design/MapControls.swift#L247), ř. 247. **Třída / metoda nebo property** `FloatingLayersPanel.body`.
- **Související kotvy** `Design/DesignSystem.swift:98,371`. Swift cesty bez kořenového adresáře jsou pod `Sources/`.
- **Současné chování, důkaz a příčina** Symbol zavření má frame 32×32, plain button a žádnou explicitně větší hit oblast. Label existuje.
- **Dopad na uživatele** Malý cíl pro prst.
- **Postup reprodukce** Změř AX frame a vyzkoušej zásah okraje na zařízení.
- **Očekávané chování a doporučená technická oprava** Explicitní nejméně 44×44, společná komponenta, logický VoiceOver focus.
- **Alternativa** Systémové Done v záhlaví panelu.
- **Náročnost a riziko opravy** S/nízké. **Závislosti** UI-001. **Pořadí** Fáze B/J.
- **Akceptační kritéria** Hit oblast alespoň 44×44 a alternativa ke gestu.
- **Potřebné testy** Accessibility audit, AX5, VoiceOver.

## UI-004 — Složitá navigační hierarchie

- **Priorita a kategorie** P1, UI. **Stav ověření** Návrh podložený zdrojem. **Jistota** V.
- **Soubor a řádek** [`Sources/Design/NavigationScreen.swift`](../../Sources/Design/NavigationScreen.swift#L459), ř. 459. **Třída / metoda nebo property** `NavigationScreen.topPanel / floatingMapButtons / bottomPanel`.
- **Související kotvy** `Design/NavigationScreen.swift:847,993,1162; Design/TransitNavigationView.swift`. Swift cesty bez kořenového adresáře jsou pod `Sources/`.
- **Současné chování, důkaz a příčina** Jedna View obsluhuje mapová tlačítka, rychlost, prompt, režimy, zásuvku a sekundární akce. Rozptylování je heuristický závěr.
- **Dopad na uživatele** Obtížná orientace během jízdy a podobný rám pro nesouvisející režimy.
- **Postup reprodukce** Zaznamenej aktivní prvky v jízdě, chůzi, preview a alertu v bezpečné simulaci.
- **Očekávané chování a doporučená technická oprava** Čtyři prezentace nad společnou session, jízdní prompt a ETA na pevném místě, sekundární úkony v kontextu.
- **Alternativa** Rozdělit současnou obrazovku postupně po režimech.
- **Náročnost a riziko opravy** L/vysoké. **Závislosti** NAV-001,UI-001. **Pořadí** Fáze F/G/H.
- **Akceptační kritéria** Recalculating a GPS status nezakryjí manévr a End zůstane dostupné.
- **Potřebné testy** UI všech módů, landscape, AX5 a sluneční kontrast.

## MAP-001 — Dvě implementace řízení kamery

- **Priorita a kategorie** P1, MAP. **Stav ověření** Statické riziko. **Jistota** S.
- **Soubor a řádek** [`Sources/Map/MapCanvas.swift`](../../Sources/Map/MapCanvas.swift#L145), ř. 145. **Třída / metoda nebo property** `MapCanvas / Coordinator`.
- **Související kotvy** `Map/MapCanvas.swift:315,509,631; Map/MapCameraCoordinator.swift:40; Map/NavigationMap.swift:589–650; Design/NavigationScreen.swift:1610–1800`. Swift cesty bez kořenového adresáře jsou pod `Sources/`.
- **Současné chování, důkaz a příčina** Explorer má priority a tokeny. Navigační kamera má vlastní follow, gesture a preview kontrolu. Skutečné kolize a lag neměřeny.
- **Dopad na uživatele** Možné přeskoky při recenter, rotaci, preview nebo návratu.
- **Postup reprodukce** Zapiš camera command, autoritu, generation, timestamp a rendered span. Replay pan s opožděným fit a dvěma recognizery.
- **Očekávané chování a doporučená technická oprava** Jeden kontrakt CameraIntent/CameraOwner, generace po změně autority, jeden commit do MKMapView v každém adaptéru.
- **Alternativa** Společný arbiter nad existujícími fyzickými adaptéry.
- **Náročnost a riziko opravy** L/vysoké. **Závislosti** UI-001,NAV-001. **Pořadí** Fáze C/F.
- **Akceptační kritéria** Pozdní efekt nepřeválcuje novější gesto nebo preview. Recenter na jeden tap.
- **Potřebné testy** Reducer priority, V68, fyzická plynulost.

## MAP-002 — Průsvitný koridor může připomínat dutou trasu

- **Priorita a kategorie** P1, MAP. **Stav ověření** Větev potvrzena; vzhled neověřen. **Jistota** S.
- **Soubor a řádek** [`Sources/Map/RouteOverlayManager.swift`](../../Sources/Map/RouteOverlayManager.swift#L442), ř. 442. **Třída / metoda nebo property** `RouteOverlayManager.renderer / RouteStyleSpec`.
- **Související kotvy** `Map/RouteOverlayManager.swift:125–136,462–475; Settings/MapSettings.swift:165,211; Design/RouteFlow.swift:175; Design/NavigationScreen.swift:1574`. Swift cesty bez kořenového adresáře jsou pod `Sources/`.
- **Současné chování, důkaz a příčina** .driving vykresluje native casing a plný fill. .selectedTrafficCorridor používá průsvitný fill. Výskyt dvou prázdných čar i bez fallback neověřen.
- **Dopad na uživatele** Nejasný jízdní koridor nebo nízký kontrast.
- **Postup reprodukce** A/B se stejnou geometrií, pořadí overlayů, styly/zoom/pitch, bez a s fallback/traffic.
- **Očekávané chování a doporučená technická oprava** Pevný čitelný fill ve výchozí trase, u traffic stejnou siluetu. U duté solid větve izolovat pořadí a identitu overlayů.
- **Alternativa** Transparentní režim ponechat jen s explicitní volbou a vizuálním testem.
- **Náročnost a riziko opravy** M/vysoké. **Závislosti** TRAFFIC-001. **Pořadí** Fáze E/F.
- **Akceptační kritéria** Souvislý střed v defaultu driving a walking; zachovat MKPolylineRenderer.
- **Potřebné testy** Model style, mapový screenshot na zařízení i simulátoru.

## ARCH-001 — ExplorerView a NavigationScreen kombinují UI a orchestrace

- **Priorita a kategorie** P2, ARCH. **Stav ověření** Potvrzeno. **Jistota** V.
- **Soubor a řádek** [`Sources/Design/ExplorerView.swift`](../../Sources/Design/ExplorerView.swift#L7), ř. 7. **Třída / metoda nebo property** `ExplorerView`.
- **Související kotvy** `Design/ExplorerView.swift:985,1247; Design/NavigationScreen.swift:7,1484; Design/RouteFlow.swift`. Swift cesty bez kořenového adresáře jsou pod `Sources/`.
- **Současné chování, důkaz a příčina** View vlastní stav a úlohy pro mapu, routování, hledání, radar a tranzit, přijímá externí události a mění více modelů.
- **Dopad na uživatele** Změna návratu, focusu nebo výhledu snadno zasáhne nesouvisející tok.
- **Postup reprodukce** Sestav event mapu Search → Place → Routes → Guidance → Back a sepiš mutace.
- **Očekávané chování a doporučená technická oprava** Rozdělit po doménách, UI události mapovat na příkazy a pozorovat úzké snapshoty, sdílená DI v rootu.
- **Alternativa** Ponechat coordinators a extrahovat view modely po feature.
- **Náročnost a riziko opravy** L/vysoké. **Závislosti** UI-001. **Pořadí** Fáze B.
- **Akceptační kritéria** Jedno action rozhraní na feature, testovatelné back a cancellation bez skutečného MapKit.
- **Potřebné testy** Reducer, snapshot a performance trace.

## NAV-001 — NavigationSession kumuluje odpovědnosti

- **Priorita a kategorie** P2, NAV. **Stav ověření** Potvrzená struktura. **Jistota** V.
- **Soubor a řádek** [`Sources/Navigation/NavigationSession.swift`](../../Sources/Navigation/NavigationSession.swift#L115), ř. 115. **Třída / metoda nebo property** `NavigationSession`.
- **Související kotvy** `Navigation/NavigationSession.swift:1158,1739,1858,2316; Navigation/NavigationRecovery.swift; Navigation/NavigationResourcePolicy.swift`. Swift cesty bez kořenového adresáře jsou pod `Sources/`.
- **Současné chování, důkaz a příčina** MainActor session vlastní mutable lifecycle, recovery, GPS, reroute, optimalizaci, transit, parking a clock.
- **Dopad na uživatele** Obtížná prevence regresí při background, příjezdu a souběžných editech.
- **Postup reprodukce** Trace interleaving reroute, nabídka, Stay, background, Cancel a konec session.
- **Očekávané chování a doporučená technická oprava** Ponechat facade a generation tokeny, vyčlenit polohu, transakce změn a lifecycle až po charakterizačních testech.
- **Alternativa** Zúžit API bez rozdělení lifecycle a route installation.
- **Náročnost a riziko opravy** L/vysoké. **Závislosti** TEST-001,DATA-001. **Pořadí** Fáze A/F.
- **Akceptační kritéria** Potvrzená trasa zůstane při selhání nebo zrušení volitelné úpravy. Stay přežije pohyb.
- **Potřebné testy** V68ActiveItinerary, V69LifecycleRecovery a deterministické sekvence.

## NAV-002 — Kruhové objezdy závisejí na datech

- **Priorita a kategorie** P1, NAV. **Stav ověření** Podmíněná přesnost. **Jistota** S.
- **Soubor a řádek** [`Sources/Navigation/RoundaboutResolver.swift`](../../Sources/Navigation/RoundaboutResolver.swift#L44), ř. 44. **Třída / metoda nebo property** `RoundaboutResolver.resolveDetails / countExitResult`.
- **Související kotvy** `Navigation/RoundaboutResolver.swift:88,245; Routing/AppleRoutingProvider.swift; Routing/OSRMRoutingProvider.swift:157; Routing/ValhallaRoutingProvider.swift; Design/RoundaboutIconView.swift; Navigation/NavigationVoice.swift`. Swift cesty bez kořenového adresáře jsou pod `Sources/`.
- **Současné chování, důkaz a příčina** Strukturované manévry, text a nezávislá topologie mají rozdílnou kvalitu. Chybná čísla v aktuálním buildu nepozorována.
- **Dopad na uživatele** Chybné číslo či příliš brzké Rovně by měly bezpečnostní dopad.
- **Postup reprodukce** Replay LHT/RHT, mini/turbo, neúplná topologie, obyčejná křižovatka a odbočení hned za výjezdem.
- **Očekávané chování a doporučená technická oprava** Zachovat provider maneuver a geometrii, fallback jen při jednoznačné topologii. View a hlas čtou stejný typovaný snapshot s confidence.
- **Alternativa** Bez čísla jen obecný výjezd u jistého typu; jinak pokyn providera.
- **Náročnost a riziko opravy** M/vysoké. **Závislosti** NAV-001,PROVIDER-001. **Pořadí** Fáze F.
- **Akceptační kritéria** Žádná vymyšlená čísla a předčasné Rovně v referenční sadě.
- **Potřebné testy** Roundabout replay, CS/EN TTS a iPhone start–výjezd.

## NAV-003 — Silniční metadata nemají univerzální dostupnost

- **Priorita a kategorie** P1, NAV. **Stav ověření** Podmíněná přesnost. **Jistota** S.
- **Soubor a řádek** [`Sources/RoadIntelligence/NavigationRoadIntelligence.swift`](../../Sources/RoadIntelligence/NavigationRoadIntelligence.swift#L640), ř. 640. **Třída / metoda nebo property** `NavigationRoadIntelligence`.
- **Související kotvy** `RoadIntelligence/ManeuverLaneResolver.swift; RoadIntelligence/SpeedLimits.swift; RoadIntelligence/RoadObjectsEngine.swift`. Swift cesty bez kořenového adresáře jsou pod `Sources/`.
- **Současné chování, důkaz a příčina** Síťová topologie, aktuální way a region rozhodují o průběžných limitech a objektech. Výstup s pruhy a cedulemi závisí i na nativních datech providera.
- **Dopad na uživatele** Riziko chybného limitu na paralelní vozovce nebo chybějícího pruhu.
- **Postup reprodukce** Paralelní vozovky, podmíněný limit, nedostupná data, jízda rovně přes sjezd.
- **Očekávané chování a doporučená technická oprava** Zobrazovat metadata s provenance a threshold, confidence sjednotit pro audio i UI. Native Valhalla lanes zachovat.
- **Alternativa** Skrýt při nízké confidence nebo nejisté cestě.
- **Náročnost a riziko opravy** M/vysoké. **Závislosti** PROVIDER-001,NAV-001. **Pořadí** Fáze F.
- **Akceptační kritéria** Pruh při jízdě rovně zobrazit jen s doloženou vazbou, neznámý limit zůstane neznámý.
- **Potřebné testy** RoundaboutLaneAndRoadObjectsV62Tests, V67LaneGuidanceTests, replay LHT/RHT.

## NAV-004 — Tunel, opačný směr a chůze vyžadují profilové ověření

- **Priorita a kategorie** P1, NAV. **Stav ověření** Neověřeno na zařízení. **Jistota** S.
- **Soubor a řádek** [`Sources/Navigation/NavigationProgress.swift`](../../Sources/Navigation/NavigationProgress.swift#L34), ř. 34. **Třída / metoda nebo property** `NavigationProgress / mode rules`.
- **Související kotvy** `Navigation/NavigationMotion.swift:62; Navigation/RouteGeometryIndex.swift:23,285; Navigation/NavigationLocationProvider.swift:107`. Swift cesty bez kořenového adresáře jsou pod `Sources/`.
- **Současné chování, důkaz a příčina** Režimy mají samostatné prahy a pěší koridor. Přesnost heuristik v terénu chybí.
- **Dopad na uživatele** Falešný reroute, skok šipky, nebo nejasná poloha v tunelu.
- **Postup reprodukce** Přehraj špatný GPS, chodník, odbočení, tunel, otočku a paralelní komunikace.
- **Očekávané chování a doporučená technická oprava** Vykazovat measured/matched/estimated/stale samostatně, kalibrovat podle režimu. V tunelu omezeně odhadovat.
- **Alternativa** Poslední důvěryhodná poloha s jasným stavem.
- **Náročnost a riziko opravy** M/vysoké. **Závislosti** NAV-001,TEST-001. **Pořadí** Fáze G.
- **Akceptační kritéria** Při nedostatku dat žádná falešná přesnost; jeden chybný vzorek nevyvolá reroute.
- **Potřebné testy** V63PedestrianMapMatching, NavigationAccuracy a pozdní fixy.

## NAV-005 — Cycling potřebuje kvalifikaci guidanci

- **Priorita a kategorie** P2, NAV. **Stav ověření** Částečná dostupnost. **Jistota** V.
- **Soubor a řádek** [`Sources/Routing/CompositeRoutingProvider.swift`](../../Sources/Routing/CompositeRoutingProvider.swift#L76), ř. 76. **Třída / metoda nebo property** `CompositeRoutingProvider.providerOrder`.
- **Související kotvy** `Routing/AppleRoutingProvider.swift:6,57; Routing/OSRMRoutingProvider.swift:73; Navigation/NavigationMotion.swift:62`. Swift cesty bez kořenového adresáře jsou pod `Sources/`.
- **Současné chování, důkaz a příčina** Cycling má Valhalla a dostupnost Apple podmíněnou runtime. OSRM omezen na driving. UI sdílí navigační rám.
- **Dopad na uživatele** Na starším OS záleží na externím providerovi; režim nedokládá bezpečnou projízdnost.
- **Postup reprodukce** S iOS 18 a novějším OS stubuj větve a projeď hranici, pěší zákaz a cyklostezku.
- **Očekávané chování a doporučená technická oprava** Samostatné UX pro tempo a bezpečnost a kontrakt cycling capability.
- **Alternativa** Do kvalifikace jasně označit scope cycling guidance.
- **Náročnost a riziko opravy** M/střední. **Závislosti** PROVIDER-001,UI-004. **Pořadí** Fáze G.
- **Akceptační kritéria** Výpadek cykloprovideru nemění mód na walking nebo driving.
- **Potřebné testy** Provider contract a cyklistické replay.

## TRAFFIC-001 — Strukturovaná doprava má omezené pokrytí

- **Priorita a kategorie** P1, TRAFFIC. **Stav ověření** Potvrzený rozsah. **Jistota** V.
- **Soubor a řádek** [`Sources/Map/GlobalTrafficProviders.swift`](../../Sources/Map/GlobalTrafficProviders.swift#L544), ř. 544. **Třída / metoda nebo property** `GlobalTrafficCoordinator.traffic(for:mode:)`, `AutobahnOpenTrafficProvider` a `TomTomTrafficProvider`.
- **Související kotvy** `Map/GlobalTrafficProviders.swift:445,579; Map/TrafficRenderingEngine.swift:72,155; Design/NavigationScreen.swift:1484`. Swift cesty bez kořenového adresáře jsou pod `Sources/`.
- **Současné chování, důkaz a příčina** Německý adaptér zkouší omezené koridory, TomTom používá klíč. MapKit showsTraffic je vrstva bez segmentových hodnot pro aplikaci.
- **Dopad na uživatele** Absence barvy neznamená volno, ETA bez live údajů musí být čitelná.
- **Postup reprodukce** CZ/DE/US, bez klíče, partial/stale a zakázaná vrstva se stubem.
- **Očekávané chování a doporučená technická oprava** Samostatné zobrazení stavu vrstvy a zdroje odhadu, coverage s provenance a časem.
- **Alternativa** Apple vizuální vrstva bez tvrzení o strukturovaném provozu.
- **Náročnost a riziko opravy** M/vysoké. **Závislosti** MAP-002,PROVIDER-001. **Pořadí** Fáze E/F.
- **Akceptační kritéria** Dostupné/částečné/zastaralé/nedostupné, žádné simulované kolony.
- **Potřebné testy** TrafficRenderingEngineTests, stale a cross-border.

## RADAR-001 — Radar závisí na směru, aktuálnosti a audiu

- **Priorita a kategorie** P1, RADAR. **Stav ověření** Zařízení neověřeno. **Jistota** S.
- **Soubor a řádek** [`Sources/RoadIntelligence/RadarLayerStore.swift`](../../Sources/RoadIntelligence/RadarLayerStore.swift#L91), ř. 91. **Třída / metoda nebo property** `RadarLayerStore.configure / update / accept`.
- **Související kotvy** `RoadIntelligence/RadarLayerStore.swift:119,246; RoadIntelligence/RadarEnforcement.swift; Navigation/NavigationVoice.swift:146`. Swift cesty bez kořenového adresáře jsou pod `Sources/`.
- **Současné chování, důkaz a příčina** Mapa je nezávislá na warning categories. Zdroj OSM má proměnlivé pokrytí a prvek bez směru nemusí být vhodný pro hlas.
- **Dopad na uživatele** Záměna mapy za garanci výstrah, zmeškání nebo falešné hlášení.
- **Postup reprodukce** Projdi směry, Free Drive, busy speech, úsek a přeshraniční režim s mock clock.
- **Očekávané chování a doporučená technická oprava** Zachovat nezávislý souhlas a explicitní pending pro busy, map-only neznámý směr, stáří a regionální politiku.
- **Alternativa** Do fyzického QA označit dostupnost upozornění.
- **Náročnost a riziko opravy** M/vysoké. **Závislosti** NAV-003,PROVIDER-001. **Pořadí** Fáze F.
- **Akceptační kritéria** Warning type neskrývá mapu, neznámý směr nehlásí, nedoručit po projetí.
- **Potřebné testy** V7RadarEngine, cestovní replay a audio matrix.

## DATA-001 — Záloha má omezený rozsah

- **Priorita a kategorie** P1, DATA. **Stav ověření** Architektonické riziko. **Jistota** V.
- **Soubor a řádek** [`Sources/Persistence/LibraryImportExport.swift`](../../Sources/Persistence/LibraryImportExport.swift#L41), ř. 41. **Třída / metoda nebo property** `LocalLibrary.exportArchiveData / commitImport`.
- **Související kotvy** `Persistence/LocalLibrary.swift:199,233,566; Routing/RouteLibrary.swift:30,294; Navigation/NavigationRecovery.swift:394`. Swift cesty bez kořenového adresáře jsou pod `Sources/`.
- **Současné chování, důkaz a příčina** Places, recents, routes, transit favorites, settings a recovery mají různé klíče a schema lifecycle. Export LocalLibrary má omezený rozsah.
- **Dopad na uživatele** Přejmenování klíčů nebo očekávání plné zálohy ohrožuje historii a knihovnu.
- **Postup reprodukce** Založ záznamy ve všech skupinách, exportuj a restauruj v test sandboxu.
- **Očekávané chování a doporučená technická oprava** Nejdřív schema-contract a inventory manifest, zachovat klíče. Případná V3 write-new/read-back/verify-then-switch, zachovat starý blob.
- **Alternativa** Zachovat formáty a redesignovat UI nad adaptérem.
- **Náročnost a riziko opravy** M/vysoké. **Závislosti** TEST-001. **Pořadí** Fáze A/I.
- **Akceptační kritéria** Stará, poškozená i future schema jsou chráněny; rozsah exportu je jasný.
- **Potřebné testy** V1/V2/future, duplicate/merge/replace, restart a rollback.

## DATA-002 — Import dekóduje uživatelský archiv na prezentační cestě

- **Priorita a kategorie** P2, DATA. **Stav ověření** Statické riziko. **Jistota** S.
- **Soubor a řádek** [`Sources/Persistence/LibraryImportExport.swift`](../../Sources/Persistence/LibraryImportExport.swift#L54), ř. 54. **Třída / metoda nebo property** `LocalLibrary.previewImport / commitImport`.
- **Související kotvy** `Persistence/LibraryImportExport.swift:229; Design/SavedPlacesView.swift; Persistence/PersistenceGuard.swift`. Swift cesty bez kořenového adresáře jsou pod `Sources/`.
- **Současné chování, důkaz a příčina** Preview provádí JSONSerialization a element-by-element decode před commitem a zálohou v defaults.
- **Dopad na uživatele** Možný zásek při otevření většího souboru.
- **Postup reprodukce** Měř 100, 1 000 a hraniční velikost záznamů, ověř cancel a overwrite.
- **Očekávané chování a doporučená technická oprava** Validovat immutable preview mimo MainActor a provést jediný commit se stejnou revizí dat.
- **Alternativa** Ponechat synchronní malá data se změřeným limitem.
- **Náročnost a riziko opravy** M/střední. **Závislosti** DATA-001,PERF-001. **Pořadí** Fáze I/J.
- **Akceptační kritéria** Chybný velký import drží stav, během validace je Back dostupné.
- **Potřebné testy** Hranice limitů, NS file URL a Time Profiler.

## PERF-001 — Mapový update a redraw potřebují profil

- **Priorita a kategorie** P2, PERF. **Stav ověření** Statické riziko. **Jistota** S.
- **Soubor a řádek** [`Sources/Design/NavigationScreen.swift`](../../Sources/Design/NavigationScreen.swift#L1539), ř. 1539. **Třída / metoda nebo property** `NavigationScreen.redraw`.
- **Související kotvy** `Map/RouteOverlayManager.swift:191,300; Map/DrivingRoutePaint.swift:13; Map/NavigationMap.swift:589`. Swift cesty bez kořenového adresáře jsou pod `Sources/`.
- **Současné chování, důkaz a příčina** SwiftUI aktualizace a synchronizace MKMapView zahrnují konstrukci obsahu a reconciliation s diff guards. FPS a alokace neznámé.
- **Dopad na uživatele** Při dlouhé trase, GPS a hustých bodech může klesat plynulost.
- **Postup reprodukce** Instrumentuj fix → projection → draw, map overlay churn, recenter a long trip v Release.
- **Očekávané chování a doporučená technická oprava** Svázat rebuild s revizí skutečných dat, geometrie mimo UI pouze jako datové hodnoty. MainActor pro UIKit.
- **Alternativa** Omezit četnost pouze po profilu.
- **Náročnost a riziko opravy** M/střední. **Závislosti** MAP-001,NAV-001. **Pořadí** Fáze J.
- **Akceptační kritéria** Fix bez změny geometrie zachová overlay IDs, získat p50/p95 s reprodukovatelnou metodikou.
- **Potřebné testy** Profil dlouhé trasy, city stress a V68 preview render identity.

## PROVIDER-001 — Veřejné demo služby nemají kvalifikovaný provozní profil

- **Priorita a kategorie** P1, PROVIDER. **Stav ověření** Potvrzeno. **Jistota** V.
- **Soubor a řádek** [`Sources/Routing/ValhallaRoutingProvider.swift`](../../Sources/Routing/ValhallaRoutingProvider.swift#L25), ř. 25. **Třída / metoda nebo property** `ValhallaRoutingProvider.init / endpoint`.
- **Související kotvy** `Routing/OSRMRoutingProvider.swift:21; Routing/ItineraryOptimizer.swift:412,522; Search/OpenDataPlaceProvider.swift:251; RoadIntelligence/OverpassRoadData.swift:16`. Swift cesty bez kořenového adresáře jsou pod `Sources/`.
- **Současné chování, důkaz a příčina** Defaulty míří na externí provozovatele; MIT source a veřejná URL samy o sobě nezajišťují podmínky, pokrytí ani dostupnost.
- **Dopad na uživatele** Routing/search mohou pod zatížením degradovat bez čitelného důvodu.
- **Postup reprodukce** Offline stub 429/5xx/invalid JSON, ověř registr provozovatelů a agregovanou zátěž.
- **Očekávané chování a doporučená technická oprava** Capability registry s povolením, kvótou, fresh/stale a regiony. Kvalifikované endpointy nebo vlastní instance.
- **Alternativa** Preferovat Apple v kompatibilních režimech, omezit nekvalifikovaný adaptér.
- **Náročnost a riziko opravy** L/vysoké. **Závislosti** SEC-001,TRANSIT-003. **Pořadí** Fáze A/H.
- **Akceptační kritéria** Release adaptér má vlastníka, podmínky, attribution, budget a zobrazenou dostupnost.
- **Potřebné testy** Provider contracts, offline CI a malý ruční live check po kvalifikaci.

## SEC-002 — Sdílení polohy vyžaduje souhrnnou dokumentaci

- **Priorita a kategorie** P1, SEC. **Stav ověření** Potvrzen tok; posouzení otevřené. **Jistota** V.
- **Soubor a řádek** [`Sources/Routing/TransitousRoutingProvider.swift`](../../Sources/Routing/TransitousRoutingProvider.swift#L90), ř. 90. **Třída / metoda nebo property** `TransitousRoutingProvider.makeURL`.
- **Související kotvy** `Resources/PrivacyInfo.xcprivacy; Routing/ValhallaRoutingProvider.swift; Search/OpenDataPlaceProvider.swift:243; Map/GlobalTrafficProviders.swift:461; Navigation/NavigationEventLog.swift:361`. Swift cesty bez kořenového adresáře jsou pod `Sources/`.
- **Současné chování, důkaz a příčina** Routing posílá start a cíl, search oblast/dotaz, traffic může poslat souřadnice. Prázdný collected data v manifestu není analýza retention.
- **Dopad na uživatele** Uživatel nemusí rozumět, kam odchází trasa a co obsahuje export diagnostiky.
- **Postup reprodukce** Zmapuj request fields při každé volbě bez zachycení cizích dat. Prověř redakci exportu.
- **Očekávané chování a doporučená technická oprava** Inventář účelů a retention per provider, transparentní popis, bezpečné nastavení exportu, validovat manifest vůči skutečným účelům.
- **Alternativa** Citlivé volitelné toky vypnout do uzavření posouzení.
- **Náročnost a riziko opravy** M/střední. **Závislosti** SEC-001,PROVIDER-001. **Pořadí** Fáze A/J.
- **Akceptační kritéria** Citlivé hodnoty nejsou v běžných logách, dokumentace a runtime toky se shodují.
- **Potřebné testy** Snapshot privacy exportu, transportní test s redakcí.

## TEST-001 — Smoke a fixtures mají omezený důkaz

- **Priorita a kategorie** P1, TEST. **Stav ověření** Potvrzeno CI a zdrojem. **Jistota** V.
- **Soubor a řádek** [`UITests/ReleaseSmokeTests.swift`](../../UITests/ReleaseSmokeTests.swift#L8), ř. 8. **Třída / metoda nebo property** `ReleaseSmokeTests`.
- **Související kotvy** `Tests/LiveNavigationAccuracyTests.swift:9,78; scripts/test-ios.sh:38; .github/workflows/full-verification.yml`. Swift cesty bez kořenového adresáře jsou pod `Sources/`.
- **Současné chování, důkaz a příčina** Release smoke testuje spuštění, základní povrchy a planner. Live je podmíněný či skip. V7 předchozí full job skončil na quality gate.
- **Dopad na uživatele** Náhodná nebo neaktivní integrace může projít smoke testem.
- **Postup reprodukce** Spáruj job log, xcresult a scénář; odliš retry, skip a skutečný assertion.
- **Očekávané chování a doporučená technická oprava** Datové kontrakty, deterministické replay, multi-device UI a fyzické checklisty, zachovat oba release smoke.
- **Alternativa** Kvalifikovat omezené vydání s explicitním scope důkazů.
- **Náročnost a riziko opravy** M/střední. **Závislosti** BUILD-001. **Pořadí** Fáze A/J.
- **Akceptační kritéria** Kritický systém má negativní případ a test dat, flake má jméno/první selhání.
- **Potřebné testy** Unit, UI, Release smoke, online ruční check, iPhone matrix.

## BUILD-001 — Evidence je rozdělená mezi config, workflow a dokumentaci

- **Priorita a kategorie** P2, BUILD. **Stav ověření** Potvrzeno CI a zdrojem. **Jistota** V.
- **Soubor a řádek** [`project.yml`](../../project.yml#L14), ř. 14. **Třída / metoda nebo property** `CURRENT_PROJECT_VERSION / schemes`.
- **Související kotvy** `.github/workflows/fast-ipa.yml; .github/workflows/full-verification.yml; scripts/validate-ipa.py`. Swift cesty bez kořenového adresáře jsou pod `Sources/`.
- **Současné chování, důkaz a příčina** 48 se definuje ručně. Fast validuje package bez testů, Full má gate a samostatný SHA. Runner používá pevnou cestu Xcode.
- **Dopad na uživatele** Přesný testovaný commit nebo podpis instalace se může zaměnit za číslo buildu.
- **Postup reprodukce** Porovnej manifest, git SHA a simulator/job inputs, připrav partial a proveď dry-run.
- **Očekávané chování a doporučená technická oprava** Evidence per SHA s mandatory result count, hold flake, SDK a installed signature zvlášť.
- **Alternativa** Ruční build number s pre-release checkem monotonicity.
- **Náročnost a riziko opravy** S/nízké. **Závislosti** TEST-001. **Pořadí** Fáze K.
- **Akceptační kritéria** Pouze plné prokázané ověření vytvoří Verified; Fast obsahuje build manifest.
- **Potřebné testy** Offline test scripts, dry-run manifestů a budoucí fáze K.

## DIST-001 — Lock a sideload lifecycle vyžadují fyzický důkaz

- **Priorita a kategorie** P1, DIST. **Stav ověření** Zařízení neověřeno. **Jistota** S.
- **Soubor a řádek** [`Resources/Info.plist`](../../Resources/Info.plist#L16), ř. 16. **Třída / metoda nebo property** `UIBackgroundModes / When In Use`.
- **Související kotvy** `Navigation/NavigationLocationProvider.swift:60,107; Navigation/NavigationSession.swift:418; Navigation/NavigationVoice.swift:226`. Swift cesty bez kořenového adresáře jsou pod `Sources/`.
- **Současné chování, důkaz a příčina** Deklarace location/audio a configure umožní zamýšlený režim podle iOS. Force quit a chování hosta otevřené.
- **Dopad na uživatele** Ztráta průběhu nebo hlasu při zamčeném telefonu.
- **Postup reprodukce** Nativní instalace vs SideStore vs LiveContainer na iPhone 14 s permission, Bluetooth a dlouhým lockem.
- **Očekávané chování a doporučená technická oprava** Fyzická akceptace podle metody instalace, při návratu kontrolovaný recovery. Respektovat sandbox a systémová oprávnění.
- **Alternativa** Deklarovat podporu pouze pro fyzicky otestované scénáře.
- **Náročnost a riziko opravy** M/vysoké. **Závislosti** NAV-001,TEST-001. **Pořadí** Fáze J/K.
- **Akceptační kritéria** Free Drive se na pozadí ukončí, navádění/recovery a audio prokaž v konkrétním scénáři.
- **Potřebné testy** iPhone 14, iOS 18/novější, lock, suspend, terminate, audio interruptions.

## DOC-001 — Historická a aktuální evidence se mísí

- **Priorita a kategorie** P3, DOC. **Stav ověření** Potvrzeno. **Jistota** V.
- **Soubor a řádek** [`README.md`](../../README.md#L5), ř. 5. **Třída / metoda nebo property** `README / release index`.
- **Související kotvy** `HANDOVER.md:3; docs/PROJECT_STATUS.md; docs/V7_RADAR_ENGINE_PUBLIC_TRANSPORT.md`. Swift cesty bez kořenového adresáře jsou pod `Sources/`.
- **Současné chování, důkaz a příčina** README začíná V4.1 a V4, handover má V7 Final následovaný starším V7 se stavem otevřené Premium UI.
- **Dopad na uživatele** OpenCode může použít starší výsledek nebo opakovat uzavřenou opravu.
- **Postup reprodukce** Porovnej čtení od README a od HEAD s posledním manifestem.
- **Očekávané chování a doporučená technická oprava** Index Current / Historical a evidence po SHA, zachovat historické výstupy.
- **Alternativa** Aktuální odkazy v jednom kořenovém release statusu.
- **Náročnost a riziko opravy** S/nízké. **Závislosti** BUILD-001. **Pořadí** Fáze K.
- **Akceptační kritéria** Nový agent najde stav verzí, chyb a device QA z jediného vstupu.
- **Potřebné testy** Ověření relativních odkazů a metadat artefaktů.

## LOC-001 — České překlady mají konfliktní duplicitní klíče

- **Priorita a kategorie** P2, lokalizace. **Stav ověření** potvrzený obsah resource souborů, zvolený runtime překlad se neměřil. **Jistota** vysoká.
- **Soubor a řádky** [`Resources/cs.lproj/Localizable.strings`](../../Resources/cs.lproj/Localizable.strings#L11), ř. 11–13, 1094–1095 a 1355. **Třída / metoda nebo property** lokalizační klíče `Fuel`, `Parking`, `EV charging`.
- **Související soubory** [anglický catalog](../../Resources/en.lproj/Localizable.strings#L11) a [`NavigationPlaceActionSheet`](../../Sources/Design/NavigationPlaceActionSheet.swift#L260).
- **Současné chování, důkaz a příčina** Česká verze má 62 duplicitních klíčů, z nich 23 s odlišnou hodnotou. Například `Fuel` má hodnoty „Čerpací stanice“ a „Palivo“. Úplný počet zahrnuje i klíče, které nemusí být aktuálně dosažitelné. Anglické zdrojové klíče mohou fungovat jako fallback, samotný rozdíl množin nepředstavuje prokázaný vizuální defekt.
- **Dopad na uživatele** Sdílený klíč může použít jiný kontextový termín v search, nastavení nebo navigaci; potenciální výskyt v konkrétní obrazovce ověřit.
- **Postup reprodukce** Na macOS zkompilovat oba resources, ověřit vyhledávací a navigační kontext v cs a porovnat terminologii v obou obrazovkách.
- **Očekávané chování a doporučená technická oprava** Každý klíč má jednu hodnotu za jazyk. Pokud stejný anglický text vyžaduje dvě české varianty, použij oddělené významové klíče a doplň CS/EN společně.
- **Alternativa** Začít odstraněním pouze identických duplicit a řešit konflikt podle testovaných call sites ve fázích B–J.
- **Náročnost a riziko opravy** S / střední. **Závislosti** UI-003, TEST-001. **Pořadí** B/J.
- **Akceptační kritéria** Žádné konfliktní duplicity, dokumentovaný fallback pro identický EN text a kategorie s věcně správnými českými labely.
- **Potřebné testy** Ordinal statický check, Xcode compiled strings a UI journeys pro cs/en, text s placeholdery a accessibility labels.
