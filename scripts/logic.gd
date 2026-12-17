class_name CarLogic
extends RefCounted

## Czysta logika gry CarEdit (Godot 4.7) — dane i zasady, bez scen.
## Zasady wg ~/workspace/caredit/README.md. Ceny w zł.
## przyspieszenie = czas 0-100 km/h w sekundach, bak = litry benzyny
## albo kWh baterii (elektryki).

const CARS: Dictionary = {
	"golfik": {
		"nazwa": "Golfik 1.2 (grat)",
		"cena": 0,
		"wartosc": 900,
		"elektryk": false,
		"vmax": 140.0,
		"przyspieszenie": 14.5,
		"bak": 45.0,
		"opis": "Stary grat na benzynę: rdza, wgniecenia i czasem nie odpala za pierwszym razem.",
	},
	"teslo": {
		"nazwa": "Teslo Model 3",
		"cena": 12000,
		"wartosc": 9500,
		"elektryk": true,
		"vmax": 200.0,
		"przyspieszenie": 5.8,
		"bak": 60.0,
		"opis": "Elektryk jak Tesla: bateria, zasięg w km i cicha jazda.",
	},
	"pickup": {
		"nazwa": "Fordzik Pickup 4x4",
		"cena": 18000,
		"wartosc": 15000,
		"elektryk": true,
		"vmax": 170.0,
		"przyspieszenie": 8.5,
		"bak": 75.0,
		"opis": "Elektryczna terenówka 4x4 — prawie nie zakopuje się w śniegu i błocie.",
	},
	"porsze": {
		"nazwa": "Porsze GT",
		"cena": 26000,
		"wartosc": 22000,
		"elektryk": true,
		"vmax": 280.0,
		"przyspieszenie": 3.5,
		"bak": 70.0,
		"opis": "Bardzo szybki elektryk sportowy — uważaj na policję!",
	},
	"zbudowane": {
		"nazwa": "Auto zbudowane od zera",
		"cena": 0,
		"wartosc": 16000,
		"elektryk": false,
		"vmax": 180.0,
		"przyspieszenie": 7.0,
		"bak": 50.0,
		"opis": "Własne auto zbudowane od zera z kupionych części.",
	},
}

## Klucze ASCII, nazwy po polsku. Ceny wg README.
const TOOLS: Dictionary = {
	"srubokret": {"nazwa": "Śrubokręt", "cena": 30},
	"klucze": {"nazwa": "Zestaw kluczy nasadowych", "cena": 150},
	"lewarek": {"nazwa": "Lewarek", "cena": 180},
	"klucz_kol": {"nazwa": "Klucz do kół", "cena": 80},
	"wiertarka": {"nazwa": "Wiertarka", "cena": 250},
	"mlotek": {"nazwa": "Młotek", "cena": 40},
	"szczypce": {"nazwa": "Szczypce", "cena": 50},
	"tasma": {"nazwa": "Taśma miernicza", "cena": 25},
	"poziomica": {"nazwa": "Poziomica", "cena": 60},
	"kable": {"nazwa": "Kable elektryczne", "cena": 70},
	"tester": {"nazwa": "Tester elektryczny", "cena": 120},
	"lopata_snieg": {"nazwa": "Łopata do odśnieżania", "cena": 60},
	"szpadel": {"nazwa": "Szpadel", "cena": 70},
	"zestaw_mycie": {"nazwa": "Zestaw do mycia auta", "cena": 40},
	"spawarka": {"nazwa": "Spawarka", "cena": 400},
}

