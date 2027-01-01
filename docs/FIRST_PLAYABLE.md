# Under the Roots — first playable v0.16 music preview · Melodic colony and combat themes

Hratelná kolonie s prvním milníkem 50 dospělců a postupným rozšířením až do 150. Worker, Nurse, Soldier, Digger, Carrier a Miner patří do téže kolonie a sdílejí její populační limit. Anglické rozhraní, logické rozložení portrétu 480 × 900, společné Godot zdroje pro web a budoucí mobilní export.

Nové ovládání, textové preference, nápověda a sledování mravence: [PLAYER_GUIDANCE.md](PLAYER_GUIDANCE.md). Veřejný web zatím zůstává ve v0.13.

Nové přírodní pixelové interiéry: [CHAMBER_ART.md](CHAMBER_ART.md).

## Mapa a komory

Svět má rozsah x = −960 až 1440, tedy šířku 2400. Rozsah y = 128–1400 se proti v0.6 nemění; přibylo místo na obou stranách hnízda. Počáteční pohled zůstává nad původní kolonií a jedním prstem lze prozkoumat mapu vodorovně i svisle. Starší uložené kolonie zachovávají všech dvanáct původních pozic a své zavedené průchody.

V Build otevřete Choose chamber. Posuvné karty ukazují účel i cenu; vybraná karta přejde přímo do plánování. Room details lze otevřít později; klepnutí do půdy vytvoří nezaplacený návrh. Tažením za návrh lze polohu upravit, tažením jinde se posouvá mapa. Confirm build znovu ověří geometrii i peněženku, odečte cenu a zařadí výkop. Cancel návrh zahodí. Náhled ukazuje komoru a přístup, nevhodná místa odmítá s vysvětlením. Změna nástroje, opuštění stavění a načtení kolonie návrh zruší. Plán nesmí přesahovat hranice, ležet na povrchu, zasahovat do kamene bez dospělého Minera, královské komory, jiné místnosti nebo již existujícího průchodu. Jedna kolonie může mít až 64 komor. Rozmisťují se celé komory s přístupovými tunely; libovolné kreslení jednotlivých chodeb zatím součástí hry není.

Klepnutí na dokončenou místnost při zvoleném stavebním nástroji určí počátek příštího přístupu. Bez této volby hra hledá vhodný dostupný počátek automaticky. Nová trasa obchází kameny a třetí místnosti, zachovává bezpečnou celou šířku průchodu a uloží se společně s plánem. Nástroj Connect rooms spojí dvě dokončené komory, včetně Queen room, pokud mezi nimi existuje vhodná trasa. Queen room lze vybrat jako první i druhý konec; již existující primární vstup nelze objednat znovu. Zvolený konec zvýrazní světlý obrys. Mravenci používají nejkratší dokončené průchody a dokončení zkratky je nepřesune skokem. Komoru nelze odstranit, dokud poskytuje původní přístup další místnosti nebo by její odstranění přerušilo probíhající dopravu z ložiska.

Širší povrch tvoří třináct stromů, vzdálený les a kořeny navazující na skutečné paty kmenů. Kořeny jsou nyní hluboké přibližně 135–225 bodů, mají jemné zužující se větve a přiměřenou tloušťku vůči kmenům; podlahy komor a chodeb je překrývají. Geometrie stromů, kořenů i půdních detailů se cachuje a stálé prostředí se nevytváří znovu při každém snímku.

| Komora | Funkce |
| --- | --- |
| Nursery | O 20 % rychlejší vývoj plodu a izolace při dešti; s přítomnou pečovatelkou o 40 % rychlejší kladení, nejvýše tři komory |
| Food store | +80 kapacity potravy; základní kapacita je 40. Rostlinný náklad vyložený zde dá o 25 % více |
| Living chamber | Bez ní kapacita 8; první dokončená komora poskytne místo do 50 dospělců, další přidají vždy 25 až do 150 |
| Processing chamber | Doprava kořisti z povrchu a postupné zpracování bílkovin na potravu |
| Ventilation chamber | Regulace vlhkosti pro lepší podmínky vývoje |
| Refuse chamber | Práce dělnice odstraňuje odpad vznikající při zpracování kořisti |
| Rearing hall | Odemyká budoucí plod Nurse, Soldier, Digger, Carrier a Miner; hostí plod a pracoviště pečovatelek |
| Guard chamber | V Auto při zapnutém Guarding přidává jednu patrolní pozici, nejvýše tři celkem; zvyšuje bojové poškození výprav o 10 % |
| Mining chamber | Vysílá mravence ke zpřístupněným konečným ložiskům jílu a živin; materiál musí skutečně dopravit domů |
| Fungus farm | Přítomný zahradník mění dvě jednotky rostlinné potravy na jednu houbu; jedna pracovní pozice na farmu |

