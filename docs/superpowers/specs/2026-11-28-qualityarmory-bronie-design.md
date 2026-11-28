# Broń do kupienia (QualityArmory) — projekt

## Cel

Gracze mają móc kupować za dolary z gry broń palną, w tym broń z II wojny
światowej. Broń ma ranić moby i graczy.

## Cele i nie-cele

- Cel: broń dostępna w sklepie za walutę EssentialsX (Vault).
- Cel: wszystkie bronie QualityArmory, również współczesne (AK-47, M16, RPG...).
  Z II wojny są wbudowane: Kar98k, M1 Garand, MP40, PPSh-41, STEN, SW-1911, granaty.
- Nie-cel: własne modele 3D ani własne definicje broni.
- Anty-cel: broń, która pozwala zabijać graczy bez pełnej zbroi (łamie
  istniejącą regułę PvP) albo psuje istniejące dane świata/pluginów.

## Ograniczenia

- Paper 26.1.2, obraz `itzg/minecraft-server:java25`, pluginy przez `PLUGINS`
  (linki Modrinth) w `compose.yaml`; te same zmienne trzeba ustawić w Cloud66.
- Konfiguracja pluginów jest w trwałym wolumenie `/data`; zmiany wprowadzamy
  skryptem przed startem (wzorzec `configure-claims.sh` + `mc-image-helper`),
  bez nadpisywania reszty ustawień.
- Uprawnienie `qualityarmory.default` (strzelanie, sklep) domyślnie mają tylko OP.

## Rozważone podejścia

1. **QualityArmory** (wybrane) — darmowy, na Modrinth, 2.2.1 wspiera 26.1.2,
   gotowe bronie z II wojny z modelami, wbudowany sklep `/qa shop` przez Vault,
   resource pack wysyłany automatycznie.
2. WeaponMechanics — bardziej realistyczny, ale paczki z II wojny płatne/od
   osób trzecich i plugin poza Modrinth.
3. Skript — pełna kontrola, ale bez modeli 3D.

Wybrał użytkownik: QualityArmory, wszystkie bronie.

## Decyzje

- Użytkownika: QualityArmory; zostają wszystkie bronie; działa na moby i graczy;
  crafting broni zostaje.
- Moje (do korekty):
  - Wersja 2.2.1 (najnowsza, wspiera 26.1.2):
    `https://cdn.modrinth.com/data/flkUwsSr/versions/Nyr2U0mp/QualityArmory.jar`.
  - Reguła pełnej zbroi z `full-armor-pvp.sk` obowiązuje też broń (QA zadaje
    obrażenia jako strzelający gracz, więc reguła działa bez zmian) — do
    potwierdzenia testem na serwerze.
  - Sprzedaż przez wbudowany `/qa shop`, ceny domyślne QA (np. AK-47 5000$).
  - Crafting zostaje włączony (decyzja użytkownika) — domyślna konfiguracja QA
    (`enableShop`, `enableCrafting`, `useDefaultResourcepack` = true) wystarcza,
    więc nie łatkujemy `plugins/QualityArmory/config.yml`.
  - Grupa `default` w LuckPerms dostaje `qualityarmory.default`.
  - Domyślny resource pack QA wysyłany graczom (`useDefaultResourcepack: true`),
    bez wyrzucania za odmowę.

## Do decyzji wykonawcy

- Czy uprawnienie nadać automatycznie (skrypt/komenda startowa), czy opisać
  jednorazową komendę w README.
- Testy w stylu `tests/test-configure-claims.sh`.

## Dodatek: przełącznik PvP dla gracza

- Użytkownika: każdy gracz może sam wyłączyć PvP; dotyczy tylko jego —
  pozostali walczą między sobą normalnie. Gracz z wyłączonym PvP nie może być
  atakowany ani atakować innych graczy.
- Użytkownika: nowi gracze zaczynają z wyłączonym PvP (ustawiane przy pierwszym
  wejściu; istniejący gracze zostają z włączonym).
- Moje (do korekty):
  - Komenda `/pvp [on|off]` (bez argumentu przełącza), ustawienie zapisane
    na stałe (zmienna Skript po UUID).
  - Blokada ucieczki: nie można wyłączyć PvP przez 30 s od ostatniego
    zadania lub otrzymania obrażeń od gracza.
  - Reguła pełnej zbroi działa dalej; walka wymaga, by obaj mieli PvP
    włączone i ofiara miała pełną zbroję. Dotyczy też broni QualityArmory.