## Sąsiedzi wg tabeli z README. chce: "opony_terenowe" / "neony" /
## "silnik" / "plug". Wszyscy chcą czystego auta.
const NEIGHBORS: Array = [
	{"imie": "Marek", "plec": "m", "kolor": "niebieski", "chce": "opony_terenowe", "budzet": 7000, "min_poziom": 1, "bez_dlugu": false},
	{"imie": "Zosia", "plec": "k", "kolor": "żółty", "chce": "neony", "budzet": 3500, "min_poziom": 1, "bez_dlugu": false},
	{"imie": "Tomek", "plec": "m", "kolor": "czarny", "chce": "silnik", "budzet": 26000, "min_poziom": 1, "bez_dlugu": true},
	{"imie": "Ania", "plec": "k", "kolor": "czerwony", "chce": "plug", "budzet": 9000, "min_poziom": 2, "bez_dlugu": false},
	{"imie": "Jan", "plec": "m", "kolor": "zielony", "chce": "opony_terenowe", "budzet": 5000, "min_poziom": 1, "bez_dlugu": false},
	{"imie": "Krystyna", "plec": "k", "kolor": "biały", "chce": "neony", "budzet": 6500, "min_poziom": 1, "bez_dlugu": false},
	{"imie": "Piotr", "plec": "m", "kolor": "szary", "chce": "silnik", "budzet": 15000, "min_poziom": 2, "bez_dlugu": false},
	{"imie": "Ewa", "plec": "k", "kolor": "pomarańczowy", "chce": "plug", "budzet": 8000, "min_poziom": 1, "bez_dlugu": false},
	{"imie": "Adam", "plec": "m", "kolor": "fioletowy", "chce": "neony", "budzet": 12000, "min_poziom": 2, "bez_dlugu": true},
	{"imie": "Maria", "plec": "k", "kolor": "czerwony", "chce": "opony_terenowe", "budzet": 4500, "min_poziom": 1, "bez_dlugu": false},
	{"imie": "Krzysztof", "plec": "m", "kolor": "niebieski", "chce": "plug", "budzet": 20000, "min_poziom": 3, "bez_dlugu": false},
	{"imie": "Halina", "plec": "k", "kolor": "żółty", "chce": "silnik", "budzet": 10000, "min_poziom": 1, "bez_dlugu": false},
]


