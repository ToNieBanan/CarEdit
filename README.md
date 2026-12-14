# CarEdit 🚗🔧

Gra 3D o własnym warsztacie samochodowym. Zaczynasz w **pustym garażu** — masz
tylko auto **Volt S** (elektryczny sedan w stylu Tesli) i 1500 zł. Resztę musisz
kupić i zarobić sam, jak w prawdziwym życiu!

## Jak grać

### Samouczek (na początku)
1. Jedź do **sklepu auto-części** (strzałka i minimapa pokazują drogę).
2. Kup **stół warsztatowy** (250 zł) — podjedź do sklepu i naciśnij **E**.
3. Kup **podstawowe narzędzia** (300 zł): śrubokręt, klucze nasadowe/oczkowe,
   lewarek i klucz do kół.
4. Wróć do garażu i **postaw stół** (E w garażu) — dopiero wtedy pojawi się
   w garażu razem z tablicą narzędzi.
5. Wybierz pierwsze zadanie z listy po prawej stronie ekranu.

Bez kupionych narzędzi **montaż jest zablokowany** — gra napisze, czego brakuje.
Lepsze narzędzia (wiertarka, młotek, szczypce, taśma miernicza, poziomica,
kable, tester) i **stół PRO** (+10% nagród) dokupujesz później za zarobioną kasę.

### Zadania
Wybierasz 1 z 3 zadań, jedziesz do sklepu po część, wracasz do garażu,
**montujesz część prawdziwymi narzędziami** i robisz pracę zarobkową:

| Zadanie | Część | Nagroda | Praca po montażu |
|---|---|---|---|
| Pług śnieżny | 400 zł | 950 zł | Odśnieżanie oznaczonej drogi |
| Neony i światła LED | 300 zł | 750 zł | Nocna dostawa ze światłami |
| Opony terenowe + lift | 500 zł | 1150 zł | Przewóz paczek po wybojach |

Po pracy możesz **sprzedać część** w sklepie (połowa ceny) albo zostawić ją na
aucie i wybrać kolejne zadanie. Za zadania dostajesz XP i awansujesz na wyższe
poziomy. Brakuje kasy? Naciśnij **J** — dostawa paczki daje +150 zł.

### Montaż jak w prawdziwym warsztacie (IRL)
Każdy montaż ma 6–7 etapów z **różnymi narzędziami**, np. przy oponach
terenowych: podnieś auto **lewarkiem** → odkręć koła **kluczem do kół** →
zamontuj lift **kluczami nasadowymi** → dobij sworznie **młotkiem** → dokręć
koła na krzyż → sprawdź **poziomicą** → **test** ciśnienia. Przy neonach
używasz taśmy mierniczej, wiertarki, śrubokręta, szczypiec, kabli i testera.

**Jak montować:** kliknij właściwe narzędzie na pasku na dole ekranu, a potem
kliknij **ELEMENT AUTA**. Złe narzędzie? Gra napisze po polsku, co tu trzeba.

## Sterowanie
- **W / S** (lub strzałki) — gaz / hamulec i wsteczny
- **A / D** — skręcanie
- **Spacja** — hamulec ręczny
- **E** — sklep / postawienie stołu / rozpoczęcie montażu
- **J** — praca dorywcza: dostawa paczki (+150 zł)
- **R** — powrót autem do garażu
- **F9** — nowa gra (kasuje zapis, trzeba nacisnąć 2 razy)
- **Esc** — wyjście z gry (zapisuje się samo)

Na ekranie widać kasę, poziom, aktualny cel, strzałkę z odległością do celu
i minimapę (czerwony punkt = ty, zielony = sklep, żółty = garaż).

Zapis gry (kasa, poziom, narzędzia, stół) trzyma się w `~/.caredit/save.json`.

## Pobieranie (Windows)
Gotowy plik **CarEdit.exe** jest w zakładce **Releases** tego repozytorium
(wersja v1.0). Pobierz, uruchom i graj — nic więcej nie trzeba instalować.

## Uruchomienie ze źródeł
```bash
pip install -r requirements.txt
python caredit.py            # gra
python caredit.py --self-test  # test logiki bez okna
python -m unittest discover -s tests
```

## Technologia
Python + **Ursina** (silnik Panda3D): oświetlenie i cienie, proceduralne
tekstury (asfalt, fasady budynków, beton, trawa), miasto z budynkami,
latarniami i drzewami. To nie jest grafika GTA 6 — to możliwie ładna grafika
3D, jaką da się zbudować w tym silniku i spakować do jednego pliku .exe.

© 2026 ToNieBanan. Wszelkie prawa zastrzeżone — patrz LICENSE.
