# Smysl komor a nečinných mravenců

Rozhodnutí z 1. ledna 2027: komory **odměňují** dobrou stavbu, netrestají kolonii bez nich. Dosavadní tempo kladení zůstává nejnižší, starší uložené kolonie se nezpomalí.

Příčina: královna kladla vždy jedno vejce za 9 simulačních sekund a počet pracovních míst s kolonií ani komorami nerostl.

| Pravidlo | Chování |
| --- | --- |
| Nursery a kladení | Každá Nursery, v níž právě pečuje dorazivší mravenec, zrychlí kladení o 40 %, nejvýše tři komory (+120 %). Bez nich platí původních 9 s. |
| Pečovatelky | Limit Auto je jedna pečovatelka na dokončenou plodovou komoru (Nursery, Rearing hall), nejvýše jedna na čtyři dospělce; High přidá jednu navíc. Obsazují se jen komory, ve kterých je plod. |
| Pracovní místa | Každá Processing chamber má 2 místa, každá Refuse chamber 1. Druhá a další komora Processing, Refuse, Farm nebo Mine zvyšuje i limit role Handling. |
| Food store | Rostlinný náklad z povrchu vyložený ve Food store dá o 25 % více potravy. Kapacita +80 zůstává. Semínka z kořenové dutiny se započítají v množství přineseného nákladu. |
| Péče o rostliny | Mravenec bez jiné práce může dojít k prázdnému zdroji a zkrátit jeho obnovu o 8 s. Nejvýše 6 pečujících na zdroj; aspoň 3 volní mravenci zůstávají doma a péče nezabírá místa nouzového sběru. Řídí se Foraging Off, Rest, Priority i úkrytem před pavoukem. Nenese náklad. |
| Obnova zdrojů | Prázdný zdroj se obnoví na nejvýše 12 jednotek (dříve 8), vždy v mezích své kapacity. |
| Uložení | Claudova větev zavedla `cargo_kind: "care"` ve formátu 19. Sloučený formát 23 zachovává péči i stavy z verze 9 playtestu. |

Mimo rozsah: bonusy za polohu, chování pavouka, nové komory, změna ceny komor.
