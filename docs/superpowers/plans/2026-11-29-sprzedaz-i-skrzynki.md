# Sprzedaż broni QA i skrzynki z rzadkościami — plan wdrożenia

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `/sell` odkupuje przedmioty QualityArmory za 50% ceny, a `/crates` (alias `/skrzynki`) sprzedaje skrzynki z przedmiotami z losowymi enchantami w pięciu rzadkościach.

**Architecture:** Skrypt przed startem (`pre-start.sh`) generuje z plików yml QualityArmory funkcję Skript `qaSellUnitPrice`. Statyczny `sprzedaz.sk` przechwytuje komendy sprzedaży EconomyShop i obsługuje przedmioty QA oraz blokuje przedmioty ze skrzynek. Skrzynki to dwa pliki Skript: losowanie (czyste funkcje) i menu/zakup/otwieranie. Paczka tekstur (etap 3 projektu) ma osobny plan; tutaj tylko nadajemy custom model data, których użyje.

**Tech Stack:** POSIX sh + awk, Skript 2.17.1, Paper 26.1.2, EconomyShop 1.1.6, QualityArmory 2.2.1, EssentialsX/Vault (saldo w Skript: `balance of player`).

**Spec:** `docs/superpowers/specs/2026-11-29-skrzynki-rzadkosci-design.md`

## Global Constraints

- Teksty dla graczy, komentarze i dokumentacja po polsku; kody kolorów `&`. Nazwy komend po angielsku (decyzja użytkownika): `/crates` z aliasem `/skrzynki`.
- Znacznik przedmiotów ze skrzynek (skrzynek i nagród): ostatnia linia lore `&8szydlowski:skrzynki`; sprawdzać po tekście bez kolorów `szydlowski:skrzynki`.
- Custom model data: nagroda = `7700000 + rarity` (7700001–7700005); skrzynka = `7701000 + kind*10 + rarity`, gdzie `rarity = 0` to niespodzianka.
- Rzadkości (`rarity` 1–5): 1 Podstawowe `&f` +0, 2 Rzadkie `&9` +2, 3 Epickie `&5` +5, 4 Legendarne `&e` +10, 5 Mityczne `&c` +15.
- Szanse niespodzianki: 60 / 25 / 10 / 4 / 1 %.
- Ceny: niespodzianka 40000, Podstawowa 10000, Rzadka 30000, Epicka 75000, Legendarna 100000, Mityczna 200000 — w bloku `options:` na górze `scripts/skrzynki.sk`.
- Rodzaje (`kind` 1–11): 1 miecz, 2 siekiera, 3 kilof, 4 łopata, 5 łuk, 6 kusza, 7 trójząb, 8 hełm, 9 napierśnik, 10 spodnie, 11 buty. Materiał diamentowy, dla `rarity >= 4` netherytowy; łuk, kusza, trójząb bez zmiany.
- Limity poziomów (po bonusie): fortune 5, looting 5, thorns 10, riptide 3, frost walker 2. Zaklęcia z maksimum I zostają na I.
- Sprzedaż QA: cena za sztukę = `price / max(craftingReturnAmount, 1) / 2`; wypłata zaokrąglona w dół do 0.01.
- Nie zmieniamy `scripts/full-armor-pvp.sk`.

## Review Focus

1. Broń QA w trybie celowania/przeładowania ma inny custom model data niż w tabeli — `/sell` nie może jej sprzedać jako zwykłej kuszy przez EconomyShop (Task 2: przedmiot z custom model data spoza tabeli jest blokowany).
2. Pełny ekwipunek przy otwieraniu skrzynki — skrzynka nie znika, nagroda nie przepada (Task 4).
3. Za mało pieniędzy lub brak miejsca przy zakupie — brak pobrania i brak skrzynki (Task 4).
4. `/sell 0`, `/sell -5`, `/sell abc`, `/sell 999` przy 30 sztukach — bez ujemnych wypłat, sprzedaż najwyżej tego, co w ręce (Task 2).
5. Pierwszy start bez plików QA — wygenerowany plik i tak definiuje `qaSellUnitPrice` (zwraca -1), więc `sprzedaz.sk` się ładuje (Task 1).