Bonusy Rearing hall a Guard chamber vyžadují dokončenou komoru. Další Guard chamber bojový násobek ani automatický počet pozic dál nezvyšuje; skutečné obsazení hlídek v Auto závisí také na velikosti kolonie a pracovní prioritě. Hlídky pracují u vstupu do hnízda.

Plány se řadí do fronty, až dva dostupní mravenci nejprve dojdou k čelu výkopu a pak kopou přístup a komoru či spojovací chodbu. Simulace ukládá i cestu k práci; prach a úlomky se zobrazují jen u skutečně přítomného pracovníka. Odstranění má dvě klepnutí; plán se zruší, dokončenou místnost nebo spojovací chodbu mravenci zasypávají. Zásoby i přepravovaný náklad zůstávají zachované. Historický vykopaný objem dál tvoří povrchové mraveniště: hlavní hromada se s dalším kopáním zvětšuje do šířky i výšky bez pevného stropu růstu, především vlevo od vstupu. Nízké pravé rameno ponechává volnou cestu k semenům.

## Průvodní questy a populace

What next? v záhlaví otevírá aktuální cíl, jeho postup, vysvětlení čekání, odměnu a přehled všech třinácti kroků. Založení komory, první dělnice a skutečně dopravená potrava vedou přes základní místnosti, vlastní houby a Minera ke kolonii o 25, 50 a 150 dospělcích. Dosažené kroky se pamatují, i když později komoru odstraníte nebo o mravence přijdete.

Odměny se vyzvedávají po pořadí tlačítkem Claim; dohromady poskytují 26 hub. Samotné otevření okna, načtení nebo návrat z nepřítomnosti odměnu nepřipíše. Každá odměna jde vyzvednout jednou; při plné peněžence zůstává k pozdějšímu vyzvednutí. Starší kolonie zachová zásoby a peněženku, hra rozpozná dosud splněné podmínky bez automatického vyplácení.

Kapacita roste 8 → 50 → 75 → 100 → 125 → 150. Je třeba pět dokončených Living chambers; odstranění bydlení existující mravence nesmaže, ale zastaví další kladení nad dostupnou kapacitu. Dospělci a rozpracovaný plod sdílejí strop 150. Spotřeba potravy s populací dál roste; do 50 dospělců zachovává původní tempo, další dospělci mají nižší mezní náklad, aby omezené obnovitelné zdroje mohly kolonii skutečně uživit.

Seznamy staveb, kast, přiřazení, nápovědy a questů lze posouvat tažením prstu přímo po jejich obsahu, včetně tlačítek. Posuvník dál funguje a gesta pracují i při jeho skrytí. Překročení prahu tažení potlačí aktivaci karty; další samostatné klepnutí opět vybírá.

Questy nabízejí přímý přechod k potřebné místnosti či pracovní nabídce; dlouhá cesta je zpočátku sbalená. Nepovinná Forest bounty poskytuje 3 houby za první doručené tělo pavouka a nikdy neblokuje hlavní cestu. Odměnu lze vyzvednout jednou; starší hlavní questy a již vyzvednuté odměny se nemění.

## Houby a povrchové zdroje

Houby jsou oddělená celočíselná měna a nepřičítají se do potravy. Nová kolonie začíná s 12 houbami. Uložení před formátem 14 dostane počátečních 12 hub; novější uložení zachová svou peněženku. Nursery, Food store a Refuse chamber stojí 2; Living, Processing, Ventilation, Guard a Mining chamber stojí 3; Rearing hall stojí 4. Fungus farm je bezplatná, aby bylo možné obnovit příjem i po vyčerpání měny. Cena se odečte jednou při přijetí platného plánu; náhled ani odmítnutý plán nic nestojí. Zrušení nedokončené komory vrací nepoužitou část ceny zaokrouhlenou dolů. Dokončená komora měnu nevrací.

Farmu musí mravenci skutečně vykopat a zahradník do ní musí dojít. Poté rezervuje dvě jednotky rostlinné potravy a za osm simulačních sekund vypěstuje jednu houbu, přibližně za 32 skutečných sekund při 1×. Bílkovinná potrava vstup nenahrazuje. Při zásobě pod šest potravy nezačne další dávku. Auto používá roli Handling a míří na zásobu přibližně 24 hub; Manual dovoluje zahradníka přiřadit konkrétní farmě. Rozpracovaný vstup i čas se ukládají; odstranění farmy rezervovaný vstup vrátí.

Šest míst na povrchu poskytuje semena na travách, listy ze stromů, bobule na keři a spadané ovoce pod stromem, zpočátku celkem 60 jednotek. Výběr zdroje zohledňuje vzdálenost a již rezervované náklady. Každý odnesený kus ubývá ze skutečné zásoby daného místa a mění jeho grafiku i náklad nosiče. Každá zbývající jednotka má viditelný sklízený dílek: koruny sklízených stromů řídnou až na holé větve, bobule ubývají z keře, semena z klasů a ovoce z podrostu. Stálé pozadí sklízenou korunu nezakrývá. Po vyčerpání zůstává prázdný zdroj s odpočtem; po 75 simulačních sekundách (pět skutečných minut při 1×) se obnoví nejvýše dvanáct jednotek; volní mravenci obnovu zkracují, viz [CHAMBER_ROLES.md](CHAMBER_ROLES.md). Vyšší rychlost tento čas krátí. Podzemní ložiska se dál neobnovují.

