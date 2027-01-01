# Pavouk a setkání na povrchu

Uživatel: pavouka přepracovat, setkání zpestřit a více znáhodnit; zachovat férové varování, uložené hry a bezpečnou nepřítomnost.

Výchozí stav: každých 100 s stejný pavouk na stejné trase. Tři dělnice ho zabily za 2 s, zásah však vyžadoval 3,5 s kontaktu, takže stálá hlídka dostávala 18 bílkovin bez rizika.

| Návštěva | Zdraví | Pobyt | Chování |
|---|---|---|---|
| Spider | 24 | 18 s | Sběračky se schovají. Každých 3,5 s souvislého boje usmrtí jednoho bojujícího mravence. Tělo jako dosud. |
| Hunter | 60 | 30 s | Stejná pravidla, větší tělo. Nejdříve čtvrtá proměnlivá návštěva. Vítězství navíc dává 4 houby. |
| Beetle | 36 | 18 s | Nikoho neohrožuje, sběr pokračuje. Vyjídá nejbližší rostlinu rychlostí 1 jednotka/s, dokud s ním nikdo nebojuje. Poražený odejde bez těla. |
| Windfall | – | 18 s | Na začátku přidá nejprázdnější rostlině nejvýše 12 jednotek do její kapacity. Nic neohrožuje. |

- První návštěva je vždy Spider v původním čase a směru. Dále přicházejí zamíchané čtveřice se všemi druhy; než smí přijít Hunter, zastupuje ho Spider.
- Návštěva uvnitř 100s okna začíná o 0–30 s později a může přijít z obou stran. Varování trvá vždy 12 s.
- Druh, čas i směr plynou jen z `encounter_seed` a pořadí návštěvy; načtení uložené hry výsledek nezmění.
- Karta Expedition už při varování ukazuje sílu skupiny a sílu, se kterou nikdo nezahyne. Dělnice má sílu 1, Soldier 2; první Guard chamber dává +25 % poškození (dříve 10 %).
- Mimo aplikaci návštěvy nikoho nezabijí, brouk nic nesní a návštěva rozběhnutá při návratu zůstává neškodná.
- Formát uložení 20 přidává `encounter_seed` a `encounter_from`. Formáty 1–19 se načtou: právě probíhající okno zůstane původním pavoukem, proměnlivé návštěvy začnou dalším.

Mimo rozsah: nové suroviny, boj v hnízdě, cizí kolonie, překreslení do 8bitového stylu.
