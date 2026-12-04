# Under the Roots v0.14 preview

Tato ověřovací verze zapracovává první tři doporučené návrhy. Hra pokračuje v Godotu; veřejné vydání zatím zůstává ve v0.13.

## Co teď

Tlačítko **What next?** otevírá rozšířený stávající přehled úkolů. Vedle cíle a průběhu vysvětluje aktuální čekání a nabídne související akci: pokračování z pauzy, pracovní priority, konkrétní zdroj potravy nebo další krok úkolu. Rozlišuje vývoj plodu, rozpracovanou stavbu, úkryt, plný sklad, prázdné zdroje a Rest. Rozběhnuté donášky a ručně rezervovaní zásobovači se posuzují podle skutečných pravidel.

Původní odměny, třináct cílů a historie zůstávají v témže okně. Nápověda nevyzvedává odměny ani nemění priority sama; časy nepředstírá jako pevné odpočty.

## Větší rozhraní

V **Menu → Text size** lze přepínat Standard a Large. Čtecí text se zvětší přibližně o čtvrtinu; kompaktní ukazatele a tlačítka zachovávají své dostupné místo. Dlouhé nabídky mají posouvání a karty větší prostor pro text. Velikost mapy se nemění.

Volba je uložená pro zařízení v `user://interface_settings.json`, odděleně od kolonie. Nová kolonie ani import zálohy ji nepřepínají.

## Sledování mravence

Klepněte na mravence a zvolte **Follow ant**. Kamera sleduje jeho vykreslenou polohu podle stabilního ID; panel ukazuje kastu, číslo a aktuální činnost. **Stop**, posun mapy, přiblížení nebo Overview vrátí ruční ovládání. Zánik mravence, nová kolonie a načtení jiného stavu sledování ukončí.

Sledování nemění přidělenou práci, rychlost ani pauzu a používá stávající grafiku a animace.

## Zachované opravy a zálohy

Součástí jsou export/import kolonie s potvrzením, atomické ověření zápisu, odmítnutí vadných starších záloh, opravy odtahu kořisti a zrušených výkopů, obnovení webu po návratu z historie a čitelné textové ovladače. Formát uložení je stále 18. Import vrací uložený okamžik bez další offline odměny.

Klidný režim, přírodovědný deník a další výzvy nejsou součástí této verze.

## Ověření

Dne 28. 11. 2026 prošlo všech 64 Godot sad, tři Node kontroly (zálohy, obnova grafiky a lifecycle) a Python test skutečně neúplného zápisu, který zachová předchozí soubor. Po závěrečném zkrácení tří stavových textů a opravě přepisované stavební nápovědy prošla znovu cílená sada rozhraní. Měření skutečným písmem ověřilo všechny stavové texty včetně názvů komor a úkolů.

Chromium s dotykovými událostmi a softwarovým WebGL ověřilo rozměry 360 × 640, 393 × 852 a 1280 × 800: nápovědu a její akce, uložení většího textu přes obnovení stránky, posouvání nabídek bez nechtěného přepnutí, sledování a ukončení tažením i Stop, dlouhý popis čekání na odtah, export/import a zachování kolonie při zrušení či vadném souboru. Kontrola zahrnula nastavení, questy, katalog, kasty, priority, nápovědu, inspektor komory, přiřazení mravenců a zálohy.

Sdílený cloudový prohlížeč při pokusu o živý náhled hlásil chybějící WebGL2. Automatizované Chromium používalo softwarové vykreslování; z těchto kontrol nelze odvozovat výkon telefonu.

Testy v Chromium s mobilními rozměry nenahrazují fyzický iPhone nebo Android. Na telefonu je potřeba ověřit čitelnost, plynulost a výběr či ukládání záložního souboru.
