# Obnova zdrojů po resetu prostředí

> Historický záznam obnovy z 28. listopadu 2026. Aktuální kompletní zdroje v0.16 jsou na [GitHubu](https://github.com/brozkarel01-svg/Game); pro další konverzaci použijte [HANDOFF.md](../HANDOFF.md) a [NEXT_SESSION.md](NEXT_SESSION.md).

Dne 28. 11. 2026 se pracovní prostředí obnovilo ze staršího základu. Git v `/workspace/Game` byl prázdný; původní místní commity v0.13 a v0.13.1 nebyly dostupné. Nová historie začíná ověřenou archivní v0.12. Historické SHA nejsou vydávány za aktuální commity.

- Zachovaný vstup: `under-the-roots-pokracovani.zip`, SHA-256 `ea742bfeaa18f19e9bfcc8aaea17cfac9299927452022bd36ffe437a1554c57e`. Jeho 193 projektových souborů odpovídá zachované v0.12.
- Veřejná v0.13: https://under-the-roots.agilesequoia2.chatgpt.site. Sites vydání 22, zdroj hostingu `d0e246b498f074c2ddef6f15fc19cb23fe1e5bba`.
- Balíček `index.pck`: SHA-256 `8d81ad853a42224a36ef2afcfd5eb4955549acc3d7b46f45a79a0bc7c6e843a4`, 1 166 744 bajtů. Hostingová kopie a veřejný soubor se shodují.
- Obnova: oficiální GDRETools v2.7.4, archiv ověřen proti publikovanému SHA-256. Obnoveno všech 21 skriptů a 443 překladových klíčů; nula chyb dekompilace.

Šestnáct původních skriptů bylo po normalizaci totožných. U `main.gd` a `colony.gd` se přenesly pouze změněné části; tři nové skripty záloh byly obnoveny celé. Kontrolní kompilace a dekompilace těchto pěti skriptů odpovídala nasazené verzi před následnými opravami. Původní grafika a zvuk z v0.12 zůstaly zachované.

Komentáře přidané ve v0.13 ani vyloučené testy a dokumentaci nelze z webového balíčku získat. Funkční kontrolní sady byly znovu vytvořeny a pozdější známé opravy obnoveny s regresními testy. Nové funkce v0.14 jsou oddělené běžné změny nad touto obnovenou verzí.

Zdrojový ZIP následujících ověřených verzí se ukládá také jako soukromá příloha do projektového přehledu Pages, aby obnova nezávisela na jediném pracovním prostředí. Veřejný GitHub repozitář při obnově neobsahoval žádnou větev.