---

### Task 1: Generator tabeli cen odsprzedaży QA

**Files:**
- Create: `scripts/generate-qualityarmory-sell-table.sh`
- Modify: `scripts/pre-start.sh` (trzecie wywołanie, po cenach), `Dockerfile` (dodać plik do `COPY --chmod=755 ... /opt/minecraft/`)
- Test: `tests/test-qualityarmory-sell-table.sh`

**Interfaces:**
- Consumes: pliki `${SERVER_DIR:-/data}/plugins/QualityArmory/{newGuns,ammo,misc,armor,attachments}/*.yml` z cenami już przemnożonymi przez `configure-qualityarmory-prices.sh`.
- Produces: `${SERVER_DIR:-/data}/plugins/Skript/scripts/qualityarmory-sell-prices.sk` z `function qaSellUnitPrice(i: item) :: number` — cena za sztukę albo `-1`. Nazwa pliku sortuje się przed `sprzedaz.sk`, więc funkcja ładuje się pierwsza.

- [ ] **Step 1: Napisz test** `tests/test-qualityarmory-sell-table.sh` (styl jak `tests/test-qualityarmory-prices.sh`: `mktemp -d`, `SERVER_DIR`, `fail()`). Fixture'y (klucze top-level):
  - `newGuns/default_ak47.yml`: `material: CROSSBOW`, `id: 4`, `variant: 0`, `price: 20000`
  - `ammo/default_9mm.yml`: `material: PHANTOM_MEMBRANE`, `id: 1`, `price: 60`, `craftingReturnAmount: 50`
  - `newGuns/hidden.yml`: `material: CROSSBOW`, `id: 90`, `price: 500`, `allowInShop: false`
  - `newGuns/variant.yml`: `material: CROSSBOW`, `id: 91`, `variant: 1`, `price: 500`
  - `misc/free.yml`: `material: QUARTZ`, `id: 92`, `price: 0`
  - `ammo/bad.yml`: `material: PHANTOM_MEMBRANE`, `id: 93`, `price: 10`, `invalid: true`
  Asercje na wygenerowanym pliku:
  - zawiera `function qaSellUnitPrice(i: item) :: number:` i jako ostatnią linię kodu `    return -1`;
  - zawiera kolejno `    if {_cmd} is 4:`, `        if {_i} is crossbow:`, `            return 10000`;
  - zawiera kolejno `    if {_cmd} is 1:`, `        if {_i} is phantom membrane:`, `            return 0.6`;
  - nie zawiera `is 90:`, `is 91:`, `is 92:`, `is 93:`;
  - drugie uruchomienie daje identyczny plik (`cmp`);
  - bez katalogu `QualityArmory` skrypt kończy się kodem 0 i plik zawiera funkcję z samym `return -1`;
  - w `scripts/pre-start.sh` linia `configure-qualityarmory-prices.sh` jest przed `generate-qualityarmory-sell-table.sh`;
  - `Dockerfile` kopiuje `scripts/generate-qualityarmory-sell-table.sh`.
  Na końcu `printf 'qualityarmory sell table: OK\n'`.

- [ ] **Step 2: Uruchom — ma nie przejść**

Run: `sh tests/test-qualityarmory-sell-table.sh`
Expected: FAIL (brak skryptu)