Klepnutí na rostlinu nebo její popisek otevře inspektor se zásobou, obnovou a volbou Rest / Normal / Priority. Rest vyřadí místo z budoucích odchodů a nechává rostlinu dál obnovovat. Již vyslané sběračky dokončí svou cestu a doručení bez ztráty rezervovaného nákladu. Normal vyvažuje rovnocenné zdroje podle vzdálenosti a rezervací. Priority vybírá místo před zdroji Normal, pokud na něm zbývá nevyhrazená potrava; při vyčerpání může kolonie dál použít Normal. Všech šest voleb Rest zastaví nové cesty pro rostlinnou potravu, ostatní dostupná práce pokračuje. Priority nezapíná automatické Foraging; ruční zásobovači Food store však mohou sbírat i při Off. Oba režimy respektují Rest, plný sklad a úkryt před pavoukem.

Priority má vedle povrchového popisku vlastní listovou značku vytvořenou přes Pixel Engine; Rest označují tlumené čárky pauzy. Normal nemá zvláštní značku. Změna volby se ihned uloží, každé místo má svůj režim. Souhrn původu grafiky a skutečných nákladů je v [PROVIDER_ASSETS.md](PROVIDER_ASSETS.md).

## Tempo a interakce

Pauza umožňuje plánovat. Speed cyklicky přepíná 1×, 2×, 4×, 8× a 16×. Jedna skutečná sekunda při 1× odpovídá 0,25 simulační sekundy, tedy čtyřikrát pomalejšímu běhu než v0.1. Úvodní založení trvá přibližně 88 skutečných sekund a první dělnice za příznivých podmínek přibližně 220 sekund; při vyšší rychlosti se časy dělí zvoleným násobkem. Vývoj zůstává záměrně mnohem rychlejší než v přírodě.

Přiblížení dvěma prsty je ukotvené pod jejich středem, jedním prstem lze mapu posouvat. Zvětšení lze ovládat i tlačítky − / + v záhlaví; Overview zobrazí celou šířku i hloubku světa. Výchozí měřítko je 0,85× a zachovává původní pohled na založení kolonie. Podporované měřítko je 0,2× až 3×; v úplném přehledu zůstává nad a pod světem volný prostor. Gesta nad mapou neaktivují stavbu a modální okna zastaví zpracování dotyků na mapě.

V nabídce Build lze zvolit komoru nebo Inspect. Klepnutí na plod ukazuje jeho stadium, čas do dalšího stadia a do dospělce. Odhady počítají s aktuálními podmínkami a zvolenou rychlostí; pauza je zobrazená výslovně. Klepnutí na dělnici ukazuje její úkol a náklad, na komoru její funkci. Inspektor nechává kolonii běžet, hráč může použít vlastní pauzu.

Záhlaví rozděluje stav na Queen, Ants a Food; Ants počítá dospělce všech kast. Colony obsahuje Work priorities, Foraging, volbu Brood a Work: Auto / Manual. Save, Load, New colony a přehled nepřítomnosti jsou společně s hudbou, velikostí textu a zálohami v Settings pod tlačítkem Menu v záhlaví.

Tlačítko ? otevírá posuvný Field guide s ovládáním, surovinami, měnou, všemi deseti komorami, šesti kastami, prací, přežitím a ukládáním. Je dostupný také ze Settings. Klepnutí na horní ukazatele Queen, Ants, Food a Fungus otevírá vysvětlivky; na povrchový zdroj ukáže skutečný zbytek a případný odpočet obnovy. Modální nápověda brání nechtěnému plánování v mapě, simulaci lze dál zastavit vlastní pauzou.

## Kasty a budoucí plod

Colony → Brood volí kastu nových vajíček. Již existující vejce, larvy a kukly svou kastu zachovávají a pokračují ve skutečném vývoji do dospělce. Nurse, Soldier, Digger, Carrier a Miner se odemknou po dokončení Rearing hall; královna klade vybraný plod, pokud má dostatek potravy a volnou populační kapacitu. Rozhraní ukazuje cenu za vejce a počty dospělců i plodu jednotlivých kast.

