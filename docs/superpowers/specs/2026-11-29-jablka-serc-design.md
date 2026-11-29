# Jabłka serc — projekt (krótki)

## Cel

Gracze kupują jabłka, które dodają serca: na stałe albo do śmierci. Coś do
zbierania obok skrzynek, z ryzykiem utraty przy śmierci.

## Decyzje użytkownika

- **Legendarne jabłko** — 100 000$ — zawsze +1 serce na stałe.
- **Jabłko szczęścia** — 20 000$ — 50%: +1 serce na stałe, 50%: +1 serce do
  śmierci.
- Maksymalnie **razem 30 serc** (potwierdzone przez użytkownika), czyli
  10 podstawowych + najwyżej 20 dodatkowych (stałe + do śmierci).
- Po każdej śmierci: −1 serce stałe i wszystkie serca do śmierci znikają.
- Nigdy poniżej 10 serc podstawowych.

## Decyzje moje (zaakceptowane bez uwag)

- Kupno w menu `/crates` (dwie pozycje obok skrzynek); jabłko to przedmiot —
  można je oddać i zjeść później.
- Bez efektów vanilla złotego jabłka (regeneracja, absorpcja) — tylko serce.
  Legendarne wygląda jak zaklęte złote jabłko, szczęścia jak złote jabłko.
- Na limicie jabłka nie da się zjeść (nie znika, komunikat).
- Jabłek nie da się sprzedać przez `/sell` (ten sam znacznik
  `szydlowski:skrzynki` co skrzynki).
- Serca zapisane w zmiennych Skript po UUID; maks. zdrowie ustawiane przy
  wejściu, odrodzeniu i zjedzeniu.

## Podejścia

Skript (jak skrzynki) — jedyne sensowne: reszta ekonomii i skrzynki są już
w Skript; plugin do „heart items” dodałby zależność dla dwóch przedmiotów.

## Do decyzji wykonawcy

Treść komunikatów w duchu istniejących; custom model data jabłek
`7702001` (legendarne) i `7702002` (szczęścia) — pod przyszłą paczkę tekstur.