- [ ] **Step 3: Napisz `scripts/generate-qualityarmory-sell-table.sh`** (`#!/bin/sh`, `set -eu`). Pliki w kolejności alfabetycznej w obrębie folderów w kolejności z Interfaces; pomija: brak `material`/`id`/`price`, `price <= 0`, `allowInShop: false`, `invalid: true`, `variant` różne od 0. Duplikat `material`+`id`: wygrywa pierwszy, wpis do logu `[qa-sell]`. Alias Skript = `material` małymi literami z `_` → spacja. Liczba: `%.2f`, potem obcięte końcowe zera i kropka (`10000`, `0.6`). Plik zaczyna się komentarzem `# Wygenerowane przez generate-qualityarmory-sell-table.sh — nie edytuj.`, potem nagłówek funkcji, `    set {_cmd} to custom model data of {_i}`, wpisy (format z testu), `    return -1`. Zapis atomowy (plik tymczasowy + `mv`), `mkdir -p` katalogu skryptów. Na końcu log `[qa-sell] N przedmiotów w tabeli: <ścieżka>`.

- [ ] **Step 4: Podłącz** w `scripts/pre-start.sh` (`sh "$script_dir/generate-qualityarmory-sell-table.sh"` jako ostatnie) i w `Dockerfile`.

- [ ] **Step 5: Uruchom wszystkie testy**

Run: `for t in tests/test-qualityarmory-*.sh tests/test-pvp-toggle.sh; do sh "$t" || exit 1; done`
Expected: każdy kończy się `OK`

- [ ] **Step 6: Commit**

```bash
git add scripts/generate-qualityarmory-sell-table.sh scripts/pre-start.sh Dockerfile tests/test-qualityarmory-sell-table.sh
git commit -m "Generate QualityArmory sell-back price table at startup"
```

### Task 2: `/sell` dla QualityArmory i blokada przedmiotów ze skrzynek

**Files:**
- Create: `scripts/sprzedaz.sk`
- Modify: `README.md` (sekcja „Broń (QualityArmory)”: odsprzedaż)
- Test: `tests/test-sprzedaz.sh`

**Interfaces:**
- Consumes: `qaSellUnitPrice(i: item) :: number` (Task 1); znacznik z Global Constraints.
- Produces: nic dla innych tasków (Task 4 polega tylko na znaczniku).

- [ ] **Step 1: Napisz test statyczny** `tests/test-sprzedaz.sh`: `scripts/sprzedaz.sk` zawiera `on command:`, `qaSellUnitPrice(`, `szydlowski:skrzynki`, `cancel event`, `balance`, oraz każdą z nazw komend `"sell"`, `"quicksell"`, `"shop"`, `"es"`, `"economyshop"`. `printf 'sprzedaz: OK\n'`.

- [ ] **Step 2: Uruchom — ma nie przejść** (`sh tests/test-sprzedaz.sh` → FAIL, brak pliku)

- [ ] **Step 3: Napisz `scripts/sprzedaz.sk`**, jedno `on command:`, tylko dla graczy. Komenda (małe litery, bez prefiksu `economyshop:`) to `sell` lub `quicksell`, albo `shop`/`es`/`economyshop` z pierwszym argumentem `sell`; inaczej `stop`. Ilość: pierwszy argument liczbowy po `sell` (dla `/shop sell hand [n]` — argument po `hand`). Kolejność reguł dla przedmiotu w ręce:
  1. lore bez kolorów zawiera `szydlowski:skrzynki` → `cancel event`, `&cPrzedmiotów ze skrzynek nie można sprzedać. Możesz je oddać lub wymienić z innym graczem.`
  2. `qaSellUnitPrice(tool) >= 0` → `cancel event`; ilość = całość w ręce, albo podana liczba obcięta do zakresu 1..ilość w ręce; liczba ≤ 0 lub nie-liczba → `&cUżycie: &e/sell [ilość]`; zmniejsz stos w ręce, dodaj do salda `floor(unit * n * 100) / 100`, `&aSprzedano &e%n%x %name of tool% &aza &e%kwota%$ &a(połowa ceny ze sklepu broni).`
  3. przedmiot ma custom model data różne od 0 → `cancel event`, `&cTego przedmiotu nie można teraz sprzedać.`
  4. inaczej nie ruszaj zdarzenia (EconomyShop sprzedaje jak dotąd).
  `/shop sell` bez `hand` otwiera menu EconomyShop — nie przechwytuj (sprawdzane ręcznie w Task 5).

