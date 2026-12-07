# Nova Maps — kompletní návrh UI/UX 2.0

Návrh pro OpenCode nad V7 Final. Současný stav je odvozen ze SwiftUI a UIKit cest. Proporce a wireframy jsou návrhové. Fyzická ergonomie, čitelnost na slunci, vykreslení a skutečné dotykové rámečky mimo explicitní layout potřebují iPhone. Priorita UI je P1, vazby jsou v [registru](NOVA_MAPS_ISSUE_REGISTER.md).

## 1. Informační architektura

**Zvolit jednu mapovou scénu s jediným kontextovým spodním panelem.** Základní domov je mapa. Primární karty jsou Hledání → Výsledky → Místo → Plán a Knihovna → Detail. Stisk Start otevře režimovou navigaci. Systémové modály slouží importu/exportu, Look Around, oprávněním a skutečně blokující volbě. List zachovává scroll, batch a keyboard intent podle explicitního Back. Důležité akce leží ve spodní třetině. Mapové měřítko, logo a attribution zůstávají dosažitelné v odkryté části mapy. Při úplném otevření nastavení nebo knihovny, kde skrytí mapy zlepší úlohu, se uloží viewport a obnoví po návratu. Hlavní kontext vlastní současně jen jednu spodní plochu.

| Varianta | Použití | Dopad |
|---|---|---|
| Floating buttons | Recenter; kompas jen při relevantním směru/rotaci. | Rychlé a mapové. Více než dva cíle zakrývá mapu a roztříští hierarchii. |
| Bottom sheets | Jediný adaptivní panel pro hledání, detail, plán, vrstvy a další kontexty. | Mapa viditelná a palec dole. Nutný kontrakt gest, klávesnice a safe area. |
| Bottom navigation | Bez permanentního tab baru. Knihovna a Nastavení mají viditelné vstupy z Home. | Větší mapa. Návrat k primárním kontextům musí být stálý a srozumitelný. |
| Contextual toolbar | Back, název a maximálně jedna pomocná akce v záhlaví. | Posiluje orientaci a možnost ukončit úkol; v navigaci zbytečně nerozšiřovat. |
| Native menus | Méně časté akce, orientace, sort, share a pokročilé nastavení. | Šetří místo, discoverability zajistí textový název a symbol, ne samostatné tajné gesto. |
| Segmented controls | Drive/Walk/Bike/Transit pouze v planneru, s alternativním řádkovým layoutem na AX5. | Jasná volba režimu. Při větším textu vodorovné zhuštění ztrácí čitelnost. |
| Search-first | Rychlý vstup na spodku mapy. Po focusu dočasně dominují nedávné a návrhy. | Typický začátek cesty bez zakrytí mapy na Home. |
| Gesture-based navigation | Pinch/pan, přesun panelu a swipe preview jako doplněk k tlačítkům. | Rychlé pro znalé, explicitní VoiceOver a tlačítkové alternativy zachovají discoverability. |

### Umístění důležitých prvků

| Funkce | Současné umístění a viditelnost | Nové umístění | Akce |
|---|---|---|---|
| Search Maps / Clear / Close | `ExplorerView.searchBar`, spodní panel, clear po textu, X v search | Spodní primární vstup, při focusu jeden řádek Zpět, pole a Clear | Zachovat a sjednotit |
| Submit / Show results / Expand / Show all | Klávesnice, `SearchContents` v kompaktním výsledku a po clusteru | Klávesnice nebo potvrzení kategorie, seznam v medium, cluster vlastní výběr v témže panelu | Sloučit |
| Search this area / Wider / Retry | Nad mapou, toggle v browse a tlačítka v empty/error | Po změně mapy jediná akce v záhlaví výsledků; širší jen při prázdném seznamu | Sloučit a kontextualizovat |
| Piny, kategorie, produktové zkratky | Kategorie v Home i návrzích, pins pod panelem a v clusteru | Kategorie pod focusem search, pin a list sdílí jeden selection ID | Přesunout/sloučit |
| Poloha | `MapControls` rail, guidance `floatingMapButtons` | Spodní okraj odkryté mapy, jedna ikonová akce s label a stavem | Zachovat a sjednotit |
| Kompas a 2D/3D | Samostatné rail ikony, kompas ve guidance | Kompas při rotaci, jedno klepnutí North up; 2D/3D ve Vrstvách s volbou guidance orientace v nabídce | Kontextualizovat/přesunout |
| Vrstvy / styly / doprava | `FloatingLayersPanel`, `LayersView`, guidance drawer | Záhlaví Home, navigační možnosti → stejný panel. Style, traffic, transit, radar samostatně | Sloučit |
| Routes / režimy | `quickActions`, detail, `RoutePlannerPanel.modePicker` | Trasa v Home a detailu, režimy jen v planneru | Zachovat s kontextem |
| Uložené / Settings / Free Drive | Home quick actions, Settings ozubené kolo vedle search | Home textové zkratky Trasa a Knihovna, Settings v záhlaví Knihovny nebo Home menu, Free Drive v Trasa nabídce | Přesunout |
| Historie | `SearchContents.browse` a `SavedPlacesSheet.historySection` | Poslední hledání v search, kompletní historie v Knihovna | Sloučit datový zdroj |
| Detail Trasa / Save / Share / Call / Open in Maps | `PlaceDetailView.actionBar` a sekce níže | Trasa prominentně, Uložit sekundární, Share/Call/Web/Open jen podle dat v menu nebo informačním řádku | Zachovat a přesunout |
| Plán, volba alternativ, ETA badge, Start | `RoutePlannerPanel`, `RoutePreviewContents`, overlay `RouteMarkerAnnotation` | Stabilní řádky trasy, tap karty či pinu vybere stejný ID. Jeden Start v patě | Sloučit a zachovat |
| Mezicíl, reverse, lock, detail, optimize, import | Waypoints, per-row menu, optimization sheets a Knihovna | + Zastávka přímo v itineráři, zbytek v nabídce odpovídajícího řádku nebo Trasy | Kontextualizovat |
| Preview a návrat | Swipe v instrukci, CTA v preview, overview zvlášť | Pokyn s pojmenovanou akcí Další krok; Preview toolbar Předchozí/Další a Zpět k navigaci | Sloučit a zachovat |
| Mute, Repeat, orientace, overview | `floatingMapButtons` i drawer | Volby v guidance; Mute přímo, pokud aktivní audio. Overview v nabídce a kontextově po doteku trasy | Přesunout |
| Stops & itinerary, faster, skip, Stay, Resume | Zásuvka, stavové karty a nabídkové panely | Jeden itinerary stack; stavový banner či akce jen při příslušné události | Kontextualizovat |
| End navigation | Rozšířená zásuvka a některé stavové větve | Stabilní CTA v jízdní patě nebo v jediných Volbách, bez hledání ve vrstvě mapy. Voľbu potvrdit při ztrátě aktivního guidance kontextu | Sloučit |
| Transit departures, favorite, lines, trip | Stop pin → detail → řádek odjezdu → trip; favorites jinde | Cesta stop pin → Odjezdy s default; favorite v hlavičce, linka jako zobrazená sekce | Zachovat a zkrátit |
| Radar refresh, info a alert preference | Vrstva, radar detail, radar settings a diagnostics | Vrstvy → Radary a kontextová informace. Kategorie upozornění v Guidance settings, nezávislé | Přesunout |
| Náhled mapového stylu a Done | `MapStylePreviewCard` a 32pt obsah Done v `FloatingLayersPanel` | Společný mapový panel s 44pt Zpět a celé řádky stylu | Nahradit |
| Diagnostic export, sim controls, interní setup | Settings / navigation drawers / sim stav | Pokročilé → Diagnostika; simulace a fixtures výhradně v testovacím/development kontextu podle skutečných feature flags | Přesunout/kontextualizovat |

## 2. Inventura obrazovek a stavů

V tabulce je u každého kontextu dnešní základ a konkrétní návrh. Všechny názvy View jsou pod `Sources/Design`, není-li uvedeno jinak.

| Obrazovka nebo stav | Dnes a vlastník | Problém / dispozice 2.0 |
|---|---|---|
| Hlavní mapa `browse` | `ExplorerView` a `ExplorerPresentation`, `MapEngine`, rail a spodní Home | Přebytek rovnocenných zkratek. Nahoře volitelný stav oblasti, mapa a poblíž panelu recenter/kompas. Pata hledání, Trasa a Knihovna. |
| Hledání `searchActive` | `ExplorerView.searchBar`, `SearchContents`, `SearchEngine` a focus | Stávající Clear a X mají rozdílné účely. Nově Zpět, field, Clear, pod tím nedávné, kategorie a následně návrhy. |
| Výsledky a cluster | `SearchContents`, `PlaceSelectionCoordinator`, `SearchMapMarkers`, compact po více výsledcích | Prostřední detent ukáže výsledky, stejný batch piny, jasný výběr, Search this area po pohybu. |
| Místo, POI, dropped pin | `PlaceDetailView`, `MapSelection`, `PlaceDetailService` a enrichment | Často dlouhý detail s více akcemi a sheets. Medium jméno/zdroj/otevřeno/Trasa/Uložit, detailní karty až po rozšíření. |
| Editace uloženého místa, share, fotky a Look Around | Modální větve `PlaceDetailView`, systémové a vlastní View | Místa a média zachovat; úprava v panelu s vlastním draft, systémové sdílení a Look Around jako modály; provenance fotek a label. |
| Měření | `ExplorerView.measurementBar`, `MapEngine` | Gestem dosažitelné a nesnadno objevitelné. Přístup z menu pinu, ve spodku hodnota, Reset a Hotovo. |
| Plán trasy | `RoutePlannerPanel`, `RoutePlanningSession`, `RouteFlow`, preference a čas | Duplicity Fit/Calculate a varovné stavy. Pole odkud/kam, + Zastávka, režim a výsledky živé až po potvrzených inputs. Výpočet má jedinou primární akci. |
| Dopravní prostředek | `RoutePlannerPanel.modePicker`, `RouteMode` | Čtyři režimy ukázat s label, unavailable vysvětlit stručně, veškeré pokračování v témže panelu. |
| Map pick/waypoint editor/detail | `RouteWaypointEditor`, `RouteWaypointDetailsView`, map pick režim v Explorer | Editor dědí query a draft revizi, Back zruší jen rozpracovanou editaci. Map pick má připnuté Potvrdit bod a návrat. |
| Optimalizace a časový plán | `RouteOptimizationControl`, `OptimizationComparisonView`, `TripScheduleSummaryView` | Zobraz zdroj matice, okna a použitá omezení. Náhled jako subview, potvrzení do stejného plánu. |
| Alternativy a navigační kroky | `RoutePreviewContents`, `RouteManeuversView`, `RouteOverlayManager` | Výběr se synchronizuje mezi mapou a kartou, jedna patička Start. Kroky uložit do detailu právě vybrané trasy. |
| Auto active, další manévr a lane/sign | `NavigationScreen`, `NavigationSession`, `RoundaboutIconView`, `LaneGuidanceStripView`, `HighwaySignboardView` | Krátký horní prompt, lane nad mapou jen při kvalifikaci, ETA dole, rychlost/limit v relevantním rohu. |
| Preview / overview | `NavigationScreen` a `ManeuverPreviewIndex`, own camera policy | Jasně odlišit živý a náhledový manévr, ruční zoom zůstává, persistentní Zpět k navigaci. |
| Odhad polohy, přepočet, pause, mismatch, arrival | `NavigationScreen.stateActions`, `NavigationSession` | Jediná stavová zóna, stávající přijatá trasa zůstává viditelná. GPS/reroute nikdy nevypadají jako ukončený guidance. |
| Aktivní mezicíl / podél trasy | `NavigationStopEditor`, `NavigationStopDetailsView`, `NavigationPlaceActionSheet` | Rekontextualizovat do otevřených Volby → Itinerář, úpravu zobrazit pending, Stay zůstane explicitní, přístup k přidání nového cíle. |
| Chůze | `NavigationScreen` mode-specific části, `NavigationSession` | Severní orientace, jedno velké Otočit, následující ulice/chodník, pěší metrika, nejistota heading viditelná. Bez rychloměru a highway dat. |
| Cyklistika | `NavigationScreen` nad cycling profile | Samostatný velký cue, kvalifikované body trasy, čas a vzdálenost, minimum akcí v jízdě a bez automobilových štítků. |
| Free Drive | `NavigationScreen` dole Find a destination, speed a road context | Zachovat Foreground, žádné prázdné ETA, spodní Hledat cíl a Ukončit. |
| Tranzit plán a filtry | `RoutePlannerPanel`, `TransitRoutePreferencesView`, `TransitousRoutingProvider` | Vedle režimu času oddělit příjezd/odjezd. Linky a přestupy mají typed timeline a indikaci plán/živě. Filtry edit draft → Apply. |
| Tranzit guidance | `TransitNavigationView`, `TransitTimeline`, `TransitNavigationTracker` | Primární další událost, čas, linka, nástupiště. Stav nepotvrzený/zmeškaný, akce Potvrdit a Nové spojení. |
| Transit vrstvy, stop a Lines | `TransitLayerStatusPill`, `TransitStopDetailView`, `TransitLinesView` | Stav pokrytí v záhlaví, při tapu na stop rovnou Odjezdy. Stáří, scheduled/predicted, očíslování bez falešného nástupiště. |
| Trip details / favorites | `TransitTripDetailsView`, `TransitFavoritesView`, transit favorites store | Stejný panel, sekce Odjezdy a Linky, záznamy trip s přístupným Back; favorita uložit jedním krokem. |
| Radary, souhlas a evidence | `RadarLayerStatusPill`, `RadarCameraDetailView`, `RadarSettingsView`, `RadarDiagnosticsView` | Mapový toggle, samostatný souhlas a detaily zdroje, warning categories v navigačním nastavení. |
| Road intelligence, dálniční fee a zastávky na trase | `RoadIntelligenceSettingsView`, `MotorwayAssistantView`, `RoadFeeCatalogView`, `ServiceAreaListView` | Zachovat kvalifikované funkce v příslušném kontextu. Katalog a data z bezpečné primární jízdní hierarchie přesunout do podrobností. |
| Knihovna, kolekce, historie | `SavedPlacesSheet`, `LocalLibrary`, `RouteLibraryView`, `RouteLibrary` | Jedna Knihovna s Místa/Trasy/Historie a oblíbené zastávky v Místa. Kontextová Edit, nikde duplikované mazání. |
| Zálohy, import/export a write protection | `SavedPlacesSheet`, `SavedLibraryDocument`, `PersistenceGuard` | Nastavení → Data, preview a rozsah backupu, ochranný banner i v Knihovně, systémový picker. |
| Settings, Appearance, Search/Traffic providers | `SettingsView`, `MapSettings`, `NavigationSettingsView` | Sekce Vzhled a jednotky / Navigace / Data a soukromí / Pokročilé. Plovoucí mapové vrstvy nahradit společným panelem. |
| Recovery, Parked Car, Summary, Diagnostics | `NavigationRecoveryView`, `ParkedCarView`, `TripSummaryView`, `NavigationDiagnosticsView` | Recovery jako obnovitelný Home řádek a vlastní review; Car/Summary thread z navigace nebo Knihovny. Diagnostika přes Pokročilé. |
| No internet, no GPS, denied/reduced accuracy | `statusBanners`, route errors, nav stateActions, `Connectivity` | Offline zachová lokální obsah, mapu a přijatou trasu. GPS degraded ukáže poslední čas. Denied má jedinou akci Nastavení a manuální origin. |
| Loading, empty, error, throttled, stale | `NovaNotice`, store statuses, search/route states | Zachovat poslední legitimní data a stáří; prázdný stav nabídne jednu akci, 429 jasné později, cancellation vrátí předchozí view. |

