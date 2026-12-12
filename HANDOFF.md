# Under the Roots — handoff

Stav k 12. prosinci 2026. Hra pokračuje v **Godotu 4.6.3 / GDScript**. Pracovní větev **`feature/8bit-art`** obsahuje nové rozhraní, výtvarné úpravy mapy, náklady komor a opravy dopravy. Veřejná [hra](https://under-the-roots.agilesequoia2.chatgpt.site) zůstává ve verzi **v0.15**.

Repozitář obsahuje kompletní zdroje, grafiku, hudbu, testy a dokumentaci. Větev `main` a tag `v0.16-music-preview` zachovávají hudební etapu. Tag `v0.15-source` zachovává zdroje předchozí vydané verze. [Stáhnout pracovní projekt pro Godot jako ZIP](https://github.com/brozkarel01-svg/Game/archive/refs/heads/feature/8bit-art.zip).

## Jak navázat

1. Načíst aktuální zdroje z `https://github.com/brozkarel01-svg/Game` a přečíst `AGENTS.md`, tento soubor a `docs/NEXT_SESSION.md`.
2. Zkontrolovat `git status --short --branch` a poslední commity. Zachovat případné novější úpravy.
3. **Vždy používat Ponytail**: využít existující kód a nativní funkce Godotu, provádět malé cílené změny a ověřovat podstatné chování. Nezavádět závislosti a nové systémy bez konkrétní potřeby.
4. **Jeden bod dokončit a ověřit, teprve potom začít další.** Souběžná pomoc se smí týkat stejné etapy.
5. Pro aktuální grafické změny pokračovat z `feature/8bit-art`. Případná konkrétní zpětná vazba k hudbě má přednost.

Uživatel výslovně schválil nahrání zdrojů a handoff poznámek do tohoto GitHub repozitáře. **To není souhlas s nasazením další verze veřejné hry.** Hotové herní změny předložit k ověření ano/ne a před novým veřejným vydáním získat souhlas. Přechod do Unity není aktuálním úkolem.

## Co je hotové

**Vydaná v0.15:** přírodnější pixelové vybavení všech 11 komor, pomalé pochůzky a zastavování nečinných mravenců, scrollovatelné vysvětlivky skutečných přínosů komor a vhodného umístění. Tyto etapy již neopakovat.

**Hudební etapa v0.16 music preview:** uživatel zvolil melodickou 8bitovou hudbu. Klidná skladba má 80 sekund při 96 BPM; samostatná bojová varianta 60 sekund při 128 BPM. Sdílejí vlastní motiv s obměnami a odlišnými aranžmá. WAV jsou mono PCM16/22050 Hz; Godot používá import QOA. Generátor je reprodukovatelný, používá pouze Python standard library a neběží při hraní.

- Bojovou variantu spouští skutečný střet expedice: `colony.expedition_status() == "fighting"`. Varování, pouhá přítomnost pavouka, cestování ani vzdálené hlídkování ji nespouštějí.
- Dva nativní `AudioStreamPlayer` přecházejí mezi stopami během **1,2 s**. Po konci boje následuje **2 s** prodleva; opakované neaktivní snímky ji neobnovují a nový střet ji zruší.
- Výchozí volba zůstává Music Off a hlasitost 25 %. Uložené On po načtení čeká na gesto. Off/0 ztiší a pozastaví obě stopy.
- Herní plánovací pauza hudbu nezastaví. Pozadí a ztráta grafického kontextu obě stopy pozastaví okamžitě i bez dalšího snímku.
- Opraven restart skladby po návratu z pozadí: `has_stream_playback()` rozlišuje pozastavenou a dosud nezahájenou stopu; přehrávání pokračuje ze zachované pozice.
- Audio preference jsou samostatné, verze 1 (`version`, `enabled`, `volume`). Formát uložení kolonie se touto etapou nezměnil.

## Kde hledat

| Soubor | Účel |
| --- | --- |
| `scripts/colony_music.gd` | Přehrávání, přechody, uspání a audio preference |
| `scripts/main.gd` | Napojení skutečného boje na hudbu |
| `tools/gen_music.py` | Partitura, offline generování a kontrola WAV |
| `assets/audio/README.md` | Popis skladeb, úrovně, délky a reprodukce |
| `tests/test_colony_music.gd` | Hudební a integrační regresní kontroly |
| `docs/MUSIC_VERIFICATION.json` | Uložený souhrn ověření hudební etapy |

## Ověření a spuštění

Při dokončení 4. prosince 2026 prošlo **65/65 Godot sad, tři Node kontroly a 6/6 webových kontrol**. Chromium při 360×640 ověřil spuštění hry, ticho před gestem, skutečné Music On s měřitelným zvukem a ztišení Music Off; žádné runtime, audio ani page errors. Bojové přechody a návrat z pozadí ověřily Godot integrační testy. Obě WAV prošly technickými kontrolami a samostatná regenerace měla shodné SHA-256.

Při obnově z uživatelem přiloženého ZIPu 4. prosince 2026 znovu prošlo **65/65 Godot sad, 3/3 Node kontrol a kontrola WAV**. Regenerace obou skladeb dala shodné SHA-256. Původních 240 souborů bylo obnoveno beze změny; poté byly aktualizovány pouze předávací dokumenty a README a přidán tento handoff a [souhrn obnovy](docs/RESTORATION_VERIFICATION.json). Nový webový export ani browser test se během obnovy neopakoval; výše uvedený výsledek 6/6 patří původní hudební etapě.

**Meze ověření:** neproběhl subjektivní poslech uživatelem ani test fyzického iPhonu/Androidu. Boj nebyl samostatně vyvolán ve webové kontrole. Softwarové vykreslení Chromia není měření výkonu telefonu.

Otevřít `project.godot` v Godotu 4.6.3 a spustit F5. Pro kontrolu z kořene projektu:

```sh
godot --headless --path . --editor --import --quit
python3 tools/gen_music.py --check
python3 tools/run_tests.py
node tools/tests/test_web_lifecycle.cjs
node tools/tests/test_screen_awake.cjs
node tools/tests/test_colony_backup.cjs
```

Web export používá preset `Web` a následné `python3 tools/prepare_web.py <složka čerstvého exportu>`. Potřebuje exportní šablony Godotu 4.6.3. Generované `.godot/`, exporty, přihlašovací údaje a uživatelská uložení nejsou zdroje hry k verzování.

## Další úkoly v pořadí uživatele

1. Sjednotit **veškerou ostatní herní grafiku** do soudržného 8bitového stylu. Nejprve prohlédnout skutečný obraz hry a stávající assety; zachovat čitelnost na telefonu. Hotové komory z v0.15 použít jako základ.
2. Upravit vzhled pavouka.
3. Zpestřit a více znáhodnit setkání na povrchu při zachování férového varování, kompatibility uložených her a bezpečného offline postupu.

Grafika mapy je na pracovní větvi `feature/8bit-art`. Aktuální výčet změn je v [docs/NEXT_SESSION.md](docs/NEXT_SESSION.md). Následuje návrh pavouka a potom povrchová setkání.

## Limity simulace

Ventilace a Guard mají globální bonus, nikoli bonus za hloubku či polohu. Odpadiště má globální vliv, ne lokální šíření nákazy. Obytné komory přidávají kapacitu a místa; únava a její regenerace nejsou simulované. Kratší průchozí cesty skutečně pomáhají dopravě. `room_service` a `tending_stock` samy nezvyšují produkci. Vysvětlivky mají tyto skutečné účinky respektovat.

## Původ zdrojového základu

Původní lokální checkpoint v0.16 music: `207985ef749c3e859e1f684c3ecba2807254a9b4`.

Zdrojový ZIP měl 240 souborů a 6 089 268 bajtů. SHA-256: `607569582b158ae18f5029c01258404b0a470fc494837f1532a646c3256768e3`.

Starší archiv v0.15: 236 souborů, 3 808 081 bajtů, SHA-256 `7c170b4f17d192a5c94b2a089a30d670ed4299cb6dac537472a0fd5be433a715`. Všech 236 souborů v tagu `v0.15-source` odpovídá tomuto archivu. Původní checkpoint v0.15 byl `cc5e08f099000a47330eb772b1c96e25336d0d85`.

Archiv neobsahoval historii `.git`; původní checkpoint proto nemusí být revizí dostupnou v nové historii repozitáře. Pro další práci použít aktuální GitHub commit a výše uvedené údaje pouze pro dohledání původu.