| Kasta | Cena za vejce | Funkce |
| --- | --- | --- |
| Worker | 2 potravy | Všestranná práce, kopání, sběr i péče |
| Nurse | 3 potravy | Při aktivní péči poskytuje +7,5 % rychlosti vývoje v rámci společného limitu 15 % |
| Soldier | 4 potravy | Dvojnásobná bojová síla proti Worker, přednostní výběr do hráčem zadaných výprav a pro hlídání |
| Digger | 3 potravy | Po dosažení čela výkopu pracuje s 1,5násobnou silou proti Worker |
| Carrier | 3 potravy | Nese 3 jednotky místo 2 při sběru, dopravě kořisti i podzemních surovin |
| Miner | 4 potravy | Jako jediný po příchodu k čelu výkopu pomalu prosekává kámen; v hlíně může pracovat společně s ostatními |

Specialisté mají vlastní pixelovou podobu a mohou pomáhat i s ostatními pracemi. V Auto dostávají při stejné prioritě přednost v odpovídající práci: Nurse v péči, Soldier v hlídání, Digger v kopání a Carrier ve sběru. Vypnuté role zůstávají pro automatické přidělení vypnuté a naléhavé zásobování má přednost. Předání pracoviště čeká na přirozenou hranici pracovního cyklu. Specialisté se vyvíjejí déle než Worker; inspektor používá skutečné délky stadií dané kasty. Pokud poslední Rearing hall přestane být dostupná, nová vejce se vrátí na Worker; již zvolená kasta existujícího plodu zůstává zachovaná.

Dospělý Miner dovoluje navrhovat komory a volné přístupy přes kámen. Pouhé vejce ani nedokončená Rearing hall tuto schopnost neposkytují. V kameni má Miner čtvrtinovou sílu běžného pracovníka v hlíně; ostatní mravenci tam materiál neodebírají a uvolní pracovní pozici. Pokud poslední Miner zmizí, výkop se na kameni zastaví. Již vysekaná část zůstává viditelná, postup i povolení kamenné trasy se ukládají s plánem. Hotový tunel zůstává průchozí i bez Minera a odstranění používá běžné zasypání.

## Pracovní priority a živé komory

Colony → Work priorities dovoluje nastavit pět skupin na Off, Normal nebo High. V Auto hráč určuje důležitost, konkrétní úkoly vybírají mravenci sami. Okno průběžně ukazuje počty přidělených pracovníků a nechává simulaci běžet; lze jej otevřít také při ruční pauze. Sběr má navíc rychlý přepínač Foraging, který používá stejnou prioritu. Změny nezahazují přenášený náklad ani rezervované suroviny.

- Digging: existující fronta výkopů, nejvýše dvě dělnice současně kvůli rychlosti čela výkopu.
- Foraging: sběr rostlinné potravy a doprava kořisti; vyšší priorita přidělí větší podíl volných pracovníků.
- Brood care: pečovatelky dojdou k lůžkům a ošetřují plod; Nurse poskytuje 7,5 % vývoje navíc, ostatní kasty 5 %. Auto přiděluje jednu pečovatelku na každou plodovou komoru (nejvýše jednu na čtyři dospělce, při High o jednu víc); společný bonus nepřesáhne 15 % ani při ručním přidělení více jedinců. Královna zvládne počáteční plod sama.
- Handling: zpracování bílkovin, úklid, pěstování hub, těžba zpřístupněných ložisek a krátké třídění již uložené potravy. Třídění nevytváří potravu.
- Guarding: patrola u vstupu do hnízda. Bojové výpravy dál zadává hráč z karty Expedition.

Před prací u plodu, zásob nebo vstupu dělnice skutečně dojdou na místo; cesta je součástí uložení. Dělnice a plod mají menší proporce, královna je výraznější; pixelové postavy a složené tělo pavouka zůstávají uvnitř dosavadních podlah, odpočívají v nepravidelných skupinách, královská komora je kompaktnější a průchody užší. Plod je rozdělen do lůžek podle stadia. Zelenohnědé hromádky rostlinné potravy jsou odlišné od syrové kořisti a připraveného proteinu.

Worker po skutečném příchodu na čelo výkopu používá osmifázovou animaci kopání ze SpriteCook: pohyb hlavy, kusadel a předních nohou při stabilnějším zadečku. Při cestě a při jiné práci používá dosavadní chůzi; specialisté zachovávají své vlastní sady. Importovaný cyklus má 8 snímků při 8 fps a sleduje interpolovaný herní čas, takže jej pauza zastaví a rychlost hry mění jeho tempo. Jednotná poloha všech snímků a sdílený atlas zachovávají ukotvení i proporce v tunelu.

Karta komory uvádí aktuálně přítomné pracovníky a podle jejího typu zásoby, kapacitu, plod či podmínky. Karta jedince zobrazuje jeho činnost a pracovní prioritu; karta plodu také péči a její aktuální přínos.

## Ruční přiřazení mravenců

Colony → Work přepíná Auto a Manual. V inspektoru dokončené komory otevře Assign ants posuvný seznam dospělců s kastou, současnou činností a rezervovanou místností. Zaškrtnutí rezervuje konkrétního mravence této komoře a současně přepne práci na Manual; odškrtnutí rezervaci zruší. Přehled odděluje počet rezervovaných a skutečně přítomných mravenců.

