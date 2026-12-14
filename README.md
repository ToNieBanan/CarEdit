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
**144 przeróbek**, budowa auta od zera z 17 części, mega sklep z półkami
i działami (nazwa i cena po najechaniu, kasa, kradzież = pościg policji
i **komornik**, bez więzienia), 12 sąsiadów z dialogiem (kupisz auto /
masz pracę tak-nie / darowizna 5% i pamięć odmowy 7 minut), bank-budynek
z pożyczką i umową, myjnia z automatem i płatnością kartą, stacja
benzynowa z ładowarkami EV obok (pistolet/kabel z animacją), śnieg i błoto
z łopatami, policja i mandaty IRL, sprzedaż auta sąsiadowi z preferencjami,
lista zadań z boku ekranu, minimapa z trasą, zapis gry.

## Sterowanie
- **Myszka** rozglądanie FPP, **V/F5** widok FPP / zza auta
- **I** silnik START, **1-4** biegi automatu P R N D
- **WASD** jazda/chodzenie, **Spacja** hamulec ręczny
- **F** wsiądź/wysiądź, **E** akcja (sklep, kasa, montaż, pukanie, bank,
  myjnia, dystrybutor, ładowarka)
- **N** telefon/nawigacja, **U** aktualizacje, **J** praca/kontrakt,
  **H** pomoc drogowa, **C** zmiana auta w garażu, **R** powrót do garażu
- **L** światła, **Q/Z/X** kierunkowskazy, **B** pasy, **K** maska,
  **T** bagażnik, **G** klakson, **Y** wycieraczki, **TAB** lista zadań

## Telefon (Android)
W Releases v1.0 obok exe jest **CarEdit.apk** — ta sama gra ze sterowaniem
dotykowym: strzałki skrętu/chodzenia, GAZ i HAMULEC, E akcja, F wsiadanie,
I silnik, V widok, J praca, biegi P R N D, menu zadań, telefon i pomoc.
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
