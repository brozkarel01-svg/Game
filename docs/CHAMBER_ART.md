# Komory v0.15 — první krok požadovaných úprav

První etapa mění grafiku všech deseti stavitelných komor a královské komory. Realističnost vychází z přírodních materiálů: vláknité výstelky, udusané hlíny, oblázků, kořenových výklenků, porézního kamene, vrstev jílu a podhoubí na listovém substrátu. Ostré pixely používají společnou paletu 24 barev. Vnitřní stupňovaný stín dodává dutinám hloubku.

Jedna společná sada devíti prvků ze SpriteCook nahrazuje původní jednoduché čáry a ovály. PNG atlas je sdílený; hra jej pouze kreslí a nevolá poskytovatele. Statické vybavení se objevuje až po dokončení komory. Veškerá potrava, odpad, suroviny, plod a mravenci zůstávají samostatné vrstvy skutečného stavu hry. Nejsou součástí dekorací.

Tvary, průchody, hitboxy, navigace, ceny i účinky komor zůstávají v této etapě stejné. Stíny stěn se kreslí před podlahami tunelů, aby nezavíraly jejich napojení.

## Zdroj a opakování přípravy

- SpriteCook asset: `6f3463ae-e7bb-4574-8b5f-63d1f6a1648a`, model `gemini-nano-banana-2.1`.
- Původní sada: `assets/generated/spritecook_chamber_props.png`, 200 × 200 px.
- Herní atlas: `assets/generated/chamber_props.png`, 96 × 72 px; devět buněk 32 × 24 px.
- Jedna generace: 12 kreditů; po ní SpriteCook vykázal 26 zbývajících kreditů.
- `python3 tools/prepare_chamber_props.py` opakuje pouze místní ořezání, zmenšení Nearest a sjednocení palety. Potřebuje Pillow; nic negeneruje přes API.
- `tools/preview_chambers.gd` vykreslí skutečnou hru do izolovaných viewportů pro porovnání všech komor, prázdných/plných zásob a stavby. Potřebuje grafický ovladač; neobnovuje hráčovo uložení.

Hashe a vazby na původní asset jsou v `assets/generated/spritecook-assets.json`.

## Ověření první etapy

Prošlo šest cílených sad: `test_surface_plants`, `test_render_culling`, `test_entity_proportions`, `test_provider_assets`, `test_caste_art` a `test_chamber_tasks_motion`. Kontrola skutečných neprůhledných pixelů potvrdila, že dekorace zůstávají uvnitř podlah i při desetinných souřadnicích volně umístěných komor. Čtyři odpočinkové výstelky zůstávají těsně vedle sebe; větší rozestupy by zasáhly do stěny.

Před/po zachycuje skutečný renderer pro všech jedenáct komor, prázdné a plné zásoby a stavbu na 95 % i 96 %. Stíny nezavírají tunelová ústí a nedokončené komory nemají hotovou výzdobu. Webový export v Godotu 4.6.3 a příprava hostingu prošly. Vykreslování bylo ověřeno přes softwarové OpenGL; nejde o měření výkonu telefonu.

Samostatné snímky vajíčka, larvy a kukly ověřily čitelnost v líhni, odchovně a královské komoře. Slámová výstelka je tlumená do okrova, aby skutečný světlý plod nesplýval s dekorací. Omezená mezipaměť nově pojme tři obrysy všech 64 komor i královské komory současně.

## Pořadí práce podle zadání

1. Realističtější 8bitová grafika jednotlivých komor.
2. Chování mravenců, kteří právě nemají přidělenou práci.
3. Herní důvody pro jednotlivé komory a vysvětlivky vhodného umístění.

Každá etapa se dokončí a ověří před zahájením další. Samotná tato grafická změna nezavádí nové herní bonusy ani chování mravenců.

## Druhá etapa — klidné pochůzky

Nečinný mravenec střídá tři blízká místa uvnitř své odpočinkové komory. Po několika krocích se zastaví; stabilní ID rozkládá rytmus jednotlivců, takže kolonie nepochoduje synchronně. Místní rychlost je 12 herních bodů za simulační sekundu, běžné pracovní cesty zachovávají svou rychlost. Pauza zastaví i pochůzky, přepnutí rychlosti je zrychlí spolu se hrou.

Jde o viditelný odpočinek: nepřidává potravu, zkušenosti ani falešnou pracovní činnost a nemění uložení kolonie. Přidělení práce ihned změní cíl a mravenec dojde existujícími průchody. Oprava společného přechodu z místního pohybu odstranila také zaseknutí mezi odpočinkem a ošetřováním plodu uvnitř stejné královské komory.