V Manual rezervovaný mravenec po uvolnění z aktuální práce slouží zvolené komoře: pečuje o plod, hlídá, zpracovává suroviny, uklízí, dopravuje potravu do skladu nebo pracuje z těžební komory. Pokud tam vhodná práce chybí, dojde na údržbu místnosti; ta nevytváří suroviny. Ruční rezervace mají přednost před automatickým rozdělením rolí. Ručně rezervovaní zásobovači Food store mohou sbírat i při Foraging Off; Rest, kapacitu skladu a úkryt před pavoukem respektují oba režimy.

Změna přiřazení nepřesune mravence okamžitě. Dokončí rozpracovanou přepravu, návštěvu nebo jiný probíhající úkol a poté přejde k rezervované komoře. Nepřiřazení mravenci dál automaticky vyvažují zásobování a ostatní práci. Přepnutí na Auto rezervace zachová pro pozdější návrat, ale při novém rozdělování práce je nepoužívá a může volně přidělit všechny dostupné mravence. Ruční přiřazení ani Auto nepozastavují kolonii.

## Podzemní ložiska

Mapa obsahuje konečné zásoby jílu a živin. Ložisko se zpřístupní teprve tehdy, když jeho místo odkryje podlaha dokončené komory nebo otevřený přístupový průchod. Samotný stavební plán ani blízkost za neodkopanou stěnou zásobu neodemknou. Po odkrytí lze klepnutím zobrazit druh materiálu a zbývající množství.

Dokončená Mining chamber vysílá pracovníky po již otevřených cestách k dostupnému ložisku. Mravenec na místě nasbírá náklad a skutečně jej přinese zpět; až návrat přidá materiál do zásob kolonie. Carrier zvládne 3 jednotky, ostatní kasty 2. Rezervace cest zabraňují vysílání dalších nosičů pro již přidělený zbytek zásoby. Ložiska se vyčerpávají a neobnovují.

Dopravený jíl se automaticky spotřebovává na zpevnění při dalším kopání komor a spojovacích tunelů a zvyšuje jeho postup až o 20 %, dokud zásoba stačí. Dílčí zbytek jílu přidá jen odpovídající část zrychlení. Podzemní živiny se ukládají jako surové bílkoviny; použitelnou potravou se stanou až prací v Processing chamber. Inspektor těžební komory ukazuje uložený jíl, surové živiny a spotřebu zpevnění. Těžba patří v Auto pod Handling, v Manual lze konkrétní mravence rezervovat těžební komoře.

## Hudba a nastavení

Settings nabízí volbu Music: Off / On a samostatný posuvník hlasitosti. Při prvním spuštění je hudba vypnutá, výchozí hlasitost je 25 %. Vlastní melodická 8bitová skladba kolonie trvá 80 sekund při 96 BPM; samostatná bojová varianta stejného motivu trvá 60 sekund při 128 BPM. Bojová hudba se spustí při skutečném střetu expedice, nikoli při pouhém varování, cestě či hlídkování. Přechod mezi stopami trvá 1,2 sekundy; po boji následuje dvousekundové doznívání před návratem ke klidné skladbě. Nahrávky mají RMS −23 a −22 dBFS a neobsahují cizí zvukové podklady. Generování probíhá předem pomocí `tools/gen_music.py`, za běhu je přehrává Godot.

Volba hudby a hlasitost se ukládají zvlášť do `user://audio_settings.json`; spuštění nové kolonie je zachovává. Dříve zapnutá hudba po načtení stránky čeká na dotyk nebo kliknutí, aby splnila požadavky mobilních prohlížečů. Při přechodu hry na pozadí a při ztrátě grafického kontextu se zvuk uspí. Ruční herní pauza hudbu nezastavuje a rychlosti 2×, 4×, 8× ani 16× nemění její tempo. Fyzické chování Safari a přerušení zvuku systémem vyžadují kontrolu na telefonu.

## Rozhodování a plynulost kolonie

V Auto nízké zásoby zvýší potřebný počet sběraček a práce se syrovou kořistí dostane při nouzi přednost před tříděním či úklidem. Vypnutá role zůstává pro automatické přidělení vypnutá. Kolonie započítává potravu, kterou už někdo nese nebo má vyzvednout, včetně větší kapacity Carrier, takže nevysílá zbytečné další výpravy do plného skladu či k vyčerpanému zdroji. Běžné sběračky vycházejí s půlsekundovým simulačním odstupem; skupinové bojové rozkazy se tím nezdržují.

Pečovatelky a strážkyně pokračují na platném pracovišti, dokud jejich práci kolonie potřebuje. Při změně priorit nebo nouzi mohou po pracovním cyklu přejít jinam. Dělnice volí bližší vhodné komory podle dostupných přístupových tras; péče směřuje do místností s plodem. Zásoby zůstávají společné pro kolonii a jejich hromádky se vizuálně dělí mezi otevřené sklady a zpracovny.