## Katalog przeróbek: 36 typów x 4 modele aut = 144 unikalne pozycje.
## Każda: {id, nazwa, kategoria, cena, poziom, narzedzie, zarobek, opis}.
## narzedzie = klucz z TOOLS, zarobek = zapłata za jedną pracę przeróbką.
static func conversions() -> Array:
	var typy: Array = [
		{"id": "plug_sniezny", "nazwa": "Pług śnieżny", "kategoria": "Praca", "cena": 600, "poziom": 1, "narzedzie": "klucze", "zarobek": 400, "opis": "Odśnieżaj drogi i podjazdy za pieniądze."},
		{"id": "neony", "nazwa": "Neony LED", "kategoria": "Styl", "cena": 300, "poziom": 1, "narzedzie": "srubokret", "zarobek": 250, "opis": "Świecące neony pod autem, nocne dostawy ze światłami."},
		{"id": "opony_lift", "nazwa": "Opony terenowe + lift", "kategoria": "Teren", "cena": 800, "poziom": 1, "narzedzie": "lewarek", "zarobek": 450, "opis": "Wielkie opony i podniesione zawieszenie na wyboje."},
		{"id": "taksowka", "nazwa": "Taksówka", "kategoria": "Praca", "cena": 1500, "poziom": 2, "narzedzie": "srubokret", "zarobek": 350, "opis": "Woź pasażerów po mieście."},
		{"id": "radiowoz", "nazwa": "Radiowóz", "kategoria": "Służby", "cena": 2500, "poziom": 3, "narzedzie": "kable", "zarobek": 500, "opis": "Koguty, syrena i malowanie policyjne."},
		{"id": "karetka", "nazwa": "Karetka", "kategoria": "Służby", "cena": 3000, "poziom": 3, "narzedzie": "wiertarka", "zarobek": 550, "opis": "Ambulans z noszami i sygnałami."},
		{"id": "dostawczak", "nazwa": "Dostawczak", "kategoria": "Praca", "cena": 1800, "poziom": 2, "narzedzie": "spawarka", "zarobek": 400, "opis": "Duża paka na paczki i zakupy."},
		{"id": "kamper", "nazwa": "Kamper", "kategoria": "Wypoczynek", "cena": 4000, "poziom": 3, "narzedzie": "wiertarka", "zarobek": 600, "opis": "Łóżko, kuchenka i wakacje na kołach."},
		{"id": "drift", "nazwa": "Drift", "kategoria": "Sport", "cena": 2200, "poziom": 3, "narzedzie": "klucze", "zarobek": 500, "opis": "Auto do ślizgania bokiem na torze."},
		{"id": "rajdowka", "nazwa": "Rajdówka", "kategoria": "Sport", "cena": 3500, "poziom": 4, "narzedzie": "klucz_kol", "zarobek": 650, "opis": "Klatka bezpieczeństwa i rajdowe zawieszenie."},
		{"id": "monster", "nazwa": "Monster truck", "kategoria": "Teren", "cena": 6000, "poziom": 5, "narzedzie": "lewarek", "zarobek": 900, "opis": "Gigantyczne koła, przejeżdża nad wszystkim."},
		{"id": "limuzyna", "nazwa": "Limuzyna", "kategoria": "Styl", "cena": 5000, "poziom": 4, "narzedzie": "spawarka", "zarobek": 800, "opis": "Długa, elegancka, do wożenia ważnych gości."},
		{"id": "food_truck", "nazwa": "Food truck", "kategoria": "Praca", "cena": 4500, "poziom": 4, "narzedzie": "wiertarka", "zarobek": 700, "opis": "Sprzedawaj burgery i frytki z auta."},
		{"id": "laweta", "nazwa": "Laweta", "kategoria": "Praca", "cena": 3800, "poziom": 3, "narzedzie": "spawarka", "zarobek": 650, "opis": "Holuj zepsute auta do warsztatu."},
		{"id": "smieciarka", "nazwa": "Śmieciarka", "kategoria": "Praca", "cena": 4200, "poziom": 4, "narzedzie": "klucze", "zarobek": 600, "opis": "Zbieraj śmieci z osiedla."},
		{"id": "woz_strazacki", "nazwa": "Wóz strażacki", "kategoria": "Służby", "cena": 5500, "poziom": 5, "narzedzie": "kable", "zarobek": 850, "opis": "Drabina, węże i gaśnice."},
		{"id": "kabriolet", "nazwa": "Kabriolet", "kategoria": "Styl", "cena": 2800, "poziom": 3, "narzedzie": "spawarka", "zarobek": 450, "opis": "Bez dachu — wiatr we włosach."},
		{"id": "wyscigowka", "nazwa": "Wyścigówka", "kategoria": "Sport", "cena": 7000, "poziom": 5, "narzedzie": "tester", "zarobek": 1000, "opis": "Torowa bestia z wielkim spoilerem."},
		{"id": "terenowka", "nazwa": "Terenówka 4x4", "kategoria": "Teren", "cena": 3200, "poziom": 3, "narzedzie": "klucz_kol", "zarobek": 550, "opis": "Napęd na cztery koła i osłony podwozia."},
		{"id": "przyczepa", "nazwa": "Przyczepa", "kategoria": "Praca", "cena": 900, "poziom": 1, "narzedzie": "klucze", "zarobek": 300, "opis": "Hak i przyczepa na większe ładunki."},
		{"id": "bagaznik_dachowy", "nazwa": "Bagażnik dachowy", "kategoria": "Wypoczynek", "cena": 350, "poziom": 1, "narzedzie": "srubokret", "zarobek": 200, "opis": "Box na dach na narty i walizki."},
		{"id": "swiatla_led", "nazwa": "Światła LED", "kategoria": "Styl", "cena": 450, "poziom": 1, "narzedzie": "kable", "zarobek": 220, "opis": "Jasne reflektory i pasek LED."},
		{"id": "wydech_sportowy", "nazwa": "Wydech sportowy", "kategoria": "Sport", "cena": 700, "poziom": 2, "narzedzie": "spawarka", "zarobek": 280, "opis": "Głośny, sportowy dźwięk silnika."},
		{"id": "turbo", "nazwa": "Turbo", "kategoria": "Sport", "cena": 2400, "poziom": 3, "narzedzie": "klucze", "zarobek": 500, "opis": "Turbosprężarka — dużo więcej mocy."},
		{"id": "felgi_sportowe", "nazwa": "Felgi sportowe", "kategoria": "Styl", "cena": 1100, "poziom": 2, "narzedzie": "klucz_kol", "zarobek": 320, "opis": "Lekkie felgi z kolorowymi zaciskami."},
		{"id": "szyby_przyciemniane", "nazwa": "Przyciemniane szyby", "kategoria": "Styl", "cena": 500, "poziom": 1, "narzedzie": "tasma", "zarobek": 240, "opis": "Ciemne szyby jak w limuzynie."},
		{"id": "spoiler", "nazwa": "Spoiler sportowy", "kategoria": "Styl", "cena": 650, "poziom": 2, "narzedzie": "wiertarka", "zarobek": 260, "opis": "Wielki spoiler na klapie bagażnika."},
		{"id": "dokladki", "nazwa": "Dokładki sportowe", "kategoria": "Styl", "cena": 550, "poziom": 2, "narzedzie": "srubokret", "zarobek": 240, "opis": "Dokładki zderzaków i progów."},
		{"id": "malowanie_specjalne", "nazwa": "Malowanie specjalne", "kategoria": "Styl", "cena": 1800, "poziom": 2, "narzedzie": "tasma", "zarobek": 400, "opis": "Wzory, paski i aerograf na karoserii."},
		{"id": "karawan", "nazwa": "Karawan", "kategoria": "Służby", "cena": 2600, "poziom": 3, "narzedzie": "spawarka", "zarobek": 500, "opis": "Elegancki i smutny — praca w zakładzie pogrzebowym."},
		{"id": "autobus_szkolny", "nazwa": "Autobus szkolny", "kategoria": "Praca", "cena": 4800, "poziom": 4, "narzedzie": "wiertarka", "zarobek": 700, "opis": "Woź dzieci do szkoły."},
		{"id": "solarka", "nazwa": "Solarka drogowa", "kategoria": "Praca", "cena": 1400, "poziom": 2, "narzedzie": "klucze", "zarobek": 380, "opis": "Posypuj oblodzone drogi solą."},
		{"id": "zamiatarka", "nazwa": "Zamiatarka", "kategoria": "Praca", "cena": 1600, "poziom": 2, "narzedzie": "szczypce", "zarobek": 360, "opis": "Zamiataj ulice osiedla."},
		{"id": "dzwig", "nazwa": "Żuraw holowniczy", "kategoria": "Praca", "cena": 5200, "poziom": 5, "narzedzie": "spawarka", "zarobek": 850, "opis": "Podnoś auta dźwigiem."},
		{"id": "koparka", "nazwa": "Koparka", "kategoria": "Praca", "cena": 5800, "poziom": 5, "narzedzie": "klucze", "zarobek": 900, "opis": "Łyżka do kopania na budowach."},
		{"id": "warsztat_mobilny", "nazwa": "Warsztat mobilny", "kategoria": "Praca", "cena": 3900, "poziom": 4, "narzedzie": "tester", "zarobek": 680, "opis": "Naprawiaj auta klientów w terenie."},
	]
	# Warianty aut: droższe auto = droższa przeróbka i lepszy zarobek.
	var warianty: Array = [
		{"auto": "golfik", "nazwa": "Golfik", "mnoznik": 1.0, "poziom_plus": 0},
		{"auto": "teslo", "nazwa": "Teslo", "mnoznik": 1.3, "poziom_plus": 0},
		{"auto": "pickup", "nazwa": "Pickup", "mnoznik": 1.5, "poziom_plus": 0},
		{"auto": "porsze", "nazwa": "Porsze", "mnoznik": 2.0, "poziom_plus": 1},
	]
	var wynik: Array = []
	for typ_v in typy:
		var typ: Dictionary = typ_v
		for wariant_v in warianty:
			var wariant: Dictionary = wariant_v
			var mnoznik: float = float(wariant["mnoznik"])
			wynik.append({
				"id": str(typ["id"]) + "_" + str(wariant["auto"]),
				"nazwa": str(typ["nazwa"]) + " (" + str(wariant["nazwa"]) + ")",
				"kategoria": str(typ["kategoria"]),
				"cena": int(round(float(typ["cena"]) * mnoznik / 10.0)) * 10,
				"poziom": mini(5, int(typ["poziom"]) + int(wariant["poziom_plus"])),
				"narzedzie": str(typ["narzedzie"]),
				"zarobek": int(round(float(typ["zarobek"]) * mnoznik / 10.0)) * 10,
				"opis": str(typ["opis"]) + " Baza: " + str(wariant["nazwa"]) + ".",
			})
	return wynik


