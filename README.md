# CarEdit 🚗🔧 (Godot 4)

Gra 3D o własnym warsztacie samochodowym, przepisana na **Godot 4.7.2**
z lepszą grafiką (światło i cienie, niebo, mgła, metaliczny lakier,
przezroczyste szyby, antyaliasing). Zaczynasz w pustym garażu ze starym
**gratem Golfik 1.2** i **1000 zł**, zarabiasz, naprawiasz, sprzedajesz
sąsiadowi i kupujesz lepsze auta: **Teslo Model 3** (elektryk, 12000 zł),
**Fordzik Pickup 4x4** (18000 zł) i **Porsze GT** (26000 zł). Modele są
wzorowane na prawdziwych autach, nazwy i znaczki stylizowane.

## Dzień i noc 🌞🌙
Pełny cykl dnia i nocy (4 minuty): słońce wstaje i zachodzi, niebo zmienia
kolor, w nocy jest ciemno, świecą lampy uliczne, okna budynków i światła
aut (L). Zegar widać w HUD, a dzień gry (7:00) jest powiązany ze spłatą
pożyczki w banku.

## Nawigacja i telefon 🧭📱
Auta z ekranem (Teslo, Pickup, Porsze) pokazują nawigację na ekranie deski:
strzałkę kierunku i odległość do celu z listy zadań, a trasa rysuje się na
minimapie. **Grat ekranu nie ma** — na początku szukasz sam według znaków
i celu w HUD albo kupujesz **telefon z nawigacją (499 zł, dział ELEKTRYKA)**
w sklepie: bierzesz go z półki, płacisz przy kasie, a klawiszem **N**
wyjmujesz telefon i kładziesz go na uchwycie w aucie (pieszo trzymasz
go w ręku).

## Aktualizacje 🔄
Gra sprawdza na GitHubie (ToNieBanan/CarEdit Releases), czy jest nowsza
**stabilna** wersja (np. v2.0) i pokazuje powiadomienie z przyciskiem
pobrania. Wersje beta/alpha/rc są pomijane. Ręczne sprawdzenie: klawisz **U**.
Brak internetu = cisza.

## Rozgrywka
Samouczek (stół i narzędzia), zadania i kontrakty bez końca, katalog
**144 przeróbek**, budowa auta od zera w 12 etapach (wybór karoserii i silnika + reszta części).
Wszystkie części budowy i **ZESTAW STARTOWY (650 zł)** stoją na półkach sklepu,
a **lista zakupów budowy** (menu sklepu/garażu) pokazuje dokładne części, ceny
i działy, nie znika sama i zamyka się iksem ✕ albo klawiszem X.
Zakupy z koszyka/wózka można położyć na **półkę w garażu** (jest od startu)
albo do bagażnika; z półki i z bagażnika wyciągasz rzeczy w ręce i montujesz
etap budowy. Celowanie na rzecz pokazuje jej kontrolki pod celownikiem.
Mega sklep z półkami i działami (nazwa i cena po najechaniu, kasa, kradzież = pościg policji
i **komornik**, bez więzienia), 12 sąsiadów z dialogiem (kupisz auto /
masz pracę tak-nie / darowizna 5% i pamięć odmowy 7 minut), bank-budynek
z pożyczką i umową (rata pobierana o 7:00, kara po terminie), myjnia z automatem i płatnością kartą, stacja
benzynowa z ładowarkami EV obok (pistolet/kabel z animacją), śnieg i błoto
z łopatami, policja i mandaty IRL, sprzedaż auta sąsiadowi z preferencjami,
lista zadań z boku ekranu, minimapa z trasą, zapis gry.

## Sterowanie
- **Myszka** rozglądanie FPP, **V/F5** widok FPP / zza auta
- **I** silnik START, **1-4** biegi automatu P R N D
- **WASD** jazda/chodzenie, **Shift** sprint pieszo, **Spacja** hamulec ręczny
- **F** wsiądź/wysiądź (z pierwszej osoby kamera wchodzi drzwiami na fotel),
  produkt do koszyka, wyciągnij z półki/bagażnika w ręce
- **E** akcja (sklep, kasa, montaż, pukanie, bank, myjnia, dystrybutor,
  ładowarka), połóż zakupy na półkę w garażu / do bagażnika, lista półki
- **X** zamknij listę zakupów budowy (pieszo)
- **N** telefon/nawigacja, **U** aktualizacje, **J** praca/kontrakt,
  **H** pomoc drogowa (tylko zakopany/bez paliwa), **C** zmiana auta pieszo w garażu
- **L** światła, **Q/Z/X** kierunkowskazy, **B** pasy, **K** maska,
  **T** bagażnik, **G** klakson, **Y** wycieraczki, **TAB** lista zadań

## Telefon (Android)
W Releases v1.0 obok exe jest **CarEdit.apk** — ta sama gra ze sterowaniem
dotykowym zależnym od stanu: w aucie skręt, GAZ, HAMULEC (cofa tylko na
biegu R), biegi P R N D, I silnik, F wysiądź, E, J, L i H; pieszo strzałki
chodzenia, E akcja, F wsiądź, C zmień auto i J praca — bez kontrolek auta.
Rozglądanie przeciąganiem palca. Na Windows przyciski dotykowe są ukryte.
Instalacja APK wymaga zgody na instalowanie aplikacji z nieznanych źródeł.

## Pobieranie i budowanie
Gotowe **CarEdit.exe** (Windows) i **CarEdit.apk** (Android) są w Releases
(v1.0). Ze źródeł: otwórz projekt w Godot 4.7.2 albo zbuduj przez GitHub
Actions (`.github/workflows/build-exe.yml`: job Windows eksportuje exe x86_64
z PCK w środku, job Android buduje APK arm64 z JDK 17, Android SDK 34
i debug keystore generowanym w CI; oba publikują do Releases v1.0).
Test: `godot --headless --path . -- --self-test`.

To nie jest grafika GTA — to możliwie ładna grafika 3D w Godocie.
© 2026 ToNieBanan.


## Sterowanie i samouczek (poprawka OP)

- **W aucie (telefon):** skręt ◀ ▶, duży GAZ, HAMULEC, ręczny, biegi P R N D
  (aktywny podświetlony), I silnik, F wysiądź, E akcja, J praca, L światła,
  H pomoc drogowa. GAZ jedzie tylko na D; HAMULEC hamuje, a cofa tylko na R.
  H nic nie robi i nic nie kosztuje, gdy auto nie jest zakopane i ma paliwo.
- **Pieszo (telefon):** strzałki chodzenia ▲▼◀▶, E akcja, F wsiądź, J praca,
  C auto. Po wysiadaniu kontrolki auta znikają.
- **Wspólne:** V widok, ☰ zadania, 📱 navi. Na komputerze te same funkcje
  mają klawisze wypisane na przyciskach (W/S/A/D, 1-4 = P/R/N/D).
- **Samouczek 1/5–5/5** prowadzi krok po kroku: sklep → ZESTAW STARTOWY
  650 zł (stół + 10 narzędzi) → garaż i postawienie stołu → kupno i montaż
  zadania/przeróbki → praca J i odbiór nagrody. Cel i nawigacja zmieniają się
  automatycznie razem z postępem.
- Dźwięki (klik, silnik, klakson G, kasa, sukces) są syntezowane w kodzie.