## 3. Uživatelské cesty a počty

Počty vycházejí ze statického modelu. Počítají tap, submit nebo explicitní gesto. Psaní, čekání sítě a první systémový souhlas jsou samostatné. Výchozí stav je Home s oprávněním. `≈` označuje odhad. Ve fázi J zaznamenat průchod s konkrétním vstupem a variantou. Dnešní chování se mění podle přítomnosti dat a výchozího módu.

| Cesta | Dnes, z kódu | 2.0 a počet | Změna |
|---|---|---|---|
| Vyhledání adresy | Focus → napsat → jednoznačné suggestion, 2. Při submitu a více výsledcích ≈4. | Focus → tap výsledek, 2, nebo focus → submit → tap, 3. | Odpadá nutnost zvětšit seznam. |
| Restaurace | Kategorie Home → kompaktní více výsledků → expand/pin → restaurace, ≈2–3. | Search → Kategorie restaurace → výsledek, 3; text návrh 2–3. | Přehlednější Home, kategorie cesta má čitelný seznam i bez gest. |
| Detail z výsledku | Tap resolved výsledku, 1 pokud je vidět. | Tap, 1. | Zachovat funkční výběr a zlepšit dostupnost seznamu. |
| Začít jízdu z detailu | Trasa → výpočet/potvrzení → Start, ≈2–3 podle režimu/config. | Trasa → Start, 2 při validních inputs, jinak + potvrzení výpočtu. | Jeden zřejmý stage CTA. |
| Začít pěšky z detailu | Trasa → Walk → výpočet → Start, ≈3–4. | Trasa → Pěšky → Start, 3. | Po volbě režimu shodná trasa a CTA. |
| Změna režimu v planneru | Tap volby, 1, další výpočet závisí na stavu. | Tap volby, 1; validní nový draft se zpracuje s odděleným pending stavem. | Stav se pojmenuje jako výpočet, start staré varianty nezamění mód. |
| Vybrat alternativu | Tap ETA badge nebo zobrazený row, 1. Compact může vyžadovat expand. | Tap row/badge, 1. | Sjednocené vybrané ID a viditelnost. |
| Přidat mezicíl v jízdě | Volby → Stops & itinerary → editor → výběr/Apply, ≈4–6. | Volby → + Zastávka → vybrat → Přidat, 4. | Jediné potvrzení změny, přijatá trasa běží. |
| Uložit místo | Uložit → podle stavu editor → Save, ≈1–2. | Uložit, 1, toast Změnit kolekci. | Předvolba osobní kolekce, žádný blokující dialog pro běžné uložení. |
| Zobrazit uložené místo | Saved Places → row, 2; v kolekci +1. | Knihovna → row, 2; v kolekci +1. | Konzistence s ostatními detaily. |
| Zobrazit odjezdy | Vrstvy → Transit on → přiměřený zoom → stop, ≈3 + zoom; se zapnutou vrstvou 1. | Tap stop, 1 se zapnutou vrstvou; z Knihovny Knihovna → stop, 2. | Odjezdy jako default, beze změny potřebného souhlasu/zoomu. |
| Zapnout dopravu | Map layers → traffic, 2, existují další nastavení. | Vrstvy → Doprava, 2, použít ihned. | Jedno umístění a čitelný scope. |
| Změnit styl | Layers → card, 2. | Vrstvy → Standard/Satelit/Hybrid, 2. | Preview zůstává jednoduchý, žádná duplicate Settings cesta. |
| Vrátit se k poloze | Recenter, 1 při viditelné liště. | Poloha, 1 ve všech mapových kontextech, kde ji lze zobrazit. | Jednotný intent. |
| Náhled dalšího manévru | Swipe instrukce, 1, gestem objevitelný. | Tlačítko Další v promptu, 1; swipe zůstane. | Přístupnost a zřetelný návrat. |
| Ukončit guidance | Volby → End / stavové End, ≈1–2. | Ukončit v patě nebo jediných Volbách, 1–2 dle stavu. | Stabilní umístění, potvrzení pouze s dopadem. |

## 4. Režimy navigace

- **Auto.** Permanentní aktuální manévr jako typovaná ikona, vzdálenost a název ulice; spodní ETA, zbývající čas a vzdálenost. Rychlost a ověřený limit smějí být vedle sebe; chybějící limit nemá imitovat značku. Daň za zobrazení nové karty je větší než přínos dekorace. Context: další manévr, pruhy v rozhodovacím okně, směrovka, konkrétní upozornění nebo alternativní trasa s časovým rozdílem a stářím. Jen jeden hlavní alert současně. Volby pro orientaci, přehled, mute, zopakovat, přidat mezicíl, auditní detail. End v patě pravidelného stavu, rychle dosažitelné. Při jízdě preferovat přímé akce, delší seznamy a editace navrhnout pro zastávku, nerušit navigační pokyn.
- **Chůze.** Vlevo výrazný směr, text orientačního bodu a vzdálenost; dole pěší čas, audio dle preference a konec. North up čistý default, zřetelný phone heading a přepnutí jen z dostupné volby. Na slabém GPS žádná oscilující šipka. Bez highway lane a rychloměru.
- **Cyklistika.** Důraz na velikost promptu, zbývající vzdálenost, ETA, bezpečný zoom a minimalizované interakce. Povrch, stoupání a výstrahu zobrazit pouze s kvalifikovanými skutečnými daty. Profil má vlastní tolerance a oddělené nastavení audio.
- **Transit.** Karta následující události, linka/směr, odjezd nebo výstup, stanice, nástupiště jen pokud je doložené, plán versus živý čas. Mezilehlé zastávky a přestupy se rozbalují v jediném panelu. Hodiny mohou nabídnout ověření, automaticky nepotvrzují nástup. Zmeškaný spoj vyzve Nové spojení. Pozorovanou polohu vozidla vykreslit jen z odpovídajícího feed.
- **Free Drive.** Rychlost/limit, kontext silnice a upozornění pouze z vlastního qualified state. CTA Hledat cíl a ukončit. Zachovat foreground-only. Žádné prázdné metriky trasy.

## 5. Design System 2.0

| Token / komponenta | Specifikace |
|---|---|
| Canvas a text | `systemBackground`, `secondarySystemBackground`, `label`, `secondaryLabel`, `separator`, iOS adaptivní. Konkrétní prototyp accent `#006E65` light, `#58DCC8` dark a on-accent kontrastová role. Ověřit konkrétní text/barvu nad mapou ve světlé, tmavé a zvýšené kontrastní variantě. |
| Stavové barvy | Systémové green/amber/red v kombinaci s ikonou a textem. „Pouze plán“, „Aktualizováno před…“, „Nedostupné“ se neliší pouze barvou. |
| Typografie | SF Pro, Dynamic Type. Obrazovka `.title2` semibold, sekce `.headline`, normální text `.body`, doplňkový `.subheadline` nebo `.footnote`, instrukce `.title` bold, metriky `.title3.monospacedDigit()`. Na výchozí velikosti přibližně 22/17/17/15/28/20 pt. Používat nativní scaling. |
| Spacing | Mřížka 4, 8, 12, 16, 24, 32 pt. Okraj panelu 16 pt, hustý jízdní řádek 12 pt. Touch min 44×44, primární CTA 48–56 pt minHeight, 8 pt odstup nezávislých akcí. |
| Radius a povrchy | Panel 24 pt, karta 16 pt, malý ovladač 12 pt a circle pro recenter. Jeden backdrop, jemný separator, minimální stín nad mapou. Primární text na dostatečně neprůsvitné ploše. |
| Materiály | iOS 18 `.regularMaterial` jen v krátkém překryvu. Reduce Transparency a High Contrast přejdou na neprůsvitnou systémovou plochu. Liquid Glass jen na podporovaném SDK/OS v kompaktních controls, ne pro manévr, záhlaví domu a vícevrstvé efekty. |
| Ikony | SF Symbols `location.fill`, `square.3.layers.3d`, `magnifyingglass`, `bookmark`, `tram`, `figure.walk`, `bicycle`. Lokalizovaný label a stav, v hustém UI vedle symbolu krátký text. Ikony odboček čtou typ manévru; roundabout exit podle směru a evidence. |
| Akce | Jedna dominantní filled action na kontext, sekundární bordered/plain, destruktivní systémová role. Inline hit areas a VoiceOver action, odůvodněné potvrzení při ztrátě dat. |
| Alert, info a status | Plochý banner s jednou akcí, loading ProgressView a text, empty s kontextem, retry bez zahození vstupu. Výrazné nav pokyny fixní zóna, priorita je skutečný lifecycle stav. |
| Mapové značky a dashed/solid | Zdrojové kategorie a selected style, handicap bez barvy. Driving plná sytá modrá, walking plný cyan, cycling emerald s mode symbolem, transit po linkách z providera s kontrolou kontrastu, alternativa neutrální a odlišená stylem. Traffic bands jen při doložených datech, zvolený koridor zachová souvislou siluetu. |
| Animace a haptika | Krátký nativní spring kolem 180–280 ms pro změnu detentu; mapové/panel efekty jen po změně intent. Reduce Motion okamžitý settle nebo lehká opacity. Haptika na potvrzený výběr či detent, žádná periodická vibrace v nav. |

Převzít `NovaPalette`, `NovaNotice`, `NovaIconButton`, `NovaHaptics` po kontrole, `PanelDrag`, `CompassControlButton`, `RoundaboutIconView`, `LaneGuidanceStripView`, čistý `TransitJourneyTimeline`, annotation reuse a Native renderer. Znovu vystavět Explorer host, FloatingLayersPanel, navigation drawer a akční lišty. [DesignSystem.swift](../../Sources/Design/DesignSystem.swift) · [Apple HIG Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility)

## 6. Jednotný systém panelů

| Detent | Výchozí použití | Pravidlo |
|---|---|---|
| Compact | Home, guidance ETA, měření, map pick | Obsahová výška s 44pt cíli a bottom safe area; nikdy nespoléhat na viditelnost skrytého scrollu. |
| Medium | Výsledky, detail, varianty, odjezdy, vrstvy | Zpravidla 40–55 % dostupné výšky, podle klávesnice a obsahu. Reportuje skutečné mapové insets. |
| Expanded | Focus search, dlouhé přestupy, knihovna na úzkém zařízení | Horní safe area a Back vždy viditelné. Focus scroluje k editu a nezakrývá CTA. |