## Części budowy auta od zera: 17 pozycji.
## Każda: {id, nazwa, cena, dzial, narzedzie}.
static func build_parts() -> Array:
	return [
		{"id": "karoseria_hatchback", "nazwa": "Karoseria hatchback", "cena": 2500, "dzial": "KAROSERIE", "narzedzie": "spawarka"},
		{"id": "karoseria_sedan", "nazwa": "Karoseria sedan", "cena": 3000, "dzial": "KAROSERIE", "narzedzie": "spawarka"},
		{"id": "karoseria_pickup", "nazwa": "Karoseria pickup", "cena": 3500, "dzial": "KAROSERIE", "narzedzie": "spawarka"},
		{"id": "karoseria_sportowa", "nazwa": "Karoseria sportowa", "cena": 5000, "dzial": "KAROSERIE", "narzedzie": "spawarka"},
		{"id": "silnik_benzyna_slaby", "nazwa": "Silnik benzynowy słaby", "cena": 2000, "dzial": "SILNIKI", "narzedzie": "klucze"},
		{"id": "silnik_benzyna_mocny", "nazwa": "Silnik benzynowy mocny", "cena": 4000, "dzial": "SILNIKI", "narzedzie": "klucze"},
		{"id": "silnik_elektryczny", "nazwa": "Silnik elektryczny z baterią", "cena": 6000, "dzial": "ELEKTRYKA", "narzedzie": "kable"},
		{"id": "skrzynia_automat", "nazwa": "Skrzynia automatyczna P R N D", "cena": 1800, "dzial": "SILNIKI", "narzedzie": "klucze"},
		{"id": "kola_zestaw", "nazwa": "Koła z felgami i oponami (4 szt.)", "cena": 1600, "dzial": "KOŁA I OPONY", "narzedzie": "klucz_kol"},
		{"id": "hamulce_zestaw", "nazwa": "Hamulce (tarcze i zaciski)", "cena": 900, "dzial": "HAMULCE", "narzedzie": "klucze"},
		{"id": "zawieszenie_zestaw", "nazwa": "Zawieszenie (sprężyny i amortyzatory)", "cena": 1200, "dzial": "KOŁA I OPONY", "narzedzie": "lewarek"},
		{"id": "wnetrze_zestaw", "nazwa": "Wnętrze (fotele, kierownica, zegary)", "cena": 1500, "dzial": "WNĘTRZE", "narzedzie": "srubokret"},
		{"id": "swiatla_zestaw", "nazwa": "Światła (reflektory i tylne lampy)", "cena": 700, "dzial": "ELEKTRYKA", "narzedzie": "srubokret"},
		{"id": "szyby_zestaw", "nazwa": "Szyby z ramkami", "cena": 800, "dzial": "KAROSERIE", "narzedzie": "tasma"},
		{"id": "wydech_zestaw", "nazwa": "Wydech kompletny", "cena": 600, "dzial": "SILNIKI", "narzedzie": "spawarka"},
		{"id": "akumulator", "nazwa": "Akumulator", "cena": 400, "dzial": "ELEKTRYKA", "narzedzie": "kable"},
		{"id": "chlodnica", "nazwa": "Chłodnica z wentylatorem", "cena": 500, "dzial": "SILNIKI", "narzedzie": "klucze"},
	]


