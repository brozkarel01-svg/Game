# Under the Roots předání pro další konverzaci

Aktualizováno 1. ledna 2027. Hudební i grafická etapa jsou hotové, veřejně nenasazené. Hlavní vstupní dokument je [HANDOFF.md](../HANDOFF.md).

## Stav a první krok

- **Hudební etapa v0.16 music preview je implementovaná.** Navazuje na zveřejněnou v0.15. Uživatel výslovně vybral „Melodická 8bitová hudba“; jeho poslech finálních ukázek ještě neproběhl.
- Veřejná hra: https://under-the-roots.agilesequoia2.chatgpt.site — stále **v0.15**, vydaná se souhlasem 29. listopadu 2026. Nová hudba zatím není nasazená. Souhlas s v0.15 neplatí pro další vydání.
- Pracovní projekt `/workspace/Game`, větev `main`, **Godot 4.6.3**, GDScript. Vždy použít **Ponytail**, nejprve existující kód a nativní funkce; žádné zbytečné závislosti. Pravidla jsou v `AGENTS.md`.
- Uživatel chce řešit **jeden bod až do dokončení a ověření**, teprve poté další. Paralelní pomoc pouze v rámci téhož bodu.
- Při navázání přečíst tento soubor, `AGENTS.md`, `git status --short --branch` a `git log -3 --oneline`; zachovat případné novější úpravy. Hudbu znovu neskládat bez zpětné vazby.
- **Další krok:** zpětná vazba uživatele a zkouška na telefonu, potom rozhodnutí o novém veřejném vydání. Přechod do Unity uživatel nežádá.

## Výkon velkých kolonií (1. ledna 2027)

Uživatel zařadil zrychlení před grafickou etapu. `tick_workers()` nyní během jednoho průchodu drží otisk chodeb a součty činností a pořadí mravenců počítá jednou. Chování simulace, uložení ani RNG se nezměnily: otisky stavu před úpravou a po ní byly shodné v pěti scénářích. Při asi 124 mravencích a 15 komorách klesl medián kroku z 33 na 4,6 ms s aktivními ložisky (18 na 6 ms bez nich), dohnání 5 minut nepřítomnosti z 10,6 na 1,3 s (stolní Linux, headless; telefon neměřen). Kontrola: `tests/test_worker_pass_cache.gd`. Prošlo 66/66 sad; `test_pixels` a `test_caste_art` stále vyžadují existující složku `/workspace/qa`.

## Smysl komor (1. ledna 2027)

Uživatel zařadil význam komor před grafickou etapu. Pravidla a důvody: [CHAMBER_ROLES.md](CHAMBER_ROLES.md). Obsazené Nursery zrychlují kladení, další pracovní komory otevírají místa, Food store dává +25 % z nákladu a volní mravenci pečují o prázdné rostliny. Formát uložení je 19. Ve skriptovaných hrách (čas při 1×) dosáhla pestrá kolonie 100 mravenců za 49–52 minut, kolonie jen s Living chambers za 68; nečinných bylo 46–51 % proti 71 %. Neověřeno na telefonu ani hráčem; veřejná verze zůstává v0.15.

## Pavouk a setkání na povrchu (1. ledna 2027)

Uživatel zařadil pavouka a setkání před grafiku. Pravidla: [SURFACE_ENCOUNTERS.md](SURFACE_ENCOUNTERS.md). Pavouk vrací údery, přibyl velký Hunter, Beetle a Windfall, karta Expedition ukazuje bezpečnou sílu. Formát uložení je 20. Skriptované hry (1×, 100 mravenců): nikdy nebojovat 49 min, vždy poslat tři dělnice 53 min a 6 ztrát, řídit se silou 46–47 min bez ztrát. Neověřeno na telefonu ani hráčem.

## Jednotný 8bitový styl (1. ledna 2027)

Pravidla: [PIXEL_STYLE.md](PIXEL_STYLE.md). Mapu převádí na mřížku a paletu 48 barev jeden shader (`scripts/pixel_map.gdshader`, `scripts/pixel_map.gd`); popisky se kreslí nad ním. Pavouk a Hunter mají nové pixelové siluety. Rozhraní má pixelové rámečky (`scripts/nest_ui_art.gd`) a písmo VT323 pro nadpisy, tlačítka a čísla. Ověřeno snímky v softwarovém OpenGL; výkon shaderu ani vzhled na telefonu ověřeny nejsou.

## Fronta podle uživatele