Stávající `InteractivePanel` implementuje vlastní drag a scroll-at-top a settle mění camera inset. Guidance má jiný `bottomPanel`, plovoucí vrstvy vlastní overlay, systémové `.sheet` a vlepené modály existují ve více Views. Migrovat na jediný map-aware host nad fungující `PanelDrag` a jednotné `PanelDestination`. Scroll uvnitř má přednost, drag ze záhlaví nebo z vrchu scrollu při pohybu dolů mění detent. Up drag z kompaktu má tlačítkový a accessibility ekvivalent. Kamera dostává pouze committed `OcclusionInsets` po settle, keyboard occlusion zvlášť od layoutu. Žádné přepočítání zoomu při každém dragu. Fokus zapne klávesnici jen explicitní vstup. Medium → Back obnoví původní detent/scroll/mapu, v rozpracované editaci Back obnoví poslední accepted draft; když obsah vyžaduje potvrdit potenciální ztrátu dat, explicitní iOS confirmation. Horizontální kompaktní výška může použít spodní nízkou lištu a trailing panel stejného koordinátoru. [InteractivePanel](../../Sources/Design/InteractivePanel.swift) · [Explorer sheets](../../Sources/Design/ExplorerView.swift#L445) · [Guidance sheets](../../Sources/Design/NavigationScreen.swift#L269)

## 7. Textové wireframy

ASCII box představuje přibližně portrétní viewport; hranaté závorky jsou dosažitelné akce. Mapa pod spodní plochou zůstává stejnou instancí. Návrh žádný ze snímků nevydává za skutečný screenshot aplikace.

```text
1 HOME                           2 FOCUS HLEDÁNÍ
┌────────────────────────┐        ┌────────────────────────┐
│               [Vrstvy] │        │    tenký pruh mapy      │
│          mapa          │        ├────────────────────────┤
│          ●             │        │ [Zpět] [Hledat…] [×]   │
│                   [N]  │        │ Nedávné                │
│ © zdroj      [Poloha]  │        │ [Hlavní nádraží]       │
├───────────━────────────┤        │ Kategorie              │
│ [Hledat místo/adresu]  │        │ [Jídlo] [Palivo] […]   │
│ [Trasa ▾] [Knihovna]   │        ├────────────────────────┤
└────────────────────────┘        │     klávesnice         │
                                  └────────────────────────┘

3 VÝSLEDKY                        4 DETAIL MÍSTA
┌────────────────────────┐        ┌────────────────────────┐
│ mapa   ①    ②          │        │ mapa       ◉ pin       │
│ © zdroj      [Poloha]  │        │ © zdroj      [Poloha]  │
├───────────━────────────┤        ├───────────━────────────┤
│ [‹] Restaurace         │        │ [‹ Výsledky]      […]  │
│ [Hledat v této oblasti]│        │ Restaurace U parku    │
│ [① U parku     200 m]  │        │ Otevřeno do 21:00     │
│ [② Na rohu     450 m]  │        │ Hlavní 8               │
│ [③ Další       560 m]  │        │ [     Trasa    ] [♡]  │
└────────────────────────┘        └────────────────────────┘

5 PLÁN                           6 ALTERNATIVY
┌────────────────────────┐        ┌────────────────────────┐
│ mapa s trasou          │        │  mapa ╍╍ ① ╍╍         │
│ © zdroj                │        │        ━━ ② ━━        │
├───────────━────────────┤        │ © zdroj      [Poloha]  │
│ [‹] Trasa      [Volby] │        ├───────────━────────────┤
│ [Odkud · Moje poloha]  │        │ [‹ Plán] Alternativy   │
│ [Kam · Nádraží]        │        │ [● ① 24 min · 14 km]  │
│ [+ Zastávka]           │        │ [○ ② 27 min · 11 km]  │
│ [Auto][Pěšky][Kolo][MHD]│       │ [Detaily] [   Start  ] │
│ [    Zobrazit trasy   ]│        └────────────────────────┘
└────────────────────────┘

7 AUTOMOBIL                       8 CHŮZE
┌────────────────────────┐        ┌────────────────────────┐
│ ↱ 250 m · Nádražní     │        │ ↰ 40 m · Stezka vlevo  │
│   [Další]  | ↑ | ↱ |   │        │    u zadního vstupu   │
│           mapa         │        │      mapa, sever ↑     │
│ [48] (50)  ━━━▲━━      │        │        ━━━•━━          │
│ © zdroj      [Poloha]  │        │ © zdroj [Poloha] [N]  │
├───────────━────────────┤        ├───────────━────────────┤
│ 16:42 · 18 min · 14 km │        │ 7 min · 480 m          │
│ [Volby]     [Ukončit]  │        │ [Volby]     [Ukončit]  │
└────────────────────────┘        └────────────────────────┘

9 CYKLISTIKA                      10 VEŘEJNÁ DOPRAVA
┌────────────────────────┐        ┌────────────────────────┐
│ ↱ 150 m · Cyklostezka  │        │ Tram 2 · nastup 16:23  │
│           mapa         │        │ Nádraží · nástupiště 2 │
│        ━━━🚲━━          │        │ mapa    ━━━○            │
│                        │        │ © zdroje · pouze plán  │
│ © zdroj      [Poloha]  │        ├───────────━────────────┤
├───────────━────────────┤        │ [Potvrdit nástup]      │
│ 22 min · 6,4 km        │        │ › Výstup Park · 16:31  │
│ [Volby]     [Ukončit]  │        │ [Spojení]     [Konec]  │
└────────────────────────┘        └────────────────────────┘

11 FREE DRIVE                     12 KNIHOVNA
┌────────────────────────┐        ┌────────────────────────┐
│  mapa · směr jízdy     │        │   zmenšený kontext mapy │
│          ▲             │        ├───────────━────────────┤
│ [48] (50)              │        │ [‹ Mapa]     [Správa]  │
│ © zdroj      [Poloha]  │        │ [Místa][Trasy][Historie]│
├───────────━────────────┤        │ [Doma]  [Práce]        │
│ Volná jízda            │        │ [Kolekce · Víkend →]   │
│ [Hledat cíl] [Ukončit] │        │ [Oblíbené zastávky →]  │
└────────────────────────┘        └────────────────────────┘

13 NASTAVENÍ                      14 VRSTVY
┌────────────────────────┐        ┌────────────────────────┐
│ [‹] Nastavení          │        │ mapa                   │
│ Vzhled a jednotky      │        │ © zdroj      [Poloha]  │
│ [Vzhled        Systém] │        ├───────────━────────────┤
│ [Jednotky         km]  │        │ [‹] Mapové vrstvy      │
│ [Navigace          ›]  │        │ [Standard][Satelit]   │
│ [Data a soukromí   ›]  │        │ [Hybrid]    [2D/3D]    │
│ [Pokročilé         ›]  │        │ Doprava        [On]   │
│                        │        │ Zastávky   [Off]      │
│                        │        │ Radary      [Off]      │
└────────────────────────┘        └────────────────────────┘
```

Historická [sada screenshotů z buildu 47](https://github.com/Brabal01/nova-maps-ios/actions/runs/47517194881/artifacts/15933019891) je svázaná s `54f0e3c…`, nikoliv s aktuálním produkčním SHA. Její existenci potvrdil GitHub connector. Zdokumentované problémy s keyboard accessibility viewportem a přístupností preview banneru jsou historický kandidát k retestu na 48. [Historické výsledky](../V7_REGRESSION_RESOLUTION_REPORT.md#L56)

## 8. Accessibility a ergonomie

- **Known statický nález** close vrstev má 32pt obsah, min 44 bodů se musí deklarovat a ověřit v hit-testu. U řádku s 30pt ikonou se měří celý Button, nikoliv obrázek. PanelHandle má adjustable, Search close label a navigační instrukce accessibility adjustable action. Tyto prvky chránit. [MapControls](../../Sources/Design/MapControls.swift#L28) · [Instruction](../../Sources/Design/NavigationScreen.swift#L712)
- **Dynamic Type a VoiceOver** zkontrolovat Standard, XL a AX5. Velká velikost přepíná vodorovný grid na seznam, hodnota ETA a manévru se nesmí ztratit. Focus Back jde na původní řádek, entry pravidlo preferuje header a relevantní CTA. Méně hluku pro změny GPS, žádná automatická periodická hlasová oznámení z UI. Poskytovat dostupný list jako ekvivalent mapových značek. Search a categories v CS/EN, RTL v layoutu a s dynamickými názvy.
- **Reach a bezpečnost** iPhone 14 portrét/landscape, úzký iPhone, velký displej, safe area a domácí indikátor. Akce při řízení ověřit v bezpečné simulaci, rychloměr a prompt nekolidují, jedna ruka pro recenter a hlavní CTA. Slunce a vozidlo vyžadují neprůsvitné pozadí, dostatečnou velikost a fyzické QA. Kontrast textu alespoň 4,5:1 běžný text, 3:1 velký text a interaktivní význačné prvky, ověřit v kontextu mapy.
- **Motion** spravovat i u MapKit režimu a ukončování gest, zachovat settled state bez přesmyku. Zvýšený kontrast a Reduce Transparency otestovat na mapových kartách. Zvětšení systému a Voice Control otestovat tlačítka s názvy.

## 9. Architektura nové prezentační vrstvy

```text
Sources/
├── AppCore/NovaMapsApp.swift                       [existuje · slim composition root]
├── Design/                                        [existuje · adapter během migrace]
│   ├── DesignSystem.swift                          [existuje · rozvinout a přesunout po stabilizaci]
│   ├── ExplorerView.swift                          [existuje · rozdělit a nakonec nahradit hosta]
│   ├── ExplorerPresentation.swift                  [existuje · adaptovat na nový stav a poté vyřadit redundanci]
│   ├── InteractivePanel.swift                       [existuje · převzít PanelDrag a settle]
│   ├── NavigationScreen.swift                       [existuje · postupně rozdělit]
│   └── PlaceDetailView.swift                        [existuje · zachovat data a rozdělit akce]
├── Map/MapCanvas.swift, NavigationMap.swift         [existují · native adaptery]
├── Map/MapCameraCoordinator.swift                   [existuje · rozšířit intent a token]
├── Navigation/NavigationSession.swift               [existuje · facade a doménový lifecycle]
├── Routing/, Search/, Persistence/, Location/      [existují · ponechat smlouvy domén]
└── Presentation/                                  [navrhovaný adresář]
    ├── Root/RootView.swift, PresentationState.swift, SheetCoordinator.swift
    ├── Map/MapScreen.swift, MapControlsView.swift, MapLayersPanel.swift
    ├── Search/SearchExperience.swift, SearchPresentationModel.swift
    ├── Places/PlaceDetailsPanel.swift
    ├── Routes/RoutePlannerExperience.swift, RouteAlternativesPanel.swift
    ├── Guidance/NavigationExperience.swift, NavigationPresentationState.swift
    ├── Guidance/DrivingGuidanceView.swift, WalkingGuidanceView.swift, CyclingGuidanceView.swift
    ├── Transit/TransitExperience.swift, TransitGuidanceView.swift
    ├── Library/LibraryExperience.swift
    ├── Settings/SettingsExperience.swift
    └── DesignSystem/Tokens.swift, PanelHost.swift, PanelHeader.swift, StatusBanner.swift
```

**Kontrakt rootu.** `PresentationState` je jediný owner mapového kontextu a návratu: `destination`, `navigationPresentation`, `panelDetent`, `activeModal?`, `returnContext` (batch/selected ID, scroll, viewport, draft ID) a `focusIntent`. `SheetCoordinator` povoluje nejvýše jeden nativní modal, předá next destination po dismiss a má explicitní supersede policy pro foreground recovery. `NavigationPresentationState` je odvozený snapshot accepted revision a progress se samostatnou user interaction částí. Zobrazení nemění GPS, voice ani doménový task přímo. Reduktor přijímá `PresentationAction`, vrací identifikovaný efekt, jeho výsledek se aplikuje jen se shodnou generací a ID. `MapCameraCoordinator` obdrží `CameraIntent` s owner a insets; UIKit adapter zapisuje jednou pro generaci. Přesná změnová mapa v [souborové matici](NOVA_MAPS_FILE_CHANGE_MATRIX.md).

**Bezpečná migrace.** Nejdřív reducer a adaptéry nad existujícími View a provider snapshots. Přesměrovat jednu navigační cestu najednou v pořadí Home → Search/Place → Routes → Guidance po módech. Opuštěné shim soubory odstranit pouze po kontrole usage, UI testů a linků. Stávající setting keys a Library schemas mají zachovat identitu. Ověření po každé fázi v [roadmapě](NOVA_MAPS_IMPLEMENTATION_ROADMAP.md).

## 10. Inventura ovladačů podle zdrojových kotev

Předchozí tabulky určují funkci, současné a cílové umístění klíčových ovladačů a společné změny podle kontextu. Níže je doplňkový index staticky nalezených call sites v Design a Map, včetně definic sdílených views, dynamických řádků, gest a Debug cest. Řádek může generovat více prvků v běhu nebo označovat modifier téže akce. V UIKit vrstvě sem spadají navíc gestové rozpoznávače a anotace i bez SwiftUI Button. Skutečné hranice viditelnosti a hit rámce se řízení zdrojovým stavem musí ověřit na zařízení. Pro všechny nezměřené native rows je velikost a reach **neověřeno**. Před vyřazením kteréhokoli vstupu ověřit reach ve fázi J.

| Kontext | Srozumitelnost / konzistence | Duplicita / potřebnost / překrytí mapy | Defaultní dispozice pro index |
|---|---|---|---|
| Explorer, mapa a gesta | Symboly recenter/kompas s label; gesta obtížně objevitelná. | Potřebné ovládání mapy, duplicitní route fit a layer entry; rail může překrývat. | Zachovat mapová gesta a polohu, sloučit vrstvy; výjimečné akce kontextové. |
| Search a detail místa | Výsledkové řádky jasné; focus, submit a expand mají slabou hierarchii. | Show/Expand/area překryvy sloučit, kontakty případně duplicitní. | Zachovat výsledky, Trasa a Save; sekundární odkazy přesunout do detailu či menu. |
| Trasy a waypointy | Pojmenované akce, více Menu a variant Fit. | Volby potřebné v kontextu, mohou zmenšit mapu. | Jednotná pata Start, show/fit sloučit, editor a advanced kontextově. |
| Guidance, Free Drive, recovery | Akce mají label, symbolické rail a drawer zhoršují objevitelnost. | Compass/pitch/layers a End mají více vstupů. Simulace výhradně dle vývojového kontextu. | Zachovat real-time CTA, přesunout volby, stavové a Debug akce kontextově. |
| Transit/radar a road data | Dobré texty podle dostupnosti, místa zdrojů a refresh rozptýlené. | Kontextové podrobnosti a attribution potřebné; souhlas a kategorie nezávislé. | Zachovat linky, sloučit layer entry, rozdělit mapový consent a warning settings. |
| Uložené, settings, schránky | Systémové texty převážně srozumitelné, skupiny mají různá entry. | Historie a vrstvy vícekrát; nemaže se uživatelská data při odstranění duplikátu tlačítka. | Sloučit historii a vrstvy, zachovat import, backup, potvrzení destruktivní akce. |

### UIKit a mapové gestové plochy

- `MapCanvas` a `NavigationMap` rozeznávají pan/pinch/rotate/tap/long press, track a kontext mapy. Zachovat. Mapový tap vybere skutečný dostupný marker či route alternative, explicitní zrušení zůstane na panelu.
- `SearchMapMarkers` a `RouteOverlayManager.view(for:)` používají annotation hit area a cluster. Zachovat kontextově a poskytnout obdobný list pro VoiceOver. Nativní attribution a mapové zoom/pinch zachovat podle SDK.
- `ManeuverSwipe` ponechat jako druhotné gesto s explicitními tlačítky v navigačním panelu.
- Kódy nastavení a systémově generované položky v seznamech závisí na datech, os a provideru. Níže označená akce patří ke call site a hlavnímu kontextu, přesné iOS runtime počty jsou otevřené.

Statický index má 515 kotev ve 32 souborech. Zápisy jsou zkráceny k identifikaci akce; přesná podmínka viditelnosti je ve zdrojovém odkazu. „Kontext“ znamená zobrazovat pouze v příslušném režimu. „Menu“ znamená přesun do méně častých akcí. Tlačítka Close/Done zůstávají v jednotné back hierarchii.

#### DesignSystem — DesignSystem

| Řádek | Akce nebo ovládací prvek | Dispozice 2.0 |
|---|---|---|
| [378](../../Sources/Design/DesignSystem.swift#L378) | `Button(action: action) {` | Kontext |

#### Explorer / mapa — ExplorerView

| Řádek | Akce nebo ovládací prvek | Dispozice 2.0 |
|---|---|---|
| [120](../../Sources/Design/ExplorerView.swift#L120) | `Button("Use OpenStreetMap road data") { finishRoadSetup(enable: true) }` | Nahradit podle souhlasu/provideru |
| [121](../../Sources/Design/ExplorerView.swift#L121) | `Button("Skip road setup", role: .cancel) { finishRoadSetup(enable: false) }` | Nahradit podle souhlasu/provideru |
| [311](../../Sources/Design/ExplorerView.swift#L311) | `Button(action: searchVisibleArea) {` | Kontext |
| [332](../../Sources/Design/ExplorerView.swift#L332) | `.onTapGesture {` | Kontext + dostupná alternativa |
| [510](../../Sources/Design/ExplorerView.swift#L510) | `Button("Open Settings") { UIApplication.shared.open(url) }` | Menu |
| [512](../../Sources/Design/ExplorerView.swift#L512) | `Button("Done", role: .cancel) {}` | Zachovat |
| [526](../../Sources/Design/ExplorerView.swift#L526) | `Button {` | Kontext |
| [571](../../Sources/Design/ExplorerView.swift#L571) | `Button {` | Kontext |
| [579](../../Sources/Design/ExplorerView.swift#L579) | `.contextMenu { Button("Discard saved trip", role: .destructive, action: navigation.dismissRecovery) }` | Zachovat |
| [652](../../Sources/Design/ExplorerView.swift#L652) | `TextField("Search Maps", text: Binding(` | Zachovat |
| [673](../../Sources/Design/ExplorerView.swift#L673) | `NovaIconButton(title: "Clear search", icon: "xmark.circle.fill", tint: .secondary) {` | Kontext |
| [685](../../Sources/Design/ExplorerView.swift#L685) | `Button(action: cancelSearch) {` | Sloučit |
| [703](../../Sources/Design/ExplorerView.swift#L703) | `Button {` | Kontext |
| [725](../../Sources/Design/ExplorerView.swift#L725) | `quickAction("Routes", icon: "point.topleft.down.to.point.bottomright.curvepath",` | Kontext |
| [730](../../Sources/Design/ExplorerView.swift#L730) | `quickAction("Saved places", icon: "bookmark.fill",` | Zachovat |
| [735](../../Sources/Design/ExplorerView.swift#L735) | `quickAction("Free Drive", icon: "steeringwheel",` | Kontext |
| [749](../../Sources/Design/ExplorerView.swift#L749) | `private func quickAction(_ title: LocalizedStringKey, icon: String, id: String,` | Kontext |
| [751](../../Sources/Design/ExplorerView.swift#L751) | `Button(action: action) {` | Kontext |
| [778](../../Sources/Design/ExplorerView.swift#L778) | `Button(action: closePlace) {` | Sloučit |
| [821](../../Sources/Design/ExplorerView.swift#L821) | `Button("Done") { stopMeasurement() }` | Zachovat |
| [887](../../Sources/Design/ExplorerView.swift#L887) | `Button {` | Kontext |
| [916](../../Sources/Design/ExplorerView.swift#L916) | `Button {` | Kontext |
| [933](../../Sources/Design/ExplorerView.swift#L933) | `Button {` | Kontext |
| [1137](../../Sources/Design/ExplorerView.swift#L1137) | `Button("Dismiss", systemImage: "xmark", action: closePlace).labelStyle(.iconOnly)` | Sloučit |

#### Explorer / vrstvy — MapControls

| Řádek | Akce nebo ovládací prvek | Dispozice 2.0 |
|---|---|---|
| [33](../../Sources/Design/MapControls.swift#L33) | `Button {` | Kontext |
| [102](../../Sources/Design/MapControls.swift#L102) | `Button(action: action) {` | Kontext |
| [165](../../Sources/Design/MapControls.swift#L165) | `CompassControlButton(mapHeading: heading, orientation: orientation,` | Kontext |
| [169](../../Sources/Design/MapControls.swift#L169) | `Button(action: onLayers) {` | Kontext |
| [181](../../Sources/Design/MapControls.swift#L181) | `Button(action: onPitch) {` | Kontext |
| [192](../../Sources/Design/MapControls.swift#L192) | `Menu {` | Kontext |
| [193](../../Sources/Design/MapControls.swift#L193) | `Button {` | Kontext |
| [199](../../Sources/Design/MapControls.swift#L199) | `Button("Follow compass heading", systemImage: "location.north.line") { onTracking(.compass) }` | Kontext |
| [200](../../Sources/Design/MapControls.swift#L200) | `Button("Follow direction of travel", systemImage: "location.north.line.fill") { onTracking(.course) }` | Kontext |
| [250](../../Sources/Design/MapControls.swift#L250) | `Button(action: onClose) {` | Kontext |
| [308](../../Sources/Design/MapControls.swift#L308) | `Button("Allow OpenStreetMap radar data") {` | Kontext |
| [312](../../Sources/Design/MapControls.swift#L312) | `Button("Cancel", role: .cancel) {}` | Zachovat |
| [319](../../Sources/Design/MapControls.swift#L319) | `Button {` | Kontext |
| [360](../../Sources/Design/MapControls.swift#L360) | `Button(action: action) {` | Kontext |

#### MotorwayAssistantView — MotorwayAssistantView

| Řádek | Akce nebo ovládací prvek | Dispozice 2.0 |
|---|---|---|
| [45](../../Sources/Design/MotorwayAssistantView.swift#L45) | `Button { onServiceAreas() } label: {` | Kontext |
| [52](../../Sources/Design/MotorwayAssistantView.swift#L52) | `Menu {` | Kontext |
| [54](../../Sources/Design/MotorwayAssistantView.swift#L54) | `Button(category.title) { onServices(category) }` | Kontext |

#### NavigationDiagnosticsView — NavigationDiagnosticsView

| Řádek | Akce nebo ovládací prvek | Dispozice 2.0 |
|---|---|---|
| [37](../../Sources/Design/NavigationDiagnosticsView.swift#L37) | `Button("Simulate driving") { onSimulation(.driving) }` | Kontext |
| [39](../../Sources/Design/NavigationDiagnosticsView.swift#L39) | `Button("Simulate walking") { onSimulation(.walking) }` | Kontext |
| [43](../../Sources/Design/NavigationDiagnosticsView.swift#L43) | `Toggle("Demo traffic preview", isOn: $settings.debugTrafficPreview)` | Menu |
| [75](../../Sources/Design/NavigationDiagnosticsView.swift#L75) | `Toggle("Record guidance diagnostics", isOn: $log.enabled)` | Menu |
| [77](../../Sources/Design/NavigationDiagnosticsView.swift#L77) | `Toggle("Show live diagnostics overlay", isOn: $log.showLiveOverlay)` | Menu |
| [81](../../Sources/Design/NavigationDiagnosticsView.swift#L81) | `Button("Export navigation report") {` | Kontext |
| [90](../../Sources/Design/NavigationDiagnosticsView.swift#L90) | `Button("Clear recorded events", role: .destructive) { log.clear() }` | Kontext |
| [425](../../Sources/Design/NavigationDiagnosticsView.swift#L425) | `Button("OK", role: .cancel) {}` | Zachovat |

#### NavigationPlaceActionSheet — NavigationPlaceActionSheet

| Řádek | Akce nebo ovládací prvek | Dispozice 2.0 |
|---|---|---|
| [107](../../Sources/Design/NavigationPlaceActionSheet.swift#L107) | `Button("Cancel") { dismiss() }` | Zachovat |
| [126](../../Sources/Design/NavigationPlaceActionSheet.swift#L126) | `Button("Add as next stop") {` | Kontext |
| [130](../../Sources/Design/NavigationPlaceActionSheet.swift#L130) | `Button("Insert at best position") {` | Kontext |
| [134](../../Sources/Design/NavigationPlaceActionSheet.swift#L134) | `Button("Keep remaining stops and set destination") {` | Kontext |
| [138](../../Sources/Design/NavigationPlaceActionSheet.swift#L138) | `Button("Cancel", role: .cancel) { pending = nil }` | Zachovat |
| [148](../../Sources/Design/NavigationPlaceActionSheet.swift#L148) | `Button("Override and apply anyway", role: .destructive) {` | Zachovat |
| [152](../../Sources/Design/NavigationPlaceActionSheet.swift#L152) | `Button("Keep current route", role: .cancel) { overridePending = nil }` | Zachovat |
| [209](../../Sources/Design/NavigationPlaceActionSheet.swift#L209) | `Button {` | Kontext |
| [219](../../Sources/Design/NavigationPlaceActionSheet.swift#L219) | `Button {` | Kontext |
| [229](../../Sources/Design/NavigationPlaceActionSheet.swift#L229) | `Button {` | Kontext |

#### NavigationRecoveryView — NavigationRecoveryView

| Řádek | Akce nebo ovládací prvek | Dispozice 2.0 |
|---|---|---|
| [92](../../Sources/Design/NavigationRecoveryView.swift#L92) | `Button("Discard saved trip", role: .destructive) {` | Zachovat |
| [107](../../Sources/Design/NavigationRecoveryView.swift#L107) | `Button {` | Kontext |
| [125](../../Sources/Design/NavigationRecoveryView.swift#L125) | `Button("Close") { dismiss() }` | Zachovat |

#### Aktivní navigace — NavigationScreen

| Řádek | Akce nebo ovládací prvek | Dispozice 2.0 |
|---|---|---|
| [139](../../Sources/Design/NavigationScreen.swift#L139) | `.onTapGesture {` | Kontext + dostupná alternativa |
| [407](../../Sources/Design/NavigationScreen.swift#L407) | `Button("Done") { sheet = nil }` | Zachovat |
| [481](../../Sources/Design/NavigationScreen.swift#L481) | `Button {` | Kontext |
| [490](../../Sources/Design/NavigationScreen.swift#L490) | `Button {` | Kontext |
| [849](../../Sources/Design/NavigationScreen.swift#L849) | `CompassControlButton(` | Kontext |
| [860](../../Sources/Design/NavigationScreen.swift#L860) | `Button {` | Kontext |
| [873](../../Sources/Design/NavigationScreen.swift#L873) | `Button {` | Kontext |
| [894](../../Sources/Design/NavigationScreen.swift#L894) | `Button {` | Kontext |
| [909](../../Sources/Design/NavigationScreen.swift#L909) | `Button {` | Kontext |
| [1041](../../Sources/Design/NavigationScreen.swift#L1041) | `Button("Find a destination") {` | Kontext |
| [1055](../../Sources/Design/NavigationScreen.swift#L1055) | `Button { setDrawerExpanded(!drawerExpanded) } label: {` | Kontext |
| [1166](../../Sources/Design/NavigationScreen.swift#L1166) | `drawerTile("Stops & itinerary", icon: "list.number", tint: NovaPalette.accent,` | Kontext |
| [1170](../../Sources/Design/NavigationScreen.swift#L1170) | `drawerTile("Repeat instruction", icon: "arrow.counterclockwise", tint: .indigo,` | Kontext |
| [1175](../../Sources/Design/NavigationScreen.swift#L1175) | `drawerTile("Pause navigation", icon: "pause.fill", tint: .orange) {` | Kontext |
| [1180](../../Sources/Design/NavigationScreen.swift#L1180) | `drawerTile("Check faster routes", icon: "point.topleft.down.to.point.bottomright.curvepath",` | Kontext |
| [1186](../../Sources/Design/NavigationScreen.swift#L1186) | `drawerTile("Skip next stop", icon: "forward.end.fill", tint: .purple,` | Kontext |
| [1193](../../Sources/Design/NavigationScreen.swift#L1193) | `drawerTile("Map layers", icon: "square.3.layers.3d", tint: .blue) {` | Sloučit |
| [1199](../../Sources/Design/NavigationScreen.swift#L1199) | `drawerTile("Parked car", icon: "car.fill", tint: .indigo) {` | Kontext |
| [1203](../../Sources/Design/NavigationScreen.swift#L1203) | `drawerTile("Trip summary", icon: "chart.bar.doc.horizontal", tint: .teal) {` | Kontext |
| [1208](../../Sources/Design/NavigationScreen.swift#L1208) | `drawerTile("Navigation settings", icon: "gearshape.fill", tint: .secondary) {` | Menu |
| [1220](../../Sources/Design/NavigationScreen.swift#L1220) | `Button(role: .destructive) {` | Kontext |
| [1236](../../Sources/Design/NavigationScreen.swift#L1236) | `private func drawerTile(_ title: LocalizedStringKey, icon: String, tint: Color,` | Kontext |
| [1238](../../Sources/Design/NavigationScreen.swift#L1238) | `Button {` | Kontext |
| [1273](../../Sources/Design/NavigationScreen.swift#L1273) | `Button("Cancel", role: .cancel) { session.cancelPendingRouteRequest() }` | Zachovat |
| [1279](../../Sources/Design/NavigationScreen.swift#L1279) | `Button("Cancel change", systemImage: "xmark.circle") {` | Zachovat |
| [1287](../../Sources/Design/NavigationScreen.swift#L1287) | `Button("Recalculate from here", systemImage: "arrow.clockwise") { session.replanFromHere() }` | Kontext |
| [1318](../../Sources/Design/NavigationScreen.swift#L1318) | `Button {` | Kontext |
| [1327](../../Sources/Design/NavigationScreen.swift#L1327) | `Button("Stay at stop") { session.stayAtWaypoint() }` | Kontext |
| [1330](../../Sources/Design/NavigationScreen.swift#L1330) | `Button("Edit remaining stops") { sheet = .waypoints }` | Kontext |
| [1332](../../Sources/Design/NavigationScreen.swift#L1332) | `Button("End navigation", role: .destructive) { session.end() }` | Kontext |
| [1344](../../Sources/Design/NavigationScreen.swift#L1344) | `Button("Resume navigation", action: session.resume)` | Kontext |
| [1349](../../Sources/Design/NavigationScreen.swift#L1349) | `Link("Open Settings", destination: url)` | Menu |
| [1352](../../Sources/Design/NavigationScreen.swift#L1352) | `Button("Plan a walk to destination", systemImage: "figure.walk") {` | Kontext |
| [1359](../../Sources/Design/NavigationScreen.swift#L1359) | `Button("View trip summary", systemImage: "chart.bar.doc.horizontal") {` | Kontext |
| [1398](../../Sources/Design/NavigationScreen.swift#L1398) | `Button("Preview") { showOverview() }.buttonStyle(.bordered)` | Kontext |
| [1399](../../Sources/Design/NavigationScreen.swift#L1399) | `Button("Use route") { session.acceptOffer(); follow() }.buttonStyle(.borderedProminent)` | Kontext |
| [1400](../../Sources/Design/NavigationScreen.swift#L1400) | `Button("Dismiss", action: session.rejectOffer).buttonStyle(.bordered)` | Zachovat |
| [1449](../../Sources/Design/NavigationScreen.swift#L1449) | `Menu {` | Kontext |
| [1450](../../Sources/Design/NavigationScreen.swift#L1450) | `Button(LocalizedStringKey(simulator.paused ? "Resume simulation" : "Pause simulation")) {` | Kontext |
| [1454](../../Sources/Design/NavigationScreen.swift#L1454) | `Button(scenario.title) { simulator.scenario = scenario; simulator.paused = false }` | Kontext |
| [1456](../../Sources/Design/NavigationScreen.swift#L1456) | `Menu("Simulation speed") {` | Kontext |
| [1458](../../Sources/Design/NavigationScreen.swift#L1458) | `Button("\(rate.formatted())Ă—") { simulator.playbackRate = rate }` | Kontext |

#### Nastavení navigace — NavigationSettingsView

| Řádek | Akce nebo ovládací prvek | Dispozice 2.0 |
|---|---|---|
| [16](../../Sources/Design/NavigationSettingsView.swift#L16) | `NavigationLink {` | Kontext |
| [18](../../Sources/Design/NavigationSettingsView.swift#L18) | `Button {` | Kontext |
| [43](../../Sources/Design/NavigationSettingsView.swift#L43) | `Picker("Voice language", selection: $settings.value.language) {` | Menu |
| [46](../../Sources/Design/NavigationSettingsView.swift#L46) | `Picker("System voice", selection: $settings.value.voiceIdentifier) {` | Menu |
| [52](../../Sources/Design/NavigationSettingsView.swift#L52) | `Toggle("Lower other audio during prompts", isOn: $settings.value.duckAudio)` | Menu |
| [58](../../Sources/Design/NavigationSettingsView.swift#L58) | `NavigationLink("Road intelligence") {` | Kontext |
| [64](../../Sources/Design/NavigationSettingsView.swift#L64) | `Picker("Presentation", selection: Binding(` | Kontext |
| [81](../../Sources/Design/NavigationSettingsView.swift#L81) | `Picker("Speed units", selection: $settings.value.speedUnits) {` | Menu |
| [84](../../Sources/Design/NavigationSettingsView.swift#L84) | `Toggle("Start in 3D", isOn: $settings.value.startsIn3D)` | Menu |
| [85](../../Sources/Design/NavigationSettingsView.swift#L85) | `Toggle("Automatic zoom", isOn: $settings.value.automaticZoom)` | Menu |
| [86](../../Sources/Design/NavigationSettingsView.swift#L86) | `Toggle("Return to navigation camera", isOn: $settings.value.resumeCamera)` | Menu |
| [88](../../Sources/Design/NavigationSettingsView.swift#L88) | `Stepper("Return after \(Int(settings.value.resumeSeconds)) seconds",` | Menu |
| [92](../../Sources/Design/NavigationSettingsView.swift#L92) | `Picker("Appearance", selection: $appearance.appearance) {` | Kontext |
| [97](../../Sources/Design/NavigationSettingsView.swift#L97) | `Toggle("Save trip summaries", isOn: $tripHistoryEnabled)` | Zachovat |
| [104](../../Sources/Design/NavigationSettingsView.swift#L104) | `Toggle("Continue automatically at stops", isOn: $settings.value.continueAtStops)` | Menu |
| [105](../../Sources/Design/NavigationSettingsView.swift#L105) | `Toggle("Suggest faster routes", isOn: $settings.value.fasterRoutes)` | Menu |
| [107](../../Sources/Design/NavigationSettingsView.swift#L107) | `Stepper("Minimum saving \(Int(settings.value.fasterMinutes)) minutes",` | Menu |
| [109](../../Sources/Design/NavigationSettingsView.swift#L109) | `Stepper("Check every \(Int(settings.value.alternativeInterval / 60)) minutes",` | Menu |
| [112](../../Sources/Design/NavigationSettingsView.swift#L112) | `Toggle("Suggest parking near destination", isOn: $settings.value.parking)` | Menu |
| [113](../../Sources/Design/NavigationSettingsView.swift#L113) | `Toggle("Continue guidance in background", isOn: $settings.value.background)` | Menu |

#### NavigationStopDetailsView — NavigationStopDetailsView

| Řádek | Akce nebo ovládací prvek | Dispozice 2.0 |
|---|---|---|
| [54](../../Sources/Design/NavigationStopDetailsView.swift#L54) | `Slider(value: $visitMinutes, in: 0...180, step: 5)` | Zachovat |
| [62](../../Sources/Design/NavigationStopDetailsView.swift#L62) | `Toggle("Set an arrival window", isOn: $windowEnabled)` | Kontext |
| [64](../../Sources/Design/NavigationStopDetailsView.swift#L64) | `Picker("Constraint", selection: $windowKind) {` | Kontext |
| [70](../../Sources/Design/NavigationStopDetailsView.swift#L70) | `DatePicker("Time", selection: $windowStart,` | Zachovat |
| [73](../../Sources/Design/NavigationStopDetailsView.swift#L73) | `DatePicker("Until", selection: $windowEnd,` | Kontext |
| [76](../../Sources/Design/NavigationStopDetailsView.swift#L76) | `Toggle("Hard constraint", isOn: $windowHard)` | Kontext |
| [86](../../Sources/Design/NavigationStopDetailsView.swift#L86) | `Toggle("Lock this position", isOn: $locked)` | Kontext |
| [102](../../Sources/Design/NavigationStopDetailsView.swift#L102) | `Picker("Planning preference", selection: $openingRequirement) {` | Kontext |
| [116](../../Sources/Design/NavigationStopDetailsView.swift#L116) | `TextField("Private note", text: $notes, axis: .vertical)` | Zachovat |
| [130](../../Sources/Design/NavigationStopDetailsView.swift#L130) | `Button("Cancel") { dismiss() }` | Zachovat |
| [133](../../Sources/Design/NavigationStopDetailsView.swift#L133) | `Button("Save") { save() }.fontWeight(.semibold)` | Zachovat |

#### NavigationStopEditor — NavigationStopEditor

| Řádek | Akce nebo ovládací prvek | Dispozice 2.0 |
|---|---|---|
| [69](../../Sources/Design/NavigationStopEditor.swift#L69) | `Button("Drive to parking") {` | Kontext |
| [74](../../Sources/Design/NavigationStopEditor.swift#L74) | `Button("Cancel", role: .cancel) { confirmParking = nil }` | Zachovat |
| [85](../../Sources/Design/NavigationStopEditor.swift#L85) | `Picker("Insert before", selection: $insertion) {` | Kontext |
| [104](../../Sources/Design/NavigationStopEditor.swift#L104) | `Button {` | Kontext |
| [118](../../Sources/Design/NavigationStopEditor.swift#L118) | `Button {` | Kontext |
| [128](../../Sources/Design/NavigationStopEditor.swift#L128) | `Button("Choose another place") { selected = nil }` | Kontext |
| [212](../../Sources/Design/NavigationStopEditor.swift#L212) | `Menu {` | Kontext |
| [213](../../Sources/Design/NavigationStopEditor.swift#L213) | `Button("Edit visit & schedule", systemImage: "slider.horizontal.3") {` | Zachovat |
| [218](../../Sources/Design/NavigationStopEditor.swift#L218) | `Button("Move earlier", systemImage: "arrow.up") {` | Kontext |
| [223](../../Sources/Design/NavigationStopEditor.swift#L223) | `Button("Move later", systemImage: "arrow.down") {` | Kontext |
| [227](../../Sources/Design/NavigationStopEditor.swift#L227) | `Button("Skip stop", systemImage: "forward.end") {` | Kontext |
| [230](../../Sources/Design/NavigationStopEditor.swift#L230) | `Button("Remove stop", systemImage: "trash", role: .destructive) {` | Menu |
| [277](../../Sources/Design/NavigationStopEditor.swift#L277) | `Button {` | Kontext |
| [291](../../Sources/Design/NavigationStopEditor.swift#L291) | `Button("Cancel", action: session.cancelRemainingOptimization)` | Zachovat |
| [303](../../Sources/Design/NavigationStopEditor.swift#L303) | `Button("Allow for optimization") {` | Kontext |
| [307](../../Sources/Design/NavigationStopEditor.swift#L307) | `Button("Not now", action: session.cancelRemainingOptimization)` | Zachovat |
| [338](../../Sources/Design/NavigationStopEditor.swift#L338) | `Button("Apply order") { session.applyRemainingOptimization(); dismiss() }` | Zachovat |
| [340](../../Sources/Design/NavigationStopEditor.swift#L340) | `Button("Cancel", action: session.cancelRemainingOptimization)` | Zachovat |
| [351](../../Sources/Design/NavigationStopEditor.swift#L351) | `Button("Dismiss", action: session.cancelRemainingOptimization)` | Zachovat |
| [361](../../Sources/Design/NavigationStopEditor.swift#L361) | `Button("Dismiss", action: session.cancelRemainingOptimization)` | Zachovat |
| [372](../../Sources/Design/NavigationStopEditor.swift#L372) | `Picker("Search area", selection: $scope) {` | Kontext |
| [389](../../Sources/Design/NavigationStopEditor.swift#L389) | `Button {` | Kontext |
| [428](../../Sources/Design/NavigationStopEditor.swift#L428) | `Button {` | Kontext |
| [501](../../Sources/Design/NavigationStopEditor.swift#L501) | `Button("Drive to this parking") {` | Kontext |
| [505](../../Sources/Design/NavigationStopEditor.swift#L505) | `Button("Add as stop") {` | Kontext |
| [529](../../Sources/Design/NavigationStopEditor.swift#L529) | `TextField("Search places or coordinates", text: query)` | Zachovat |
| [535](../../Sources/Design/NavigationStopEditor.swift#L535) | `Button(action: submit) {` | Kontext |
| [550](../../Sources/Design/NavigationStopEditor.swift#L550) | `Button {` | Kontext |
| [572](../../Sources/Design/NavigationStopEditor.swift#L572) | `Button { pick(RouteWaypoint(place: place), at: 0) } label: {` | Kontext |
| [597](../../Sources/Design/NavigationStopEditor.swift#L597) | `Button { choose(pin) } label: {` | Kontext |

#### ParkedCarView — ParkedCarView

| Řádek | Akce nebo ovládací prvek | Dispozice 2.0 |
|---|---|---|
| [24](../../Sources/Design/ParkedCarView.swift#L24) | `Button {` | Kontext |
| [33](../../Sources/Design/ParkedCarView.swift#L33) | `TextField("Floor or section", text: $floor)` | Zachovat |
| [34](../../Sources/Design/ParkedCarView.swift#L34) | `TextField("Parking note", text: $notes, axis: .vertical)` | Zachovat |
| [36](../../Sources/Design/ParkedCarView.swift#L36) | `Button("Save details") {` | Menu |
| [41](../../Sources/Design/ParkedCarView.swift#L41) | `Button("Update to current position", systemImage: "location.fill") {` | Kontext |
| [46](../../Sources/Design/ParkedCarView.swift#L46) | `Button("Remove parked car", systemImage: "trash", role: .destructive) {` | Kontext |
| [55](../../Sources/Design/ParkedCarView.swift#L55) | `Button("Save current position", systemImage: "parkingsign.circle.fill") {` | Zachovat |
| [71](../../Sources/Design/ParkedCarView.swift#L71) | `Button("Done") { dismiss() }` | Zachovat |
| [79](../../Sources/Design/ParkedCarView.swift#L79) | `Button("Remove parked car", role: .destructive) {` | Kontext |
| [84](../../Sources/Design/ParkedCarView.swift#L84) | `Button("Cancel", role: .cancel) {}` | Zachovat |

#### Detail místa — PlaceDetailView

| Řádek | Akce nebo ovládací prvek | Dispozice 2.0 |
|---|---|---|
| [169](../../Sources/Design/PlaceDetailView.swift#L169) | `Button {` | Kontext |
| [192](../../Sources/Design/PlaceDetailView.swift#L192) | `Button {` | Kontext |
| [303](../../Sources/Design/PlaceDetailView.swift#L303) | `Button(action: {` | Kontext |
| [314](../../Sources/Design/PlaceDetailView.swift#L314) | `Button {` | Kontext |
| [325](../../Sources/Design/PlaceDetailView.swift#L325) | `ShareLink(item: shareURL) {` | Menu |
| [330](../../Sources/Design/PlaceDetailView.swift#L330) | `Link(destination: dial) {` | Kontext |
| [356](../../Sources/Design/PlaceDetailView.swift#L356) | `Button {` | Kontext |
| [475](../../Sources/Design/PlaceDetailView.swift#L475) | `Button {` | Kontext |
| [549](../../Sources/Design/PlaceDetailView.swift#L549) | `Button {` | Kontext |
| [679](../../Sources/Design/PlaceDetailView.swift#L679) | `Button {` | Kontext |
| [720](../../Sources/Design/PlaceDetailView.swift#L720) | `Link(destination: dial) {` | Kontext |
| [730](../../Sources/Design/PlaceDetailView.swift#L730) | `Link(destination: url) {` | Kontext |
| [737](../../Sources/Design/PlaceDetailView.swift#L737) | `Button { sheet = .more } label: {` | Kontext |
| [744](../../Sources/Design/PlaceDetailView.swift#L744) | `Button {` | Kontext |
| [780](../../Sources/Design/PlaceDetailView.swift#L780) | `Button(action: onMeasure) {` | Kontext |
| [793](../../Sources/Design/PlaceDetailView.swift#L793) | `Link(destination: appleURL) {` | Kontext |
| [809](../../Sources/Design/PlaceDetailView.swift#L809) | `Link(destination: googleURL) {` | Kontext |
| [938](../../Sources/Design/PlaceDetailView.swift#L938) | `TextField("Name (optional)", text: $name)` | Zachovat |
| [939](../../Sources/Design/PlaceDetailView.swift#L939) | `TextField("Note (optional)", text: $note, axis: .vertical)` | Zachovat |
| [943](../../Sources/Design/PlaceDetailView.swift#L943) | `Picker("Role", selection: $role) {` | Kontext |
| [951](../../Sources/Design/PlaceDetailView.swift#L951) | `Picker("Collection", selection: $collectionID) {` | Kontext |
| [964](../../Sources/Design/PlaceDetailView.swift#L964) | `Button("Cancel") { dismiss() }` | Zachovat |
| [967](../../Sources/Design/PlaceDetailView.swift#L967) | `Button("Save") {` | Zachovat |
| [1028](../../Sources/Design/PlaceDetailView.swift#L1028) | `Link("Wikimedia Commons", destination: source)` | Kontext |
| [1038](../../Sources/Design/PlaceDetailView.swift#L1038) | `Button("Done") { dismiss() }` | Zachovat |
| [1080](../../Sources/Design/PlaceDetailView.swift#L1080) | `.toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }` | Zachovat |

#### Radary — RadarMapViews

| Řádek | Akce nebo ovládací prvek | Dispozice 2.0 |
|---|---|---|
| [38](../../Sources/Design/RadarMapViews.swift#L38) | `Button(action: onTap) {` | Kontext |
| [135](../../Sources/Design/RadarMapViews.swift#L135) | `Link(destination: osmURL) {` | Kontext |
| [148](../../Sources/Design/RadarMapViews.swift#L148) | `Button("Done") { dismiss() }` | Zachovat |
| [182](../../Sources/Design/RadarMapViews.swift#L182) | `Toggle("Show radar layer on the map", isOn: $settings.road.radarMapEnabled)` | Menu |
| [188](../../Sources/Design/RadarMapViews.swift#L188) | `Button {` | Kontext |
| [199](../../Sources/Design/RadarMapViews.swift#L199) | `Button("Revoke radar map consent", role: .destructive) {` | Kontext |
| [211](../../Sources/Design/RadarMapViews.swift#L211) | `Button {` | Kontext |
| [220](../../Sources/Design/RadarMapViews.swift#L220) | `Toggle("Fixed speed cameras", isOn: $settings.road.fixedCameras)` | Menu |
| [222](../../Sources/Design/RadarMapViews.swift#L222) | `Toggle("Red-light cameras", isOn: $settings.road.redLightCameras)` | Menu |
| [223](../../Sources/Design/RadarMapViews.swift#L223) | `Toggle("Average speed sections", isOn: $settings.road.averageSpeedZones)` | Menu |
| [224](../../Sources/Design/RadarMapViews.swift#L224) | `Toggle("Reported mobile enforcement", isOn: $settings.road.mobileCameras)` | Menu |
| [233](../../Sources/Design/RadarMapViews.swift#L233) | `Toggle("Show camera warning card", isOn: $settings.road.cameraVisual)` | Menu |
| [235](../../Sources/Design/RadarMapViews.swift#L235) | `Toggle("Show measured average speed", isOn: $settings.road.showAverageSpeed)` | Menu |
| [237](../../Sources/Design/RadarMapViews.swift#L237) | `Toggle("Show camera markers during navigation", isOn: $settings.road.showCameraMarkers)` | Menu |
| [238](../../Sources/Design/RadarMapViews.swift#L238) | `Picker("Warning distance", selection: $settings.road.cameraWarningMode) {` | Menu |
| [244](../../Sources/Design/RadarMapViews.swift#L244) | `Picker("Warning lead", selection: $settings.road.cameraWarningPreference) {` | Menu |
| [253](../../Sources/Design/RadarMapViews.swift#L253) | `Stepper("Camera warning distance \(Int(settings.road.cameraDistance)) m",` | Menu |
| [259](../../Sources/Design/RadarMapViews.swift#L259) | `Toggle("Play camera warning tone", isOn: $settings.road.cameraSound)` | Menu |
| [261](../../Sources/Design/RadarMapViews.swift#L261) | `Toggle("Speak camera warnings", isOn: $settings.road.cameraVoice)` | Menu |
| [263](../../Sources/Design/RadarMapViews.swift#L263) | `Button {` | Kontext |
| [282](../../Sources/Design/RadarMapViews.swift#L282) | `NavigationLink {` | Kontext |
| [291](../../Sources/Design/RadarMapViews.swift#L291) | `Button(role: .destructive) {` | Kontext |

#### RoadFeeCatalogView — RoadFeeCatalogView

| Řádek | Akce nebo ovládací prvek | Dispozice 2.0 |
|---|---|---|
| [34](../../Sources/Design/RoadFeeCatalogView.swift#L34) | `Link("Official information", destination: url)` | Kontext |

#### Silniční data — RoadIntelligenceViews

| Řádek | Akce nebo ovládací prvek | Dispozice 2.0 |
|---|---|---|
| [241](../../Sources/Design/RoadIntelligenceViews.swift#L241) | `Link("© OpenStreetMap contributors", destination: URL(string: "https://www.openstreetmap.org/copyright")!)` | Kontext |
| [256](../../Sources/Design/RoadIntelligenceViews.swift#L256) | `Toggle("Use OpenStreetMap road data", isOn: $settings.road.enabled)` | Nahradit podle souhlasu/provideru |
| [262](../../Sources/Design/RoadIntelligenceViews.swift#L262) | `Toggle("Show posted speed limit", isOn: $settings.road.showLimit)` | Menu |
| [263](../../Sources/Design/RoadIntelligenceViews.swift#L263) | `Toggle("Warn when exceeding the limit", isOn: $settings.road.warnOverspeed)` | Menu |
| [265](../../Sources/Design/RoadIntelligenceViews.swift#L265) | `Stepper("Warning tolerance \(Int(settings.road.tolerance)) km/h",` | Menu |
| [267](../../Sources/Design/RoadIntelligenceViews.swift#L267) | `Toggle("Play warning sound", isOn: $settings.road.soundOverspeed)` | Menu |
| [268](../../Sources/Design/RoadIntelligenceViews.swift#L268) | `Toggle("Speak speed warning", isOn: $settings.road.speakOverspeed)` | Menu |
| [272](../../Sources/Design/RoadIntelligenceViews.swift#L272) | `Toggle("Show upcoming speed limits", isOn: $settings.road.upcomingLimit)` | Menu |
| [276](../../Sources/Design/RoadIntelligenceViews.swift#L276) | `NavigationLink {` | Kontext |
| [293](../../Sources/Design/RoadIntelligenceViews.swift#L293) | `Toggle("Show road name or number", isOn: $settings.road.showRoadName)` | Menu |
| [294](../../Sources/Design/RoadIntelligenceViews.swift#L294) | `Toggle("Advanced lane guidance", isOn: $settings.road.showLaneGuidance)` | Menu |
| [296](../../Sources/Design/RoadIntelligenceViews.swift#L296) | `Toggle("Lane voice", isOn: $settings.road.laneVoice)` | Menu |
| [297](../../Sources/Design/RoadIntelligenceViews.swift#L297) | `Picker("Advance timing", selection: $settings.road.laneAdvanceTiming) {` | Menu |
| [302](../../Sources/Design/RoadIntelligenceViews.swift#L302) | `Toggle("Show mapped lane layout", isOn: $settings.road.showMappedLaneLayout)` | Menu |
| [304](../../Sources/Design/RoadIntelligenceViews.swift#L304) | `Toggle("Show highway signboards", isOn: $settings.road.showHighwaySignboards)` | Menu |
| [317](../../Sources/Design/RoadIntelligenceViews.swift#L317) | `Toggle("Show traffic signals", isOn: $settings.road.showTrafficSignals)` | Menu |
| [318](../../Sources/Design/RoadIntelligenceViews.swift#L318) | `Toggle("Show stop and give-way signs", isOn: $settings.road.showStopSigns)` | Menu |
| [319](../../Sources/Design/RoadIntelligenceViews.swift#L319) | `Toggle("Show railway crossings", isOn: $settings.road.showRailwayCrossings)` | Menu |
| [320](../../Sources/Design/RoadIntelligenceViews.swift#L320) | `Toggle("Show tunnels and bridges", isOn: $settings.road.showStructures)` | Menu |
| [321](../../Sources/Design/RoadIntelligenceViews.swift#L321) | `Toggle("Show toll roads", isOn: $settings.road.showToll)` | Menu |
| [322](../../Sources/Design/RoadIntelligenceViews.swift#L322) | `Toggle("Show height, weight and access restrictions", isOn: $settings.road.showRestrictions)` | Menu |
| [323](../../Sources/Design/RoadIntelligenceViews.swift#L323) | `Toggle("Show mapped camera markers", isOn: $settings.road.showCameraMarkers)` | Menu |
| [326](../../Sources/Design/RoadIntelligenceViews.swift#L326) | `NavigationLink {` | Kontext |
| [341](../../Sources/Design/RoadIntelligenceViews.swift#L341) | `Button("Clear road data cache", role: .destructive) {` | Kontext |

#### Knihovna tras — RouteLibraryView

| Řádek | Akce nebo ovládací prvek | Dispozice 2.0 |
|---|---|---|
| [59](../../Sources/Design/RouteLibraryView.swift#L59) | `Toggle("Keep route history", isOn: $library.historyEnabled)` | Kontext |
| [82](../../Sources/Design/RouteLibraryView.swift#L82) | `Button("Clear route history", role: .destructive) { clearing = true }` | Kontext |
| [89](../../Sources/Design/RouteLibraryView.swift#L89) | `TextField("Route name", text: $name)` | Zachovat |
| [90](../../Sources/Design/RouteLibraryView.swift#L90) | `Button("Cancel", role: .cancel) {}` | Zachovat |
| [91](../../Sources/Design/RouteLibraryView.swift#L91) | `Button("Save") {` | Zachovat |
| [97](../../Sources/Design/RouteLibraryView.swift#L97) | `Button("Clear route history", role: .destructive) { library.clearHistory() }` | Kontext |
| [98](../../Sources/Design/RouteLibraryView.swift#L98) | `Button("Cancel", role: .cancel) {}` | Zachovat |
| [113](../../Sources/Design/RouteLibraryView.swift#L113) | `Button {` | Kontext |
| [127](../../Sources/Design/RouteLibraryView.swift#L127) | `Button {` | Kontext |
| [161](../../Sources/Design/RouteLibraryView.swift#L161) | `Menu {` | Kontext |
| [163](../../Sources/Design/RouteLibraryView.swift#L163) | `Button(record.favorite` | Kontext |
| [169](../../Sources/Design/RouteLibraryView.swift#L169) | `Button("Rename itinerary", systemImage: "pencil") {` | Kontext |
| [174](../../Sources/Design/RouteLibraryView.swift#L174) | `Button("Duplicate itinerary", systemImage: "plus.square.on.square") {` | Kontext |
| [177](../../Sources/Design/RouteLibraryView.swift#L177) | `Button("Trip notes", systemImage: "note.text") {` | Kontext |
| [181](../../Sources/Design/RouteLibraryView.swift#L181) | `Button("Share itinerary", systemImage: "square.and.arrow.up") {` | Menu |
| [184](../../Sources/Design/RouteLibraryView.swift#L184) | `Button("Delete itinerary", systemImage: "trash", role: .destructive) {` | Kontext |
| [228](../../Sources/Design/RouteLibraryView.swift#L228) | `Link(destination: url) { Label("Website", systemImage: "safari").frame(minHeight: 44) }` | Kontext |
| [230](../../Sources/Design/RouteLibraryView.swift#L230) | `Button(action: add) {` | Kontext |

#### RouteOptimizationViews — RouteOptimizationViews

| Řádek | Akce nebo ovládací prvek | Dispozice 2.0 |
|---|---|---|
| [15](../../Sources/Design/RouteOptimizationViews.swift#L15) | `Button {` | Kontext |
| [35](../../Sources/Design/RouteOptimizationViews.swift#L35) | `Button("Cancel") { session.cancelOptimization() }` | Zachovat |
| [48](../../Sources/Design/RouteOptimizationViews.swift#L48) | `Button("Try again") { session.requestOptimization() }` | Zachovat |
| [59](../../Sources/Design/RouteOptimizationViews.swift#L59) | `Button("Try again") { session.requestOptimization() }` | Zachovat |
| [65](../../Sources/Design/RouteOptimizationViews.swift#L65) | `Button {` | Kontext |
| [121](../../Sources/Design/RouteOptimizationViews.swift#L121) | `Button("Use Valhalla estimate") {` | Kontext |
| [127](../../Sources/Design/RouteOptimizationViews.swift#L127) | `Button("Not now") { session.cancelOptimization() }` | Zachovat |
| [167](../../Sources/Design/RouteOptimizationViews.swift#L167) | `Button("Keep original") {` | Menu |
| [173](../../Sources/Design/RouteOptimizationViews.swift#L173) | `Button("Apply") {` | Zachovat |

#### Plán trasy — RoutePlannerPanel

| Řádek | Akce nebo ovládací prvek | Dispozice 2.0 |
|---|---|---|
| [68](../../Sources/Design/RoutePlannerPanel.swift#L68) | `Button {` | Kontext |
| [88](../../Sources/Design/RoutePlannerPanel.swift#L88) | `DatePicker(scheduleChoice.title, selection: Binding(` | Kontext |
| [121](../../Sources/Design/RoutePlannerPanel.swift#L121) | `Button("Restore draft") { session.restoreRecoverableDraft() }` | Kontext |
| [123](../../Sources/Design/RoutePlannerPanel.swift#L123) | `Button("Discard") { session.discardRecoverableDraft() }` | Kontext |
| [137](../../Sources/Design/RoutePlannerPanel.swift#L137) | `Button {` | Kontext |
| [175](../../Sources/Design/RoutePlannerPanel.swift#L175) | `Menu {` | Kontext |
| [177](../../Sources/Design/RoutePlannerPanel.swift#L177) | `Button {` | Kontext |
| [202](../../Sources/Design/RoutePlannerPanel.swift#L202) | `Menu {` | Kontext |
| [203](../../Sources/Design/RoutePlannerPanel.swift#L203) | `Toggle("Avoid highways", isOn: preference(\.avoidHighways))` | Kontext |
| [204](../../Sources/Design/RoutePlannerPanel.swift#L204) | `Toggle("Avoid tolls", isOn: preference(\.avoidTolls))` | Kontext |
| [205](../../Sources/Design/RoutePlannerPanel.swift#L205) | `Toggle("Avoid ferries", isOn: preference(\.avoidFerries))` | Kontext |
| [222](../../Sources/Design/RoutePlannerPanel.swift#L222) | `Menu {` | Kontext |
| [224](../../Sources/Design/RoutePlannerPanel.swift#L224) | `Button {` | Kontext |
| [260](../../Sources/Design/RoutePlannerPanel.swift#L260) | `Button {` | Kontext |
| [292](../../Sources/Design/RoutePlannerPanel.swift#L292) | `Menu {` | Kontext |
| [293](../../Sources/Design/RoutePlannerPanel.swift#L293) | `Button("Reverse itinerary", systemImage: "arrow.up.arrow.down") {` | Menu |
| [297](../../Sources/Design/RoutePlannerPanel.swift#L297) | `Button("Undo", systemImage: "arrow.uturn.backward") {` | Kontext |
| [302](../../Sources/Design/RoutePlannerPanel.swift#L302) | `Toggle("Keep origin fixed", isOn: Binding(` | Menu |
| [306](../../Sources/Design/RoutePlannerPanel.swift#L306) | `Toggle("Keep destination fixed", isOn: Binding(` | Menu |
| [340](../../Sources/Design/RoutePlannerPanel.swift#L340) | `Button {` | Kontext |
| [369](../../Sources/Design/RoutePlannerPanel.swift#L369) | `Button {` | Kontext |
| [399](../../Sources/Design/RoutePlannerPanel.swift#L399) | `Button {` | Kontext |
| [471](../../Sources/Design/RoutePlannerPanel.swift#L471) | `Menu {` | Kontext |
| [473](../../Sources/Design/RoutePlannerPanel.swift#L473) | `Button("Set as origin", systemImage: "location.fill") {` | Kontext |
| [478](../../Sources/Design/RoutePlannerPanel.swift#L478) | `Button("Set as destination", systemImage: "mappin") {` | Kontext |
| [483](../../Sources/Design/RoutePlannerPanel.swift#L483) | `Button("Move earlier", systemImage: "arrow.up") {` | Kontext |
| [488](../../Sources/Design/RoutePlannerPanel.swift#L488) | `Button("Move later", systemImage: "arrow.down") {` | Kontext |
| [492](../../Sources/Design/RoutePlannerPanel.swift#L492) | `Button(waypoint.isLocked` | Kontext |
| [498](../../Sources/Design/RoutePlannerPanel.swift#L498) | `Button("Edit details", systemImage: "slider.horizontal.3") {` | Menu |
| [502](../../Sources/Design/RoutePlannerPanel.swift#L502) | `Button("Remove stop", systemImage: "trash", role: .destructive) {` | Menu |
| [569](../../Sources/Design/RoutePlannerPanel.swift#L569) | `calculateButton("Calculate route")` | Kontext |
| [574](../../Sources/Design/RoutePlannerPanel.swift#L574) | `calculateButton("Try again")` | Zachovat |
| [582](../../Sources/Design/RoutePlannerPanel.swift#L582) | `Button("Cancel", role: .cancel) { session.cancel() }` | Zachovat |
| [598](../../Sources/Design/RoutePlannerPanel.swift#L598) | `Button("Fit route on map", systemImage: "arrow.up.left.and.arrow.down.right") {` | Sloučit |
| [603](../../Sources/Design/RoutePlannerPanel.swift#L603) | `calculateButton("Try again")` | Zachovat |
| [610](../../Sources/Design/RoutePlannerPanel.swift#L610) | `calculateButton("Try again")` | Zachovat |
| [617](../../Sources/Design/RoutePlannerPanel.swift#L617) | `calculateButton("Calculate route")` | Kontext |
| [620](../../Sources/Design/RoutePlannerPanel.swift#L620) | `Button("Recalculate", systemImage: "arrow.clockwise") { calculate() }` | Kontext |
| [633](../../Sources/Design/RoutePlannerPanel.swift#L633) | `private func calculateButton(_ title: LocalizedStringKey) -> some View {` | Kontext |
| [634](../../Sources/Design/RoutePlannerPanel.swift#L634) | `Button(action: calculate) {` | Kontext |

#### Náhled trasy — RoutePreviewViews

| Řádek | Akce nebo ovládací prvek | Dispozice 2.0 |
|---|---|---|
| [54](../../Sources/Design/RoutePreviewViews.swift#L54) | `DisclosureGroup("Route details") { legs(selected) }` | Menu |
| [65](../../Sources/Design/RoutePreviewViews.swift#L65) | `DisclosureGroup("Save and share itinerary") { transferActions }` | Menu |
| [75](../../Sources/Design/RoutePreviewViews.swift#L75) | `Button("Share without GPS coordinates") { share(includeCurrent: false) }` | Menu |
| [76](../../Sources/Design/RoutePreviewViews.swift#L76) | `Button("Include GPS coordinates") { share(includeCurrent: true) }` | Menu |
| [77](../../Sources/Design/RoutePreviewViews.swift#L77) | `Button("Cancel", role: .cancel) {}` | Zachovat |
| [82](../../Sources/Design/RoutePreviewViews.swift#L82) | `TextField("Route name", text: $routeName)` | Zachovat |
| [83](../../Sources/Design/RoutePreviewViews.swift#L83) | `Button("Cancel", role: .cancel) {}` | Zachovat |
| [84](../../Sources/Design/RoutePreviewViews.swift#L84) | `Button("Save") {` | Zachovat |
| [114](../../Sources/Design/RoutePreviewViews.swift#L114) | `Button(action: startNavigation) {` | Zachovat |
| [125](../../Sources/Design/RoutePreviewViews.swift#L125) | `return Button {` | Kontext |
| [252](../../Sources/Design/RoutePreviewViews.swift#L252) | `Button(action: action) {` | Kontext |
| [328](../../Sources/Design/RoutePreviewViews.swift#L328) | `DisclosureGroup("Trip sections") {` | Kontext |
| [347](../../Sources/Design/RoutePreviewViews.swift#L347) | `Menu {` | Kontext |
| [349](../../Sources/Design/RoutePreviewViews.swift#L349) | `Button {` | Kontext |
| [381](../../Sources/Design/RoutePreviewViews.swift#L381) | `Button {` | Kontext |
| [399](../../Sources/Design/RoutePreviewViews.swift#L399) | `Button("Save itinerary", systemImage: "bookmark") {` | Zachovat |
| [411](../../Sources/Design/RoutePreviewViews.swift#L411) | `Button("Share itinerary", systemImage: "square.and.arrow.up") {` | Menu |
| [421](../../Sources/Design/RoutePreviewViews.swift#L421) | `Button("Open in Apple Maps", systemImage: "map") { openURL(link.url) }` | Menu |
| [483](../../Sources/Design/RoutePreviewViews.swift#L483) | `Button { focus(step) } label: { stepLabel(step, maneuver: maneuver) }` | Kontext |

#### RouteShareViews — RouteShareViews

| Řádek | Akce nebo ovládací prvek | Dispozice 2.0 |
|---|---|---|
| [92](../../Sources/Design/RouteShareViews.swift#L92) | `Toggle("Include private labels and notes", isOn: $includePrivateDetails)` | Menu |
| [118](../../Sources/Design/RouteShareViews.swift#L118) | `Button("Done") { dismiss() }` | Zachovat |
| [121](../../Sources/Design/RouteShareViews.swift#L121) | `ShareLink(item: text) {` | Menu |
| [148](../../Sources/Design/RouteShareViews.swift#L148) | `TextField("Private notes", text: $notes, axis: .vertical)` | Zachovat |
| [161](../../Sources/Design/RouteShareViews.swift#L161) | `Button("Cancel") { dismiss() }` | Zachovat |
| [164](../../Sources/Design/RouteShareViews.swift#L164) | `Button("Save") {` | Zachovat |

#### RouteWaypointDetailsView — RouteWaypointDetailsView

| Řádek | Akce nebo ovládací prvek | Dispozice 2.0 |
|---|---|---|
| [54](../../Sources/Design/RouteWaypointDetailsView.swift#L54) | `Slider(value: $visitMinutes, in: 0...180, step: 5)` | Zachovat |
| [58](../../Sources/Design/RouteWaypointDetailsView.swift#L58) | `Button(shortDuration(value)) { visitMinutes = value }` | Kontext |
| [70](../../Sources/Design/RouteWaypointDetailsView.swift#L70) | `Toggle("Set an arrival window", isOn: $windowEnabled)` | Kontext |
| [73](../../Sources/Design/RouteWaypointDetailsView.swift#L73) | `Picker("Constraint", selection: $windowKind) {` | Kontext |
| [79](../../Sources/Design/RouteWaypointDetailsView.swift#L79) | `DatePicker("Time", selection: $windowStart,` | Zachovat |
| [82](../../Sources/Design/RouteWaypointDetailsView.swift#L82) | `DatePicker("Until", selection: $windowEnd,` | Kontext |
| [85](../../Sources/Design/RouteWaypointDetailsView.swift#L85) | `Toggle("Hard constraint", isOn: $windowHard)` | Kontext |
| [95](../../Sources/Design/RouteWaypointDetailsView.swift#L95) | `Toggle("Lock this position", isOn: $locked)` | Kontext |
| [111](../../Sources/Design/RouteWaypointDetailsView.swift#L111) | `Picker("Planning preference", selection: $openingRequirement) {` | Kontext |
| [125](../../Sources/Design/RouteWaypointDetailsView.swift#L125) | `TextField("Private note", text: $notes, axis: .vertical)` | Zachovat |
| [139](../../Sources/Design/RouteWaypointDetailsView.swift#L139) | `Button("Cancel") { dismiss() }` | Zachovat |
| [142](../../Sources/Design/RouteWaypointDetailsView.swift#L142) | `Button("Save") { save() }` | Zachovat |

#### RouteWaypointEditor — RouteWaypointEditor

| Řádek | Akce nebo ovládací prvek | Dispozice 2.0 |
|---|---|---|
| [19](../../Sources/Design/RouteWaypointEditor.swift#L19) | `Button {` | Kontext |
| [42](../../Sources/Design/RouteWaypointEditor.swift#L42) | `Button {` | Kontext |
| [66](../../Sources/Design/RouteWaypointEditor.swift#L66) | `TextField("Search places or coordinates", text: $search.query)` | Zachovat |
| [74](../../Sources/Design/RouteWaypointEditor.swift#L74) | `NovaIconButton(title: "Clear search", icon: "xmark.circle.fill", tint: .secondary) {` | Kontext |
| [86](../../Sources/Design/RouteWaypointEditor.swift#L86) | `Button {` | Kontext |
| [111](../../Sources/Design/RouteWaypointEditor.swift#L111) | `Button {` | Kontext |
| [146](../../Sources/Design/RouteWaypointEditor.swift#L146) | `Button {` | Kontext |
| [196](../../Sources/Design/RouteWaypointEditor.swift#L196) | `Button {` | Kontext |
| [206](../../Sources/Design/RouteWaypointEditor.swift#L206) | `Button(action: submit) {` | Kontext |
| [228](../../Sources/Design/RouteWaypointEditor.swift#L228) | `Button {` | Kontext |
| [247](../../Sources/Design/RouteWaypointEditor.swift#L247) | `Button("Try again", action: submit).font(.subheadline.weight(.semibold))` | Zachovat |

#### Knihovna míst — SavedPlacesView

| Řádek | Akce nebo ovládací prvek | Dispozice 2.0 |
|---|---|---|
| [155](../../Sources/Design/SavedPlacesView.swift#L155) | `Menu {` | Kontext |
| [158](../../Sources/Design/SavedPlacesView.swift#L158) | `Button {` | Kontext |
| [169](../../Sources/Design/SavedPlacesView.swift#L169) | `Button {` | Kontext |
| [176](../../Sources/Design/SavedPlacesView.swift#L176) | `Button {` | Kontext |
| [186](../../Sources/Design/SavedPlacesView.swift#L186) | `Button {` | Kontext |
| [192](../../Sources/Design/SavedPlacesView.swift#L192) | `Button {` | Kontext |
| [206](../../Sources/Design/SavedPlacesView.swift#L206) | `Button("Done") { dismiss() }` | Zachovat |
| [254](../../Sources/Design/SavedPlacesView.swift#L254) | `Button("OK", role: .cancel) {}` | Zachovat |
| [259](../../Sources/Design/SavedPlacesView.swift#L259) | `Button("Cancel", role: .cancel) {}` | Zachovat |
| [260](../../Sources/Design/SavedPlacesView.swift#L260) | `Button("Reset", role: .destructive) {` | Kontext |
| [286](../../Sources/Design/SavedPlacesView.swift#L286) | `Button("Restore from backup") {` | Kontext |
| [293](../../Sources/Design/SavedPlacesView.swift#L293) | `Button("Reset storage", role: .destructive) {` | Kontext |
| [351](../../Sources/Design/SavedPlacesView.swift#L351) | `TextField("Search saved places", text: $query)` | Zachovat |
| [354](../../Sources/Design/SavedPlacesView.swift#L354) | `Button { query = "" } label: {` | Kontext |
| [365](../../Sources/Design/SavedPlacesView.swift#L365) | `Button {` | Kontext |
| [390](../../Sources/Design/SavedPlacesView.swift#L390) | `Button {` | Kontext |
| [410](../../Sources/Design/SavedPlacesView.swift#L410) | `Button {` | Kontext |
| [428](../../Sources/Design/SavedPlacesView.swift#L428) | `Button {` | Kontext |
| [458](../../Sources/Design/SavedPlacesView.swift#L458) | `Button {` | Kontext |
| [470](../../Sources/Design/SavedPlacesView.swift#L470) | `Button {` | Kontext |
| [504](../../Sources/Design/SavedPlacesView.swift#L504) | `Button {` | Kontext |
| [535](../../Sources/Design/SavedPlacesView.swift#L535) | `.onTapGesture {` | Kontext + dostupná alternativa |
| [564](../../Sources/Design/SavedPlacesView.swift#L564) | `Button("Clear search history", role: .destructive) {` | Kontext |
| [592](../../Sources/Design/SavedPlacesView.swift#L592) | `Button {` | Kontext |
| [678](../../Sources/Design/SavedPlacesView.swift#L678) | `Button(action: onNavigate) {` | Kontext |
| [689](../../Sources/Design/SavedPlacesView.swift#L689) | `Menu {` | Kontext |
| [690](../../Sources/Design/SavedPlacesView.swift#L690) | `Button {` | Kontext |
| [695](../../Sources/Design/SavedPlacesView.swift#L695) | `Button(role: .destructive, action: onDelete) {` | Kontext |
| [710](../../Sources/Design/SavedPlacesView.swift#L710) | `.onTapGesture(perform: onSelect)` | Kontext + dostupná alternativa |
| [729](../../Sources/Design/SavedPlacesView.swift#L729) | `TextField("Collection name", text: $name)` | Zachovat |
| [730](../../Sources/Design/SavedPlacesView.swift#L730) | `Toggle("Show on map", isOn: $isVisibleOnMap)` | Kontext |
| [737](../../Sources/Design/SavedPlacesView.swift#L737) | `Button {` | Kontext |
| [758](../../Sources/Design/SavedPlacesView.swift#L758) | `Button {` | Kontext |
| [775](../../Sources/Design/SavedPlacesView.swift#L775) | `Button("Delete collection", role: .destructive) {` | Kontext |
| [786](../../Sources/Design/SavedPlacesView.swift#L786) | `Button("Cancel") { dismiss() }` | Zachovat |
| [789](../../Sources/Design/SavedPlacesView.swift#L789) | `Button("Save") {` | Zachovat |
| [833](../../Sources/Design/SavedPlacesView.swift#L833) | `TextField("Name (optional)", text: $name)` | Zachovat |
| [834](../../Sources/Design/SavedPlacesView.swift#L834) | `TextField("Note (optional)", text: $note, axis: .vertical)` | Zachovat |
| [838](../../Sources/Design/SavedPlacesView.swift#L838) | `Picker("Role", selection: $role) {` | Kontext |
| [846](../../Sources/Design/SavedPlacesView.swift#L846) | `Picker("Collection", selection: $collectionID) {` | Kontext |
| [859](../../Sources/Design/SavedPlacesView.swift#L859) | `Button("Cancel") { dismiss() }` | Zachovat |
| [862](../../Sources/Design/SavedPlacesView.swift#L862) | `Button("Save") {` | Zachovat |
| [925](../../Sources/Design/SavedPlacesView.swift#L925) | `Picker("Mode", selection: $mode) {` | Kontext |
| [952](../../Sources/Design/SavedPlacesView.swift#L952) | `Toggle("Import valid items only", isOn: $allowCorruptedPartial)` | Kontext |
| [963](../../Sources/Design/SavedPlacesView.swift#L963) | `Button("Cancel") { dismiss() }` | Zachovat |
| [966](../../Sources/Design/SavedPlacesView.swift#L966) | `Button("Import") {` | Kontext |
| [978](../../Sources/Design/SavedPlacesView.swift#L978) | `Button("Cancel", role: .cancel) {}` | Zachovat |
| [979](../../Sources/Design/SavedPlacesView.swift#L979) | `Button("Replace all", role: .destructive) {` | Kontext |
| [1022](../../Sources/Design/SavedPlacesView.swift#L1022) | `Button("Restore") {` | Kontext |
| [1041](../../Sources/Design/SavedPlacesView.swift#L1041) | `Button("Done") { dismiss() }` | Zachovat |

#### Hledání — SearchContents

| Řádek | Akce nebo ovládací prvek | Dispozice 2.0 |
|---|---|---|
| [66](../../Sources/Design/SearchContents.swift#L66) | `Button("Show all", action: onClearCluster)` | Sloučit |
| [80](../../Sources/Design/SearchContents.swift#L80) | `Button(action: onShowResults) {` | Sloučit |
| [125](../../Sources/Design/SearchContents.swift#L125) | `Button(action: onSearchWider) {` | Kontext |
| [136](../../Sources/Design/SearchContents.swift#L136) | `Button(action: onRetry) {` | Zachovat |
| [153](../../Sources/Design/SearchContents.swift#L153) | `Button(action: onRetry) {` | Zachovat |
| [175](../../Sources/Design/SearchContents.swift#L175) | `Button {` | Kontext |
| [207](../../Sources/Design/SearchContents.swift#L207) | `Button(action: onExpandResults) {` | Sloučit |
| [238](../../Sources/Design/SearchContents.swift#L238) | `Button {` | Kontext |
| [325](../../Sources/Design/SearchContents.swift#L325) | `Button { onSavedPin(pin) } label: {` | Zachovat |
| [352](../../Sources/Design/SearchContents.swift#L352) | `Button("Clear") { library.clearRecentPlaces() }` | Kontext |
| [363](../../Sources/Design/SearchContents.swift#L363) | `Button {` | Kontext |
| [390](../../Sources/Design/SearchContents.swift#L390) | `Button("Clear") { library.clearHistory() }` | Kontext |
| [401](../../Sources/Design/SearchContents.swift#L401) | `Button {` | Kontext |
| [429](../../Sources/Design/SearchContents.swift#L429) | `Button { onSavedPin(pin) } label: {` | Zachovat |
| [457](../../Sources/Design/SearchContents.swift#L457) | `categoryButton(category)` | Kontext |
| [462](../../Sources/Design/SearchContents.swift#L462) | `Toggle("Search in this map area", isOn: $search.inVisibleRegion)` | Sloučit |
| [470](../../Sources/Design/SearchContents.swift#L470) | `private func categoryButton(_ category: PlaceCategory) -> some View {` | Kontext |
| [472](../../Sources/Design/SearchContents.swift#L472) | `return Button { onCategory(category) } label: {` | Kontext |
| [504](../../Sources/Design/SearchContents.swift#L504) | `Button(action: action) {` | Kontext |

#### ServiceAreaListView — ServiceAreaListView

| Řádek | Akce nebo ovládací prvek | Dispozice 2.0 |
|---|---|---|
| [60](../../Sources/Design/ServiceAreaListView.swift#L60) | `Button("Close") { dismiss() }` | Zachovat |
| [69](../../Sources/Design/ServiceAreaListView.swift#L69) | `Button {` | Kontext |

#### Nastavení — SettingsView

| Řádek | Akce nebo ovládací prvek | Dispozice 2.0 |
|---|---|---|
| [34](../../Sources/Design/SettingsView.swift#L34) | `NavigationLink {` | Kontext |
| [41](../../Sources/Design/SettingsView.swift#L41) | `NavigationLink {` | Kontext |
| [43](../../Sources/Design/SettingsView.swift#L43) | `Picker("Distance units", selection: $settings.units) {` | Menu |
| [53](../../Sources/Design/SettingsView.swift#L53) | `NavigationLink {` | Kontext |
| [62](../../Sources/Design/SettingsView.swift#L62) | `Toggle("Haptic feedback", isOn: $settings.haptics)` | Menu |
| [70](../../Sources/Design/SettingsView.swift#L70) | `NavigationLink {` | Kontext |
| [79](../../Sources/Design/SettingsView.swift#L79) | `NavigationLink {` | Kontext |
| [88](../../Sources/Design/SettingsView.swift#L88) | `NavigationLink {` | Kontext |
| [98](../../Sources/Design/SettingsView.swift#L98) | `NavigationLink {` | Kontext |
| [111](../../Sources/Design/SettingsView.swift#L111) | `Toggle("Transit stops", isOn: $settings.transitLayer)` | Menu |
| [117](../../Sources/Design/SettingsView.swift#L117) | `NavigationLink {` | Kontext |
| [127](../../Sources/Design/SettingsView.swift#L127) | `NavigationLink {` | Kontext |
| [134](../../Sources/Design/SettingsView.swift#L134) | `NavigationLink {` | Kontext |
| [136](../../Sources/Design/SettingsView.swift#L136) | `Toggle("Avoid highways", isOn: $routes.preferences.avoidHighways)` | Kontext |
| [137](../../Sources/Design/SettingsView.swift#L137) | `Toggle("Avoid tolls", isOn: $routes.preferences.avoidTolls)` | Kontext |
| [138](../../Sources/Design/SettingsView.swift#L138) | `Toggle("Avoid ferries", isOn: $routes.preferences.avoidFerries)` | Kontext |
| [148](../../Sources/Design/SettingsView.swift#L148) | `NavigationLink {` | Kontext |
| [158](../../Sources/Design/SettingsView.swift#L158) | `NavigationLink {` | Kontext |
| [170](../../Sources/Design/SettingsView.swift#L170) | `Toggle("Keep route history", isOn: $routes.historyEnabled)` | Kontext |
| [176](../../Sources/Design/SettingsView.swift#L176) | `Button(role: .destructive) {` | Kontext |
| [195](../../Sources/Design/SettingsView.swift#L195) | `NavigationLink {` | Kontext |
| [204](../../Sources/Design/SettingsView.swift#L204) | `Button(role: .destructive) {` | Kontext |
| [237](../../Sources/Design/SettingsView.swift#L237) | `Button("Done") { dismiss() }` | Zachovat |
| [245](../../Sources/Design/SettingsView.swift#L245) | `Button("Cancel", role: .cancel) {}` | Zachovat |
| [246](../../Sources/Design/SettingsView.swift#L246) | `Button("Reset", role: .destructive) {` | Kontext |
| [310](../../Sources/Design/SettingsView.swift#L310) | `Button {` | Kontext |
| [420](../../Sources/Design/SettingsView.swift#L420) | `.toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }` | Zachovat |
| [456](../../Sources/Design/SettingsView.swift#L456) | `Toggle("Traffic", isOn: $settings.traffic)` | Menu |
| [460](../../Sources/Design/SettingsView.swift#L460) | `Toggle("Terrain relief", isOn: $settings.terrain)` | Menu |
| [463](../../Sources/Design/SettingsView.swift#L463) | `Toggle("Transit stops", isOn: $settings.transitLayer)` | Menu |
| [468](../../Sources/Design/SettingsView.swift#L468) | `Toggle("Points of Interest", isOn: $settings.showPOIs)` | Menu |
| [473](../../Sources/Design/SettingsView.swift#L473) | `Toggle("Muted map", isOn: $settings.mutedMap)` | Menu |
| [479](../../Sources/Design/SettingsView.swift#L479) | `Toggle("Radar layer", isOn: Binding(` | Kontext |
| [500](../../Sources/Design/SettingsView.swift#L500) | `Toggle("Show mapped camera markers", isOn: $navigation.road.showCameraMarkers)` | Kontext |
| [517](../../Sources/Design/SettingsView.swift#L517) | `Button("Allow OpenStreetMap radar data") {` | Kontext |
| [521](../../Sources/Design/SettingsView.swift#L521) | `Button("Cancel", role: .cancel) {}` | Zachovat |
| [535](../../Sources/Design/SettingsView.swift#L535) | `Picker("Routing provider", selection: $selectedProvider) {` | Kontext |
| [572](../../Sources/Design/SettingsView.swift#L572) | `Toggle("Automatic fallback routing", isOn: $fallbackEnabled)` | Kontext |
| [654](../../Sources/Design/SettingsView.swift#L654) | `Toggle("Integrate traffic into active route", isOn: $settings.integrateTrafficIntoRoute)` | Menu |
| [655](../../Sources/Design/SettingsView.swift#L655) | `Toggle("Apple Native Traffic fallback", isOn: $settings.appleNativeTrafficFallback)` | Menu |
| [657](../../Sources/Design/SettingsView.swift#L657) | `Toggle("Show traffic incidents", isOn: $settings.showTrafficIncidents)` | Menu |
| [658](../../Sources/Design/SettingsView.swift#L658) | `Toggle("Show traffic delays", isOn: $settings.showTrafficDelays)` | Menu |
| [665](../../Sources/Design/SettingsView.swift#L665) | `Toggle("Surrounding roads traffic", isOn: $settings.traffic)` | Menu |
| [689](../../Sources/Design/SettingsView.swift#L689) | `Toggle("Enable TomTom live traffic", isOn: $tomtomEnabled)` | Kontext |
| [701](../../Sources/Design/SettingsView.swift#L701) | `SecureField("TomTom Developer API key", text: $tomtomKeyInput)` | Kontext |
| [705](../../Sources/Design/SettingsView.swift#L705) | `Button("Save key") {` | Zachovat |
| [717](../../Sources/Design/SettingsView.swift#L717) | `Button("Remove key", role: .destructive) {` | Kontext |
| [749](../../Sources/Design/SettingsView.swift#L749) | `Picker("Search provider", selection: $settings.searchProvider) {` | Menu |
| [768](../../Sources/Design/SettingsView.swift#L768) | `Picker("POI provider", selection: $settings.poiProvider) {` | Menu |
| [776](../../Sources/Design/SettingsView.swift#L776) | `Toggle("OpenStreetMap details for Photon places", isOn: $settings.externalPlaceEnrichmentEnabled)` | Menu |
| [794](../../Sources/Design/SettingsView.swift#L794) | `Toggle("Low-data mode", isOn: $settings.lowDataMode)` | Menu |
| [799](../../Sources/Design/SettingsView.swift#L799) | `Button("Reset counters", role: .destructive) {` | Kontext |
| [822](../../Sources/Design/SettingsView.swift#L822) | `Picker("Map browsing", selection: $settings.browseOrientation) {` | Menu |
| [826](../../Sources/Design/SettingsView.swift#L826) | `Picker("Walking navigation", selection: $settings.walkingOrientation) {` | Menu |
| [830](../../Sources/Design/SettingsView.swift#L830) | `Picker("Driving navigation", selection: $settings.drivingOrientation) {` | Menu |
| [834](../../Sources/Design/SettingsView.swift#L834) | `Picker("Cycling navigation", selection: $settings.cyclingOrientation) {` | Menu |
| [838](../../Sources/Design/SettingsView.swift#L838) | `Picker("Free Drive", selection: $settings.freeDriveOrientation) {` | Menu |

#### Zastávky — TransitMapViews

| Řádek | Akce nebo ovládací prvek | Dispozice 2.0 |
|---|---|---|
| [61](../../Sources/Design/TransitMapViews.swift#L61) | `Button {` | Kontext |
| [119](../../Sources/Design/TransitMapViews.swift#L119) | `Button {` | Kontext |
| [171](../../Sources/Design/TransitMapViews.swift#L171) | `Button("Try again") { Task { await load() } }` | Zachovat |
| [176](../../Sources/Design/TransitMapViews.swift#L176) | `NavigationLink {` | Kontext |
| [188](../../Sources/Design/TransitMapViews.swift#L188) | `Button {` | Kontext |
| [205](../../Sources/Design/TransitMapViews.swift#L205) | `Button("Done") { dismiss() }` | Zachovat |
| [245](../../Sources/Design/TransitMapViews.swift#L245) | `NavigationLink {` | Kontext |

#### TransitNavigationView — TransitNavigationView

| Řádek | Akce nebo ovládací prvek | Dispozice 2.0 |
|---|---|---|
| [99](../../Sources/Design/TransitNavigationView.swift#L99) | `Button { onStep(false) } label: {` | Kontext |
| [105](../../Sources/Design/TransitNavigationView.swift#L105) | `Button { onStep(true) } label: {` | Kontext |

#### TransitRoutePreferencesView — TransitRoutePreferencesView

| Řádek | Akce nebo ovládací prvek | Dispozice 2.0 |
|---|---|---|
| [12](../../Sources/Design/TransitRoutePreferencesView.swift#L12) | `Toggle(isOn: includes(mode)) {` | Kontext |
| [23](../../Sources/Design/TransitRoutePreferencesView.swift#L23) | `Picker("Maximum transfers", selection: $draft.maximumTransfers) {` | Kontext |
| [29](../../Sources/Design/TransitRoutePreferencesView.swift#L29) | `Picker("Walk to or from transit", selection: $draft.accessMinutes) {` | Kontext |
| [40](../../Sources/Design/TransitRoutePreferencesView.swift#L40) | `Toggle("Wheelchair access reported", isOn: $draft.wheelchairAccess)` | Kontext |
| [49](../../Sources/Design/TransitRoutePreferencesView.swift#L49) | `Button("Cancel", role: .cancel) { dismiss() }` | Zachovat |
| [52](../../Sources/Design/TransitRoutePreferencesView.swift#L52) | `Button("Apply") {` | Zachovat |

#### Tranzitní spoj — TransitTripDetailsView

| Řádek | Akce nebo ovládací prvek | Dispozice 2.0 |
|---|---|---|
| [18](../../Sources/Design/TransitTripDetailsView.swift#L18) | `Link("Transitous data sources", destination: TransitousHTTP.sourcesURL)` | Menu |
| [19](../../Sources/Design/TransitTripDetailsView.swift#L19) | `Link("© OpenStreetMap contributors", destination: URL(string: "https://www.openstreetmap.org/copyright")!)` | Kontext |
| [41](../../Sources/Design/TransitTripDetailsView.swift#L41) | `NavigationLink {` | Kontext |
| [65](../../Sources/Design/TransitTripDetailsView.swift#L65) | `Button("Try again") { retry += 1 }` | Zachovat |
| [153](../../Sources/Design/TransitTripDetailsView.swift#L153) | `Button("Try again") { retry += 1 }` | Zachovat |

#### TripSummaryView — TripSummaryView

| Řádek | Akce nebo ovládací prvek | Dispozice 2.0 |
|---|---|---|
| [84](../../Sources/Design/TripSummaryView.swift#L84) | `Button("Clear trip history", role: .destructive) { store.clear() }` | Kontext |
| [92](../../Sources/Design/TripSummaryView.swift#L92) | `Button("Done") { dismiss() }` | Zachovat |
| [96](../../Sources/Design/TripSummaryView.swift#L96) | `Toggle("Save trip summaries", isOn: $historyEnabled)` | Zachovat |