## Przedmioty na półkach mega sklepu, działy wg README.
## Każda: {id, nazwa, cena, dzial, pasuje}. W tym stół i wszystkie narzędzia.
static func shop_items() -> Array:
	var wynik: Array = [
		# SILNIKI
		{"id": "silnik_v4", "nazwa": "Silnik V4", "cena": 1600, "dzial": "SILNIKI", "pasuje": "wszystkie auta"},
		{"id": "silnik_mocniejszy", "nazwa": "Mocniejszy silnik", "cena": 1800, "dzial": "SILNIKI", "pasuje": "wszystkie auta"},
		{"id": "naprawa_silnika", "nazwa": "Naprawa silnika grata", "cena": 700, "dzial": "SILNIKI", "pasuje": "golfik"},
		{"id": "turbo_kit", "nazwa": "Zestaw turbo", "cena": 2400, "dzial": "SILNIKI", "pasuje": "wszystkie auta"},
		{"id": "wydech_sportowy", "nazwa": "Wydech sportowy", "cena": 700, "dzial": "SILNIKI", "pasuje": "wszystkie auta"},
		{"id": "chlodnica_sportowa", "nazwa": "Chłodnica sportowa", "cena": 500, "dzial": "SILNIKI", "pasuje": "wszystkie auta"},
		# KOŁA I OPONY
		{"id": "opony_nowe", "nazwa": "Nowe opony (4 szt.)", "cena": 1200, "dzial": "KOŁA I OPONY", "pasuje": "wszystkie auta"},
		{"id": "opony_terenowe", "nazwa": "Opony terenowe + lift", "cena": 800, "dzial": "KOŁA I OPONY", "pasuje": "wszystkie auta"},
		{"id": "felgi_sportowe", "nazwa": "Felgi sportowe (4 szt.)", "cena": 1100, "dzial": "KOŁA I OPONY", "pasuje": "wszystkie auta"},
		{"id": "kola_zimowe", "nazwa": "Koła zimowe (4 szt.)", "cena": 1000, "dzial": "KOŁA I OPONY", "pasuje": "wszystkie auta"},
		# HAMULCE
		{"id": "klocki_hamulcowe", "nazwa": "Klocki hamulcowe", "cena": 300, "dzial": "HAMULCE", "pasuje": "wszystkie auta"},
		{"id": "tarcze_hamulcowe", "nazwa": "Tarcze hamulcowe", "cena": 600, "dzial": "HAMULCE", "pasuje": "wszystkie auta"},
		{"id": "zaciski_sportowe", "nazwa": "Zaciski sportowe kolorowe", "cena": 900, "dzial": "HAMULCE", "pasuje": "wszystkie auta"},
		# WNĘTRZE
		{"id": "fotele_skorzane", "nazwa": "Fotele skórzane", "cena": 1400, "dzial": "WNĘTRZE", "pasuje": "wszystkie auta"},
		{"id": "kierownica_sportowa", "nazwa": "Kierownica sportowa", "cena": 600, "dzial": "WNĘTRZE", "pasuje": "wszystkie auta"},
		{"id": "dywaniki", "nazwa": "Dywaniki gumowe", "cena": 120, "dzial": "WNĘTRZE", "pasuje": "wszystkie auta"},
		{"id": "ekran_dotykowy", "nazwa": "Ekran dotykowy z mapą", "cena": 800, "dzial": "WNĘTRZE", "pasuje": "wszystkie auta"},
		# NARZĘDZIA (stół + narzędzia z TOOLS dopisane niżej)
		{"id": "stol_warsztatowy", "nazwa": "Stół warsztatowy", "cena": 250, "dzial": "NARZĘDZIA", "pasuje": "garaż"},
		{"id": "stol_pro", "nazwa": "Stół PRO (+10% nagród)", "cena": 900, "dzial": "NARZĘDZIA", "pasuje": "garaż"},
		# LAKIERY
		{"id": "lakierowanie", "nazwa": "Lakierowanie auta z myciem", "cena": 1800, "dzial": "LAKIERY", "pasuje": "wszystkie auta"},
		{"id": "malowanie_specjalne", "nazwa": "Malowanie specjalne (wzory)", "cena": 2500, "dzial": "LAKIERY", "pasuje": "wszystkie auta"},
		{"id": "folia_kolorowa", "nazwa": "Folia kolorowa na karoserię", "cena": 1500, "dzial": "LAKIERY", "pasuje": "wszystkie auta"},
		{"id": "wosk", "nazwa": "Wosk do lakieru", "cena": 90, "dzial": "LAKIERY", "pasuje": "wszystkie auta"},
		# ELEKTRYKA
		{"id": "neony_led", "nazwa": "Neony i światła LED", "cena": 300, "dzial": "ELEKTRYKA", "pasuje": "wszystkie auta"},
		{"id": "swiatla_led", "nazwa": "Reflektory LED", "cena": 450, "dzial": "ELEKTRYKA", "pasuje": "wszystkie auta"},
		{"id": "akumulator", "nazwa": "Akumulator", "cena": 400, "dzial": "ELEKTRYKA", "pasuje": "wszystkie auta"},
		{"id": "ladowarka_ev", "nazwa": "Ładowarka domowa EV", "cena": 700, "dzial": "ELEKTRYKA", "pasuje": "teslo, pickup, porsze"},
		{"id": "glosniki", "nazwa": "Głośniki i radio", "cena": 500, "dzial": "ELEKTRYKA", "pasuje": "wszystkie auta"},
		{"id": "telefon", "nazwa": "Telefon z nawigacją", "cena": 499, "dzial": "ELEKTRYKA", "pasuje": "grat bez ekranu i pieszo"},
		# KAROSERIE
		{"id": "plug_sniezny", "nazwa": "Pług śnieżny", "cena": 600, "dzial": "KAROSERIE", "pasuje": "wszystkie auta"},
		{"id": "spoiler", "nazwa": "Spoiler sportowy", "cena": 650, "dzial": "KAROSERIE", "pasuje": "wszystkie auta"},
		{"id": "bagaznik_dachowy", "nazwa": "Bagażnik dachowy", "cena": 350, "dzial": "KAROSERIE", "pasuje": "wszystkie auta"},
		{"id": "blacharka_lakier", "nazwa": "Blacharka i lakier grata", "cena": 600, "dzial": "KAROSERIE", "pasuje": "golfik"},
		{"id": "zderzak_sportowy", "nazwa": "Zderzak sportowy", "cena": 750, "dzial": "KAROSERIE", "pasuje": "wszystkie auta"},
	]
	# Zestaw startowy i WSZYSTKIE części budowy auta też stoją fizycznie
	# na półkach (nie tylko w menu) — gracz ma je znaleźć w sklepie.
	wynik.append({"id": "zestaw_startowy", "nazwa": "⭐ ZESTAW STARTOWY: stół + 10 narzędzi", "cena": 650, "dzial": "NARZĘDZIA", "pasuje": "garaż (samouczek)"})
	for part in build_parts():
		var part_id := str(part.get("id", ""))
		var already_on_shelf := false
		for existing in wynik:
			if str(existing.get("id", "")) == part_id:
				already_on_shelf = true
				break
		if not already_on_shelf:
			wynik.append({
				"id": part_id,
				"nazwa": str(part.get("nazwa", "")),
				"cena": int(part.get("cena", 0)),
				"dzial": str(part.get("dzial", "KAROSERIE")),
				"pasuje": "budowa auta od zera",
			})
	for tool_id_v in TOOLS.keys():
		var tool_id: String = str(tool_id_v)
		var tool: Dictionary = TOOLS[tool_id]
		wynik.append({
			"id": "narzedzie_" + tool_id,
			"nazwa": str(tool["nazwa"]),
			"cena": int(tool["cena"]),
			"dzial": "NARZĘDZIA",
			"pasuje": "warsztat",
		})
	return wynik