- [ ] **Step 4: Dopisz do README** w sekcji QualityArmory punkt: `/sell` z bronią, amunicją lub innym przedmiotem z `/qa shop` w ręce sprzedaje go za połowę aktualnej ceny ze sklepu (amunicja za sztukę); tabelę cen tworzy przy starcie `scripts/generate-qualityarmory-sell-table.sh`.

- [ ] **Step 5: Uruchom testy** (`sh tests/test-sprzedaz.sh` → `sprzedaz: OK`)

- [ ] **Step 6: Commit** — `git add scripts/sprzedaz.sk tests/test-sprzedaz.sh README.md && git commit -m "Sell QualityArmory items for half price via /sell"`

### Task 3: Losowanie nagród

**Files:**
- Create: `scripts/skrzynki-losowanie.sk`
- Test: `tests/test-skrzynki.sh` (część statyczna dla tego pliku)

**Interfaces:**
- Produces (używane w Task 4):
  - `function crateRollRarity() :: number` — 1–5 wg szans z Global Constraints.
  - `function crateRarityName(r: number) :: text` — np. `Mityczne`; `crateRarityColor(r: number) :: text` — np. `&c`.
  - `function crateKindName(k: number) :: text` — np. `Miecz`, `Łopata`, `Trójząb`, `Hełm`, `Napierśnik`, `Spodnie`, `Buty`, `Siekiera`, `Kilof`, `Łuk`, `Kusza`.
  - `function crateBuildReward(k: number, r: number) :: item` — gotowy przedmiot z enchantami, nazwą `<kolor><Nazwa> &7[<kolor><Rzadkość>&7]`, lore `<kolor>✦ <Rzadkość>` i `&8szydlowski:skrzynki`, custom model data `7700000 + r`.
- Nazwa pliku sortuje się przed `skrzynki.sk` (funkcje ładują się pierwsze).

- [ ] **Step 1: Napisz test** `tests/test-skrzynki.sh` (rozszerzany w Task 4). Dla `scripts/skrzynki-losowanie.sk` asercje `grep -qF` na: pięć sygnatur z Interfaces; nazwy rzadkości i kolory z Global Constraints; `7700000`; `szydlowski:skrzynki`; każdy limit jako para nazwa→wartość (`"fortune"` i `5`, `"looting"` i `5`, `"thorns"` i `10`, `"riptide"` i `3`, `"frost walker"` i `2` — w jednej linii); każda nazwa zaklęcia z tabeli w Step 3. `printf 'skrzynki: OK\n'`.

- [ ] **Step 2: Uruchom — ma nie przejść**

- [ ] **Step 3: Napisz `scripts/skrzynki-losowanie.sk`**. Pule (nazwa Skript : maksimum vanilla; `[X]` = grupa wykluczeń, z grupy trafia najwyżej jedno):
  - miecz: sharpness 5 [A], smite 5 [A], bane of arthropods 5 [A], knockback 2, fire aspect 2, looting 3, sweeping edge 3, unbreaking 3, mending 1
  - siekiera: sharpness 5 [A], smite 5 [A], bane of arthropods 5 [A], efficiency 5, fortune 3 [F], silk touch 1 [F], unbreaking 3, mending 1
  - kilof, łopata: efficiency 5, fortune 3 [F], silk touch 1 [F], unbreaking 3, mending 1
  - łuk: power 5, punch 2, flame 1, infinity 1 [I], mending 1 [I], unbreaking 3
  - kusza: quick charge 3, piercing 4 [M], multishot 1 [M], unbreaking 3, mending 1
  - trójząb: impaling 5, loyalty 3 [R], channeling 1 [R], riptide 3 [R2], unbreaking 3, mending 1 — riptide wyklucza loyalty i channeling (grupy R i R2 wzajemnie się wykluczają; loyalty z channeling mogą być razem)
  - hełm: protection 4 [P], fire protection 4 [P], blast protection 4 [P], projectile protection 4 [P], respiration 3, aqua affinity 1, thorns 3, unbreaking 3, mending 1
  - napierśnik: grupa [P], thorns 3, unbreaking 3, mending 1
  - spodnie: grupa [P], swift sneak 3, thorns 3, unbreaking 3, mending 1
  - buty: grupa [P], feather falling 4, depth strider 3 [D], frost walker 2 [D], soul speed 3, thorns 3, unbreaking 3, mending 1

  Algorytm `crateBuildReward`:
  ```
  liczba = losowa całkowita 2..4
  kandydaci = pula rodzaju
  powtarzaj liczba razy, dopóki są kandydaci:
      e = losowy kandydat; usuń e i wszystkich z grup wykluczonych przez e
      poziom = losowa całkowita 1..max(e)
      jeśli max(e) > 1: poziom += bonus(r)
      poziom = min(poziom, limit(e)) jeśli e ma limit
      nadaj "<e> <poziom>" sparsowane jako enchantment type (bez limitu vanilla)
  ```
  Materiał wg Global Constraints (np. `diamond_sword` / `netherite_sword`).

