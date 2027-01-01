# Under the Roots

Portrait 2D ant-colony management game, first playable v0.16 music preview — Melodic colony and combat themes. Godot 4.6.3 / GDScript, Compatibility renderer. Player-facing text is English and lives in `localization/strings.csv`; developer documentation is Czech.

## Předání a stažení

Aktuální zdroje v0.16 music preview jsou na větvi `main`. Začněte v [HANDOFF.md](HANDOFF.md), další kroky jsou v [docs/NEXT_SESSION.md](docs/NEXT_SESSION.md). Starší zdrojová verze má tag `v0.15-source`; hudební checkpoint má tag `v0.16-music-preview`.

[Stáhnout zdroje ZIP](https://github.com/brozkarel01-svg/Game/archive/refs/heads/main.zip) — projekt pro Godot. Pro hraní na telefonu otevřete [vydanou webovou hru v0.15](https://under-the-roots.agilesequoia2.chatgpt.site); hudební v0.16 ještě nebyla nasazena.

## Spuštění

Otevřete `project.godot` v Godotu 4.6.3 (standardní verze bez .NET), nechte doběhnout import a stiskněte F5. Webová sestavení používají jednovláknový export pro Safari na iPhonu.

```sh
godot --headless --path . --editor --import --quit
python3 tools/run_tests.py
```

Testy používají oddělené adresáře uživatelských dat. Jejich runner zachytí také chyby GDScriptu, u kterých engine někdy vrací kód 0.

Ve v0.14 prošlo 64/64 herních testovacích sad, tři Node kontroly webových záloh a lifecycle a test skutečně neúplného zápisu souboru. Poslední textové úpravy prošly také samostatnou kontrolou většího rozhraní. Chromium se softwarovým vykreslováním ověřilo nové funkce při mobilních i desktopových rozměrech; fyzický telefon zůstává k ověření. Podrobnosti jsou v [docs/PLAYER_GUIDANCE.md](docs/PLAYER_GUIDANCE.md).

## Aktuální verze

Melodická 8bitová hudba kolonie (80 s) a samostatná bojová varianta (60 s) s plynulými přechody: [assets/audio/README.md](assets/audio/README.md). Při obnově v0.16 prošlo 65/65 Godot sad, tři Node kontroly a kontrola hudby: [docs/RESTORATION_VERIFICATION.json](docs/RESTORATION_VERIFICATION.json).

Realističtější pixelové interiéry, klidné pochůzky nečinných mravenců a vysvětlivky účelu i umístění všech komor: [docs/CHAMBER_ART.md](docs/CHAMBER_ART.md).

Novinky v0.14: [docs/PLAYER_GUIDANCE.md](docs/PLAYER_GUIDANCE.md). Obnova po resetu prostředí: [docs/RECOVERY.md](docs/RECOVERY.md).

Rozsah, pravidla a omezení: [docs/FIRST_PLAYABLE.md](docs/FIRST_PLAYABLE.md).

- What next? vysvětluje čekání a nabízí akci podle aktuálního cíle a stavu kolonie.
- Menu → Text size přepíná Standard / Large; preference se ukládá odděleně od kolonie.
- Inspektor mravence → Follow ant zapíná kameru sledující konkrétního jedince, s viditelnou činností a tlačítkem Stop.
- Menu → Colony backups nabízí ověřený export/import JSON s potvrzením a zachováním současné kolonie při chybě či zrušení.

- Choose chamber otevře posuvný katalog s účelem a cenou každé komory. Seznamy lze táhnout přímo za obsah i ovládat posuvníkem; tažení neaktivuje karty. Klepnutí do půdy vytvoří návrh; hráč jej posune prstem a stavbu potvrdí tlačítkem Confirm build. Do potvrzení se měna nespotřebuje. Jedna kolonie může mít až 64 komor; výběr počátku a bezpečná cesta respektují kameny, královnu, ostatní komory i existující průchody.
- Mapa se rozšiřuje do stran: x = −960 až 1440, šířka 2400, rozsah y = 128–1400 zůstává stejný. Původních dvanáct pozic uložených kolonií a jejich průchody zůstávají zachované.
- Širší pixelový les se třinácti stromy, několika plány zelených korun a teplejšími vrstvami půdy. Jemnější kořeny mají hloubku přibližně 135–225 bodů a navazují na přiměřeně silné kmeny. Světlé podlahy a stupňované okraje komor zachovávají původní kolizní geometrii. Povrchové mraveniště dál roste podle vykopaného objemu.
- Královna zakládá kolonii; autonomní mravenci kopou, sbírají a nosí potravu, hlídají, bojují, zpracovávají kořist a uklízejí odpad.
- Deset funkčních typů komor s vlastní siluetou a vybavením. Mining chamber vysílá mravence ke konečným podzemním ložiskům jílu a živin odkrytým dokončeným výkopem.
- Houby jsou oddělená celočíselná měna pro nové komory. Začátek má 12 hub; bezplatná Fungus farm umožňuje obnovit příjem i s prázdnou peněženkou. Přítomný pracovník vypěstuje jednu houbu ze dvou jednotek rostlinné potravy.
- Šest skutečných povrchových zdrojů: semenné trávy, bobulový keř, sklízené koruny stromů a spadané ovoce pod stromem. Koruny i bobule se vykreslují podle skutečných zbývajících jednotek; po vyčerpání jsou vidět holé větve. Sběračky vybírají podle vzdálenosti, zásob a rezervací; odebraný náklad mizí z konkrétní hromádky. Vyčerpaný zdroj má viditelný odpočet obnovy.
- Klepnutí na povrchový zdroj nabízí Rest / Normal / Priority pro budoucí sběr. Rest nechá rostlinu obnovovat a dokončí již rozběhnuté cesty; Priority upřednostní dostupnou nevyhrazenou zásobu před Normal. Foraging řídí automatický sběr; ruční zásobovači Food store mohou sbírat i při Off. Oba režimy respektují Rest, volnou kapacitu skladu a úkryt před pavoukem. Prioritní místo označuje pixelový list vytvořený přes Pixel Engine.
- Běžná Worker používá při skutečném kopání po příchodu na čelo výkopu osmifázovou animaci ze SpriteCook. Přehrávání sleduje herní čas, pauzu i zrychlení; snímky sdílejí jednu texturu. Původ a lokální použití obou dodavatelů: [docs/PROVIDER_ASSETS.md](docs/PROVIDER_ASSETS.md).
- Tlačítko ? otevírá posuvný Field guide. Klepnutí na ukazatele Queen, Ants, Food a Fungus vysvětluje jejich význam; nabídka stavby uvádí ceny.
- Vývoj vajíčko → larva → kukla → dospělec; šest kast stejné kolonie: Worker, Nurse, Soldier, Digger, Carrier a Miner. Digger kope o 50 % rychleji, Carrier nese 3 jednotky místo 2. Miner pomalu prosekává kámen; vyžaduje skutečný příchod na čelo výkopu a průchody zůstávají uložené i po jeho ztrátě.
- Dopravený jíl se spotřebovává na zpevnění a přidává až 20 % rychlosti kopání; surové živiny ze země vyžadují zpracovnu.
- Po dokončení Processing chamber tým nejméně dvou mravenců dojde k poraženému pavoukovi a odtáhne celé tělo do komory. Teprve po příchodu se připíše 18 syrových bílkovin ke zpracování; další těla čekají na povrchu.
- Přežití, varování před deštěm a pavoukem, skupinové výpravy a ústup; první milník 50 a další rozvoj až do 150 dospělců napříč kastami.
- Rozmanité návštěvy na povrchu: pavouk, velký lovec, brouk vyjídající rostliny a spadané plody. Karta Expedition ukazuje sílu skupiny potřebnou k boji beze ztrát.
- Connect rooms propojí také Queen room s dokončenou komorou; nová chodba prochází skutečným výkopem a po dokončení může zkrátit přepravu.
- Třináct průvodních questů od založení po 150 mravenců s tlačítkem pro další potřebnou akci a rozbalitelnou cestou. Celkem 26 hub za výslovné jednorázové vyzvednutí; volitelná Forest bounty přidává 3 houby za první společnou dopravu pavouka. průběh i dřívější dosažené milníky se ukládají.
- Populační kapacita roste 8 → 50 → 75 → 100 → 125 → 150: první Living chamber přidá prostor do 50, další vždy 25. Horní ukazatel zobrazuje skutečnou obsazenost a kapacitu.
- Přiblížení dvěma prsty, posun mapy v obou směrech a Overview celého světa při 0,2×. Výchozí měřítko 0,85× zachovává pohled na založení kolonie.
- Auto rozděluje práci podle pěti priorit Off / Normal / High. Manual používá rezervace konkrétních mravenců přes inspektor komory → Assign ants; nepřiřazení dál zajišťují ostatní práci.
- Pauza a rychlosti 1×, 2×, 4×, 8×, 16×; základní běh je čtyřikrát pomalejší než v0.1.
- Chytřejší rozdělení práce podle zásob a dostupných komor, pokračující péče a automatický návrat sběraček při varování před pavoukem.
- Plynulejší rozjezdy, zatáčení a míjení, příchody sběraček rozložené v čase.
- Přehlednější ukazatele Queen / Ants / Food, volba budoucího plodu v Colony a samostatné Settings pro ukládání a hudbu.
- Přírodní rozhraní s papírovými panely, dřevěnými a listovými prvky. `canvas_items` a HiDPI vykreslují text odděleně od pixelového světa s filtrem Nearest.
- Vlastní melodická 8bitová hudba: 80sekundová skladba kolonie a 60sekundová bojová varianta, která reaguje na skutečný střet expedice. Při prvním spuštění je vypnutá, má vlastní hlasitost a oddělené nastavení.
- Verzované uložení 20, migrace 1–19, uložené volné pozice a cesty oddělené pro každou kolonii, měna, rozpracované pěstování, pracovní rezervace, zdroje a bezpečný omezený postup mimo aplikaci. Starší zdroje dostanou režim Normal, nové volby sběru se ukládají pro každé místo zvlášť.

## Struktura

- `scripts/colony.gd`: deterministická simulace, průvodní questy, populace a validace uložení.
- `scripts/main.gd`: rozhraní, výběr nástrojů, inspektor, lifecycle a ukládání.
- `scripts/touch_scroll.gd`: společné tažení obsahu nabídek přes volitelné karty, potlačení nechtěné aktivace po posunu, zachované posuvníky.
- `scripts/world_view.gd`: dotyky, tažení a přiblížení oříznuté mapy.
- `scripts/map_camera.gd`: souřadnice a ukotvení přiblížení, meze posunu a přehled celé mapy.
- `scripts/nest_renderer.gd`: menší mravenci, organické chodby, lůžka plodu, hromádky zásob a činnosti v komorách.
- `scripts/map_layout.gd`: původní geometrie, validace volných pozic a hledání bezpečných spojení; geometrie vlastní kolonie se uchovává v její simulaci a uložení.
- `scripts/environment_layer.gd`, `environment_raster_job.gd`: pět sdílených rastrových částí stálého prostředí (12,2 MB); dočasný vykreslovací úkol bezpečně přežije výměnu herní scény a poté se uvolní. Headless testy používají zachované vektorové příkazy.
- `scripts/colony_music.gd`, `assets/audio/woodland_loop.wav`, `assets/audio/combat_loop.wav`: melodická 8bitová hudba kolonie a boje, plynulé přechody, samostatné preference a uspání obou stop při opuštění hry; zdrojový generátor je `tools/gen_music.py`.
- `scripts/ant_motion.gd`: plynulý pohyb podle stabilních ID po průchodech.
- `scripts/nest_art.gd`, `tunnel_art.gd`, `environment_art.gd`, `pixel_ant.gd`: procedurální kreslená grafika a pixelové animace.
- `assets/generated/`: lokální grafika z Pixel Engine a SpriteCook, její manifesty a `provider_actions.json` pro sdílené snímky kopání. Hra nevolá API dodavatelů. Webový preset výslovně zahrnuje `assets/generated/provider_actions.json`, protože obyčejný JSON není importovaný Godot resource; postup a hashe uvádí [docs/PROVIDER_ASSETS.md](docs/PROVIDER_ASSETS.md).
- `scripts/nest_ui_art.gd`: původní textury papíru, dřeva a listů pro rozhraní.
- `scripts/offline_progress.gd`, `save_checkpoint.gd`: omezený postup při nepřítomnosti a webový checkpoint.
- `localization/strings.csv`: oddělené anglické texty; další jazyk přidejte jako sloupec a importovaný překlad do nastavení projektu.
- `web/manifest.webmanifest`, `assets/icon.svg`, `tools/gen_app_icons.gd`: samostatné spuštění z plochy a původní ikony; `tools/prepare_web.py <adresář exportu>` připraví čerstvý webový export pro hosting.
- `web/screen_awake.js`: obnova po ztrátě grafického kontextu a podpora Screen Wake Lock.
- `tests/`: simulace, ukládání, pohyb a vstup přes viewport; `node tools/tests/test_screen_awake.cjs` ověřuje webový lifecycle a záchranné rozhraní.

Uložení je v `user://colony.json`, se zápisem přes dočasný soubor. Hudba ukládá svou volbu a hlasitost zvlášť do `user://audio_settings.json`; nová kolonie je neresetuje. Po načtení stránky dříve zapnutá hudba čeká na první dotyk nebo kliknutí. Pro Godot v omezeném prostředí nastavte `XDG_DATA_HOME`, `XDG_CONFIG_HOME` a `XDG_CACHE_HOME` na zapisovatelné adresáře.

## Mobilní vydání

Doporučení k další etapě, skutečné požadavky a stav podpory plochy: [docs/MOBILE_APP.md](docs/MOBILE_APP.md).

Godot pod licencí MIT umožňuje společný 2D projekt pro iOS i Android. Aktuálně je připraven webový export. Nativní iOS distribuce vyžaduje Mac s Xcode, šablony, podpis a Apple Developer účet; Android vyžaduje šablony, SDK/JDK a podpisový klíč. Tyto údaje nejsou součástí zdrojů. Fyzický iPhone musí ještě ověřit výkon při 150 dospělcích, Safari lifecycle, bezpečné okraje a spotřebu.