## Mandat jak w Polsce (limit domyślnie 50 km/h): do +5 km/h bez mandatu,
## do +20 -> 200 zł, do +30 -> 400 zł, powyżej -> 800 zł.
static func fine_for_speed(speed_kmh: float, limit: float = 50.0) -> int:
	var ponad: float = speed_kmh - limit
	if ponad <= 5.0:
		return 0
	if ponad <= 20.0:
		return 200
	if ponad <= 30.0:
		return 400
	return 800


## Zdolność kredytowa: poziom 1 = 1000 zł, 3 = 3000 zł, 5 = 5000 zł.
static func loan_limit(level: int) -> int:
	if level >= 5:
		return 5000
	if level >= 3:
		return 3000
	if level >= 1:
		return 1000
	return 0


## Całkowita kwota do oddania: pożyczka + 10% odsetek.
static func loan_total(amount: int) -> int:
	return int(round(float(amount) * 1.1))


## Cena sprzedaży sąsiadowi: wartość bazowa auta + ulepszenia/przeróbka
## + 300 zł za czyste auto + 500 zł bonusu za ulubiony kolor sąsiada.
static func sale_price(car_id: String, clean: bool, color_match: bool, upgrades_value: int) -> int:
	var baza: int = 0
	if CARS.has(car_id):
		var car: Dictionary = CARS[car_id]
		baza = int(car["wartosc"])
	var cena: int = baza + upgrades_value
	if clean:
		cena += 300
	if color_match:
		cena += 500
	return cena


