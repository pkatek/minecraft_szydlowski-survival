# Jabłka serc — plan wdrożenia

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Legendarne jabłko i Jabłko szczęścia, kupowane w `/crates`, dodają serca na stałe lub do śmierci.

**Architecture:** Nowy `scripts/jablka.sk` z funkcjami (budowa/rozpoznanie jabłka, zakup, zastosowanie serc) i zdarzeniami (jedzenie, śmierć, odrodzenie, wejście). `scripts/skrzynki.sk` dostaje dwie pozycje w menu 1, które wołają funkcję zakupu. `jablka.sk` sortuje się przed `skrzynki.sk`, więc funkcje są gotowe.

**Tech Stack:** Skript 2.17.1, Paper 26.1.2, EssentialsX/Vault (`balance of player`).

**Spec:** `docs/superpowers/specs/2026-11-29-jablka-serc-design.md`

## Global Constraints

- Teksty, komentarze, dokumentacja po polsku; kolory `&`. Komendy po angielsku.
- Ceny w `options:` na górze `scripts/jablka.sk`: `cena_legendarne: 100000`, `cena_szczescia: 20000`; `max_dodatkowe: 20` (razem 30 serc z 10 podstawowymi).
- Typ jabłka `t`: 1 = Legendarne jabłko (`enchanted golden apple`, nazwa `&6&lLegendarne jabłko`, custom model data `7702001`), 2 = Jabłko szczęścia (`golden apple`, nazwa `&eJabłko szczęścia`, custom model data `7702002`). Ostatnia linia lore `&8szydlowski:skrzynki`.
- Zmienne: `{szydlowski.serca.stale::%uuid%}` (dodatkowe stałe), `{szydlowski.serca.smierc::%uuid%}` (dodatkowe do śmierci). Maks. zdrowie = `10 + stale + smierc` serc; nigdy poniżej 10.
- Śmierć: `stale = max(stale - 1, 0)`, `smierc` usunięte.
- Skrypty muszą przejść istniejące linty w `tests/test-skrzynki.sh` (brak gołego `loop-value` w zagnieżdżonych pętlach, parzysta liczba `%`).

## Review Focus

1. Jabłko w lewej ręce — zjedzone z lewej ręki ma działać i zabrać właśnie to jabłko (Task 1).
2. Na limicie 20 dodatkowych — jabłko nie znika, komunikat (Task 1).
3. Śmierć przy 0 stałych — nie schodzi poniżej 10 serc (Task 1).
4. Zakup bez pieniędzy / bez miejsca — brak pobrania, brak jabłka (Task 1, `appleBuy`).
5. Wylogowanie i restart — serca wracają po wejściu (Task 1).

---

### Task 1: `scripts/jablka.sk` — jabłka i serca

**Files:**
- Create: `scripts/jablka.sk`
- Test: `tests/test-jablka.sh`

**Interfaces:**
- Produces (dla Task 2):
  - `function appleBuild(t: number) :: item` — jabłko wg Global Constraints; lore: dla 1 `&7Zjedz, aby dostać &c+1 ❤ &7na stałe.`; dla 2 `&750%: &c+1 ❤ &7na stałe` i `&750%: &c+1 ❤ &7do śmierci`; dla obu potem `&7Po śmierci tracisz 1 stałe serce i wszystkie serca do śmierci.` i `&8szydlowski:skrzynki`.
  - `function applePrice(t: number) :: number` — z `options:`.
  - `function appleBuy(p: player, t: number)` — miejsce w ekwipunku, potem `balance >= cena`, potem pobranie i danie `appleBuild(t)`. Komunikaty: `&cZa mało pieniędzy. Jabłko kosztuje &e%cena%$&c.`, `&cZrób miejsce w ekwipunku.`, `&aKupiono jabłko. Zjedz je, aby dostać serce.`
  - `function heartsApply(p: player)` — ustawia maks. zdrowie wg Global Constraints.
