# Zadání pro Antigravity Finální redesign a stabilizace Nova Maps

## Úkol a očekávaný výsledek

Převezmi rozpracovanou iOS aplikaci Nova Maps a dotáhni celý update od reprodukce problému na přiložené fotce přes implementaci až po ověření výsledného buildu. Chci aplikaci, ve které běžný uživatel najde místo, vybere ho a rozjede navigaci bez zkoumání gest, překrývajících se panelů nebo zbytečných kroků. Stejnou pozornost věnuj navigační správnosti, odezvě, použitelnosti bez signálu a kvalitě provedení.

Úkol zahrnuje **celou aplikaci, její běh, opravy i redesign**. Fáze A–K a 30 položek auditu jsou výchozí rozsah. Projdi i běžné produkční scénáře mimo původní registr. Pokud při nich najdeš novou chybu, zaznamenej ji s reprodukcí, oprav příčinu, doplň ověření a pokračuj. Jedna oprava klávesnice, první zelený CI běh ani hotová mapa úkol neuzavírají. Pracuj v ucelených změnách a pokračuj po checkpointech samostatně. Věnuj práci tolik času, kolik účelně potřebuješ. Při limitu relace ulož přesný stav a pokračuj, jakmile se kontext obnoví.

**Rozsah redesignu je celé uživatelské rozhraní.** Můžeš odstranit duplicitní ovladače, přemístit akce, přeorganizovat navigaci mezi obrazovkami a nahradit nevhodné prezentační komponenty. Každá změna má zachovat přístup k užitečným funkcím a uživatelským datům. Udrž stávající kompatibilní doménové kontrakty a postupně přepojuj skutečné uživatelské cesty. Majitel primárně používá noční režim a preferuje modrou. Rozložení a barevné požadavky v části 4 mají přednost před dřívějšími návrhovými variantami v auditu.

## 1. Převzetí repozitáře a důkazů