- [ ] **Step 4: Uruchom testy** (`sh tests/test-skrzynki.sh` → `skrzynki: OK`)

- [ ] **Step 5: Commit** — `git add scripts/skrzynki-losowanie.sk tests/test-skrzynki.sh && git commit -m "Add crate reward rolling with rarity enchant bonuses"`

### Task 4: Menu `/crates`, zakup i otwieranie

**Files:**
- Create: `scripts/skrzynki.sk`
- Modify: `config/scoreboards.yml` (linia `&7Skrzynki: &f/crates` nad `PvP`, przenumerować w górę), `README.md` (nowa sekcja „Skrzynki”), `tests/test-skrzynki.sh`

**Interfaces:**
- Consumes: funkcje z Task 3.
- Produces: przedmiot skrzynki: `chest`, custom model data `7701000 + k*10 + r`, ostatnia linia lore `&8szydlowski:skrzynki`.

- [ ] **Step 1: Rozszerz test** o `scripts/skrzynki.sk`: `command /crates`; `aliases: skrzynki`; `options:` z sześcioma cenami z Global Constraints (`40000`, `10000`, `30000`, `75000`, `100000`, `200000`); `7701000`; `crateBuildReward(`; `crateRollRarity(`; `on place`; `cancel event`; `balance`; `config/scoreboards.yml` zawiera `/crates`.

- [ ] **Step 2: Uruchom — ma nie przejść**

- [ ] **Step 3: Napisz `scripts/skrzynki.sk`**:
  - `command /crates` z `aliases: skrzynki` otwiera menu 1 (chest, 1 rząd, tytuł `&8Skrzynki`): niespodzianka + 5 rzadkości; każda pozycja z ceną, a niespodzianka z szansami w lore. Klik → menu 2 (2 rzędy, tytuł `&8Wybierz przedmiot`) z 11 rodzajami. Klik w menu 2 → zakup. Które menu jest otwarte — metadane gracza `szydlowski.skrzynki.menu` (`"1"` lub `"2:<r>"`), kasowane przy zamknięciu; każdy klik w naszym menu `cancel event`.
  - Zakup: najpierw miejsce w ekwipunku, potem `balance >= cena`; dopiero wtedy `remove cena from player's balance` i daj skrzynkę. Komunikaty: `&cZa mało pieniędzy. Skrzynka kosztuje &e%cena%$&c.`, `&cZrób miejsce w ekwipunku.`, `&aKupiono skrzynkę. Kliknij ją prawym przyciskiem, aby otworzyć.`
  - Nazwa skrzynki niespodzianki: `&c&l? &6&lN&e&li&a&le&b&ls&9&lp&5&lo&d&ld&c&li&6&la&e&ln&a&lk&b&la &9&l?`; skrzynki rzadkości: `<kolor>Skrzynka: <Rzadkość>`. Lore: `&7Przedmiot: &f<Nazwa>`, `&7Rzadkość: <kolor><Rzadkość>` (niespodzianka: `&7Rzadkość: &flosowa`), `&7Kliknij prawym, aby otworzyć.`, `&8szydlowski:skrzynki`.
  - Otwieranie: prawy klik z naszą skrzynką → `cancel event`; `k`, `r` z custom model data; `r = 0` → `crateRollRarity()`; brak miejsca → komunikat i nic nie zabieraj; inaczej zabierz 1 skrzynkę, daj `crateBuildReward(k, r)`, tytuł `<kolor><Rzadkość>` z podtytułem nazwy przedmiotu, dźwięk; `r >= 4` → fajerwerk w kolorze rzadkości i ogłoszenie `&e%player% &7wylosował(a) <kolor><Rzadkość> &7<Nazwa>!`.
  - `on place` naszej skrzynki → `cancel event` (zabezpieczenie).

