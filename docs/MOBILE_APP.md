# Mobilní aplikace — stav v0.10

Samostatná mobilní aplikace dává jako další distribuční etapa smysl. Hra už je projekt Godot / GDScript s rendererem Compatibility; pro iPhone ani Android se herní simulace nemusí přepisovat. Současný odkaz používá webový export stejného projektu.

## Doporučený postup

1. Ve veřejné webové verzi dokončit questy, nové prostředí a ověřit rozšíření do 150 dospělců.
2. Připravit podepsaný iOS build a rozeslat jej přes TestFlight stejné malé skupině testerů. Web ponechat dostupný pro rychlé sdílení.
3. Porovnat na stejném fyzickém iPhonu plynulost při 50/100/150 dospělcích, spotřebu, obnovu po uspání, zvuk a ukládání. Nativní export sám o sobě nezaručuje lepší výkon simulace.
4. Po ověření připravit Android APK/AAB a teprve poté veřejné vydání v obchodech.

## Co chybí k podepsanému iOS sestavení

Oficiální Godot export pro iOS vyžaduje macOS s Xcode a iOS exportní šablony. Potřebuje také App Store Team ID a skutečný identifikátor aplikace. Pro distribuci testerům je potřeba zřídit aplikaci v App Store Connect, podepsat sestavení a nahrát je do TestFlight. Vlastní Mac není jediná možnost: lze později použít spravovaný cloudový macOS builder, ale podepisování a účet vydavatele je stále nutné nakonfigurovat.

Aktuální pracovní prostředí je Linux a má webové šablony. iOS IPA ani instalovatelný Android APK v této etapě nevznikly. Účty, certifikáty a podpisové klíče nejsou součástí zdrojů. Pro samostatnou aplikaci je třeba také vyřešit přenos existujícího browserového uložení; nativní aplikace má vlastní datový adresář, automatický přenos nyní neexistuje.

## Přidání aktuální webové hry na plochu

Web má vlastní původní ikonu, manifest a režim `standalone`. Na iPhonu lze v Safari použít Sdílet → Přidat na plochu; tím lze hru spouštět z vlastní ikony. Je to stále webová hra, vyžaduje připojení pro načtení a tento krok není nativní iOS vydání ani TestFlight build. Úložiště samostatně spuštěné webové aplikace se může lišit od běžné záložky prohlížeče; přenos uložené kolonie se tím neslibuje.

Manifest nepřidává servisního workera ani neukládá celé herní binární soubory pro offline start. Tím také nezavádí novou cache starých verzí hry. Chování plochy a úložiště je třeba ověřit na fyzickém telefonu.

## Podklady

- [Godot: Exporting for iOS](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_ios.html)
- [Apple: TestFlight](https://developer.apple.com/testflight/)

Ověřeno 8. listopadu 2026. Rozhodnutí o přechodu na aplikaci je doporučení, nikoli tvrzení o již vydaném mobilním sestavení.