1. Hotová hudební etapa: vlastní zapamatovatelný motiv kolonie a samostatná bojová varianta. Případná konkrétní zpětná vazba k poslechu má přednost.
2. Hotovo: jednotný 8bitový styl mapy a rozhraní.
3. Hotovo: chování i vzhled pavouka.
4. Hotovo: rozmanitá setkání na povrchu.
5. Předložit konkrétní ukázky a rozhodnutí ano/ne. Před novým veřejným vydáním získat souhlas. Uživatel výslovně schválil nahrání zdrojů a handoffu na veřejný GitHub `brozkarel01-svg/Game`; souhlas s tímto uploadem není souhlas s novým nasazením hry.

## Dokončená hudba

- `assets/audio/woodland_loop.wav`: 80 sekund, 96 BPM, RMS −23 dBFS, peak −9,42 dBFS.
- `assets/audio/combat_loop.wav`: 60 sekund, 128 BPM, RMS −22 dBFS, peak −8,61 dBFS.
- Vlastní explicitně napsaná melodie se společným motivem D–A–C–B–F, obměnami, kontrastní částí a návratem. Boj má vlastní aranžmá s rychlejším rytmem. Žádné cizí nahrávky ani placená zvuková služba.
- Zdrojové WAV jsou mono PCM16/22050 Hz, dohromady 6 174 088 bajtů. Godot je importuje jako QOA (oba přehrávače dohromady asi 1,25 MB dat). „8bit“ znamená hudební styl, nikoli nekvalitní PCM8.
- `tools/gen_music.py`: reprodukovatelný offline generátor pouze z Python stdlib; `--check` ověřuje oba soubory bez přepisu. Regenerace v samostatné složce dala stejné SHA-256. Podrobnosti v `assets/audio/README.md`.
- `scripts/colony_music.gd`: dva nativní `AudioStreamPlayer`, lineární přechod 1,2 s. Skutečný boj začne okamžitě přepínat hudbu; konec boje má 2 s prodlevu. Opakované false z hlavní smyčky prodlevu neobnovuje, obnovený boj ji ruší.
- `scripts/main.gd`: `music.set_combat(colony.expedition_status() == "fighting")` po `colony.advance`. Varování, přítomnost pavouka, cestování ani vzdálené hlídkování bojovou hudbu nespouštějí.
- Hudba zůstává výchozí Off/25 %, dříve uložené On čeká na gesto. Off/0 ztiší a pozastaví obě stopy; herní plánovací pauza hudbu nechává běžet. Pozadí/ztráta grafického kontextu obě stopy okamžitě zastaví i bez dalšího snímku.
- Opraven restart skladby po návratu z pozadí: Godot hlásí `playing=false` i u pozastavené stopy. Rozhodnutí, zda volat `play()`, nyní používá `has_stream_playback()`, a zachová tak pozici.
- Preference `user://audio_settings.json` zůstaly verze 1 a obsahují pouze version/enabled/volume. Kolonie a její formát uložení se neměnily.
- Zvukové limity a kontinuita byly měřeny; subjektivní poslech uživatelem a fyzický iPhone/Android zbývá. Technické testy nejsou tvrzení o hudebním vkusu nebo výkonu telefonu.

## Ověření a spouštění

Dne 4. prosince 2026 prošlo **65/65 Godot testovacích sad**, všechny tři Node kontroly webového lifecycle/wake/backup a kontrola obou WAV. Webový export prošel 6/6 kontrolami v mobilním Chromiu 360×640: ticho před gestem, skutečné zapnutí Music On s měřitelným zvukem a ztišení Music Off; žádné runtime/page/audio chyby. Combat v prohlížeči nebyl samostatně vyvolán, jeho integraci ověřila Godot sada. Trvalý souhrn: `docs/MUSIC_VERIFICATION.json`. Regresní test nejprve zachytil restart skladby po návratu z pozadí a po opravě prošel. Původní lokální logy byly v `/workspace/qa/music-v016` a při změně prostředí nemusí existovat. Souhrn hudební etapy je zachován v repozitáři. Při obnově ZIPu pro GitHub znovu prošlo 65/65 Godot sad, 3/3 Node kontrol, validace WAV a bitově shodná regenerace skladeb; viz `docs/RESTORATION_VERIFICATION.json`. Webový export a browser test se při této obnově neopakovaly. Cílená sada `tests/test_colony_music.gd` pokrývá obě smyčky, autoplay, přechody, doznívání, návrat do boje, plánovací pauzu, pozadí, zachování pozice, preference a skutečné stavy main scény warning/travelling/guarding/fighting/retreat.

```sh
cd /workspace/Game
python3 tools/gen_music.py --check
UTR_TEST_RUNTIME=/workspace/qa/music-next python3 tools/run_tests.py
node tools/tests/test_web_lifecycle.cjs
node tools/tests/test_screen_awake.cjs
node tools/tests/test_colony_backup.cjs
```