- [ ] **Step 4: Scoreboard i README.** Panel: zachowaj kolejność istniejących linii i wstaw `&7Skrzynki: &f/crates` między `Bronie` a `PvP`, numerując od `8` (`Twoje saldo`) w dół do `0` (`Pomoc`). README: sekcja „Skrzynki” z cenami, szansami, bonusami rzadkości, limitami (Szczęście/Grabież ≤ V, Ciernie ≤ X, Porywistość ≤ III, Mroźny chód ≤ II), zakazem sprzedaży i informacją, że kolorowe iskry dojdą z paczką tekstur.

- [ ] **Step 5: Uruchom wszystkie testy** (pętla z Task 1 Step 5 plus `tests/test-sprzedaz.sh`, `tests/test-skrzynki.sh`) — wszystkie `OK`.

- [ ] **Step 6: Commit** — `git add scripts/skrzynki.sk config/scoreboards.yml README.md tests/test-skrzynki.sh && git commit -m "Add /crates crate shop with rarity crates and mystery crate"`

### Task 5: Sprawdzenie na serwerze testowym

Testy statyczne nie uruchamiają Skript; ten task to lista do przejścia po `docker compose up -d --build` na kopii świata. Błędy naprawiać w taskach 1–4, a wynik zapisać w README („Sprawdzenie zmian na serwerze testowym”).

- [ ] **Step 1: Logi startu** — `[qa-prices]`, `[qa-sell] N przedmiotów`, Skript ładuje `qualityarmory-sell-prices.sk`, `sprzedaz.sk`, `skrzynki-losowanie.sk`, `skrzynki.sk` bez błędów.
- [ ] **Step 2: Sprzedaż** — AK-47 z `/qa shop` (20000$) → `/sell` daje 10000$; 50 naboi 9mm → 30$; `/sell 10` przy 50 nabojach → sprzedaje 10; `/sell 0`, `/sell abc` → komunikat użycia; broń podczas celowania → blokada; zwykłe diamenty → `/sell` EconomyShop jak dotąd.
- [ ] **Step 3: Menu EconomyShop** — czy `/shop sell` (menu) przyjmuje broń QA lub nagrodę ze skrzynki. Jeśli tak: dopisz w `scripts/sprzedaz.sk` blokadę kliknięcia tych przedmiotów w tym menu i powtórz krok.
- [ ] **Step 4: Skrzynki** — zakup bez pieniędzy, z pełnym ekwipunkiem i poprawny; otwarcie z pełnym ekwipunkiem (skrzynka zostaje); 20× niespodzianka (rozkład rzadkości z grubsza zgodny); Mityczny miecz ma np. Ostrość ≥ XVI i działa powyżej V; Mityczne buty — Mroźny chód ≤ II, Ciernie ≤ X; kilof — Szczęście ≤ V; próba postawienia skrzynki — nic się nie stawia; `/sell` z nagrodą — blokada.
- [ ] **Step 5: Commit** poprawek i notatek z testów.