Během varování před pavoukem a jeho přítomnosti běžné sběračky nevyrážejí na povrch a odchozí se vracejí; rozpracovaný náklad dopraví domů. Výpravy dál řídí hráč. Stav kolonie a důvod konkrétní práce lze přečíst v anglickém rozhraní. Během započítávání nepřítomnosti zůstávají nebezpečí neškodná.

Pohyb má plynulé zrychlení a brzdění, jediné rozhodnutí o natočení a malou toleranci na pracovištích. Při míjení se vykreslená těla mírně rozestoupí uvnitř tunelu; deterministická navigace zůstává na společné středové trase. Mravenci ve vzdálenějších komorách sledují své skutečně zvolené pracoviště. Čelo výkopu, podlaha a částice sdílejí interpolovaný postup; jeden výkop projde obvod komory jednou. Zasypávání čeká na příchod k celému pracovišti a jeho rychlost dovoluje pracovníkům sledovat čelo.

Vykreslení používá pevnou geometrii elips a historii pracovníků vyhledává podle ID. Tato optimalizace neznamená ověřenou snímkovou frekvenci na fyzickém iPhonu.

## Přežití a kořist

Hlad, nevhodná vlhkost a nahromaděný odpad nejdřív zpomalují vývoj. Hlad má ochrannou lhůtu před ztrátou dělnice. Déšť a pavouk mají předchozí varování. Déšť zpomaluje práci a zvlhčuje půdu; smrtící záplavy zatím nejsou.

Expedition vysílá skupinu tří mravenců, dovolí posily až do šesti a ústup. Z dostupných jedinců vybírá nejprve Soldier; naložené nosiče ani rozpracované dávky zpracování nepřerušuje. Mravenci bojují automaticky u semen; pavouk každých 3,5 s boje usmrtí jednoho z nich, takže rozhoduje síla skupiny. Druhy návštěv popisuje [SURFACE_ENCOUNTERS.md](SURFACE_ENCOUNTERS.md). Poražený pavouk čeká na povrchu, dokud není dokončená Processing chamber. Při zapnutém Foraging se shromáždí nejméně dva dostupní mravenci (cílově tři). Nejprve skutečně dojdou k tělu, potom je pomalu odtáhnou po otevřené trase do komory. Celých 18 jednotek se změní v syrové bílkoviny až po příchodu, předem nevzniká použitelná potrava. Ztráta doprovodu tělo zastaví a náhrady k němu musí dojít; cíl ani potřebnou cestu nelze během dopravy odstranit. Další těla čekají ve frontě. Složené nohy těla se vejdou do úzkého tunelu a doprovod i tělo používají stejnou interpolaci. Kořist se mění na použitelnou potravu až během práce ve zpracovně. Syrové kusy i připravené bílkoviny mají jinou grafiku než zelená rostlinná potrava. Náklad, rozpracované zpracování a zbývající tělo jsou součástí uložení.

## Ukládání a nepřítomnost

Formát 20 migruje uložení 1–19 a zachovává původní pozice, přístupy, chodby, kasty, pracovní priority i postup cesty mravenců k práci. Každý zdroj ze staršího uložení dostane režim Normal; zásoby, obnova a rozběhnuté cesty se kvůli této migraci nemění. Uložení před zavedením kast doplní Worker; novější starší uložení zachovají své kasty. Pouze uložení před formátem 13 doplní Auto bez ručních rezervací a počáteční podzemní ložiska. Uložením před formátem 14 migrace přidá 12 hub a dosavadní komory zpětně nezpoplatní. Původní souhrnná povrchová zásoba zůstane u semen; ostatní zdroje začnou prázdné s odpočtem obnovy a staré sběračky pokračují po původní cestě. Uložení ve formátu 14 zachová celou peněženku i všech šest povrchových zdrojů. Uložením před formátem 15 se doplní výchozí zákaz zásahu do kamene; uložené kamenné výkopy formátu 15 zůstanou zachované.

Nové uložení obsahuje přesné volné pozice a zvolené cesty komor i propojení, pracovní rezervace a režim práce, kasty plodu a dospělců, volbu budoucích vajíček, stav ložisek, náklady nosičů a zásoby jílu. Každá kolonie vlastní svou geometrii; načtení jiné kolonie nesmí přesunout její místnosti ani přepsat cesty ostatních instancí. Automatické načtení, uložení každých 10 skutečných sekund a při uspání. Web používá také synchronní lokální checkpoint pro rychlé zavření stránky.

