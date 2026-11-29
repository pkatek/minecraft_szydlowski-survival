# Skrzynki z rzadkościami, sprzedaż broni i paczka tekstur — projekt

## Cel

Gracze mają kupować za dolary z gry skrzynki z mocnymi przedmiotami
(broń biała, narzędzia, zbroja) z losowymi enchantami w pięciu
rzadkościach — coś do zbierania i chwalenia się, wzorowane na serwerach typu
„anarchia” (bez kopiowania ich przedmiotów). Do tego broń z QualityArmory ma
się dać odsprzedać za połowę ceny, a rzadkość ma być widoczna na przedmiocie
(iskry w kolorze rzadkości).

## Cele, nie-cele, anty-cele

- Cel: menu `/crates` (alias `/skrzynki`; komendy po angielsku — decyzja użytkownika) z dwoma rodzajami skrzynek:
  - **Niespodzianka** (tęczowy „?”) — rzadkość losowana przy otwarciu.
  - **Skrzynka konkretnej rzadkości** — droższa, gwarantuje rzadkość.
- Cel: `/sell` z broną/amunicją QualityArmory w ręce wypłaca 50% aktualnej
  ceny sklepowej; dla innych przedmiotów `/sell` działa jak dotąd (EconomyShop).
- Cel: paczka tekstur z iskrami w kolorze rzadkości, połączona z paczką broni
  QualityArmory.
- Nie-cel: animacja kręcenia skrzynki jak w pluginach do skrzynek.
- Nie-cel (na później): kolorowy wygląd zbroi założonej na postać.
- Nie-cel: zmiana koloru samej poświaty enchantu (wymaga shaderów, które
  psują się z Sodium/Iris/OptiFine).
- Anty-cel: sposób na drukowanie pieniędzy (np. sprzedaż wylosowanego
  Mitycznego za połowę ceny Mitycznej skrzynki, Szczęście XVIII na kilofie
  i diamenty na `/sell`).
- Anty-cel: zepsucie broni QualityArmory (zła paczka tekstur, kolizje modeli)
  albo istniejących reguł PvP (pełna zbroja, `/pvp`).

## Ograniczenia

- Paper 26.1.2, Skript 2.17.1, EconomyShop 1.1.6 (`/sell` = szybka sprzedaż
  z ręki, alias `/quicksell`; także `/shop sell hand`), QualityArmory 2.2.1.
- Skrypty `.sk` z `scripts/` trafiają do `/data/plugins/Skript/scripts`
  (Dockerfile). Konfiguracja pluginów leży w trwałym `/data`; zmiany przed
  startem robi `scripts/pre-start.sh` (PRE_START_SCRIPT).
- QualityArmory rozpoznaje swoje przedmioty po materiale + custom model data
  (`id` w yml) + `variant`. Ceny są w `plugins/QualityArmory/{newGuns,ammo,misc,armor,attachments}/*.yml`
  (`price`). Amunicja: `price` kupuje paczkę `craftingReturnAmount` sztuk.
- QualityArmory wysyła paczkę przez `setResourcePack`, co kasuje inne paczki
  serwera. Dla 1.21.4+ używa
  `https://github.com/ZombieStriker/QualityArmory-Resourcepack/releases/download/latest/QualityArmory-21.zip`
  (pack_format 46, definicje `assets/minecraft/items/` dla: crossbow,
  crossbow_arrow, phantom_membrane, quartz, rabbit_hide). Własny URL ustawia
  się w `plugins/QualityArmory/config.yml`: `DefaultResourcepackOverride: true`
  i `DefaultResourcepack: <url>`.
- Repozytorium paczki QualityArmory nie ma licencji; przerabiamy ją
  i udostępniamy dalej (ryzyko zaakceptowane przez nas jako niewielkie —
  paczka jest przeznaczona do wysyłania graczom).

## Rozważone podejścia

1. **Skript** (wybrane przez użytkownika) — menu, skrzynki, losowanie
   i przechwycenie `/sell` w tym samym pluginie co PvP i teleporty, bez
   nowych zależności. Minus: brak efektownej animacji.
2. Gotowy plugin do skrzynek (np. ExcellentCrates) — animacje, ale nagrody to
   stałe przedmioty; losowanie enchantów z bonusem i tak trzeba by dopisać,
   plus ryzyko zgodności z 26.1.
3. Własny plugin Java — pełna kontrola, ale osobny build i utrzymanie;
   za dużo jak na tę funkcję.

Paczka tekstur jest taka sama przy każdym podejściu.

## Decyzje

### Użytkownika

- Pięć rzadkości z bonusem do poziomów enchantów i kolorem:

  | Rzadkość    | Kolor          | Bonus poziomów |
  |-------------|----------------|----------------|
  | Podstawowe  | zwykła poświata| +0             |
  | Rzadkie     | niebieski      | +2             |
  | Epickie     | fioletowy      | +5             |
  | Legendarne  | żółty          | +10            |
  | Mityczne    | czerwony       | +15            |

- Oba rodzaje skrzynek: niespodzianka (tęczowy „?”, losowa rzadkość)
  i skrzynki konkretnej rzadkości — droższe od niespodzianki.
- **Ceny skrzynek** (jedno miejsce w skrypcie, łatwo zmienić):
  niespodzianka 40 000$; Podstawowa 10 000$, Rzadka 30 000$,
  Epicka 75 000$, Legendarna 100 000$, Mityczna 200 000$.
  Przy szansach poniżej niespodzianka jest średnio warta ok. 27 000$ —
  płaci się za emocje losowania, nie za opłacalność.
- Kolor rzadkości pokazują iskry w paczce tekstur („zobaczymy, jak zadziała”).
- `/sell` (istniejący mechanizm) ma sprzedawać broń QualityArmory za połowę
  ceny.