- Pomocnicze: `function appleDecode(i: item) :: number` — 1, 2 albo -1 (po custom model data `7702001`/`7702002` i znaczniku w lore bez kolorów).

- [ ] **Step 1: Napisz test** `tests/test-jablka.sh` (styl `tests/test-sprzedaz.sh`): `scripts/jablka.sk` zawiera pięć sygnatur z Interfaces, `cena_legendarne: 100000`, `cena_szczescia: 20000`, `max_dodatkowe: 20`, `7702001`, `7702002`, `szydlowski:skrzynki`, `{szydlowski.serca.stale::`, `{szydlowski.serca.smierc::`, `on consume`, `on death`, `on respawn`, `on join`, `max health`, `cancel event`; `printf 'jablka: OK\n'`.
- [ ] **Step 2: Uruchom — ma nie przejść.**
- [ ] **Step 3: Napisz `scripts/jablka.sk`**: funkcje z Interfaces oraz:
  - `on consume` jabłka z `appleDecode(event-item) > 0`: `cancel event` (bez efektów vanilla); jeśli `stale + smierc >= {@max_dodatkowe}` → `&cMasz już maksymalnie 30 serc.` i stop; zabierz jedno to konkretne jabłko (ręka główna lub lewa); t=1 → `stale + 1`, `&6+1 serce na stałe!`; t=2 → losowo 1–2: `stale + 1` (`&6Szczęście! +1 serce na stałe!`) albo `smierc + 1` (`&e+1 serce do śmierci.`); `heartsApply(player)`, ulecz o 1 serce, dźwięk.
  - `on death` gracza: reguła śmierci z Global Constraints; jeśli coś stracił → po odrodzeniu `&cStraciłeś serca po śmierci. Masz teraz &e%serca% ❤&c.`
  - `on respawn` i `on join`: `wait 1 tick`, `heartsApply(player)`.
- [ ] **Step 4: Uruchom testy** — `for t in tests/test-*.sh; do case "$t" in *configure-claims*) continue;; esac; sh "$t" || exit 1; done` → wszystkie `OK`.
- [ ] **Step 5: Commit** — `git add scripts/jablka.sk tests/test-jablka.sh && git commit -m "Add heart apples: permanent and until-death hearts"`

### Task 2: Jabłka w menu `/crates` i README

**Files:**
- Modify: `scripts/skrzynki.sk` (menu 1: sloty 7 i 8; obsługa kliknięcia), `README.md` (sekcja „Jabłka serc” po „Skrzynki”), `tests/test-jablka.sh`

**Interfaces:**
- Consumes: `appleBuild`, `applePrice`, `appleBuy` (Task 1).

- [ ] **Step 1: Rozszerz test**: `scripts/skrzynki.sk` zawiera `appleBuild(1)`, `appleBuild(2)`, `appleBuy(player, 1)`, `appleBuy(player, 2)`; README zawiera `Legendarne jabłko`, `Jabłko szczęścia`, `100 000$`, `20 000$`, `30 serc`.
- [ ] **Step 2: Uruchom — ma nie przejść.**
- [ ] **Step 3: Menu**: w menu 1 slot 7 = Legendarne jabłko, slot 8 = Jabłko szczęścia (przedmiot z `appleBuild`, z dodatkową linią lore z ceną `&7Cena: &e%cena%$` przed znacznikiem — znacznik zostaje ostatni); klik w slot 7/8 → `appleBuy(player, 1/2)` i menu zostaje otwarte. Zakres slotów skrzynek 1–6 bez zmian.
- [ ] **Step 4: README** — sekcja „Jabłka serc”: ceny, szanse, limit 30 serc razem, utrata po śmierci, brak efektów złotego jabłka, brak sprzedaży przez `/sell`.
- [ ] **Step 5: Uruchom testy** (jak w Task 1 Step 4) — wszystkie `OK`.
- [ ] **Step 6: Commit** — `git add scripts/skrzynki.sk README.md tests/test-jablka.sh && git commit -m "Sell heart apples in the /crates menu"`