V prostředí při obnově je Godot `/usr/local/bin/godot`. Při předchozím exportu byly webové šablony v `/workspace/game-tooling/godot/data/godot/export_templates/4.6.3.stable`; v novém prostředí ověřit jejich dostupnost. Pro import a testy v omezeném prostředí nastavit `XDG_DATA_HOME`, `XDG_CONFIG_HOME` a `XDG_CACHE_HOME` na zapisovatelné adresáře. Nový export připravovat do nové složky; `prepare_web.py` volat jednou na čerstvý export:

```sh
mkdir -p exports/next-preview
XDG_DATA_HOME=/workspace/game-tooling/godot/data XDG_CONFIG_HOME=/workspace/game-tooling/godot/config XDG_CACHE_HOME=/workspace/game-tooling/godot/cache godot --headless --path . --export-release Web exports/next-preview/index.html
python3 tools/prepare_web.py exports/next-preview
```

Původní hudební webový export byl `exports/v016-music-preview`; exporty nejsou součástí zdrojového repozitáře. Předchozí skriptované webové testy používaly Chromium se SwiftShader. Cloud Browser dříve neměl WebGL2; z toho nevyvozovat, že nefunguje celý projekt. Náhled uživateli pouze nabídnout, otevřít na požádání. Dostupnost preview a nástrojů ověřit v aktuálním prostředí.

## Obnova v nové konverzaci

Aktuální zdroje jsou v repozitáři https://github.com/brozkarel01-svg/Game, větev `main`. Při ztrátě prostředí použít tento repozitář a nejprve přečíst `AGENTS.md`, `HANDOFF.md` a tento soubor:

```sh
git clone https://github.com/brozkarel01-svg/Game.git
cd Game
git status --short --branch
git log -3 --oneline
```

Tag `v0.16-music-preview` zachovává nynější hudební checkpoint, `v0.15-source` předchozí vydanou zdrojovou verzi. Pro další vývoj použít aktuální `main`, pokud už neobsahuje novější změny uživatele. Běžné stažení je GitHub → Code → Download ZIP. Originální archivy byly ověřeny včetně CRC a SHA-256; údaje o jejich původu jsou v `HANDOFF.md`.

Archivy neobsahovaly historii `.git`, takže staré lokální SHA nemusí být revizemi v nové historii. Generované `.godot/`, exporty, přihlašovací údaje a uživatelská data nejsou součástí zdrojů. MP3 poslechové ukázky byly samostatnou přílohou původního předání; v repozitáři jsou kompletní zdrojové WAV a jejich generátor.

## Vydaná v0.15 a hosting

V0.15 obsahuje přírodnější pixelové vybavení všech 11 komor, pomalé pochůzky nečinných mravenců a scrollovatelné popisy skutečných účinků a vhodného umístění všech komor. Tyto etapy již neopakovat. Před vydáním prošlo 65/65 Godot sad a mobilní Chromium; po nasazení odpovídaly hashe živých HTML/PCK/JS.

- Herní commit vydané verze: `cc5e08f099000a47330eb772b1c96e25336d0d85`.
- Původní hosting checkout `/workspace/recovery/sites-v22` nemusí v novém prostředí existovat; historický commit `3699904b45550b16588a47e1efecf3de8d66875a`, Sites verze 23.
- Sites projekt `appgprj_6aefad4648948191868eaf05bcc31653`, nasazení `appgdep_6b0bf46c6db08191a3cc8140d3252ab2`. Při dalším schváleném nasazení zachovat projekt/doménu, aby zůstalo prohlížečové uložení.
- Zdrojový GitHub `https://github.com/brozkarel01-svg/Game` obsahuje obnovu v0.15 a navazující v0.16 music preview. Zdrojový upload nemění nasazenou webovou verzi v0.15.
- SpriteCook pro atlas komor použil asset `6f3463ae-e7bb-4574-8b5f-63d1f6a1648a`; před dalším generováním ověřit aktuální dostupnost služby a kreditů.

## Limity simulace a odložené nápady

Ventilace a Guard mají globální bonus, nikoli bonus za hloubku/polohu. Odpadiště má globální vliv, ne lokální šíření nákazy. Obytné komory přidávají kapacitu a místa, nikoli regeneraci neexistující únavy. Skutečné kratší cesty pomáhají dopravě. `room_service`/`tending_stock` samy nezvyšují produkci. Tyto limity nepřikrášlovat ve vysvětlivkách.

Starší neschválené nápady mají nižší prioritu než aktuální fronta: lepší automatický výběr dolu/zpracovatelské komory (nyní první), smysl přiřazení do pasivních komor, skutečné prostorové bonusy, klidný režim, přírodovědný deník, nepovinné výzvy. Neimplementovat je automaticky.