## Czy sąsiad kupi auto? "" = kupuje, inaczej powód odmowy po polsku.
## car: {kolor, czyste, ma: {opony_terenowe, neony, silnik, plug},
##       poziom, dlug, cena}
static func neighbor_refusal(neighbor: Dictionary, car: Dictionary) -> String:
	if not bool(car.get("czyste", false)):
		return "Nie kupię, auto jest brudne!"
	var lubiany_kolor: String = str(neighbor.get("kolor", ""))
	if str(car.get("kolor", "")) != lubiany_kolor:
		return "Nie lubię tego koloru, wolę " + lubiany_kolor + "."
	var ma: Dictionary = car.get("ma", {})
	var chce: String = str(neighbor.get("chce", ""))
	if chce != "" and not bool(ma.get(chce, false)):
		match chce:
			"neony":
				return "Brakuje neonów! Chcę auto z neonami LED."
			"plug":
				return "Brakuje pługa śnieżnego!"
			"opony_terenowe":
				return "Brakuje opon terenowych!"
			"silnik":
				return "Za słaby silnik! Chcę mocniejszy silnik."
			_:
				return "Brakuje mi czegoś w tym aucie."
	var min_poziom: int = int(neighbor.get("min_poziom", 1))
	if int(car.get("poziom", 1)) < min_poziom:
		return "Auto ma za niski poziom — chcę co najmniej poziom %d." % min_poziom
	if bool(neighbor.get("bez_dlugu", false)) and int(car.get("dlug", 0)) > 0:
		return "Nie kupię auta z długiem!"
	var budzet: int = int(neighbor.get("budzet", 0))
	if int(car.get("cena", 0)) > budzet:
		return "Za drogo! Mój budżet to %d zł." % budzet
	return ""


