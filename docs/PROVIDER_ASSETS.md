# Grafika z Pixel Engine a SpriteCook

V0.15 přidává sdílený atlas přírodních interiérů komor ze SpriteCook: [CHAMBER_ART.md](CHAMBER_ART.md). Asset `6f3463ae-e7bb-4574-8b5f-63d1f6a1648a` stál 12 kreditů. Původní `spritecook_chamber_props.png` má sha12 `e003ccd6894a`; herní `chamber_props.png` má sha12 `3485fb793b55`. Následující část dokumentuje předchozí podklady v0.12.

Pixel Engine dodal značku pro upřednostněný povrchový zdroj. SpriteCook dodal podobu běžné dělnice a její osmifázové kopání. Výsledné PNG jsou uložené v projektu: při hraní se nepřistupuje k API poskytovatelů a hráč nepotřebuje jejich účet ani klíče. První načtení webové hry dál zajišťuje hosting.

## Použití ve hře

Klepnutí na povrchový zdroj nabízí Rest / Normal / Priority. Priority upřednostňuje dostupnou nevyhrazenou potravu pro budoucí cesty a zobrazuje vedle popisku zdroje listovou značku z Pixel Engine. Rest zastaví nové odchody k danému místu, ponechá obnovu rostliny a již rozběhnuté dopravy. Výběr dál respektuje zapnuté Foraging, volnou kapacitu a ochranu před predátorem. Volby se ukládají ve formátu 18; verze 1–17 migrují každý zdroj na Normal.

SpriteCook cyklus používá pouze Worker ve fázi `digging`, když její skutečná pozice dosáhla pracoviště a póza označuje práci s hlínou. Cesta k výkopu i specialisté používají dosavadní sady. Snímky mění pohyb hlavy, kusadel a předních nohou. Animace používá interpolovaný herní čas, pauzu a rychlost hry.

## Soubory a původ

`sha12` je prvních 12 znaků SHA-256 příslušného lokálního souboru. Pixel Engine poskytl ID úlohy; SpriteCook poskytl ID assetů. Upravený strip ponechává stejné zdrojové SpriteCook ID a má vlastní hash.

| Lokální soubor | Rozměry | ID poskytovatele | sha12 |
| --- | --- | --- | --- |
| `assets/generated/pixel_engine_priority.png` | 32 × 32 | Pixel Engine job `ff4101e6-c231-4582-a0b8-763ee37cb403` | `289a36f0029d` |
| `assets/generated/spritecook_worker_still.png` | 48 × 32 | SpriteCook asset `66054633-5684-4054-b473-3059f1bc949f` | `63dfe68e9a12` |
| `assets/generated/spritecook_worker_dig_raw.png` | 480 × 60 | SpriteCook asset `a3f27aa3-2579-41f2-bdcb-ecf4ca2a7c5b` | `13868304a935` |
| `assets/generated/spritecook_worker_dig.png` | 320 × 28 | SpriteCook asset `a3f27aa3-2579-41f2-bdcb-ecf4ca2a7c5b` | `9f9183279b50` |

Strojové manifesty `assets/generated/pixel-engine-assets.json` a `assets/generated/spritecook-assets.json` uchovávají ID, hashe a popisky. Neobsahují klíče, tokeny, podepsané odkazy ani údaje účtů. Původní odmítnutý návrh dělnice se ve hře nepoužívá.

## Příprava a Godot

SpriteCook vrátil osm vodorovných buněk 60 × 60 při 8 fps, transparentní pozadí Basic a model `pixel-engine-v1.1`. Rozměry animace se liší od zdrojového obrázku. Offline nástroj `tools/normalize_provider_animation.gd` používá jeden společný obdélník všech snímků `(6, 26, 48, 34)`, zmenší obsah na 33 × 24 filtrem Nearest a umístí jej do pevných buněk 40 × 28. Samostatné ořezávání snímků by měnilo jejich polohu a způsobovalo poskakování.

Pro opakování normalizace existujícího lokálního stripu z kořene projektu:

```sh
godot --headless --path . --script tools/normalize_provider_animation.gd -- \
  res://assets/generated/spritecook_worker_dig_raw.png 60 60 8 8 8 \
  res://assets/generated/spritecook_worker_dig.png worker_dig
```

Příkaz pouze zpracuje lokální obrázek a aktualizuje lokální katalog; nevyvolává generování ani placenou službu. `assets/generated/provider_actions.json` obsahuje klíč `worker_dig`, cestu k výslednému stripu, rozměry 40 × 28, počet 8, rychlost 8 fps a zapnutou smyčku. `scripts/pixel_ant.gd` vytváří a sdílí `AtlasTexture` snímky a `SpriteFrames`; při každém vykreslení ani pro každého mravence nevytváří nové obrázky. Značku zdroje načítá a sdílí `scripts/nest_renderer.gd`.

Webový preset používá `export_filter="all_resources"` a musí současně obsahovat `include_filter="assets/generated/provider_actions.json"`. JSON je čten pomocí `FileAccess`, takže jej Godot bez tohoto výslovného zahrnutí může z exportu vynechat. Manifesty původu nejsou pro samotné přehrávání potřeba. Platnost výsledného balíčku ověřuje hlavní exportní postup.

## Skutečné náklady této etapy

| Poskytovatel | Čerpání existujících kreditů |
| --- | --- |
| Pixel Engine | 6 kreditů za značku Priority |
| SpriteCook | 32 kreditů: první návrh 6, opravená výchozí póza 6, osmifázová animace 20 |

SpriteCook po dokončení vykázal 8 zbývajících kreditů. Čerpání proběhlo pouze při přípravě podkladů; opakované hraní, import a normalizace další kredity nespotřebovávají.

Sady `tests/test_surface_priorities.gd`, `tests/test_surface_policy_ui.gd` a `tests/test_provider_assets.gd` pokrývají pravidla sběru, dotykovou volbu, ukládání a migraci i návaznost animace na skutečný příchod dělnice. Ve v0.12 prošlo všech 57/57 herních sad a Node kontrola lifecycle a obnovy grafiky. Nativní vizuální kontrola zahrnula oba skutečné podklady, Rest / Normal / Priority a HiDPI rozhraní; fyzický iPhone se tím nenahrazuje.