Uložení obsahuje také celočíselnou měnu, zaplacené ceny plánů, skutečné zásoby a odpočty jednotlivých povrchových zdrojů, vybraný zdroj každé cesty a rozpracovaný vstup farmy. Formát 15 přidává Minery a povolení výkopu kamene u komor i spojení. Spojení s Queen room mají vlastní rozsah pracovních ID; stávající ID místností a spojů se nemění. Formát 16 přidává trvalé pokroky questů, pořadí vyzvednutých odměn a počet skutečně vypěstovaných hub. Nová uložení připouštějí celkem nejvýše 150 dospělců a plodu; starší verze dál respektují svůj historický rozsah. Formát 17 ukládá také stav společného transportu, jeho přesnou trasu a doprovod, počet dopravených těl a vyzvednutí Forest bounty. Starší samostatní nosiči dokončí již rozehraný náklad; nové výpravy pro kořist už používají společný transport. Neplatné stavy se odmítnou před změnou živé kolonie.

Formát 18 navíc ukládá `priority` u každého povrchového zdroje: 0 = Rest, 1 = Normal, 2 = Priority. Načtení odmítá chybějící či neplatnou volbu ve formátu 18 před změnou živé kolonie. Migrace starších verzí ji doplní hodnotou 1.

Při návratu lze započítat nejvýše 300 skutečných sekund při základní rychlosti 1×, tedy nejvýše 75 simulačních sekund. Uložená pauza zastaví i tento postup. Během nepřítomnosti jsou smrtící události vypnuté a po návratu se nepřičítá smrtící dluh. Časová značka se spotřebuje jednou; opakované Load nepřičte tutéž absenci znovu. Přehled nepřítomnosti běh dočasně pozastaví během čtení.

## Vykreslení a grafický výpadek v Safari

Rozhraní používá přírodní papírové panely, dřevěné okraje a listové prvky z původních procedurálních textur. Projekt má logické rozložení 480 × 900, režim `canvas_items` a zapnuté HiDPI. Texty a ovládací prvky se vykreslují při rozlišení okna; pixelový svět a náhledy mravenců používají filtr Nearest. Celé rozhraní se tedy nejprve neskládá do malé bitmapy režimu viewport. Čitelnost a skutečné chování na fyzickém iPhonu zůstávají předmětem ověření.

Koruny a keře používají sdílené pixelové textury s limitem 256 záznamů a 8 MB; kreslené stupňované okraje komor mají vlastní cache omezenou na 192 záznamů a nemění fyzické obrysy. Stálé prostředí se jednou připraví do pěti sdílených textur v rozlišení světa (celkem 12,2 MB RGBA). Během přípravy zůstává původní pozadí viditelné a dočasný vykreslovací úkol se po dokončení uvolní; jeho životnost nezávisí na herní scéně. Headless režim bez obrazového výstupu zachovává vektorové příkazy. Vzdálené komory a úseky chodeb mimo výhled se vynechávají při vykreslování, jejich simulace pokračuje. Geometrie tunelů má omezenou cache bez hromadného zahazování všech uložených cest. Počet snímků je omezen na 60. Tato opatření sama o sobě nepotvrzují odstranění konkrétního grafického výpadku na uživatelově telefonu.

Pixel Engine značka a SpriteCook kopání jsou lokální PNG součástí projektu; při hraní se nevolají API poskytovatelů a nejsou potřeba jejich klíče ani přihlášení. Katalog `assets/generated/provider_actions.json` definuje `worker_dig`; Godot vytváří sdílené `AtlasTexture` snímky a `SpriteFrames` jednou. Webový export v `export_presets.cfg` výslovně zahrnuje tento JSON pomocí `include_filter`, protože samotné `all_resources` obyčejné JSON soubory nezahrnuje. Úplné cesty, hashe a offline příprava jsou v [PROVIDER_ASSETS.md](PROVIDER_ASSETS.md).

Pokud Safari oznámí ztrátu WebGL kontextu, web nejprve zavolá synchronní checkpoint a pozastaví další simulaci se zachováním původní volby pauzy. Potom zobrazí anglické rozhraní Resume game nad herním plátnem; tlačítko znovu načte stránku a obnoví poslední platné uložení. Obnova není tiché automatické načtení. Podporované prohlížeče navíc drží obrazovku aktivní během viditelného hraní a uvolní ji při pauze či opuštění stránky.

Chování obsluhy výpadku, pořadí checkpointu, jediná obnova a souběhy Wake Lock jsou ověřené Node testem s řízenými náhradami API; skutečný grafický výpadek Safari na fyzickém iPhonu v tomto prostředí reprodukovaný nebyl.

## Ověření a další práce

V0.14: prošlo 64/64 herních sad, tři Node kontroly a test atomického zápisu s vyvolaným neúplným zápisem. Nové testy pokrývají doporučení dalšího kroku, preference textu a sledování mravence včetně oddělení dotyku Stop od mapy a dlouhých popisů činnosti. Poslední zkrácení textů má samostatnou kontrolu skutečných rozměrů písma a rozhraní. Aktuální prohlížečové ověření a jeho omezení: [PLAYER_GUIDANCE.md](PLAYER_GUIDANCE.md).