Ověření: úplná sada 64/64 prošla s novým pohybem; následné úpravy odstupu a animace nohou prošly rozšířeným `test_chamber_tasks_motion` a kontrolami plynulosti, kvality pohybu, volné mapy a sledování mravence. Cílený test ověřuje chůzi i zastavení při 1×/16×, stabilní ID, pauzu, neměnnost simulace, pracovní přechody a nejméně 5,5 bodu odstupu středu od obrysu ve všech komorách. Původní verze cílené zkoušky pohybu a královského přechodu nesplnila.

Video skutečného rendereru zachycuje 15 simulačních sekund (4× běžné herní tempo) ve dvou komorách. Všech 12 mravenců urazilo 14–40 herních bodů a také stálo; největší krok byl 0,401 bodu při kroku 1/30 simulační sekundy. Jde o kontrolu zobrazení, ne měření výkonu zařízení.

## Třetí etapa — proč stavět a kam

Audit skutečné simulace potvrdil herní přínos všech deseti typů. Tato etapa je zpřístupňuje v popisech a doplňuje samostatnou část **Where to place it** při výběru stavby, v inspektoru komory i v nápovědě. Delší podrobnosti lze posouvat prstem; zůstává dostupné potvrzení i zavření. Texty hry zůstávají anglické.

Tabulka popisuje v0.15; pozdější přínosy komor jsou v [CHAMBER_ROLES.md](CHAMBER_ROLES.md).

| Komora | Konkrétní důvod ke stavbě | Podložené doporučení umístění |
|---|---|---|
| Nursery | První líheň násobí vývoj plodu 1,2 před celkovým limitem; tlumí změny vlhkosti za deště. | Krátké přístupové cesty ošetřovatelů. Hloubka bonus nezvyšuje. |
| Food store | Každá zásobárna přidává místo pro 80 potravy. | Krátká cesta k povrchu zrychluje opakované donášky. |
| Living chamber | Kapacita dospělců 8 → 50; další +25 až do 150. Také skutečně zobrazená odpočinková místa. | Snadno dostupná půda a krátká stavba; kapacita na poloze nezávisí. |
| Processing | Odvoz poražených pavouků a zpracování syrových bílkovin či podzemních živin na jídlo. | První komoru napojit krátce na povrch; blízké odpadiště zkracuje změny práce. Odvoz používá první dokončenou zpracovnu. |
| Ventilation | První komora zlepšuje regulaci vlhkosti a přidává 8 % rychlosti práce a cest. | Libovolné snadno vykopatelné místo. Účinek je globální, bez nutného obsazení a bez násobení dalšími komorami. |
| Refuse | Uklízeči odstraňují odpad, který může zpomalit vývoj plodu až o 45 %. | Krátké cesty od pracovišť. Vzdálenost od plodu zatím zdravotní účinek nemění. |
| Rearing hall | Odemkne všech pět specializovaných kast a poskytuje prostor plodu. | Krátký přístup ošetřovatelů; další hala neodemkne další kasty. |
| Guard chamber | První komora přidává 10 % poškození vyslané expedice a jeden automatický hlídkový slot, nejvýše tři. | Poloha obranný bonus nemění. Útok provádí vyslaná expedice. |
| Mining chamber | Dosažený jíl může zrychlit kopání až o 20 %; živiny se zpracují na jídlo. | Odkryté ložisko a krátká dopravní cesta. Automatika používá první důl, další vyžadují ruční přiřazení. |
| Fungus farm | Dvě rostlinné potravy → jedna houba na stavby; farma samotná stojí nula hub. | Krátký přístup pěstitele. Sdílené zásoby nevyžadují vedlejší sklad; automatická rezerva je 24 hub. |

Čísla vycházejí z `Colony.development_factor`, `condition_speed`, `tick_conditions`, pracovních cyklů, kapacit a výběru cest. Nezavádí se nová měna, potřeba únavy, lokální infekce ani model proudění vzduchu. Pro tyto dosud nesimulované vztahy popisy neslibují výhodu. Zachované účinky i uložení dovolují pokračovat ve stávající kolonii.

Závěrečná kompletní sada prošla **65/65**. Nová kontrola ověřuje všech deset popisů při Standard/Large a rozměrech 360×640, 393×852 a 1280×800, dosažení konce textu, dostupná tlačítka a zachování posunutí při aktualizaci inspektoru. Kontrola skutečného vykreslení našla a oprava odstranila roztažení dialogu způsobené skrytým původním textovým polem. Šest výsledných snímků ověřilo katalog, stavební vysvětlivky a inspektor; webový export a kontrola shody rozděleného WASM prošly. Fyzický telefon nebyl testován.