- Ceny `/qa shop`: broń 4× cena domyślna, amunicja 30× — **już zrobione**
  (`scripts/configure-qualityarmory-prices.sh`, zmienne
  `QA_GUN_PRICE_MULTIPLIER=4`, `QA_AMMO_PRICE_MULTIPLIER=30`).
- Podejście: Skript. Pozostałe propozycje poniżej zaakceptowane („reszta jest
  okej”).

### Moje (zaakceptowane, do korekty)

- **Rodzaj przedmiotu wybiera się przy zakupie**; losuje się rzadkość
  (niespodzianka) i enchanty. Rodzaje: miecz, siekiera, kilof, łopata, łuk,
  kusza, trójząb, hełm, napierśnik, spodnie, buty.
- **Materiał:** diamentowy; Legendarne i Mityczne — netherytowy (łuk, kusza,
  trójząb bez zmiany materiału).
- **Komenda:** `/crates`, alias `/skrzynki` (decyzja użytkownika: komendy po angielsku; napisy po polsku).
- **Skrzynka to przedmiot** (można ją oddać/sprzedać innemu graczowi);
  otwiera się prawym kliknięciem. Wynik: tytuł na ekranie, dźwięk;
  Legendarne i Mityczne — fajerwerk i ogłoszenie na czacie.
- **Losowanie enchantów:** 2–4 zaklęcia z puli pasującej do przedmiotu,
  poziom bazowy losowy od 1 do normalnego maksimum, potem + bonus rzadkości.
  Zaklęcia wykluczające się nie występują razem (Ostrość/Pogrom
  nieumarłych/Zmora stawonogów, rodzaje Ochrony, Szczęście/Jedwabny dotyk,
  Nieskończoność/Naprawa, Lojalność/Pływ vs Porywistość itd.).
  Zaklęcia z maksimum I (Naprawa, Jedwabny dotyk, Nieskończoność, Płomień,
  Wielostrzał, Przewodnictwo/Channeling, Podwodna praca/Aqua Affinity)
  zostają na I.
  Klątwy nie występują.
- Bez bonusu za rzadkość (moja decyzja, do korekty): Porywistość (Riptide)
  zostaje ≤ III, bo wyższe poziomy wyrzucają gracza na setki bloków;
  Mroźny chód (Frost Walker) ≤ II, bo promień zamrażania rośnie z poziomem
  i zamraża całe jeziora.
- **Limit ekonomiczny:** Szczęście (Fortune), Grabież (Looting) i Szczęście
  morza mają najwyżej V niezależnie od rzadkości.
- **Limit PvP (decyzja użytkownika):** Ciernie (Thorns) najwyżej X — powyżej X
  odbijają (poziom − 10) obrażeń przy prawie każdym ciosie.
- **Szanse w niespodziance:** Podstawowe 60%, Rzadkie 25%, Epickie 10%,
  Legendarne 4%, Mityczne 1%.
- **Przedmiotów ze skrzynek nie da się sprzedać** przez `/sell`
  i inne sprzedaże EconomyShop (komunikat zamiast sprzedaży). Handel między
  graczami działa normalnie.
- **Wygląd bez paczki:** nazwa w kolorze rzadkości (np. „&cMityczny miecz”),
  pierwsza linia opisu „✦ Mityczne”. Niespodzianka: nazwa z literami w
  kolorach tęczy i „?”.
- **Sprzedaż QualityArmory:** 50% aktualnej ceny (`price` po mnożnikach) dla
  wszystkich przedmiotów ze sklepu QA (broń, amunicja, granaty, apteczki,
  pancerze, dodatki). Amunicja: za sztukę = `price / craftingReturnAmount / 2`
  × liczba sztuk w ręce. Przedmiot z ceną ≤ 0 lub `allowInShop: false` — bez
  sprzedaży QA.

## Etapy

1. `/sell` dla QualityArmory.
2. Skrzynki i rzadkości (działają bez paczki).
3. Paczka tekstur z iskrami, połączona z paczką QualityArmory, hostowana jako
   plik w Releases osobnego publicznego repozytorium
   `pkatek/szydlowski-survival-resourcepack` (repo z konfiguracją serwera
   zostaje prywatne). Osobny plan po etapie 2.

## Do decyzji wykonawcy

- Rozpoznanie przedmiotu QA w Skript: rekomendowane po materiale + custom
  model data (tak jak robi to QA), z tabelą cen generowaną przy starcie przez
  `pre-start.sh` z plików yml QA do pliku `.sk` w
  `/data/plugins/Skript/scripts` (Skript nie czyta yml bez dodatków).
  Uwaga na kolejność: generowanie musi nastąpić po mnożnikach cen.
- Znacznik przedmiotu ze skrzynki (rzadkość, rodzaj): lore i/lub custom model
  data; gracz nie może podrobić go kowadłem (kowadło nie nadaje kolorów ani
  lore).
- Custom model data przedmiotów ze skrzynek: zakres niekolidujący z QA na tych
  samych materiałach (QA używa m.in. `crossbow` — kusza ze skrzynki musi
  dostać wpisy w scalonym `items/crossbow.json`).
- Czy EconomyShop w menu sprzedaży (GUI, sklepy w skrzyniach) przyjmuje
  przedmioty z enchantami/nazwą — sprawdzić; jeśli tak, zablokować tam
  przedmioty ze skrzynek (zdarzenie kliknięcia w ekwipunku).
- Format paczki dla 26.1 (`pack.mcmeta` z zakresem formatów), tekstura iskier
  (własna, animowana `.mcmeta`), definicje `items/*.json`
  z `range_dispatch` po custom model data i nakładką na model vanilla.
- Testy w stylu istniejących `tests/*.sh` (statyczne) + lista testów ręcznych
  na serwerze testowym.