Ve v0.12 prošlo 57/57 herních testovacích sad a Node kontrola lifecycle a obnovy grafiky. Nativní vizuální ověření zahrnulo skutečnou Pixel Engine značku, SpriteCook kopání, volby Rest / Normal / Priority a HiDPI rozhraní. Sady pro zdroje pokrývají přednost nevyhrazených zásob, pokračování rozběhnuté dopravy, obnovu Rest, bezpečnost, formát 18 a migraci; sada pro podklady ověřuje sdílené snímky, ukotvení a spuštění kopání až po příchodu. Výsledky starších etap jsou uvedené níže jako historické ověření.

`python3 tools/run_tests.py` pokrývá simulaci, ukládání a migrace, fáze práce, pohyb, plánování, přežití, bezpečný postup mimo aplikaci a rozhraní. Dosavadní kontroly se zaměřují také na přesné volné souřadnice, bezpečnou celou šířku tras kolem překážek, zachování původních kolonií, oddělení jejich geometrie, hustou mapu, obousměrný posun a úplný přehled. Další kontroly pokrývají kasty, rezervace Manual / Auto, dopravu konečných ložisek, spotřebu jílu, růst povrchového mraveniště, širší prostředí a vykreslení rozhraní. Nové kontroly ověřují skutečné posouvání návrhu prstem, oddělený posun mapy a přiblížení, potvrzení s aktuální peněženkou, dosažitelnost šesté karty Minera, jeho vývoj do dospělce, pomalé kopání kamene po příchodu, zastavení bez Minera, zachování vysekané podlahy po načtení a skutečné zkratky s Queen room včetně pohybu a bezpečné validace uložení. Další kontroly ověřují ceny a vratky plánů, výrobu hub po skutečném příchodu zahradníka, rezervovaný vstup, více současných cílů sběru, odečtení nákladu z konkrétního zdroje, obnovu bez skrytého přičítání a nápovědu přes skutečné dotyky. Node test ověřuje webovou obnovu grafiky; kontrola audia používá ovladač Dummy a nenahrazuje poslech v Safari. Historický výsledek v0.11: prošlo všech 54 herních testovacích sad, Node test obnovy grafiky a validátor hudební smyčky. Nové kontroly pokrývají posouvání obsahu i barů včetně skrytého posuvníku, potlačení nechtěné volby po tažení, přímé akce questů, minimální skutečně přítomný doprovod, plynulý odtah celého těla, přesných 18 surovin po doručení, okamžité uložení po ztrátě nosičů, dva úlovky bez duplikace, chráněnou trasu a odměnu Forest bounty jednou. Nativní scénář skutečně porazil pavouka, počkal na zpracovnu a dokončil odtah za asistence tří mravenců. Další kontroly pokrývají trvalé questy a jednorázové odměny, bezpečnou migraci, skutečný růst bydlení do 150, konečný součet dospělců a plodu, šest kast při 150, proporce kořenů a stromů i přesné mizení a obnovu sklízených rostlin. Dvě další simulace 1000 sekund při 150 mravencích (s nebezpečími a v bezpečném režimu) nepřidávaly potravu během běhu; s pěti Living chambers a čtyřmi sklady neztratily mravence a měly rostoucí zásoby. Nativní snímky ověřily questy, koruny a keře před i po vyčerpání, housing 150 a HiDPI rozhraní. Dřívější nativní ověření zahrnuje vysvětlivky před stavbou, nepotvrzený plán přes kámen, pracujícího Minera, jeho šestou kartu a zvýrazněný výběr Queen room, náhled měny, nápovědy, farmy a skutečně vyčerpaných povrchových zdrojů, skutečné dotyky při 393 × 852, rozhraní při dvojnásobném rozlišení a smíšenou kolonii 50 dospělců všech pěti kast při 1× i 16×. Těžební doprava i příchod k dlouhému výkopu byly ověřeny na volně umístěných komorách na obou stranách mapy. Rastrová vrstva prošla kontrolou paměťového limitu, sdílení mezi scénami, ukončení přípravy po zavření původní scény a porovnáním skutečných pixelů. Vynechávání vzdálených komor zachovalo přesně stejné pixely ve čtyřech pohledech. Měření na softwarovém llvmpipe ukázalo nižší čas vykreslení; nejde o snímkovou frekvenci na iPhonu.

Posouzení samostatné aplikace, TestFlight a rozdíl proti spuštění z plochy shrnuje [MOBILE_APP.md](MOBILE_APP.md).

Na fyzickém iPhonu zbývá ověřit čitelnost a ostrost rozhraní, Safari při uspání a rychlém zavření, přehrávání a přerušení hudby, výkon při 50, 100 a 150 dospělcích, spotřebu a dlouhodobé hráčské vyvážení. Nativní distribuce, další mapy, volné kreslení tunelů, další predátoři a cizí kolonie jsou další etapy.