- Pracuj na stávající větvi `feature/v7-radar-engine-public-transport`. Ověř `git status --short --branch`, HEAD, upstream, poslední commity a necommitnutý diff. Při přípravě zadání byl HEAD `0035f1e` a rozpracované změny byly v `Sources/AppCore/NovaMapsApp.swift` a dvou dříve upravených dokumentech. Ověř jejich skutečný obsah a vlastnictví. Zachovej práci uživatele a předchozího agenta. Stageuj konkrétní zkontrolované soubory.
- Přečti `AGENTS.md`, `docs/PROJECT_STATUS.md`, [poslední předání OpenCode](NOVA_MAPS_OPENCODE_PROGRESS.md), [souhrn auditu](NOVA_MAPS_EXECUTIVE_SUMMARY.md), [roadmapu](NOVA_MAPS_IMPLEMENTATION_ROADMAP.md), [registr 30 položek](NOVA_MAPS_ISSUE_REGISTER.md), [souborovou matici](NOVA_MAPS_FILE_CHANGE_MATRIX.md) a relevantní části [hlavního auditu](NOVA_MAPS_MASTER_AUDIT.md) a [14 návrhů rozložení](NOVA_MAPS_UI_UX_REDESIGN.md). U každé položky znovu najdi skutečný produkční vstup. Staré kotvy a závěry používej jako vodítko.
- [Známý průběh Full Verification](https://github.com/Brabal01/nova-maps-ios/actions/runs/47633246707) testoval `4e5b79e`; podle posledního předání zůstalo pět UI metod. Ověř, zda existuje novější relevantní běh, než začneš měnit kód. Pět jmen z tohoto běhu je uvedeno níže. Zelený samostatný test vedle selhání v plné sadě je vodítko k reprodukci. Příčinu může mít stav aplikace, fixture, geometrie, accessibility nebo infrastruktura.
- Přiložený snímek je vstup pro regresi. Build, SHA a instalační režim na fotce nejsou doložené. Při pořizování nových důkazů použij anonymní fixtures. Soukromý snímek s uživatelskou historií nepřidávej do veřejného repozitáře ani logů.

### Povinný průchod všemi částmi aplikace

Založ v progress dokumentu kontrolu podle tabulky. Pro každý řádek najdi běžný produkční vstup a ověř typický průchod, chybu a návrat do použitelného stavu. Zaznamenej současné chování, změnu a konkrétní důkaz. Vedle testů pro jednotlivé komponenty ověř i přechody mezi nimi ve stejné relaci.

| Oblast | Scénáře, které musíš projít |
|---|---|
| Spuštění a návrat | První start, upgrade s existujícími daty, cold/warm start, zamítnutá a snížená přesnost polohy, návrat z Nastavení systému, offline start a návrat připojení. |
| Mapa a ovládání | Poloha a kompas, gesto a následný recenter, rotace a 2D/3D, vrstvy a atribuce, husté piny, výběr bodu, měření, mapové přizpůsobení panelům a přepnutí vzhledu. |
| Hledání a místa | Adresa, podnik, stejnojmenné pobočky, kategorie, oblast mapy, historie, kontextový detail, uložení a odstranění, kontaktní údaje a otevírací doba, pokud mají zdroj. |
| Plánovač | Trasa z polohy i z vybraného bodu, všechny režimy a dostupné preference, alternativy, přesun a odstranění zastávky, změna módu, neúspěšný výpočet a zachování draftu. |
| Jízda a Free Drive | Start, hlas a zvuk, rychlostní limit, kruhové objezdy, relevantní pruhy a cedule, preview a návrat, ztráta GPS, paralelní silnice, odbočení z trasy, přepočet, zastávka, příjezd, ukončení a radarové upozornění. |
| Chůze, kolo a MHD | Vlastní parametry polohy a kamery, jasný výběr cíle, vhodné pokyny a ověřený výstup. V MHD také vrstva zastávek, odjezd, nástupiště, přestup, zpoždění, zrušení, zmeškaný spoj a nedostupná GPS. |
| Knihovna a nastavení | Místa, kolekce, uložené trasy a historie, návrat ke konkrétnímu záznamu, import/export a obnova, poškozený i novější formát. Změny vzhledu, hlasu, jednotek, vrstev a souhlasů mají fungovat po restartu. |
| Celý běh a distribuce | Dlouhá trasa, opakované hledání, omezený signál, low power, lock/suspend, návrat po přerušení a legitimní recovery. Odděleně dolož údaje z CI, simulátoru a fyzické instalace. |

Na závěr projdi alespoň dvě nepřerušené jízdy aplikací. První od studeného startu přes hledání, detail, trasu, navigaci s odbočením a ukončení až po návrat na mapu. Druhou od plánování MHD přes výběr zastávky, detail odjezdu a přestup až po výpadek GPS či sítě a obnovu. Přidej samostatnou Free Drive jízdu s radarovým scénářem. Pro běhy v simulátoru použij deterministická data. Fyzickou zkoušku plánuj na stejných rozhodujících situacích s bezpečným způsobem ověření.

## 2. První oprava P1 — klávesnice, spodní panel a uříznuté hledání

Na snímku je české hledání v tmavém režimu. Nedávná místa končí uříznutým řádkem. Mezi spodní hranou panelu a horní hranou klávesnice je široký pruh mapy. Při otevření hledání musí mít uživatel souvislou čitelnou plochu a všechny požadované řádky musí být dosažitelné scrollováním.

1. Reprodukuj v GitHub Actions na iPhone 14 simulátoru s tmavým vzhledem, CS a syntetickou historií přesahující viewport. Otevři hledání, aktivuj klávesnici, scrolluj, napiš dotaz, zvol výsledek, vrať se, zavři klávesnici gestem i zrušením hledání. Pořiď před/po screenshoty na stejném rozměru a zaznamenej incident ve výsledku testu. Proveď ucelenou reprodukci i tehdy, když současný test projde.
2. V současném stromu prověř `ExplorerView.explorer`, `panelContent`, `InteractivePanel`, `PanelHeight`, měření `onSettledHeight`, mapové insets a všechny `ignoresSafeArea`. Dosavadní kód přidává `.padding(.bottom, searchFocused ? keyboardHeight : 0)` a počítá překrytí vůči `UIScreen.main.bounds`. Současně může působit systémová keyboard safe area. Dvojí započítání je ověřitelná hypotéza, nikoli hotová diagnóza.
3. Změř horní hranu klávesnice, spodní okraj vykresleného panelu, rozsah scroll viewportu a jeho accessibility frame. Sleduj změnu při focusu, animaci, rotaci a návratu. Porovnej skutečné hodnoty ve stejném souřadném prostoru okna. Ověř, zda chyba vzniká dvojím insets, výpočtem detentu z plné výšky, nesprávným ořezem, priority scroll/drag nebo kombinací.
4. Zaveď jediného vlastníka keyboard insetu. Použij nativní safe area, kde pokrývá požadované chování. Pokud potřebuješ explicitní geometrický vstup, odvozuj jej od aktivního okna a skutečné plochy překrytí, aplikuj ho jednou. Odměř zobrazitelnou výšku panelu až po známé horní a spodní hranici. Při zobrazené klávesnici má vyhledávací povrch plynule navazovat na její horní okraj. Hranice scrollování i dostupných prvků musí odpovídat skutečně viditelné ploše. Mapa podklad může zůstat viditelný nad panelem.
5. Odděl focus, editovaný text, uložený dotaz, committed dávku a detent. Otevření detailu ukončí psaní, zachová stav návratu a nepřepočítá autoritu mapy každým mezisnímkem keyboard animace. Zavření obnoví spodní mapový panel do původního stavu bez skoku.
6. Rozšiř reálný UI test v `RedesignJourneyTests` nebo `InterfaceJourneyTests`. Vedle kontroly, že viewport neleží pod klávesnicí, musí scénář zachytit i vznik široké mezery nad klávesnicí. V ustáleném stavu počítej jen s malým systémovým nebo výslovně navrženým odsazením. U částečně viditelného řádku prokaž, že jej lze scrollováním dostat celý do viditelné a klikatelné plochy. Porovnej tmavý a světlý režim, CS/EN, kompaktní výšku, landscape, větší Dynamic Type a hardwarovou klávesnici, pokud to umožní dostupné prostředí.

## 3. Hledání s kvalitou očekávanou od Google Maps

Měřítkem je rychlost, relevance, jistota a jednoduchost průchodu. Vizuální identita zůstane vlastní Nova Maps. Použij Apple MapKit a kvalifikované open-data zdroje, které už projekt podporuje. Google retirement a čitelnost dříve uložených Google identit musí zůstat chráněné.

- Ověř našeptávání od aktivace pole. Stabilní výsledky nemají přeskakovat s každou odpovědí. Kontroluj debounce a cancellation, starou odpověď po novém dotazu, návrat z detailu, rychlé psaní i smazání, rychlé přepnutí kategorie a síťový výpadek. Zruš nebo zahazuj staré efekty podle generace.
- Adresy, POI, ulice, města, kategorie a pobočky potřebují srozumitelnou hierarchii. Ranking posuď na českých dotazech se znaky i bez znaků, překlepu, vícejazyčných a zahraničních adresách, stejnojmenných obcích a pobočkách. Vzdálenost je kontext, relevantní výsledek nesmí vypadnout jen proto, že leží mimo aktuální viewport. Vždy umožni i hledání v oblasti mapy. Jednotky, lokalizaci a psaní otestuj i mimo Česko.
- Stejnojmenné pobočky s různou adresou zůstanou oddělené. Skutečné duplicity sjednoť s ohledem na provider ID, adresu a geografickou blízkost. Ověř jednotnou shodu textového řádku, pinů a detailu při opožděném druhém providerovi.
- Jedno klepnutí na vyřešený výsledek ukončí focus, označí odpovídající pin, přerámuje mapu s ohledem na panel, otevře detail a ukáže primární Trasa. Zpět vrátí stejný dotaz, dávku, scroll a smysluplný viewport. Pro 0/1/N výsledků ukaž deterministické chování. Více textových výsledků musí být viditelných bez dalšího gesta. Kategorie porovnej s touto akceptací. Pokud bezpečně změníš starý compact kontrakt, aktualizuj testy s důkazem lepšího průchodu.
- Detail má stručné záhlaví, zdroj, adresu, hodiny nebo kontakt, pokud jsou k dispozici, a stabilní akce Trasa a Uložit. Při timeoutu, 429 nebo offline ponech uživatelský dotaz a pravdivě označ stav. Zachovej oddělené, čitelné nedávné dotazy a místa. Pro výsledky a kliknutí zahrň offline stubs i povolené malé vzorky skutečných providerů, pokud máš jejich oprávnění a vhodné limity.

## 4. Rozhraní, které funguje jako jeden produkt

- Udělej hlavní mapu jako domovskou obrazovku. Projdi kompletní inventuru ovladačů z auditu a ověř proti aktuálnímu kódu jejich skutečné umístění a účel. Každému přiřaď výsledný kontext, defaultní viditelnost a ověřitelný vstup. Zvyklosti z navigačních aplikací použij pro očekávané chování tlačítek a přechodů. Vizuální identita Nova Maps zůstane vlastní.
- Použij jeden mapový kontext, jeden kontextový panel s detenty a jednoho koordinátora systémové prezentace. Migruj cestu po cestě. Ověř otevření, návrat, focus, scroll, stav po zrušení, radar detail, transit stop a recovery. Zachovej vlastnictví kamery během gest a preview. Přechod mezi režimy nesmí přijít o výběr, dotaz, draft, původní pozici nebo legitimní obnovu. Nepřepisuj root i navigation engine v jednom diffu.
- V každém hlavním toku otestuj Dynamic Type, VoiceOver labels a focus při návratu, čitelný stav bez spoléhání na barvu, Reduce Motion, Reduce Transparency, safe areas a dotykovou plochu alespoň 44 × 44 bodů. Ověř portrét, landscape, iPhone 14 a malé i velké viewporty. Editor místa, knihovna, nastavení, uložené trasy a import/export mají stejná pravidla.

### Kde mají být ovladače

| Kontext | Prvky, které má uživatel najít okamžitě | Další potřebné akce |
|---|---|---|
| Hlavní mapa | Dole jeden výrazný vstup **Hledat**. Vedle něj v kompaktním panelu čitelné **Trasa** a **Knihovna**. **Moje poloha** v dolním rohu odkryté mapy, těsně nad panelem a v dosahu palce. | **Vrstvy** mají jediný snadno dostupný vstup na mapě. Kompas ukázat při rotaci nebo aktivní orientaci podle směru. 2D/3D, styl, doprava, zastávky a radar patří do vrstev. Free Drive dostupný z nabídky Trasa. |
| Hledání | Záhlaví s návratem, textovým polem a vymazáním dotazu. Viditelné návrhy, nedávná místa nebo výsledky bez mezery nad klávesnicí. Jeden tap na řádek vybere místo. | Kategorie v hledání. **Hledat v této oblasti** až po přesunu mapy, pokud dává smysl. Rozlišené prázdné, offline a chybové stavy s jednou odpovídající akcí. |
| Detail místa | Návrat v záhlaví. Název, adresa a hlavní **Trasa** ve spodním panelu, **Uložit** jako stálá sekundární akce. Vybraný pin na odkryté části mapy. | Volat, web a sdílení podle dostupných údajů. Pokročilé akce v kontextové nabídce. |
| Plánovač | Nahoře **Odkud** a **Kam**, přímo pod nimi Auto/Pěšky/Kolo/MHD a **Přidat zastávku**. Varianty čitelné v přehledu. Jedno **Start** v patě. | Preference, čas a pokročilá optimalizace v kontextu. Klepnutí na ETA mapy i jeho řádek vybere stejnou variantu. Dlouhodobý draft a návrat zachovat po odchodu do detailu. |
| Jízda | Nahoře jedna výrazná instrukce s ikonou, vzdáleností a názvem ulice. Dole stálé ETA a zbývající čas či vzdálenost. **Moje poloha** na předvídatelném místě. | Pruhy a značky jen v kontextu. Jedna nabídka **Volby** pro hlas, přehled, zastávku a ukončení. Ukončení má předvídatelné umístění a je dosažitelné nejvýše přes jednu nabídku. Preview ukazuje jasné **Zpět k navigaci**. |
| Chůze, kolo a MHD | Chůze a kolo mají stručný pokyn, polohu a jejich vlastní metriky. MHD nahoře ukáže další skutečnou událost, linku a případné nástupiště. Dole jsou další kroky cesty. | U MHD jsou detaily spoje a přestupy dostupné jedním rozbalením, **Nové spojení** se objeví při relevantní události. Odděl odhad od potvrzeného postupu. Free Drive nemá prázdné ETA ani instrukce. |
| Knihovna a nastavení | Knihovna má pojmenované vstupy **Místa**, **Trasy**, **Historie**. Nastavení otevírá jedno konzistentní menu z domova nebo knihovny. | Kolekce, správa dat, import a export zůstávají dosažitelné. Diagnostika, providery a pokročilé volby patří do samostatné skupiny. |

Ověř společný vzor pro Zpět, Zavřít, potvrzení a destruktivní akci. Zpět obnovuje předchozí kontext, Zavřít ukončuje aktuální úlohu, destruktivní úkon má viditelný dopad. Kde gesto zrychluje práci, nabídni také dosažitelnou zřetelnou akci. Panel může reagovat na výšku a jazyk, funkce ani pořadí klíčových akcí se při tom nesmějí ztratit. Po testu jednou rukou posuň ovladač, pokud kvůli němu uživatel musí přehmatávat, a změnu zdůvodni v předání.

### Modrý design a noční režim

- Hlavní vizuální referencí je noční režim. Použij neutrální tmavě námořnické povrchy, světlý text a čistou modrou pro primární akce, zvolený řádek a focus. Výchozí návrh tokenů pro ověření je canvas `#0B1220`, panel `#121C2E`, zvýšená plocha `#1A263A`, primární text `#F3F7FF`, sekundární text `#BAC7DB`, noční akcent `#78AFFF` a text na světlém modrém tlačítku `#071A34`. Pro světlý režim vyjdi z bílé a systémových neutrálních povrchů s akcentem `#1D4ED8`. Uprav odstíny podle změřeného kontrastu na skutečném layoutu.
- Modrou používej konzistentně a střídmě. Focus, výběr a stav mají také tvar, symbol nebo text. Navigační trasa má sytou plnou modrou s viditelným kontrastním obrysem a odlišenými alternativami. Dopravní významy, omezení, varování a stav linky si ponechají své sémantické barvy. Hlasové a stavové zprávy musí být čitelné i nad různými mapovými styly.
- Dotáhni tmavý režim do všech obrazovek včetně klávesnice, prázdných stavů, potvrzení, nastavení, importu, řízení auta a tranzitu. Během noční jízdy použij tmavé klidné povrchy bez oslnivých ploch, s čitelnou instrukcí a přiměřeně jasnou primární akcí. Zachovej volbu Systém/Světlý/Tmavý a uložený vzhled uživatele. `Reduce Transparency` musí mít neprůhlednou a dostatečně kontrastní variantu. Materiály použij střídmě a zachovej iOS 18 fallback.
- Sjednoť tokeny, písmo, spacing, stavové komponenty, zaoblení a SF Symbols napříč aplikací. Světlý režim nadále otestuj samostatně. Pro tmavý i světlý vzhled změř kontrast textu a vizuálních stavů a ručně prohlédni skutečné screenshoty. Klíčové porovnání před/po pořiď nejprve na iPhone 14 v nočním režimu.

## 5. Plánování, navigace a data

- Dokonči fáze E–H. Ověř plán, volbu módu, alternativy, kroky, mezicíle a návrat z editace. Změna módu nesmí ponechat tlačítko Start pro trasu jiného režimu. Přijatou trasu drž během volitelné úpravy při výpočtu, chybě i zrušení. Zachovej zdroj geometrie a manévrů v rámci stejné trasy, nativní `MKPolylineRenderer`, nativní Valhalla lanes a viditelnou plnou trasu.
- Odděl obrazovky podle potřeb řidiče, pěšího, cyklisty a cestujícího MHD. V autě jsou primární manévr, vzdálenost, ETA, recenter a dosažitelné ukončení. Prověř směr, správný výjezd z kruhu, hlas, ukázku dalšího manévru, ruční pinch a návrat, parkování, reroute, paralelní komunikace a tunel. Při nízké kvalitě dat nevydávej neověřený pokyn za jistotu. Pro chůzi a kolo zachovej vlastní pohybové prahy a ověř kompas a nezávislost ruční orientace.
- Transit musí oddělit plán, předpověď, skutečně potvrzený postup a zmeškaný spoj. Ověř zastávky, odjezdy, platform, přestup, zrušené spoje, foreground refresh a selhání provideru. Zachovej ochranu čerstvého GPS fixu a stávající službu konzultuj podle podmínek Transitous. Živou polohu vozidla vykresluj pouze s doloženým pozorováním a identitou spoje. Pro oblast bez pokrytí použij čitelný fallback.
- Radar mapa, souhlas a typy upozornění zůstávají samostatné. Neznámý směr map-only, busy audio pending podle existujícího kontraktu, Free Drive zůstává foreground-only. Uživatelé mají zachovat místa, kolekce, cesty, drafty, navigační recovery a nastavení. Chraň downgradované/future záznamy a používej data kontrakty z A1/A1.1.

### Radary jsou povinná produktová funkce

V projektu už existují součásti Radar Engine 3.0. Doruč kompletní uživatelskou cestu, a kde současná integrace něco nesplňuje, doplň nebo oprav ji. Projdi [architekturu radarů](../RADAR_ENGINE_3_0.md), [regionální pravidla radaru](../RADAR_LEGAL_POLICY.md), `RadarLayerStore`, `RadarEnforcement`, `RadarMapViews`, `MapControls`, produkční napojení Exploreru a navigace a odpovídající unit/UI testy.

1. **Mapa → Vrstvy → Radary.** Ověř jasný přepínač a případný souhlas, načtení radaru v odkryté části mapy i bez aktivní trasy a detail po klepnutí. Po zavření detailu zůstane stejný viewport. Kategorie zvukových hlášení nemění viditelnost mapových bodů. Detail vysvětlí typ, známý rychlostní limit nebo směr, zdroj, čerstvost a omezení. Neznámá pole zůstanou otevřeně neznámá.
2. **Samostatné nastavení upozornění.** Zákonné a datově podložené typy nabídni v nastavení navigace. Rozliš pevný rychlostní radar, úsekové měření a kameru na červenou, pokud je zdroj správně určuje. Ukazuj úsek či měřený průměr jen při použitelné geometrii a časování. Nový živý zdroj mobilních radarů přidej pouze s doloženým oprávněním, pokrytím a rozumnou čerstvostí. Bez něj mobilní pokrytí označ jako nedostupné.
3. **Navigace a Free Drive.** Ověř upozornění na správné vozovce ve směru jízdy, bez opakovaného hlasu a rušení klíčového manévru. Opačná vozovka a neznámý směr nesmějí vytvořit hlasovou výstrahu. Při obsazeném audiu zachovej čekající událost do konce její platnosti. Jestliže uživatel radar minul, nedoručuj pozdní signál.
4. **Dostupnost a hranice.** Prověř souhlas, regionální politiku a chování při překročení hranice. Rozliš žádný záznam v oblasti, chybějící pokrytí, stará data, offline a omezení služby. Dolož původ a oprávnění pro každý používaný zdroj. Projekční odhad ani testovací fixture nesmí vystupovat jako reálný radar.
5. **Akceptace.** Doplň UI scénář pro vypnutí/zapnutí vrstvy, detail bez trasy a návrat na mapu. Přidej nebo znovu spusť replay testy směru, souběžné vozovky, úseku a audio priority. Ověř radarovou vrstvenou cestu v celé UI sadě, nejen samostatně. Na fyzickém iPhonu eviduj zvuk a reálnou použitelnost zvlášť. Oprava je doložená podle konkrétních scénářů, výsledků a použitého providera.

## 6. Výkon a stabilita

- Změř baseline před změnami, kde lze. Sleduj cold/warm launch, otevření hledání, odezvu návrhů ze stubu, tap → detail, recenter, pan/zoom, redraw při GPS, husté piny, dlouhou trasu, aktivní guidance a návrat z pozadí. Odděl síťové čekání od práce UI. Použij stejné scénáře a konfiguraci pro srovnání before/after. Uváděj zařízení, runtime, metriky a podmínky.
- Sleduj stejně odezvu při zapnuté vrstvě radarů a zastávek, počet síťových požadavků při přesouvání mapy, CPU a paměť po opakovaném otevření hledání a navigace. Na fyzickém zařízení přidej dlouhou navigaci, výdrž a reakci při zahřívání, pokud máš k dispozici srovnatelné podmínky. Nejdřív změř kritický tok, oprav konkrétní úzké místo a znovu změř stejný tok. Zaznamenej p50 a p95, kde to podle počtu měření dává smysl. Pro každou zjištěnou regresi urč konkrétní událost, která ji může znovu odhalit.
- Projdi SwiftUI invalidace, MainActor práci, detent/camera feedback, anotace, setRegion/setCamera, lifecycle tasků, cancel a backoff, dobíhající odpovědi a opakované požadavky. U každé optimalizace zachovej matching tras, UI čerstvost a správnou cache. Když není dostupné měření na zařízení, dolož statický nález a příkaz k reprodukci, výsledky výkonu nevymýšlej.
- Rozliš prázdné výsledky, timeout, výpadek sítě, ztrátu GPS, zamítnutí oprávnění, nízkou přesnost, zastaralá data a stavy při návratu. Zachovej poslední platný obsah a popiš jeho dostupnost. Testuj rapid tap a návrat z modálu, rotační/keyboard změny, restart, pozdní response a opakovaný pokus. U iPhonu odděl nativní instalaci, SideStore a LiveContainer podle toho, co lze skutečně otestovat.

## 7. GitHub Actions, regressions a dokončení

Ověřujeme přes GitHub Actions. Lokálně zkontroluj příslušný diff a dostupné statické kontroly. Pracuj přes malé logické commity na stávající feature větvi a používej existující workflow. Push zdrojové změny spouští Fast IPA Build. Tím doložíš build/package, XCTest potřebuje `Full Verification`. Sloučení do main a produkční vydání nech vlastníkovi.

Poslední plná sada uvádí pět metod. Ověř je proti aktuálním logům:

1. `ExplorerSmokeTests.testMeasurementAndReturnToDetail`
2. `RedesignJourneyTests.testKeyboardDoesNotCoverSearchListAndCloseRestoresDock`
3. `V68ManeuverPreviewUITests.testManualZoomOutSurvivesGestureCompletionAndRecenterKeepsSelection`
4. `V7LayerJourneyUITests.testRadarMarkersAreVisibleAndSelectableWithoutGuidance`
5. `V7LayerJourneyUITests.testTransitStopDepartureAndTripUseProductionPresentation`

U každé zaznamenej první skutečně selhané tvrzení, screenshot a log, pořadí při full suite a rozdíl proti samostatnému běhu. Reprodukuj konkrétní produkční nebo testovací příčinu. Zachovej smysluplné assertions, neskrývej selhání skipem, umělým delším sleepem nebo změnou quality gate. Timeout runneru odliš od chyby aplikace. Opravu ověř cíleně a pak v plné sadě. Běhy plánuj po ucelených dávkách, analyzuj selhání před opakováním.

Na výsledném SHA spusť ruční `Full Verification` s prázdným `test_filter`, zapnutými unit/UI/Release smoke a volitelnými live sondami vypnutými, pokud pro ně není zadaný rozsah a schválené podmínky. Sleduj job do konce, přečti výsledné counts, případné flaky retries, quality gate a artifact. Uveď přesný run, SHA, konfiguraci a přímý odkaz na výsledný SideStore IPA. Respektuj značení Verified a Unverified.

**Podmínky dokončení**

- Závada z přiložené fotky má průkaznou opravu a srovnatelné screenshoty nebo záznam. Klávesnice, panel, scroll a přechod do detailu fungují jako jedna cesta. Všechny klíčové obrazovky mají reálně prohlédnutý vizuální výstup s doloženou konfigurací.
- Přilož přehled aktuálního a nového umístění klíčových tlačítek a počet kroků pro hledání, spuštění trasy, změnu módu, recenter, vrstvy a konec navigace. Dolož skutečné screeny po redesignu v nočním režimu pro mapu, hledání s klávesnicí, detail, plánovač, čtyři navigační režimy, vrstvy, knihovnu a nastavení. Na hlavních cestách dolož i světlý režim a čitelnost s větším textem. Porovnej screenshoty s cíli této části a opakuj kontrolu, dokud jsou vidět nedořešené mezery, nezřetelné akce nebo nekonzistentní obrazovky.
- A–K prošly implementací i kontrolou akceptace. V [progress dokumentu](NOVA_MAPS_OPENCODE_PROGRESS.md) má všech 30 ID svůj stav, změnu, test a odkaz na důkaz. Označ reálné externí mezery samostatně a žádnou dokončenou fází je nezakrývej.
- Stav každé části matrice úplného průchodu je doložený. Radar má viditelný vstup ve vrstvách, ověřený detail, nezávislé nastavení upozornění a záznam výsledku jízdy či replaye. Souhrn ukáže i nové závady a měřitelné výsledky změn v celém běhu, včetně přechodů mezi obrazovkami a hlavních výkonových scénářů.
- Finální CI je vyhodnocené pro přesný SHA, IPA má přímý odkaz a skutečný status. Fyzické zkoušky na iPhone 14 zahrnou lock/suspend, hlas a zvuk, radar, dlouhou jízdu, čitelnost, hledání a případně LiveContainer. Pokud nemáš přístup k zařízení nebo oprávnění providera, dokonči všechny nezávislé práce a předej jeden přesný seznam otevřených zkoušek.
- Po prvním zeleném výsledku pokračuj dalšími otevřenými fázemi. Při zablokování jedné položky zapiš konkrétní předpoklad a pokračuj prací bez této závislosti. Dotaz majiteli je potřeba pouze u skutečné otázky rozsahu, oprávnění, nevratné změny dat nebo chybějícího fyzického kroku, když už zbývající implementaci nelze provést jinak.
