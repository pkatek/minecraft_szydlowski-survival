# Broń do kupienia (QualityArmory) — plan wdrożenia

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Gracze kupują i używają broni QualityArmory (w tym z II wojny) za dolary EssentialsX.

**Architecture:** Plugin dochodzi do listy `PLUGINS` w `compose.yaml` (itzg pobiera go przy starcie). Domyślna konfiguracja QA wystarcza (sklep, crafting, resource pack włączone). Uprawnienie dla graczy nadaje skrypt Skript przy ładowaniu, idempotentnie, przez LuckPerms.

**Tech Stack:** Docker Compose, `itzg/minecraft-server:java25`, Paper 26.1.2, QualityArmory 2.2.1, Skript, LuckPerms, EssentialsX + VaultUnlocked.

**Spec:** `docs/superpowers/specs/2026-11-28-qualityarmory-bronie-design.md`

## Global Constraints

- URL pluginu: `https://cdn.modrinth.com/data/flkUwsSr/versions/Nyr2U0mp/QualityArmory.jar` (QualityArmory 2.2.1, wspiera 26.1.2).
- Nie zmieniamy `plugins/QualityArmory/config.yml` — zostają domyślne `enableShop`, `enableCrafting`, `useDefaultResourcepack` (= true), `KickPlayerIfDeniedResourcepack` (= false).
- Uprawnienie: grupa LuckPerms `default` dostaje `qualityarmory.default`.
- Nie zmieniamy `scripts/full-armor-pvp.sk` — reguła pełnej zbroi ma obejmować broń.
- Teksty dla graczy i dokumentacja po polsku.

## Review Focus

1. Gracz bez pełnej zbroi postrzelony przez gracza — obrażenia mają zostać anulowane (test ręczny, Task 2).
2. Gracz odrzuca resource pack — nie jest wyrzucany, broń nadal działa (test ręczny, Task 2).
3. Zakup w `/qa shop` bez wystarczających środków — brak zakupu, saldo bez zmian (test ręczny, Task 2).
4. Restart serwera z istniejącym wolumenem — uprawnienie nie dubluje się, reszta danych nienaruszona (`lp ... permission set` jest idempotentne; test ręczny, Task 2).
5. Wdrożenie Cloud66 — `PLUGINS` trzeba zaktualizować także w panelu (README, Task 2).

---

### Task 1: Plugin i uprawnienie dla graczy

**Files:**
- Modify: `compose.yaml` (lista `PLUGINS`, dopisać URL na końcu)
- Create: `scripts/qualityarmory-permissions.sk`
- Test: `tests/test-qualityarmory-setup.sh`

**Interfaces:**
- Produces: plik `.sk` kopiowany przez istniejące `COPY scripts/*.sk /plugins/Skript/scripts/` w `Dockerfile` (bez zmian w Dockerfile).

- [ ] **Step 1: Napisz test statyczny** `tests/test-qualityarmory-setup.sh` (`#!/bin/sh`, `set -eu`, ścieżki względem katalogu repo jak w `tests/test-configure-claims.sh`). Asercje (każda z `grep -qF`, komunikat błędu i `exit 1`):
  - `compose.yaml` zawiera URL z Global Constraints;
  - `scripts/qualityarmory-permissions.sk` istnieje i zawiera `lp group default permission set qualityarmory.default true`;
  - `scripts/qualityarmory-permissions.sk` zaczyna się od zdarzenia `on load:`.
  Na końcu `printf 'qualityarmory setup: OK\n'`.

- [ ] **Step 2: Uruchom — ma nie przejść**

Run: `sh tests/test-qualityarmory-setup.sh`
Expected: FAIL (brak URL w `compose.yaml`)

- [ ] **Step 3: Dopisz URL do `PLUGINS` w `compose.yaml`** jako ostatnią linię listy, z tym samym wcięciem.

- [ ] **Step 4: Utwórz `scripts/qualityarmory-permissions.sk`**: komentarz po polsku (po co), potem `on load:` z `wait 5 seconds` (LuckPerms gotowy) i `execute console command "lp group default permission set qualityarmory.default true"`.

- [ ] **Step 5: Uruchom test — ma przejść**

Run: `sh tests/test-qualityarmory-setup.sh`
Expected: `qualityarmory setup: OK`

- [ ] **Step 6: Sprawdź składnię Compose**

Run: `docker compose config --quiet`
Expected: brak błędów

- [ ] **Step 7: Commit**

```bash
git add compose.yaml scripts/qualityarmory-permissions.sk tests/test-qualityarmory-setup.sh
git commit -m "Add QualityArmory guns with shop access for players"
```

### Task 2: Dokumentacja i weryfikacja na serwerze

**Files:**
- Modify: `README.md` (nowa sekcja `## Broń (QualityArmory)` przed `## Cloud66`)