## Losowy kontrakt bez końca: {nazwa, nagroda, cel}.
## Nagroda rośnie z poziomem gracza.
static func make_contract(rng: RandomNumberGenerator, level: int) -> Dictionary:
	var los: RandomNumberGenerator = rng
	if los == null:
		los = RandomNumberGenerator.new()
		los.randomize()
	var szablony: Array = [
		{"nazwa": "Odśnieżanie ulic", "cel": "Odśnież pługiem %d oznaczonych ulic", "baza": 500},
		{"nazwa": "Dostawa paczek", "cel": "Dowieź %d paczek pod wskazane adresy", "baza": 350},
		{"nazwa": "Przewóz pasażerów", "cel": "Przewieź taksówką %d pasażerów", "baza": 400},
		{"nazwa": "Holowanie aut", "cel": "Odholuj lawetą %d zepsutych aut", "baza": 600},
		{"nazwa": "Dostawa jedzenia", "cel": "Sprzedaj z food trucka %d porcji jedzenia", "baza": 450},
		{"nazwa": "Przewóz zakupów", "cel": "Przewieź sąsiadom zakupy ze sklepu %d razy", "baza": 300},
		{"nazwa": "Mycie aut", "cel": "Umyj %d aut sąsiadów zestawem do mycia", "baza": 280},
		{"nazwa": "Wymiana kół", "cel": "Wymień koła w %d autach (lewarek + klucz do kół)", "baza": 420},
		{"nazwa": "Przewóz mebli", "cel": "Przewieź przyczepą %d mebli", "baza": 480},
		{"nazwa": "Nocna dostawa", "cel": "Zrób %d nocnych dostaw ze światłami LED", "baza": 380},
		{"nazwa": "Odśnieżanie podjazdów", "cel": "Odśnież łopatą %d podjazdów sąsiadów", "baza": 320},
		{"nazwa": "Dostawa kwiatów", "cel": "Dowieź %d bukietów kwiatów", "baza": 300},
	]
	var szablon: Dictionary = szablony[los.randi_range(0, szablony.size() - 1)]
	var ilosc: int = los.randi_range(2, 6)
	var nagroda: int = int(szablon["baza"]) + maxi(0, level - 1) * 100 + los.randi_range(0, 20) * 10
	return {
		"nazwa": str(szablon["nazwa"]),
		"nagroda": nagroda,
		"cel": str(szablon["cel"]) % ilosc,
	}
