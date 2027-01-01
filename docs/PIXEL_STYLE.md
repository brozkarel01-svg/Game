# Jednotný 8bitový styl

Výchozí stav: koruny stromů mají velké bloky, mravenci drobné, tunely, kořeny, kameny a pavouk jsou hladké kresby; rozhraní má roztřepený papír a hladké písmo.

## Mapa

- Celá mapa má jednu mřížku: 1 pixel = 1 logický bod při šířce 480. Mřížka je ukotvená ke kameře, takže se při posunu nechvěje.
- Celá mapa používá jednu omezenou paletu, nejvýše 48 barev, odvozenou z dosavadních odstínů.
- Obojí dělá jeden shader nad hotovou kresbou mapy. Stávající kreslení, pohyb, zásahové plochy a simulace se nemění.
- Popisky, procenta a varování se kreslí nad shaderem v plném rozlišení.
- Mravenci, plod a suroviny musí zůstat rozeznatelní při výchozím přiblížení.
- Pavouk, Hunter a Beetle mají čitelnou pixelovou siluetu ve stejné paletě; Hunter se odlišuje i jinak než velikostí.

## Rozhraní

- Panely a tlačítka: rovné pixelové rámečky se stupňovitými rohy, světlou horní a tmavou dolní hranou, bez roztřepených okrajů a šumu. Stávající barvy a význam zůstávají.
- Pixelové písmo VT323 (licence OFL, `assets/fonts/`) pro nadpis, tlačítka a číselné ukazatele. Delší text ke čtení zůstává v hladkém písmu kvůli čitelnosti.
- Vše se musí vejít při 360×640 i s volbou Large text.

Beze změny: uložené hry, pravidla, rozložení obrazovky, atlas komor, hudba. Veřejné vydání vyžaduje nový souhlas.