- [ ] **Step 1: Dopisz sekcję w README**: `/qa shop` (kupno za dolary), crafting włączony, przykładowe bronie z II wojny (Kar98k, M1 Garand, MP40, PPSh-41, STEN, SW-1911), reguła pełnej zbroi obejmuje broń, resource pack wysyłany automatycznie, uprawnienie nadawane przez `scripts/qualityarmory-permissions.sk`, oraz że w Cloud66 trzeba dopisać URL do `PLUGINS` w panelu.

- [ ] **Step 2: Zbuduj i uruchom lokalnie**

Run: `docker compose up -d --build && docker compose logs -f minecraft`
Expected: w logach `[QualityArmory] Enabling QualityArmory v2.2.1`, brak wyjątków QA, oraz wykonanie komendy LuckPerms przez Skript.

- [ ] **Step 3: Testy ręczne w grze** (dwóch graczy albo gracz + alt), wynik każdego zapisz w opisie commita:
  - zwykły gracz (nie OP): `/qa shop` otwiera sklep; zakup Kar98k zabiera cenę z `/bal`;
  - zakup bez środków nie przechodzi, saldo bez zmian;
  - strzał w moba zadaje obrażenia;
  - strzał w gracza bez pełnej zbroi — obrażenia anulowane i komunikat z `full-armor-pvp.sk`; w pełnej zbroi — obrażenia zadane;
  - odrzucenie resource packa nie wyrzuca z serwera;
  - restart (`docker compose restart minecraft`) — `/lp group default permission info` pokazuje `qualityarmory.default` raz.

- [ ] **Step 4: Commit**

```bash
git add README.md
git commit -m "Document QualityArmory guns"
```

Jeśli test zbroi z Step 3 nie przejdzie (QA zadaje obrażenia bez gracza jako atakującego), zatrzymaj się i zgłoś to — decyzja należy do użytkownika.

### Task 3: Przełącznik PvP dla gracza

**Files:**
- Modify: `scripts/full-armor-pvp.sk:1-5` (handler `on damage of player`) + nowa komenda `/pvp` w tym samym pliku
- Test: `tests/test-pvp-toggle.sh`
- Modify: `README.md` (sekcja z Task 2: dopisać `/pvp`)

**Interfaces:**
- Produces: zmienne Skript `{szydlowski.pvp.off::<uuid>}` (true = PvP wyłączone; brak = włączone) i `{szydlowski.pvp.lastcombat::<uuid>}` (data ostatnich obrażeń PvP).

Zachowanie (spec, „Dodatek”): `/pvp` przełącza, `/pvp on|off` ustawia. Atak gracz→gracz jest anulowany, gdy atakujący LUB ofiara ma PvP wyłączone (komunikat do atakującego: kto ma wyłączone), a dalej obowiązuje reguła pełnej zbroi. Gdy obrażenia przejdą, obu graczom zapisuje się `lastcombat = now`. `/pvp off` w ciągu 30 s od `lastcombat` jest odrzucane z komunikatem, ile sekund zostało. Przy pierwszym wejściu (`on first join`) gracz dostaje `{szydlowski.pvp.off::<uuid>}` = true i komunikat, jak włączyć PvP.

- [ ] **Step 1: Test statyczny** `tests/test-pvp-toggle.sh` (styl jak `tests/test-qualityarmory-setup.sh`). Asercje `grep -qF` na `scripts/full-armor-pvp.sk`: `command /pvp`, `{szydlowski.pvp.off::`, `{szydlowski.pvp.lastcombat::`, `30 seconds`, `on first join` ustawiające `szydlowski.pvp.off`; oraz że sprawdzenie PvP-off występuje w pliku przed sprawdzeniem zbroi (`awk` porównujący numery linii `szydlowski.pvp.off` i `victim's helmet`). Koniec: `printf 'pvp toggle: OK\n'`.

- [ ] **Step 2: Uruchom — FAIL**

Run: `sh tests/test-pvp-toggle.sh`
Expected: FAIL (brak `command /pvp`)

- [ ] **Step 3: Implementacja** w `scripts/full-armor-pvp.sk` zgodnie z opisem zachowania powyżej; komunikaty po polsku w stylu pliku (`&c` błąd, `&a` sukces).

- [ ] **Step 4: Uruchom — PASS**

Run: `sh tests/test-pvp-toggle.sh && sh tests/test-qualityarmory-setup.sh`
Expected: `pvp toggle: OK` i `qualityarmory setup: OK`

- [ ] **Step 5: README** — `/pvp`, `/pvp on`, `/pvp off`, 30 s blokady, nowi gracze zaczynają z wyłączonym PvP.

- [ ] **Step 6: Weryfikacja na serwerze**: po restarcie Skript ładuje skrypt bez błędów (`/sk reload full-armor-pvp` → brak błędów); A `/pvp off` → B nie może zaatakować A i A nie może zaatakować B; B ↔ C walczą; po ataku `/pvp off` odrzucone przez 30 s; ustawienie przetrwa relog; nowy gracz ma PvP wyłączone.

- [ ] **Step 7: Commit**

```bash
git add scripts/full-armor-pvp.sk tests/test-pvp-toggle.sh README.md
git commit -m "Add per-player PvP toggle"
```
