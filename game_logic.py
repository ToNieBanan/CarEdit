"""Logika gry CarEdit (bez silnika 3D) — testowalna w --self-test i unittest."""
from __future__ import annotations

import json
import random
from dataclasses import dataclass, field, asdict
from pathlib import Path

# ---------------------------------------------------------------- narzędzia
TOOLS = {
    "srubokret":   {"name": "Śrubokręt",            "price": 30,  "basic": True},
    "klucze":      {"name": "Klucze nasadowe/oczkowe", "price": 150, "basic": True},
    "lewarek":     {"name": "Lewarek (podnośnik)",  "price": 180, "basic": True},
    "klucz_do_kol": {"name": "Klucz do kół",        "price": 80,  "basic": True},
    "wiertarka":   {"name": "Wiertarka",            "price": 250, "basic": False},
    "mlotek":      {"name": "Młotek",               "price": 40,  "basic": False},
    "szczypce":    {"name": "Szczypce",             "price": 50,  "basic": False},
    "tasma":       {"name": "Taśma miernicza",      "price": 25,  "basic": False},
    "poziomica":   {"name": "Poziomica",            "price": 60,  "basic": False},
    "kable":       {"name": "Zestaw kabli i złączek", "price": 70, "basic": False},
    "tester":      {"name": "Tester / sprawdzenie", "price": 120,  "basic": False},
    "lopata_snieg": {"name": "Łopata do odśnieżania", "price": 60, "basic": False},
    "szpadel":     {"name": "Szpadel (do błota)",    "price": 70, "basic": False},
    "mycie":       {"name": "Zestaw do mycia auta",   "price": 40, "basic": False},
}
# narzędzia terenowe/pomocnicze — nie pokazujemy ich na pasku montażu w garażu
NON_INSTALL_TOOLS = {"lopata_snieg", "szpadel", "mycie"}
BASIC_TOOLS = [k for k, v in TOOLS.items() if v["basic"]]
BASIC_SET_PRICE = sum(TOOLS[k]["price"] for k in BASIC_TOOLS)  # 440
WORKBENCH_PRICE = 250
WORKBENCH_PRO_PRICE = 900
START_MONEY = 1000  # starcza na stół (250), podstawowe narzędzia (440) i łopatę (60)

# ---------------------------------------------------------------- śnieg/błoto, policja
SPEED_LIMIT_KMH = 50
FINE_AMOUNT = 200          # mandat bazowy (widełki jak w Polsce: patrz fine_amount)


def fine_amount(speed_kmh: float) -> int:
    """Mandat jak w prawdziwym życiu: im większe przekroczenie, tym drożej.
    Do 20 km/h ponad limit = 200 zł, do 30 = 400 zł, więcej = 800 zł."""
    over = speed_kmh - SPEED_LIMIT_KMH
    if over <= 20:
        return 200
    if over <= 30:
        return 400
    return 800
# ---------------------------------------------------------------- kamera FPP
VIEW_FPP = "fpp"                    # z pierwszej osoby (domyślna)
VIEW_THIRD = "trzecia"              # kamera za autem / postacią
DEFAULT_VIEW = VIEW_FPP
LOOK_PITCH_LIMIT = 62.0             # rozglądanie myszką w górę/dół (stopnie)
DRIVER_YAW_LIMIT = 125.0            # kierowca może obejrzeć się na boki/tył


def toggle_view(view: str) -> str:
    """Klawisz V / F5: FPP <-> kamera za autem/postacią."""
    return VIEW_THIRD if view == VIEW_FPP else VIEW_FPP


def clamp_look_pitch(pitch: float) -> float:
    return max(-LOOK_PITCH_LIMIT, min(LOOK_PITCH_LIMIT, pitch))


def clamp_driver_yaw(yaw: float) -> float:
    """Obrót głowy kierowcy względem przodu auta (nie kręci się w kółko)."""
    return max(-DRIVER_YAW_LIMIT, min(DRIVER_YAW_LIMIT, yaw))


def should_lock_mouse(view: str, menu_open: bool, released: bool = False,
                      screenshot: bool = False) -> bool:
    """Myszka złapana tylko w FPP w grze; menu i Esc ją zwalniają."""
    return view == VIEW_FPP and not menu_open and not released and not screenshot


ROADSIDE_HELP_PRICE = 250  # pomoc drogowa, gdy zakopiesz się bez łopaty
DIG_CLICKS = 4             # ile razy trzeba kopać łopatą, żeby wyjechać
HAZARDS = {
    "snieg": {"name": "głęboki śnieg", "tool": "lopata_snieg"},
    "bloto": {"name": "błoto", "tool": "szpadel"},
}

# ---------------------------------------------------------------- ulepszenia i auta
UPGRADES = {
    "naprawa_silnika": {"name": "Naprawa silnika grata", "price": 700,
               "desc": "grat odpala za pierwszym razem, nie gaśnie i mniej dymi"},
    "blacharka": {"name": "Blacharka i usuwanie rdzy", "price": 600,
               "desc": "wgniecenia, rysy i rdza znikają — auto wygląda jak nowe"},
    "silnik": {"name": "Mocniejszy silnik", "price": 1800,
               "desc": "auto jedzie szybciej i lepiej przyspiesza"},
    "opony":  {"name": "Nowe opony (zimowe/terenowe)", "price": 1200,
               "desc": "zamiast zużytych opon: lepsza przyczepność, mniej zakopywania"},
}
# Progresja aut: ZACZYNASZ OD GRATA (stary benzyniak), zarabiasz, naprawiasz,
# sprzedajesz sąsiadowi i kupujesz lepsze — aż do elektryka jak Tesla.
CARS = {
    "grat":   {"name": "Golfik 1.2 (stary grat)", "price": 0, "max_speed": 17, "accel": 7,
               "grip": 0.65, "electric": False, "tank_liters": 35,
               "desc": "stary benzyniak: rdza, wgniecenia, zużyte opony, "
                       "czasem gaśnie i nie odpala za pierwszym razem"},
    "volt":   {"name": "Teslo Model 3", "price": 12000, "max_speed": 27, "accel": 16,
               "grip": 1.0, "electric": True, "battery_kwh": 60, "range_km": 400,
               "desc": "elektryczny sedan jak Tesla: cichy, bateria i zasięg "
                       "na ekranie, ładowanie na ładowarce"},
    "pickup": {"name": "Fordzik Pickup 4x4", "price": 18000, "max_speed": 25, "accel": 15,
               "grip": 2.2, "electric": True, "battery_kwh": 75, "range_km": 450,
               "desc": "elektryczna terenówka — prawie nie zakopuje się w śniegu/błocie"},
    "gt":     {"name": "Porsze GT", "price": 26000, "max_speed": 34, "accel": 21,
               "grip": 0.9, "electric": True, "battery_kwh": 80, "range_km": 480,
               "desc": "sportowy elektryk — bardzo szybki (uważaj na policję!)"},
    "custom": {"name": "Twoje auto z garażu", "price": 0, "max_speed": 26, "accel": 15,
               "grip": 1.0, "electric": False, "tank_liters": 40,
               "battery_kwh": 65, "range_km": 420,
               "desc": "auto zbudowane przez ciebie od zera z części"},
}
START_CAR = "grat"
# Skrzynia automatyczna P R N D i energia (paliwo / bateria)
GEARS = ("P", "R", "N", "D")
FUEL_PRICE_PER_LITER = 6.50       # benzyna jak IRL
CHARGE_PRICE_PER_KWH = 1.80       # ładowanie elektryka jak IRL
LOW_ENERGY_PCT = 15               # poniżej: komunikat i słabsze przyspieszenie


def shift_gear(current: str, target: str, speed_kmh: float) -> tuple[bool, str, str]:
    """Zmiana biegu automatu. Zwraca (ok, nowy bieg, komunikat PL).
    P tylko na postoju, R/D nie przełączysz w szybkiej jeździe w drugą stronę."""
    if target not in GEARS:
        return False, current, "Nie ma takiego biegu. Biegi: P R N D (klawisze 1-4)."
    if target == current:
        return True, current, f"Bieg {target}."
    if target == "P" and abs(speed_kmh) > 2:
        return False, current, "P (parkowanie) włączysz tylko, gdy auto stoi!"
    if target == "R" and speed_kmh > 8:
        return False, current, "Najpierw się zatrzymaj, potem włącz R (wsteczny)!"
    if target == "D" and speed_kmh < -8:
        return False, current, "Najpierw się zatrzymaj, potem włącz D (do przodu)!"
    names = {"P": "P — parkowanie", "R": "R — wsteczny",
             "N": "N — luz", "D": "D — jazda do przodu"}
    return True, target, f"Bieg: {names[target]}."


def gear_allows_drive(gear: str, engine_on: bool, forward: bool) -> bool:
    """Bez D auto nie jedzie do przodu, bez R nie cofa, P/N = stoi, silnik
    musi być odpalony (przycisk START / klawisz I)."""
    if not engine_on:
        return False
    return gear == "D" if forward else gear == "R"

# ---------------------------------------------------------------- sąsiedzi: dorabianie
NEIGHBOUR_JOBS = {
    "snieg_podjazd": {"name": "Odśnież podjazd sąsiada", "pay": 200, "xp": 20,
                      "tools": ["lopata_snieg"], "clicks": 4,
                      "desc": "Łopatą do odśnieżania odkop podjazd (E x4 przy domu)."},
    "zakupy": {"name": "Przewieź sąsiadowi zakupy", "pay": 180, "xp": 20,
               "tools": [], "clicks": 0,
               "desc": "Jedź do sklepu po zakupy i wróć z nimi do sąsiada."},
    "mycie": {"name": "Umyj auto sąsiada", "pay": 120, "xp": 15,
              "tools": ["mycie"], "clicks": 4,
              "desc": "Zestawem do mycia umyj auto sąsiada (E x4 przy domu)."},
    "kolo": {"name": "Wymień koło w aucie sąsiada", "pay": 300, "xp": 30,
             "tools": ["lewarek", "klucz_do_kol"], "clicks": 3,
             "desc": "Lewarek + klucz do kół: podnieś auto, odkręć i dokręć koło (E x3)."},
}

# ---------------------------------------------------------------- sprzedaż auta sąsiadowi
# Kolory lakieru (rgb do grafiki 3D). Auto startowe jest czerwone,
# pickup niebieski, GT żółte — ale każde auto można przemalować w sklepie.
CAR_COLORS = {
    "czerwony":     {"name": "czerwony",     "rgb": (196, 24, 36)},
    "niebieski":    {"name": "niebieski",    "rgb": (36, 70, 190)},
    "zolty":        {"name": "żółty",        "rgb": (245, 180, 20)},
    "zielony":      {"name": "zielony",      "rgb": (34, 150, 70)},
    "czarny":       {"name": "czarny",       "rgb": (26, 26, 32)},
    "bialy":        {"name": "biały",        "rgb": (238, 240, 244)},
    "pomaranczowy": {"name": "pomarańczowy", "rgb": (245, 120, 20)},
    "fioletowy":    {"name": "fioletowy",    "rgb": (130, 60, 200)},
    "szary":        {"name": "szary (wypłowiały)", "rgb": (118, 124, 132)},
}
DEFAULT_CAR_COLOR = {"grat": "szary", "volt": "czerwony",
                     "pickup": "niebieski", "gt": "zolty", "custom": "zielony"}
REPAINT_PRICE = 1800        # lakierowanie auta w sklepie (z myciem)
CAR_WASH_PRICE = 40
CAR_WASH_PREMIUM_PRICE = 60  # program premium z woskiem — auto dłużej czyste        # myjnia samochodowa na mapie
# Ceny sprzedaży: grat tani, elektryk drogi (jak IRL)
CAR_BASE_VALUE = {"grat": 900, "volt": 9500, "pickup": 15000, "gt": 22000, "custom": 16000}
UPGRADE_VALUE = {"naprawa_silnika": 600, "blacharka": 550,
                 "silnik": 1400, "opony": 900}
CLEAN_BONUS = 300          # czyste auto jest warte więcej
# Kolor sąsiada dokłada do ceny (lakierowanie 1800 opłaca się przy drogich
# autach; przy gracie sąsiad dopłaca mniej, bo auto jest tanie)
COLOR_MATCH_BONUS = {"grat": 500, "volt": 2200, "pickup": 2200, "gt": 2200, "custom": 2200}

# Czego sąsiad może wymagać od auta (feature -> opis po polsku)
CAR_FEATURES = {
    "neony": "neony LED",
    "plug": "pług śnieżny",
    "opony_terenowe": "opony terenowe",
    "silnik": "mocniejszy silnik",
}

# Każdy sąsiad ma stałe preferencje i budżet. Sąsiad NIE zawsze kupuje:
# ogląda auto i jak coś mu się nie podoba, mówi dokładnie co — gracz może
# to zmienić (umyć, przemalować, dokupić ulepszenie) i pokazać auto jeszcze raz.
NEIGHBOUR_PREFS = [
    {"name": "Pan Marek", "budget": 7000, "color": "niebieski", "clean": True,
     "feature": "opony_terenowe", "no_debt": False, "min_car_level": 1},
    {"name": "Pani Zosia", "budget": 3500, "color": "zolty", "clean": True,
     "feature": "neony", "no_debt": False, "min_car_level": 1},
    {"name": "Pan Tomek", "budget": 26000, "color": "czarny", "clean": True,
     "feature": "silnik", "no_debt": True, "min_car_level": 1},
    {"name": "Pani Ania", "budget": 9000, "color": "czerwony", "clean": True,
     "feature": "plug", "no_debt": False, "min_car_level": 2},
]

# ---------------------------------------------------------------- zadania
# steps: (narzędzie, opis czynności jak w prawdziwym warsztacie)
TASKS = {
    "plug": {
        "name": "Zamień auto w pług śnieżny",
        "part": "Pług śnieżny",
        "part_price": 600,
        "reward": 1600,
        "xp": 60,
        "work_name": "Odśnież oznaczoną drogę",
        "checkpoints": 5,
        "steps": [
            ("lewarek", "Podnieś przód auta lewarkiem i postaw na kobyłkach"),
            ("klucze", "Odkręć osłonę zderzaka kluczem nasadowym"),
            ("wiertarka", "Wywierć otwory w mocowaniu ramy pługa"),
            ("klucze", "Przykręć ramę pługa śrubami (klucz oczkowy)"),
            ("poziomica", "Ustaw lemiesz pługa prosto poziomicą"),
            ("szczypce", "Załóż zawleczki zabezpieczające szczypcami"),
            ("tester", "Sprawdź dokręcenie i zrób test podnoszenia pługa"),
        ],
    },
    "neon": {
        "name": "Zamontuj neony i światła LED",
        "part": "Zestaw neonów LED",
        "part_price": 300,
        "reward": 1050,
        "xp": 60,
        "work_name": "Nocna dostawa — przejedź trasę ze światłami",
        "checkpoints": 5,
        "steps": [
            ("tasma", "Odmierz taśmą miejsca na listwy LED"),
            ("wiertarka", "Wywierć otwory pod uchwyty listew"),
            ("srubokret", "Przykręć listwy LED śrubokrętem"),
            ("szczypce", "Zdejmij izolację z końcówek kabli szczypcami"),
            ("kable", "Podłącz przewody i złączki do akumulatora"),
            ("tester", "Sprawdź testerem, czy wszystkie neony świecą"),
        ],
    },
    "teren": {
        "name": "Opony terenowe + lift zawieszenia",
        "part": "Opony terenowe i zestaw liftu",
        "part_price": 800,
        "reward": 1900,
        "xp": 70,
        "work_name": "Przewieź paczki po wyboistej trasie",
        "checkpoints": 5,
        "steps": [
            ("lewarek", "Podnieś auto lewarkiem i zabezpiecz kobyłkami"),
            ("klucz_do_kol", "Odkręć koła kluczem do kół"),
            ("klucze", "Zamontuj podkładki liftu kluczami nasadowymi"),
            ("mlotek", "Dobij sworznie młotkiem (delikatnie!)"),
            ("klucz_do_kol", "Załóż opony terenowe i dokręć koła na krzyż"),
            ("poziomica", "Sprawdź poziomicą, czy auto stoi równo"),
            ("tester", "Sprawdź ciśnienie w oponach i zrób test"),
        ],
    },
}

TUTORIAL = [
    "Samouczek 1/5: Jedź do sklepu (strzałka pokazuje drogę).",
    "Samouczek 2/5: W sklepie kup STÓŁ WARSZTATOWY (podjedź i naciśnij E).",
    "Samouczek 3/5: Kup PODSTAWOWE NARZĘDZIA (śrubokręt, klucze, lewarek, klucz do kół).",
    "Samouczek 4/5: Wróć do garażu i postaw stół warsztatowy (E w garażu).",
    "Samouczek 5/5: Wybierz pierwsze zadanie z listy!",
]


# ------------------------------------------------- wizyta u sąsiada (pukanie)
# Gracz podchodzi pieszo do drzwi i puka (E): animacja pukania, drzwi się
# otwierają, sąsiad wychodzi, macha i mówi w chmurce nad głową. Dopiero
# wtedy otwiera się menu pracy/sprzedaży. Po rozmowie sąsiad wraca do domu.
VISIT_DURATIONS = {"knocking": 1.5, "door_opening": 0.9, "coming_out": 2.6,
                   "returning": 2.6, "door_closing": 0.9}
VISIT_GREETINGS = ["Dzień dobry! Już wychodzę!", "Cześć! Co tam u ciebie?",
                   "Dzień dobry, sąsiedzie!", "Hej! Miło cię widzieć!"]


@dataclass
class NeighbourVisit:
    """Stan rozmowy z sąsiadem: pukanie -> drzwi -> wyjście -> menu ->
    oględziny auta -> powrót do domu. Czysta logika, animuje ją caredit.py."""
    neighbour_id: int
    stage: str = "idle"      # idle/knocking/door_opening/coming_out/talking/
                             # watching/inspecting/returning/door_closing
    timer: float = 0.0
    line: str = ""           # tekst w chmurce nad głową sąsiada
    inspection_lines: list = field(default_factory=list)
    inspection_index: int = 0
    inspection_seconds: float = 2.4

    @property
    def menu_ready(self) -> bool:
        return self.stage == "talking"

    @property
    def busy(self) -> bool:
        """Animacja w toku — gracz nie jeździ i nie otwiera innych menu."""
        return self.stage in ("knocking", "door_opening", "coming_out",
                              "inspecting", "returning", "door_closing")

    @property
    def neighbour_out(self) -> bool:
        return self.stage in ("coming_out", "talking", "watching",
                              "inspecting", "returning")

    def knock(self) -> bool:
        if self.stage != "idle":
            return False
        self.stage, self.timer = "knocking", 0.0
        self.line = "Puk, puk!"
        return True

    def start_inspection(self, lines: list) -> None:
        self.stage, self.timer = "inspecting", 0.0
        self.inspection_lines = list(lines)
        self.inspection_index = 0
        self.line = self.inspection_lines[0] if lines else ""

    def finish_inspection(self, line: str = "") -> None:
        self.stage, self.timer = "talking", 0.0
        if line:
            self.line = line

    def watch_job(self, line: str = "Powodzenia! Będę patrzeć, jak pracujesz.") -> None:
        self.stage, self.timer = "watching", 0.0
        self.line = line

    def say(self, line: str) -> None:
        self.line = line

    def go_home(self, line: str = "Do zobaczenia!") -> None:
        if self.stage in ("talking", "watching", "inspecting"):
            self.stage, self.timer = "returning", 0.0
            self.line = line

    def update(self, dt: float) -> str | None:
        """Przesuwa animację; zwraca nowy etap, gdy się zmienił (inaczej None)."""
        if self.stage == "inspecting":
            self.timer += dt
            if self.timer >= self.inspection_seconds:
                self.timer = 0.0
                self.inspection_index += 1
                if self.inspection_index >= len(self.inspection_lines):
                    self.stage = "talking"
                    return "talking"
                self.line = self.inspection_lines[self.inspection_index]
                return "inspection_line"
            return None
        duration = VISIT_DURATIONS.get(self.stage)
        if duration is None:
            return None
        self.timer += dt
        if self.timer < duration:
            return None
        self.timer = 0.0
        nxt = {"knocking": "door_opening", "door_opening": "coming_out",
               "coming_out": "talking", "returning": "door_closing",
               "door_closing": "idle"}[self.stage]
        self.stage = nxt
        if nxt == "door_opening":
            self.line = VISIT_GREETINGS[self.neighbour_id % len(VISIT_GREETINGS)]
        elif nxt == "coming_out":
            self.line = "Już idę!"
        elif nxt == "talking":
            pref = NEIGHBOUR_PREFS[self.neighbour_id]
            self.line = f"Cześć! Jestem {pref['name']}. W czym mogę pomóc?"
        elif nxt == "idle":
            self.line = ""
        return nxt


# ------------------------------------------------- dialog z sąsiadem
# Po zapukaniu sąsiad wychodzi i gracz wybiera pytanie z przycisków:
# kupno auta / praca (TAK albo NIE) / darowizna (mega mała szansa).
NEIGHBOUR_WORK_CHANCE = 0.65     # szansa, że sąsiad ma dziś pracę
DONATION_CHANCE = 0.05           # mega mała szansa na darowiznę
DONATION_MIN, DONATION_MAX = 20, 100
DONATION_COOLDOWN = 180.0        # s — nie da się spamować pytaniem
WORK_ANSWER_COOLDOWN = 90.0      # s — ta sama odpowiedź o pracy


def ask_neighbour_work(rng: random.Random | None = None) -> bool:
    """„Czy masz dla mnie pracę?” — sąsiad odpowiada TAK albo NIE."""
    return (rng or random).random() < NEIGHBOUR_WORK_CHANCE


def ask_donation(rng: random.Random | None = None) -> int:
    """„Czy dasz darowiznę?” — zwykle 0, rzadko (5%) mała kwota 20-100 zł."""
    r = rng or random
    if r.random() >= DONATION_CHANCE:
        return 0
    return r.randint(DONATION_MIN, DONATION_MAX)


# ------------------------------------------------- bank i pożyczka
# Jak w IRL: umowa, oprocentowanie 10% łącznie, rata co dzień gry,
# termin 7 dni gry (dzień gry = 3 minuty), odsetki karne po terminie.
LOAN_AMOUNTS = (1000, 3000, 5000)
LOAN_INTEREST = 0.10            # 10% łącznie od kwoty
LOAN_TERM_DAYS = 7
GAME_DAY_SECONDS = 180.0        # 1 dzień gry = 3 minuty prawdziwego czasu
LOAN_LATE_DAILY = 0.02          # odsetki karne: +2% długu za dzień spóźnienia


def loan_limit(level: int) -> int:
    """Zdolność kredytowa: limit rośnie z poziomem (1000 zł na poziom)."""
    return min(5000, 1000 * max(1, level))


def loan_offer(amount: int) -> dict:
    """Warunki umowy: kwota, koszt, rata dzienna, termin."""
    total = round(amount * (1 + LOAN_INTEREST))
    return {"amount": amount, "total": total, "cost": total - amount,
            "installment": -(-total // LOAN_TERM_DAYS),
            "term_days": LOAN_TERM_DAYS}


# ---------------------------------------------------------- katalog przeróbek
# Ok. 100+ opcji: typy przeróbek × modele aut. Każda ma cenę, wymagany
# poziom, narzędzia, pracę zarobkową i bonus do ceny sprzedaży.
# Po przeróbce gracz wybiera: pracować przeróbką ALBO sprzedać auto drożej.
_CONVERSION_TYPES = [
    # (nazwa, kategoria, cena bazowa, poziom, praca, zarobek za zlecenie, wizual)
    ("Pług śnieżny", "Praca", 900, 1, "odśnieżanie dróg", 420, "plug"),
    ("Neony LED", "Wygląd", 650, 1, "pokazy świetlne", 260, "neon"),
    ("Lift terenowy 4x4", "Teren", 1400, 2, "holowanie z błota", 520, "teren"),
    ("Taksówka", "Praca", 1600, 2, "wożenie pasażerów", 480, "sign"),
    ("Radiowóz policyjny", "Służby", 2600, 4, "patrole po mieście", 760, "sign"),
    ("Karetka", "Służby", 3200, 5, "przewóz pacjentów", 900, "sign"),
    ("Dostawczak", "Praca", 1800, 2, "rozwożenie paczek", 540, "sign"),
    ("Kamper", "Podróże", 2800, 3, "wynajem kampera turystom", 820, "sign"),
    ("Drift", "Sport", 2200, 3, "pokazy driftu", 700, "neon"),
    ("Rajdówka", "Sport", 3000, 4, "rajdy po szutrze", 880, "teren"),
    ("Monster truck", "Teren", 5200, 6, "pokazy monster trucków", 1400, "teren"),
    ("Limuzyna", "Wygląd", 4600, 5, "wożenie gości na wesela", 1250, "sign"),
    ("Food truck", "Praca", 3400, 3, "sprzedaż jedzenia", 950, "sign"),
    ("Laweta", "Praca", 3000, 3, "holowanie aut", 900, "sign"),
    ("Śmieciarka", "Praca", 2600, 3, "wywóz śmieci", 780, "sign"),
    ("Wóz strażacki", "Służby", 4800, 6, "akcje gaśnicze", 1350, "sign"),
    ("Kabriolet", "Wygląd", 2400, 3, "przejażdżki kabrioletem", 650, "sign"),
    ("Wyścigówka torowa", "Sport", 4200, 5, "wyścigi na torze", 1200, "neon"),
    ("Terenówka expedition", "Teren", 3600, 4, "wyprawy w teren", 1000, "teren"),
    ("Przyczepa kempingowa", "Podróże", 1500, 2, "wynajem przyczepy", 460, "sign"),
    ("Bagażnik dachowy + box", "Podróże", 700, 1, "przewóz bagaży", 280, "sign"),
    ("Światła LED off-road", "Teren", 800, 1, "nocne wyprawy", 320, "neon"),
    ("Wydech sportowy", "Sport", 1100, 2, "pokazy dźwięku wydechu", 400, "sign"),
    ("Turbo / większa moc", "Sport", 2800, 4, "szybkie dostawy ekspresowe", 850, "sign"),
    ("Felgi sportowe", "Wygląd", 1300, 2, "sesje zdjęciowe auta", 420, "sign"),
    ("Przyciemniane szyby", "Wygląd", 600, 1, "prywatne przewozy VIP", 300, "sign"),
    ("Spoiler GT", "Sport", 1000, 2, "pokazy tuningowe", 380, "neon"),
    ("Dokładki i bodykit", "Wygląd", 1700, 3, "zloty tuningowe", 560, "neon"),
    ("Malowanie specjalne", "Wygląd", 1500, 2, "reklama na aucie", 500, "sign"),
    ("Dźwig / HDS", "Praca", 4400, 5, "podnoszenie ciężarów", 1250, "sign"),
    ("Pług + solarka", "Praca", 1900, 3, "odśnieżanie i posypywanie dróg", 680, "plug"),
    ("Auto nauki jazdy", "Praca", 1400, 2, "lekcje jazdy", 520, "sign"),
    ("Kurier ekspresowy", "Praca", 1200, 1, "ekspresowe paczki", 430, "sign"),
    ("Auto lodówka", "Praca", 2300, 3, "dostawy mrożonek", 720, "sign"),
    ("Mobilny warsztat", "Praca", 2700, 4, "naprawy u klientów", 860, "sign"),
    ("Auto ślubne", "Wygląd", 2000, 3, "wożenie pary młodej", 900, "sign"),
]
CONVERSION_CATEGORIES = sorted({t[1] for t in _CONVERSION_TYPES})
CONVERSIONS = {}
for _type_name, _cat, _base, _lvl, _job, _pay, _visual in _CONVERSION_TYPES:
    for _car_id, _car in CARS.items():
        if _car_id == "custom":
            continue
        _cid = f"{_type_name.lower().replace(' ', '_').replace('/', '')}__{_car_id}"
        _mult = {"grat": 0.7, "volt": 1.0, "pickup": 1.25, "gt": 1.5}[_car_id]
        CONVERSIONS[_cid] = {
            "id": _cid,
            "name": f"{_type_name} — {_car['name']}",
            "type": _type_name, "category": _cat, "car": _car_id,
            "price": int(_base * _mult),
            "level": _lvl,
            "tools": ["klucze", "wiertarka"] if _lvl >= 3 else ["klucze"],
            "job": _job, "job_pay": int(_pay * _mult),
            "value_bonus": int(_base * _mult * 1.35),
            "visual": _visual,
        }


def search_conversions(query: str = "", category: str = "") -> list:
    """Wyszukiwanie w katalogu przeróbek (nazwa/kategoria)."""
    q = query.strip().lower()
    out = []
    for conv in CONVERSIONS.values():
        if category and conv["category"] != category:
            continue
        if q and q not in conv["name"].lower() and q not in conv["job"].lower():
            continue
        out.append(conv)
    return sorted(out, key=lambda c: (c["category"], c["price"]))


# ---------------------------------------------------------- budowa auta od zera
BUILD_PARTS = {
    "karoseria_hatchback": {"name": "Karoseria hatchback", "price": 2500, "level": 2,
                            "tools": ["spawarka"], "stage": "karoseria"},
    "karoseria_sedan": {"name": "Karoseria sedan", "price": 3200, "level": 2,
                        "tools": ["spawarka"], "stage": "karoseria"},
    "karoseria_pickup": {"name": "Karoseria pickup", "price": 3800, "level": 3,
                         "tools": ["spawarka"], "stage": "karoseria"},
    "karoseria_sportowa": {"name": "Karoseria sportowa", "price": 5200, "level": 4,
                           "tools": ["spawarka"], "stage": "karoseria"},
    "silnik_benzyna_slaby": {"name": "Silnik benzynowy słaby 1.2", "price": 1800,
                             "level": 2, "tools": ["klucze", "lewarek"], "stage": "silnik"},
    "silnik_benzyna_mocny": {"name": "Silnik benzynowy mocny 2.0 turbo", "price": 4200,
                             "level": 4, "tools": ["klucze", "lewarek"], "stage": "silnik"},
    "silnik_elektryczny": {"name": "Silnik elektryczny z baterią", "price": 6500,
                           "level": 5, "tools": ["klucze", "tester"], "stage": "silnik"},
    "skrzynia_automat": {"name": "Skrzynia automatyczna P R N D", "price": 1600,
                         "level": 2, "tools": ["klucze"], "stage": "skrzynia"},
    "kola_felgi_opony": {"name": "Koła z felgami i oponami (4 szt.)", "price": 1400,
                         "level": 1, "tools": ["klucze"], "stage": "kola"},
    "hamulce": {"name": "Hamulce (tarcze + zaciski)", "price": 900, "level": 2,
                "tools": ["klucze"], "stage": "hamulce"},
    "zawieszenie": {"name": "Zawieszenie", "price": 1100, "level": 2,
                    "tools": ["klucze", "lewarek"], "stage": "zawieszenie"},
    "wnetrze": {"name": "Wnętrze (fotele, kierownica, zegary)", "price": 1300,
                "level": 2, "tools": ["wiertarka"], "stage": "wnetrze"},
    "swiatla": {"name": "Światła przód/tył LED", "price": 600, "level": 1,
                "tools": ["tester"], "stage": "swiatla"},
    "szyby": {"name": "Szyby", "price": 700, "level": 1,
              "tools": ["szczypce"], "stage": "szyby"},
    "wydech": {"name": "Wydech", "price": 550, "level": 1,
               "tools": ["klucze"], "stage": "wydech"},
    "akumulator": {"name": "Akumulator", "price": 350, "level": 1,
                   "tools": ["klucze"], "stage": "akumulator"},
    "chlodnica": {"name": "Chłodnica", "price": 500, "level": 2,
                  "tools": ["klucze", "szczypce"], "stage": "chlodnica"},
}
BUILD_STAGES = ["karoseria", "zawieszenie", "kola", "hamulce", "silnik",
                "skrzynia", "chlodnica", "wydech", "akumulator", "wnetrze",
                "swiatla", "szyby"]
BUILD_STAGE_NAMES = {
    "karoseria": "Karoseria na kozłach", "zawieszenie": "Zawieszenie",
    "kola": "Koła z felgami i śrubami", "hamulce": "Hamulce",
    "silnik": "Silnik", "skrzynia": "Skrzynia automatyczna",
    "chlodnica": "Chłodnica", "wydech": "Wydech", "akumulator": "Akumulator",
    "wnetrze": "Wnętrze i zegary", "swiatla": "Światła", "szyby": "Szyby",
}
# Spawarka to nowe narzędzie do budowy od zera
TOOLS.setdefault("spawarka", {"name": "Spawarka", "price": 800, "basic": False})

# Kontrakty bez końca: losowe zlecenia, rosnące nagrody — gra się nie kończy
CONTRACT_KINDS = [
    ("Odśnież parking pod sklepem", "plug"), ("Zawieź pasażera na dworzec", "sign"),
    ("Dostarcz paczki do sąsiadów", "sign"), ("Holuj zepsute auto do garażu", "sign"),
    ("Sprzedaj jedzenie na rynku", "sign"), ("Przewieź meble do nowego domu", "sign"),
    ("Zawieź turystów nad jezioro", "sign"), ("Dostarcz części do warsztatu", "sign"),
    ("Odśnież drogę do banku", "plug"), ("Zawieź zakupy starszej pani", "sign"),
    ("Przewieź rowery na wycieczkę", "sign"), ("Dostarcz kwiaty na wesele", "sign"),
]


def generate_contract(level: int, done: int,
                      rng: random.Random | None = None) -> dict:
    """Nowe losowe zlecenie. Nagroda rośnie z poziomem i liczbą kontraktów."""
    r = rng or random
    name, _visual = r.choice(CONTRACT_KINDS)
    pay = int((220 + level * 60 + done * 12) * r.uniform(0.9, 1.5))
    return {"name": name, "pay": pay, "xp": 25 + level * 5}



# ------------------------------------------------- mega sklep, kradzież, komornik
SHOP_DEPARTMENTS = ["SILNIKI", "KOŁA I OPONY", "HAMULCE", "WNĘTRZE",
                    "NARZĘDZIA", "LAKIERY", "ELEKTRYKA", "KAROSERIE"]
# Części na półkach sklepu: dział -> (akcja, nazwa, cena)
SHOP_SHELF_ITEMS = [
    ("SILNIKI", "buildpart:silnik_benzyna_slaby"),
    ("SILNIKI", "buildpart:silnik_benzyna_mocny"),
    ("SILNIKI", "buildpart:silnik_elektryczny"),
    ("KOŁA I OPONY", "buildpart:kola_felgi_opony"),
    ("KOŁA I OPONY", "upgrade:opony"),
    ("HAMULCE", "buildpart:hamulce"),
    ("HAMULCE", "buildpart:zawieszenie"),
    ("WNĘTRZE", "buildpart:wnetrze"),
    ("NARZĘDZIA", "tool:wiertarka"),
    ("NARZĘDZIA", "tool:spawarka"),
    ("NARZĘDZIA", "tool:mlotek"),
    ("LAKIERY", "upgrade:blacharka"),
    ("ELEKTRYKA", "buildpart:akumulator"),
    ("ELEKTRYKA", "buildpart:swiatla"),
    ("ELEKTRYKA", "tool:tester"),
    ("KAROSERIE", "buildpart:karoseria_hatchback"),
    ("KAROSERIE", "buildpart:karoseria_sedan"),
    ("KAROSERIE", "buildpart:karoseria_sportowa"),
    ("SILNIKI", "upgrade:naprawa_silnika"),
    ("SILNIKI", "upgrade:silnik"),
]


def shelf_item_info(action: str) -> tuple[str, int]:
    """Nazwa i cena części z półki sklepu."""
    kind, _, ident = action.partition(":")
    if kind == "buildpart" and ident in BUILD_PARTS:
        part = BUILD_PARTS[ident]
        return part["name"], part["price"]
    if kind == "tool" and ident in TOOLS:
        return TOOLS[ident]["name"], TOOLS[ident]["price"]
    if kind == "upgrade" and ident in UPGRADES:
        return UPGRADES[ident]["name"], UPGRADES[ident]["price"]
    return action, 0


@dataclass
class GameState:
    money: int = START_MONEY
    level: int = 1
    xp: int = 0
    tutorial_step: int = 0          # 0..4 w trakcie, 5 = ukończony
    has_workbench: bool = False     # kupiony (jeszcze nie postawiony)
    workbench_placed: bool = False
    workbench_pro: bool = False
    tools: list = field(default_factory=list)
    current_task: str | None = None
    phase: str = "tutorial"         # tutorial|choose|go_shop|return|install|work|done
    part_bought: bool = False
    install_step: int = 0
    checkpoints_done: int = 0
    installed_part: str | None = None
    completed: dict = field(default_factory=dict)
    deliveries: int = 0
    upgrades: list = field(default_factory=list)      # kupione ulepszenia auta
    owned_cars: list = field(default_factory=lambda: ["grat"])  # start: stary grat
    current_car: str = "grat"
    fuel_liters: float = 12.0       # benzyna w gracie (bak 35 l)
    battery_pct: float = 85.0       # bateria elektryka w %
    energy_used_kwh: float = 0.0    # zużycie energii elektryka (statystyka)
    start_attempts: int = 0         # próby odpalenia grata (rozrusznik)
    conversion_id: str | None = None   # przeróbka z katalogu (100+ opcji)
    contracts_done: int = 0            # kontrakty bez końca
    contract: dict | None = None       # aktualne losowe zlecenie
    build_parts: list = field(default_factory=list)   # części kupione do budowy
    build_done: list = field(default_factory=list)    # zamontowane etapy budowy
    build_engine: str = ""             # silnik auta od zera (benzyna/elektryczny)
    wanted_level: int = 0              # poziom poszukiwania po kradzieży
    stolen_value: int = 0              # wartość ukradzionej części (komornik)
    fine_debt: int = 0        # niezapłacona część mandatów (kasa nie schodzi poniżej 0)
    tickets: int = 0          # ile mandatów dostałeś
    stuck_kind: str | None = None   # "snieg" | "bloto" | None
    dig_progress: int = 0
    neighbour_jobs_done: int = 0
    car_color: str = "szary"        # grat: wypłowiały szary lakier
    car_colors: dict = field(default_factory=dict)  # lakier każdego posiadanego auta
    car_dirty: bool = True          # grat na starcie jest brudny
    sold_to_neighbours: list = field(default_factory=list)  # indeksy sąsiadów, którzy już kupili
    cars_sold: int = 0
    dirt_resistance: int = 0        # wosk z myjni premium: auto dłużej czyste
    loan_remaining: int = 0         # ile zostało do spłaty pożyczki (z odsetkami)
    loan_seconds_left: float = 0.0  # czas do terminu spłaty (sekundy gry)
    loan_installment: int = 0       # rata dzienna z umowy
    loan_overdue_days: int = 0      # ile dni po terminie już naliczono

    # ---------------------------------------------------------- bank / pożyczka
    @property
    def has_loan(self) -> bool:
        return self.loan_remaining > 0

    @property
    def loan_days_left(self) -> int:
        """Ile dni gry zostało do terminu (0 = termin minął / dziś)."""
        if not self.has_loan:
            return 0
        return max(0, -(-int(self.loan_seconds_left) // int(GAME_DAY_SECONDS)))

    def take_loan(self, amount: int) -> tuple[bool, str]:
        """Podpisanie umowy: jedna pożyczka naraz, limit od poziomu."""
        if amount not in LOAN_AMOUNTS:
            return False, "Bank pożycza tylko 1000, 3000 albo 5000 zł."
        if self.has_loan:
            return False, (f"Najpierw spłać obecną pożyczkę "
                           f"({self.loan_remaining} zł) — bank nie da drugiej.")
        if amount > loan_limit(self.level):
            return False, (f"Brak zdolności: na poziomie {self.level} limit to "
                           f"{loan_limit(self.level)} zł. Zdobądź wyższy poziom!")
        offer = loan_offer(amount)
        self.money += amount
        self.loan_remaining = offer["total"]
        self.loan_installment = offer["installment"]
        self.loan_seconds_left = LOAN_TERM_DAYS * GAME_DAY_SECONDS
        self.loan_overdue_days = 0
        return True, (f"Umowa podpisana! Bank przelał {amount} zł. Do spłaty "
                      f"{offer['total']} zł (rata {offer['installment']} zł co "
                      f"dzień gry, termin {LOAN_TERM_DAYS} dni gry).")

    def repay_loan(self, amount: int | None = None) -> tuple[bool, str]:
        """Spłata w banku: rata albo całość (amount=None)."""
        if not self.has_loan:
            return False, "Nie masz pożyczki do spłaty."
        pay = self.loan_remaining if amount is None else min(amount, self.loan_remaining)
        if self.money <= 0:
            return False, "Nie masz kasy na spłatę — zarób coś najpierw!"
        pay = min(pay, self.money)
        self.money -= pay
        self.loan_remaining -= pay
        if self.loan_remaining <= 0:
            self.loan_remaining = 0
            self.loan_seconds_left = 0.0
            self.loan_installment = 0
            self.loan_overdue_days = 0
            return True, f"Pożyczka spłacona w całości ({pay} zł). Dziękujemy!"
        return True, (f"Wpłacono {pay} zł. Zostało do spłaty "
                      f"{self.loan_remaining} zł.")

    def loan_due(self, dt: float) -> list:
        """Upływ czasu pożyczki. Zwraca komunikaty (rata/termin/kara).

        Po terminie: co dzień gry odsetki karne +2% długu i bank zabiera
        część kasy z konta na poczet długu."""
        msgs = []
        if not self.has_loan or dt <= 0:
            return msgs
        before_days = self.loan_days_left
        self.loan_seconds_left -= dt
        if self.loan_seconds_left > 0:
            if self.loan_days_left < before_days:
                msgs.append(f"Bank: rata pożyczki {self.loan_installment} zł — "
                            f"zostało {self.loan_remaining} zł, termin za "
                            f"{self.loan_days_left} dni gry.")
            return msgs
        overdue = int(-self.loan_seconds_left // GAME_DAY_SECONDS) + 1
        while self.loan_overdue_days < overdue and self.has_loan:
            self.loan_overdue_days += 1
            penalty = max(10, round(self.loan_remaining * LOAN_LATE_DAILY))
            self.loan_remaining += penalty
            seized = min(self.money, max(50, self.money // 10),
                         self.loan_remaining)
            self.money -= seized
            self.loan_remaining -= seized
            msgs.append(f"Bank: pożyczka po terminie! Odsetki karne +{penalty} zł, "
                        f"bank zabrał z konta {seized} zł. Do spłaty "
                        f"{self.loan_remaining} zł — nowej pożyczki nie dostaniesz.")
            if self.loan_remaining <= 0:
                self.loan_remaining = 0
                self.loan_seconds_left = 0.0
                msgs.append("Bank: dług ściągnięty z konta — pożyczka zamknięta.")
        return msgs

    # ---------------------------------------------------------- pomocnicze
    def missing_tools_for_task(self, task_id: str) -> list:
        need = {tool for tool, _ in TASKS[task_id]["steps"]}
        return sorted(need - set(self.tools))

    def can_install(self) -> tuple[bool, str]:
        if not self.workbench_placed:
            return False, "Nie masz postawionego stołu warsztatowego w garażu!"
        if not self.current_task:
            return False, "Najpierw wybierz zadanie."
        if not self.part_bought:
            return False, "Nie kupiłeś jeszcze części w sklepie."
        missing = self.missing_tools_for_task(self.current_task)
        if missing:
            names = ", ".join(TOOLS[t]["name"] for t in missing)
            return False, f"Brakuje narzędzi: {names}. Kup je w sklepie."
        return True, "Możesz montować."

    def add_xp(self, amount: int) -> bool:
        """Zwraca True, jeśli awansował poziom."""
        self.xp += amount
        leveled = False
        while self.xp >= self.level * 100:
            self.xp -= self.level * 100
            self.level += 1
            leveled = True
        return leveled

    # ---------------------------------------------------------- samouczek/sklep
    def buy_workbench(self) -> tuple[bool, str]:
        if self.has_workbench or self.workbench_placed:
            return False, "Masz już stół warsztatowy."
        if self.money < WORKBENCH_PRICE:
            return False, f"Brakuje kasy na stół ({WORKBENCH_PRICE} zł)."
        self.money -= WORKBENCH_PRICE
        self.has_workbench = True
        if self.tutorial_step == 1:
            self.tutorial_step = 2
        return True, "Kupiono stół warsztatowy! Teraz kup podstawowe narzędzia."

    def buy_basic_tools(self) -> tuple[bool, str]:
        missing = [t for t in BASIC_TOOLS if t not in self.tools]
        if not missing:
            return False, "Masz już podstawowe narzędzia."
        price = sum(TOOLS[t]["price"] for t in missing)
        if self.money < price:
            return False, f"Brakuje kasy na narzędzia ({price} zł)."
        self.money -= price
        self.tools.extend(missing)
        if self.tutorial_step == 2:
            self.tutorial_step = 3
        return True, "Kupiono podstawowe narzędzia! Wróć do garażu postawić stół."

    def buy_tool(self, tool_id: str) -> tuple[bool, str]:
        if tool_id not in TOOLS:
            return False, "Nie ma takiego narzędzia."
        if tool_id in self.tools:
            return False, f"Masz już: {TOOLS[tool_id]['name']}."
        price = TOOLS[tool_id]["price"]
        if self.money < price:
            return False, f"Brakuje kasy ({price} zł) na: {TOOLS[tool_id]['name']}."
        self.money -= price
        self.tools.append(tool_id)
        return True, f"Kupiono: {TOOLS[tool_id]['name']}."

    def buy_workbench_pro(self) -> tuple[bool, str]:
        if not self.workbench_placed:
            return False, "Najpierw postaw zwykły stół warsztatowy."
        if self.workbench_pro:
            return False, "Masz już stół PRO."
        if self.money < WORKBENCH_PRO_PRICE:
            return False, f"Brakuje kasy na stół PRO ({WORKBENCH_PRO_PRICE} zł)."
        self.money -= WORKBENCH_PRO_PRICE
        self.workbench_pro = True
        return True, "Stół PRO kupiony! Nagrody za zadania +10%."

    def place_workbench(self) -> tuple[bool, str]:
        if self.workbench_placed:
            return False, "Stół już stoi w garażu."
        if not self.has_workbench:
            return False, "Nie kupiłeś stołu warsztatowego — jedź do sklepu."
        self.workbench_placed = True
        if self.tutorial_step == 3:
            self.tutorial_step = 4
        return True, "Stół warsztatowy postawiony! Wybierz pierwsze zadanie."

    # ---------------------------------------------------------- zadania
    def choose_task(self, task_id: str) -> tuple[bool, str]:
        if task_id not in TASKS:
            return False, "Nie ma takiego zadania."
        if not self.workbench_placed:
            return False, "Najpierw skończ samouczek: kup i postaw stół warsztatowy."
        if self.current_task:
            return False, "Masz już aktywne zadanie — dokończ je najpierw."
        self.current_task = task_id
        self.part_bought = False
        self.install_step = 0
        self.checkpoints_done = 0
        self.phase = "go_shop"
        if self.tutorial_step == 4:
            self.tutorial_step = 5
        missing = self.missing_tools_for_task(task_id)
        extra = ""
        if missing:
            names = ", ".join(TOOLS[t]["name"] for t in missing)
            extra = f" W sklepie dokup też narzędzia: {names}."
        return True, f"Zadanie: {TASKS[task_id]['name']}. Jedź do sklepu po część.{extra}"

    def buy_part(self) -> tuple[bool, str]:
        if not self.current_task or self.phase != "go_shop":
            return False, "Nie masz zadania z częścią do kupienia."
        if self.part_bought:
            return False, "Część już kupiona."
        price = TASKS[self.current_task]["part_price"]
        if self.money < price:
            return False, (f"Brakuje kasy na część ({price} zł). "
                           "Zrób pracę dorywczą (dostawa paczki, klawisz J).")
        self.money -= price
        self.part_bought = True
        self.phase = "return"
        return True, f"Kupiono: {TASKS[self.current_task]['part']}. Wróć do garażu."

    def start_install(self) -> tuple[bool, str]:
        ok, msg = self.can_install()
        if not ok:
            return False, msg
        self.phase = "install"
        self.install_step = 0
        return True, "Montaż! Wybierz narzędzie z paska i kliknij element auta."

    def install_click(self, tool_id: str) -> tuple[bool, str]:
        """Kliknięcie elementu wybranym narzędziem. Zwraca (sukces, komunikat PL)."""
        if self.phase != "install" or not self.current_task:
            return False, "Nie jesteś w trakcie montażu."
        steps = TASKS[self.current_task]["steps"]
        if self.install_step >= len(steps):
            return False, "Montaż już skończony."
        need_tool, desc = steps[self.install_step]
        if tool_id not in self.tools:
            return False, f"Nie masz narzędzia: {TOOLS.get(tool_id, {}).get('name', tool_id)}. Kup je w sklepie."
        if tool_id != need_tool:
            return False, (f"To nie to narzędzie! Tu trzeba: {TOOLS[need_tool]['name']}. "
                           f"Czynność: {desc}")
        self.install_step += 1
        if self.install_step >= len(steps):
            self.installed_part = self.current_task
            self.phase = "work"
            self.checkpoints_done = 0
            return True, (f"Gotowe: {desc}. Montaż skończony i przetestowany! "
                          f"Teraz praca: {TASKS[self.current_task]['work_name']}.")
        next_desc = steps[self.install_step][1]
        return True, f"Dobrze: {desc}. Następny krok: {next_desc}"

    def checkpoint(self) -> tuple[bool, str]:
        if self.phase != "work" or not self.current_task:
            return False, "Nie masz aktywnej pracy."
        total = TASKS[self.current_task]["checkpoints"]
        self.checkpoints_done += 1
        if self.checkpoints_done >= total:
            return self._finish_task()
        return True, f"Punkt {self.checkpoints_done}/{total} zaliczony!"

    def _finish_task(self) -> tuple[bool, str]:
        task = TASKS[self.current_task]
        reward = task["reward"]
        if self.workbench_pro:
            reward = int(reward * 1.10)
        self.money += reward
        leveled = self.add_xp(task["xp"])
        self.completed[self.current_task] = self.completed.get(self.current_task, 0) + 1
        done_task = self.current_task
        self.current_task = None
        self.part_bought = False
        self.phase = "done"
        msg = f"Zadanie skończone! Zarobiłeś {reward} zł i {task['xp']} XP."
        if leveled:
            msg += f" Awans na poziom {self.level}!"
        msg += " Możesz sprzedać część (sklep) albo wybrać kolejne zadanie."
        return True, msg

    def sell_part(self) -> tuple[bool, str]:
        if not self.installed_part:
            return False, "Nie masz zamontowanej części do sprzedania."
        if self.current_task:
            return False, "Dokończ najpierw aktywne zadanie."
        price = TASKS[self.installed_part]["part_price"] // 2
        name = TASKS[self.installed_part]["part"]
        self.money += price
        self.installed_part = None
        self.phase = "choose"
        return True, f"Sprzedano: {name} za {price} zł."

    def delivery_job(self) -> tuple[bool, str]:
        """Praca dorywcza, żeby nigdy nie zabrakło kasy na część/narzędzia."""
        pay = 150
        self.money += pay
        self.deliveries += 1
        leveled = self.add_xp(15)
        msg = f"Dostawa paczki zrobiona! +{pay} zł."
        if leveled:
            msg += f" Awans na poziom {self.level}!"
        return True, msg


    # ---------------------------------------------------------- auto / ulepszenia
    def car_stats(self) -> dict:
        """Parametry aktualnego auta z ulepszeniami (prędkość, przyspieszenie, przyczepność)."""
        car = CARS.get(self.current_car, CARS["volt"])
        max_speed, accel, grip = car["max_speed"], car["accel"], car["grip"]
        if "silnik" in self.upgrades:
            max_speed += 6
            accel += 5
        if "opony" in self.upgrades:
            grip *= 2.0
        if self.installed_part == "teren":   # opony terenowe z zadania też pomagają
            grip *= 1.8
        if "naprawa_silnika" in self.upgrades and self.current_car == "grat":
            accel += 2
            max_speed += 2
        if self.energy_pct() < LOW_ENERGY_PCT:   # niska bateria/paliwo
            accel *= 0.55
        return {"max_speed": max_speed, "accel": accel, "grip": grip,
                "max_kmh": round(max_speed * 3.6)}

    # ---------------------------------------------------------- energia auta
    @property
    def is_electric(self) -> bool:
        if self.current_car == "custom":
            return self.build_engine == "silnik_elektryczny"
        return bool(CARS.get(self.current_car, {}).get("electric"))

    def energy_pct(self) -> float:
        """Poziom energii w %: bateria elektryka albo paliwo grata."""
        if self.is_electric:
            return max(0.0, min(100.0, self.battery_pct))
        tank = CARS[self.current_car].get("tank_liters", 35)
        return max(0.0, min(100.0, self.fuel_liters / tank * 100))

    def range_km(self) -> int:
        """Zasięg: elektryk z baterii, grat z paliwa (ok. 12 km z litra)."""
        if self.is_electric:
            full = CARS[self.current_car].get("range_km", 400)
            return round(full * self.battery_pct / 100)
        return round(self.fuel_liters * 12)

    def drive_energy(self, distance_m: float, speed_kmh: float,
                     braking: bool = False) -> str | None:
        """Zużycie podczas jazdy. Elektryk: bateria schodzi, przy hamowaniu
        rekuperacja oddaje trochę energii. Grat: paliwo schodzi szybciej
        przy dużej prędkości. Zwraca komunikat przy niskim poziomie / 0."""
        if distance_m <= 0:
            return None
        before = self.energy_pct()
        if self.is_electric:
            used_pct = distance_m * 0.0012 * (1 + max(0.0, speed_kmh - 50) / 90)
            if braking:      # rekuperacja: hamowanie ładuje baterię
                used_pct -= distance_m * 0.0010
            self.battery_pct = max(0.0, min(100.0, self.battery_pct - used_pct))
            kwh = CARS[self.current_car].get("battery_kwh", 60)
            self.energy_used_kwh += max(0.0, used_pct) / 100 * kwh
        else:
            liters = distance_m * 0.00045 * (1 + max(0.0, speed_kmh - 50) / 60)
            self.fuel_liters = max(0.0, self.fuel_liters - liters)
        after = self.energy_pct()
        if after <= 0 < before:
            return ("Bateria pusta! Auto staje. Wezwij pomoc drogową (H) "
                    "albo doładuj awaryjnie." if self.is_electric else
                    "Skończyło się paliwo! Auto staje. Wezwij pomoc "
                    "drogową (H) z kanistrem.")
        if after < LOW_ENERGY_PCT <= before:
            return (f"Niska bateria ({after:.0f}%, zasięg {self.range_km()} km) "
                    "— jedź na ładowarkę, auto słabiej przyspiesza!"
                    if self.is_electric else
                    f"Mało paliwa ({self.fuel_liters:.0f} l) — jedź na stację "
                    "benzynową, auto słabiej przyspiesza!")
        return None

    def refuel(self, liters: float, payment: str = "karta") -> tuple[bool, str]:
        """Tankowanie grata pistoletem na stacji: 6,50 zł/l, karta/gotówka."""
        if self.is_electric:
            return False, "To elektryk — tankowanie nie działa, jedź na ładowarkę!"
        if payment not in ("karta", "gotowka"):
            return False, "Płatność tylko kartą albo gotówką."
        tank = CARS[self.current_car].get("tank_liters", 35)
        liters = min(liters, tank - self.fuel_liters)
        if liters <= 0.05:
            return False, "Bak jest pełny!"
        cost = round(liters * FUEL_PRICE_PER_LITER)
        if self.money < cost:
            liters = self.money / FUEL_PRICE_PER_LITER
            cost = round(liters * FUEL_PRICE_PER_LITER)
            if liters <= 0.05:
                return False, "Nie masz kasy na paliwo (6,50 zł za litr)."
        self.money -= cost
        self.fuel_liters += liters
        pay = ("Płatność kartą zaakceptowana!" if payment == "karta"
               else "Zapłacono gotówką.")
        return True, (f"Zatankowano {liters:.0f} l benzyny za {cost} zł "
                      f"(6,50 zł/l). {pay} W baku: {self.fuel_liters:.0f} l.")

    def charge_battery(self, kwh: float,
                       payment: str = "karta") -> tuple[bool, str]:
        """Ładowanie elektryka na ładowarce: 1,80 zł/kWh, karta/gotówka."""
        if not self.is_electric:
            return False, "Grat jest na benzynę — jedź na stację benzynową!"
        if payment not in ("karta", "gotowka"):
            return False, "Płatność tylko kartą albo gotówką."
        capacity = CARS[self.current_car].get("battery_kwh", 60)
        kwh = min(kwh, capacity * (100 - self.battery_pct) / 100)
        if kwh <= 0.05:
            return False, "Bateria jest pełna (100%)!"
        cost = round(kwh * CHARGE_PRICE_PER_KWH)
        if self.money < cost:
            kwh = self.money / CHARGE_PRICE_PER_KWH
            cost = round(kwh * CHARGE_PRICE_PER_KWH)
            if kwh <= 0.05:
                return False, "Nie masz kasy na ładowanie (1,80 zł/kWh)."
        self.money -= cost
        self.battery_pct = min(100.0, self.battery_pct + kwh / capacity * 100)
        pay = ("Płatność kartą zaakceptowana!" if payment == "karta"
               else "Zapłacono gotówką.")
        return True, (f"Naładowano {kwh:.0f} kWh za {cost} zł (1,80 zł/kWh). "
                      f"{pay} Bateria: {self.battery_pct:.0f}%, "
                      f"zasięg {self.range_km()} km.")

    def emergency_energy(self) -> tuple[bool, str]:
        """Pomoc drogowa przy pustej baterii / braku paliwa (H)."""
        cost = ROADSIDE_HELP_PRICE
        if self.money < cost:
            return False, f"Pomoc drogowa kosztuje {cost} zł — brakuje kasy."
        self.money -= cost
        if self.is_electric:
            self.battery_pct = max(self.battery_pct, 25.0)
            return True, (f"Pomoc drogowa doładowała baterię do "
                          f"{self.battery_pct:.0f}% (-{cost} zł). "
                          "Jedź prosto na ładowarkę!")
        self.fuel_liters = max(self.fuel_liters, 8.0)
        return True, (f"Pomoc drogowa przywiozła kanister: +8 l paliwa "
                      f"(-{cost} zł). Jedź na stację benzynową!")

    def try_start_engine(self, rng: random.Random | None = None) -> tuple[bool, str]:
        """Odpalanie przyciskiem START (I). Elektryk: od razu i cicho.
        Grat: czasem nie odpala za pierwszym razem (rozrusznik kręci),
        po naprawie silnika odpala zawsze. Bez energii nie odpali."""
        if self.energy_pct() <= 0:
            return False, ("Bateria pusta — naładuj auto!" if self.is_electric
                           else "Brak paliwa — zatankuj grata!")
        if self.is_electric:
            return True, "Elektryk gotowy do jazdy. Cicho jak myszka!"
        self.start_attempts += 1
        if "naprawa_silnika" in self.upgrades:
            return True, "Silnik grata odpalił od razu. Naprawa działa!"
        chance = 0.55 if self.start_attempts == 1 else 0.9
        if (rng or random).random() < chance:
            return True, "Grat odpalił! Silnik głośno warczy i dymi z wydechu."
        return False, ("Rozrusznik kręci: wr-wr-wr... Grat nie odpalił! "
                       "Spróbuj jeszcze raz (I). Naprawa silnika w sklepie "
                       "pomoże.")

    def buy_upgrade(self, upgrade_id: str) -> tuple[bool, str]:
        if upgrade_id not in UPGRADES:
            return False, "Nie ma takiego ulepszenia."
        up = UPGRADES[upgrade_id]
        if upgrade_id in self.upgrades:
            return False, f"Masz już: {up['name']}."
        if self.money < up["price"]:
            return False, (f"Brakuje kasy na {up['name']} ({up['price']} zł). "
                           "Dorób u sąsiadów albo na zadaniach.")
        self.money -= up["price"]
        self.upgrades.append(upgrade_id)
        return True, f"Kupiono ulepszenie: {up['name']} — {up['desc']}."

    # ---------------------------------------------------------- przeróbki (katalog)
    def buy_conversion(self, conversion_id: str) -> tuple[bool, str]:
        """Kup i zamontuj przeróbkę z katalogu (montaż etapami w grze).
        Potem wybór gracza: pracować nią (J) albo sprzedać auto drożej."""
        conv = CONVERSIONS.get(conversion_id)
        if not conv:
            return False, "Nie ma takiej przeróbki w katalogu."
        if conv["car"] != self.current_car:
            return False, (f"Ta przeróbka jest na auto {CARS[conv['car']]['name']}, "
                           f"a jedziesz autem {CARS[self.current_car]['name']}.")
        if self.level < conv["level"]:
            return False, f"Przeróbka wymaga poziomu {conv['level']} (masz {self.level})."
        missing = [TOOLS[t]["name"] for t in conv["tools"] if t not in self.tools]
        if missing:
            return False, "Brakuje narzędzi: " + ", ".join(missing) + "."
        if self.money < conv["price"]:
            return False, f"Brakuje kasy na przeróbkę ({conv['price']} zł)."
        self.money -= conv["price"]
        self.conversion_id = conversion_id
        leveled = self.add_xp(40)
        msg = (f"Zamontowano przeróbkę: {conv['name']}! Teraz możesz nią "
               f"pracować ({conv['job']}, J = +{conv['job_pay']} zł) albo "
               f"sprzedać auto drożej (+{conv['value_bonus']} zł do ceny).")
        if leveled:
            msg += f" Awans na poziom {self.level}!"
        return True, msg

    def conversion_job(self) -> tuple[bool, str]:
        """Praca przeróbką: taksówka wozi pasażerów, laweta holuje itd."""
        conv = CONVERSIONS.get(self.conversion_id or "")
        if not conv:
            return False, ("Nie masz przeróbki. Kup ją w sklepie w katalogu "
                           "przeróbek (ponad 100 opcji), żeby nią zarabiać.")
        pay = conv["job_pay"]
        self.money += pay
        leveled = self.add_xp(30)
        msg = f"Praca przeróbką ({conv['job']}): +{pay} zł!"
        if leveled:
            msg += f" Awans na poziom {self.level}!"
        return True, msg

    # ---------------------------------------------------------- kontrakty bez końca
    def current_contract(self, rng: random.Random | None = None) -> dict:
        if not self.contract:
            self.contract = generate_contract(self.level, self.contracts_done, rng)
        return self.contract

    def complete_contract(self, rng: random.Random | None = None) -> tuple[bool, str]:
        """Ukończ kontrakt — od razu generuje się nowy, gra się nie kończy."""
        contract = self.current_contract(rng)
        self.money += contract["pay"]
        self.contracts_done += 1
        leveled = self.add_xp(contract["xp"])
        self.contract = generate_contract(self.level, self.contracts_done, rng)
        msg = (f"Kontrakt zrobiony: {contract['name']} (+{contract['pay']} zł)! "
               f"Nowy kontrakt: {self.contract['name']} "
               f"({self.contract['pay']} zł). Kontrakty nigdy się nie kończą!")
        if leveled:
            msg += f" Awans na poziom {self.level}!"
        return True, msg

    # ---------------------------------------------------------- budowa auta od zera
    def buy_build_part(self, part_id: str) -> tuple[bool, str]:
        part = BUILD_PARTS.get(part_id)
        if not part:
            return False, "Nie ma takiej części."
        if part_id in self.build_parts:
            return False, f"Masz już część: {part['name']}."
        # jedna karoseria i jeden silnik
        for owned in self.build_parts:
            if BUILD_PARTS[owned]["stage"] == part["stage"] and \
                    part["stage"] in ("karoseria", "silnik"):
                return False, (f"Masz już {BUILD_PARTS[owned]['name']} — "
                               "jeden taki element wystarczy.")
        if self.level < part["level"]:
            return False, f"Część wymaga poziomu {part['level']} (masz {self.level})."
        if self.money < part["price"]:
            return False, f"Brakuje kasy na {part['name']} ({part['price']} zł)."
        self.money -= part["price"]
        self.build_parts.append(part_id)
        if part["stage"] == "silnik":
            self.build_engine = part_id
        return True, (f"Kupiono część: {part['name']}. Montaż w garażu "
                      "etapami narzędziami (E przy aucie w budowie).")

    def next_build_stage(self) -> str | None:
        for stage in BUILD_STAGES:
            if stage not in self.build_done:
                return stage
        return None

    def assemble_build_stage(self) -> tuple[bool, str]:
        """Zamontuj kolejny etap budowy (narzędzia wymagane). Po ostatnim
        etapie auto jest gotowe: test odpalenia i jazdy, można jeździć,
        przerabiać, pracować i sprzedać drożej."""
        stage = self.next_build_stage()
        if stage is None:
            return False, "Auto od zera jest już zbudowane!"
        part_id = next((pid for pid in self.build_parts
                        if BUILD_PARTS[pid]["stage"] == stage), None)
        if not part_id:
            names = [BUILD_PARTS[p]["name"] for p in BUILD_PARTS
                     if BUILD_PARTS[p]["stage"] == stage]
            return False, (f"Brakuje części na etap {BUILD_STAGE_NAMES[stage]}. "
                           "Kup w sklepie: " + " albo ".join(names) + ".")
        part = BUILD_PARTS[part_id]
        missing = [TOOLS[t]["name"] for t in part["tools"] if t not in self.tools]
        if missing:
            return False, "Brakuje narzędzi do montażu: " + ", ".join(missing) + "."
        self.build_done.append(stage)
        leveled = self.add_xp(35)
        if self.next_build_stage() is None:
            if "custom" not in self.owned_cars:
                self.owned_cars.append("custom")
            self.car_colors.setdefault("custom", "zielony")
            if self.build_engine == "silnik_elektryczny":
                self.battery_pct = max(self.battery_pct, 80.0)
            else:
                self.fuel_liters = max(self.fuel_liters, 20.0)
            msg = ("AUTO ZBUDOWANE OD ZERA! Test odpalenia: silnik działa! "
                   "W garażu naciśnij C, żeby wsiąść do swojego auta. "
                   "Możesz je przerabiać, pracować nim i sprzedać drożej.")
        else:
            msg = (f"Zamontowano: {BUILD_STAGE_NAMES[stage]} "
                   f"({len(self.build_done)}/{len(BUILD_STAGES)} etapów). "
                   f"Następny etap: {BUILD_STAGE_NAMES[self.next_build_stage()]}.")
        if leveled:
            msg += f" Awans na poziom {self.level}!"
        return True, msg


    # ---------------------------------------------------------- sklep i kradzież
    def grant_shelf_item(self, action: str) -> tuple[bool, str]:
        """Część z półki po zapłaceniu przy kasie ląduje w ekwipunku/garażu."""
        kind, _, ident = action.partition(":")
        if kind == "buildpart":
            if ident in self.build_parts:
                return False, "Masz już tę część w garażu."
            self.build_parts.append(ident)
            if BUILD_PARTS[ident]["stage"] == "silnik":
                self.build_engine = ident
            return True, f"Część w garażu: {BUILD_PARTS[ident]['name']}."
        if kind == "tool":
            if ident in self.tools:
                return False, "Masz już to narzędzie."
            self.tools.append(ident)
            return True, f"Narzędzie w ekwipunku: {TOOLS[ident]['name']}."
        if kind == "upgrade":
            if ident in self.upgrades:
                return False, "Masz już to ulepszenie."
            self.upgrades.append(ident)
            return True, f"Ulepszenie zamontowane: {UPGRADES[ident]['name']}."
        return False, "Nieznana część."

    def pay_at_checkout(self, action: str, payment: str = "karta") -> tuple[bool, str]:
        """Kasa w sklepie: płatność kartą albo gotówką za część z półki."""
        if payment not in ("karta", "gotowka"):
            return False, "Płatność tylko kartą albo gotówką."
        name, price = shelf_item_info(action)
        if self.money < price:
            return False, (f"Kasjer: brakuje kasy na {name} ({price} zł). "
                           "Odłóż część na półkę albo dorób kasę.")
        ok, msg = self.grant_shelf_item(action)
        if not ok:
            return False, msg
        self.money -= price
        pay = ("Płatność kartą zaakceptowana!" if payment == "karta"
               else "Zapłacono gotówką.")
        return True, f"Kasjer: {pay} {msg} Dziękujemy za zakupy!"

    def steal_item(self, action: str) -> tuple[bool, str]:
        """Wyjście ze sklepu z częścią bez płacenia: alarm i policja.
        Część zostaje u gracza, ale rośnie poziom poszukiwania."""
        name, price = shelf_item_info(action)
        ok, msg = self.grant_shelf_item(action)
        if not ok:
            return False, msg
        self.stolen_value += price
        self.wanted_level = min(5, self.wanted_level + 1)
        return True, (f"ALARM! Ukradłeś: {name} ({price} zł) bez płacenia! "
                      "Policja cię ściga radiowozem! Jak cię złapie, przyjdzie "
                      "KOMORNIK i zabierze cenne rzeczy. Uciekaj i zgub policję!")

    def bailiff_seizure(self) -> tuple[bool, str]:
        """Policja złapała złodzieja: NIE ma więzienia — przychodzi komornik
        i zabiera kasę, narzędzia i części o wartości kradzieży + kara."""
        if self.stolen_value <= 0:
            return False, "Komornik nie ma czego zabrać."
        penalty = round(self.stolen_value * 0.5) + 200
        due = self.stolen_value + penalty
        taken = []
        cash = min(self.money, due)
        if cash:
            self.money -= cash
            due -= cash
            taken.append(f"kasa {cash} zł")
        # narzędzia od najdroższych (poza podstawowymi, żeby gra działała)
        for tool in sorted([t for t in self.tools if t not in BASIC_TOOLS],
                           key=lambda t: -TOOLS[t]["price"]):
            if due <= 0:
                break
            self.tools.remove(tool)
            due -= TOOLS[tool]["price"]
            taken.append(f"narzędzie: {TOOLS[tool]['name']}")
        for part in list(reversed(self.build_parts)):
            if due <= 0:
                break
            if BUILD_PARTS[part]["stage"] in self.build_done:
                continue
            self.build_parts.remove(part)
            due -= BUILD_PARTS[part]["price"]
            taken.append(f"część: {BUILD_PARTS[part]['name']}")
        if due > 0:
            self.fine_debt += due
            taken.append(f"dług {due} zł do zapłaty")
        self.stolen_value = 0
        self.wanted_level = 0
        return True, ("Policja cię złapała! Nie ma więzienia — przyszedł "
                      "KOMORNIK i zabrał: " + ", ".join(taken) +
                      f" (wartość kradzieży + kara {penalty} zł). "
                      "Następnym razem zapłać przy kasie!")

    def escape_police(self) -> tuple[bool, str]:
        """Zgubiłeś policję: część zostaje, ale poszukiwanie rośnie
        i następnym razem policja jest szybsza."""
        if self.stolen_value <= 0:
            return False, "Nikt cię nie ściga."
        self.wanted_level = min(5, self.wanted_level + 1)
        return True, (f"Udało się zgubić policję! Ukradziona część zostaje, "
                      f"ale poziom poszukiwania rośnie do {self.wanted_level} "
                      "i następnym razem policja będzie szybsza. Komornik "
                      "nadal może przyjść, jak cię złapią!")

    def buy_car(self, car_id: str) -> tuple[bool, str]:
        if car_id not in CARS:
            return False, "Nie ma takiego auta."
        car = CARS[car_id]
        if car_id == "grat":
            return False, "Grat to twoje auto startowe — lepsze auta kupisz w sklepie."
        if car_id == "custom":
            return False, "Auto od zera budujesz sam z części w garażu!"
        if car_id in self.owned_cars:
            return False, f"Masz już auto: {car['name']}."
        if self.money < car["price"]:
            return False, (f"Brakuje kasy na {car['name']} ({car['price']} zł). "
                           "Dorób u sąsiadów, na zadaniach i dostawach.")
        self.money -= car["price"]
        self.owned_cars.append(car_id)
        if car.get("electric"):
            self.battery_pct = max(self.battery_pct, 80.0)
        return True, (f"Kupiono auto: {car['name']}! W garażu naciśnij C, "
                      "żeby się na nie przesiąść.")

    def select_car(self, car_id: str) -> tuple[bool, str]:
        if car_id not in self.owned_cars:
            return False, "Nie masz tego auta — kup je w sklepie."
        self.current_car = car_id
        self.car_color = self.car_colors.get(
            car_id, DEFAULT_CAR_COLOR.get(car_id, "czerwony"))
        return True, (f"Jedziesz teraz autem: {CARS[car_id]['name']} "
                      f"(kolor: {CAR_COLORS[self.car_color]['name']}).")

    def cycle_car(self) -> tuple[bool, str]:
        if len(self.owned_cars) < 2:
            return False, "Masz tylko jedno auto. Drugie kupisz w sklepie."
        i = self.owned_cars.index(self.current_car) if self.current_car in self.owned_cars else 0
        return self.select_car(self.owned_cars[(i + 1) % len(self.owned_cars)])

    # ---------------------------------------------------------- śnieg i błoto
    def hazard_stuck_seconds(self) -> float:
        """Ile sekund wolnej jazdy w śniegu/błocie, zanim auto się zakopie.
        Lepsze opony / terenówka = więcej czasu na wyjechanie."""
        return 1.2 * self.car_stats()["grip"]

    def get_stuck(self, kind: str) -> tuple[bool, str]:
        if kind not in HAZARDS:
            return False, "?"
        if self.stuck_kind:
            return False, "Już jesteś zakopany!"
        self.stuck_kind = kind
        self.dig_progress = 0
        self.make_car_dirty()   # po śniegu/błocie auto jest brudne (chyba że wosk)
        tool = HAZARDS[kind]["tool"]
        if tool in self.tools:
            hint = f"Masz {TOOLS[tool]['name']} — naciskaj E przy aucie, żeby się odkopać."
        else:
            hint = (f"Nie masz narzędzia: {TOOLS[tool]['name']} ({TOOLS[tool]['price']} zł "
                     f"w sklepie). Naciśnij H — pomoc drogowa za {ROADSIDE_HELP_PRICE} zł.")
        return True, f"Zakopałeś się! Auto utknęło ({HAZARDS[kind]['name']}). {hint}"

    def dig_out(self, tool_id: str | None) -> tuple[bool, str]:
        """Jedno kopnięcie łopatą. Zwraca (czy wyjechałeś / kopnięcie dobre, komunikat)."""
        if not self.stuck_kind:
            return False, "Nie jesteś zakopany."
        need = HAZARDS[self.stuck_kind]["tool"]
        if not tool_id or tool_id not in self.tools:
            return False, (f"Bez narzędzia nie odkopiesz auta! Trzeba: "
                           f"{TOOLS[need]['name']} ({TOOLS[need]['price']} zł w sklepie). "
                           f"Albo naciśnij H — pomoc drogowa {ROADSIDE_HELP_PRICE} zł.")
        if tool_id != need:
            return False, (f"To nie ta łopata! Tu trzeba: {TOOLS[need]['name']}, "
                           f"a nie {TOOLS[tool_id]['name']}.")
        self.dig_progress += 1
        if self.dig_progress >= DIG_CLICKS:
            kind = self.stuck_kind
            self.stuck_kind = None
            self.dig_progress = 0
            return True, f"Odkopane! Wyjechałeś z: {HAZARDS[kind]['name']}. Jedź ostrożnie."
        return True, f"Kopiesz... {self.dig_progress}/{DIG_CLICKS} — jeszcze trochę!"

    def roadside_help(self) -> tuple[bool, str]:
        if not self.stuck_kind:
            return False, "Nie jesteś zakopany — pomoc drogowa niepotrzebna."
        paid = min(self.money, ROADSIDE_HELP_PRICE)
        self.money -= paid
        rest = ROADSIDE_HELP_PRICE - paid
        if rest:
            self.fine_debt += rest
        self.stuck_kind = None
        self.dig_progress = 0
        msg = f"Pomoc drogowa wyciągnęła auto. Zapłaciłeś {paid} zł."
        if rest:
            msg += f" Reszta ({rest} zł) dopisana do długu — zapłać w sklepie."
        msg += " Kup łopatę w sklepie, będzie taniej!"
        return True, msg

    # ---------------------------------------------------------- policja i mandaty
    def speeding_fine(self, speed_kmh: float, police_near: bool) -> tuple[bool, str]:
        """Mandat tylko, gdy przekraczasz limit i policja jest w zasięgu.
        Kasa nie schodzi poniżej 0 — reszta mandatu to dług do zapłaty w sklepie."""
        if speed_kmh <= SPEED_LIMIT_KMH + 5:
            return False, ""
        if not police_near:
            return False, ""
        amount = fine_amount(speed_kmh)
        paid = min(self.money, amount)
        self.money -= paid
        rest = amount - paid
        if rest:
            self.fine_debt += rest
        self.tickets += 1
        msg = (f"POLICJA! Jechałeś {int(speed_kmh)} km/h, a limit to {SPEED_LIMIT_KMH} km/h. "
               f"Mandat {amount} zł (zapłacono {paid} zł).")
        if rest:
            msg += f" Do zapłaty w sklepie zostało {rest} zł długu."
        return True, msg

    def pay_debt(self) -> tuple[bool, str]:
        if self.fine_debt <= 0:
            return False, "Nie masz długu. Brawo, jeździsz przepisowo!"
        if self.money <= 0:
            return False, "Nie masz kasy na spłatę długu. Dorób u sąsiadów (E przy domu sąsiada)."
        paid = min(self.money, self.fine_debt)
        self.money -= paid
        self.fine_debt -= paid
        if self.fine_debt:
            return True, f"Zapłacono {paid} zł długu. Zostało {self.fine_debt} zł."
        return True, f"Dług spłacony w całości ({paid} zł)."

    # ---------------------------------------------------------- sąsiedzi
    def neighbour_job_missing_tools(self, job_id: str) -> list:
        return [t for t in NEIGHBOUR_JOBS[job_id]["tools"] if t not in self.tools]

    def do_neighbour_job(self, job_id: str) -> tuple[bool, str]:
        if job_id not in NEIGHBOUR_JOBS:
            return False, "Sąsiad nie ma takiej pracy."
        job = NEIGHBOUR_JOBS[job_id]
        missing = self.neighbour_job_missing_tools(job_id)
        if missing:
            names = ", ".join(f"{TOOLS[t]['name']} ({TOOLS[t]['price']} zł)" for t in missing)
            return False, f"Do tej pracy brakuje: {names}. Kup w sklepie."
        self.money += job["pay"]
        self.neighbour_jobs_done += 1
        leveled = self.add_xp(job["xp"])
        msg = f"Praca u sąsiada zrobiona: {job['name']}. +{job['pay']} zł i {job['xp']} XP."
        if leveled:
            msg += f" Awans na poziom {self.level}!"
        return True, msg

    # ---------------------------------------------------------- lakier, mycie, myjnia
    def repaint(self, color_id: str) -> tuple[bool, str]:
        """Lakierowanie auta w sklepie: wybór koloru za kasę (z myciem)."""
        if color_id not in CAR_COLORS:
            return False, "Nie ma takiego koloru lakieru."
        if color_id == self.car_color:
            return False, f"Auto już jest w kolorze: {CAR_COLORS[color_id]['name']}."
        if self.money < REPAINT_PRICE:
            return False, (f"Brakuje kasy na lakierowanie ({REPAINT_PRICE} zł). "
                           "Dorób u sąsiadów albo na zadaniach.")
        self.money -= REPAINT_PRICE
        self.car_color = color_id
        self.car_colors[self.current_car] = color_id
        self.car_dirty = False   # lakiernia oddaje auto czyste
        return True, (f"Auto przemalowane na kolor: {CAR_COLORS[color_id]['name']} "
                      f"i umyte. (-{REPAINT_PRICE} zł)")

    def wash_car(self) -> tuple[bool, str]:
        """Mycie własnego auta zestawem do mycia (tańsza opcja niż myjnia)."""
        if not self.car_dirty:
            return False, "Auto już jest czyste."
        if "mycie" not in self.tools:
            return False, (f"Nie masz zestawu do mycia ({TOOLS['mycie']['price']} zł "
                           "w sklepie). Albo jedź na MYJNIĘ (E przy myjni).")
        self.car_dirty = False
        return True, "Auto umyte zestawem do mycia — czyste i błyszczące!"

    def car_wash(self, premium: bool = False,
                 payment: str = "karta") -> tuple[bool, str]:
        """Myjnia samochodowa: w automacie wybierasz program (podstawowy
        40 zł / premium z woskiem 60 zł) i płacisz KARTĄ zbliżeniową
        albo gotówką."""
        if payment not in ("karta", "gotowka"):
            return False, "Automat przyjmuje tylko kartę albo gotówkę."
        price = CAR_WASH_PREMIUM_PRICE if premium else CAR_WASH_PRICE
        pay_text = ("Płatność kartą zaakceptowana! " if payment == "karta"
                    else "Zapłacono gotówką. ")
        if not self.car_dirty and not premium:
            return False, "Auto już jest czyste — myjnia niepotrzebna."
        if self.money < price:
            return False, (f"Brakuje kasy na myjnię ({price} zł). "
                           "Zestawem do mycia umyjesz auto za darmo.")
        self.money -= price
        self.car_dirty = False
        if premium:
            self.dirt_resistance = 2
            return True, (pay_text + f"Myjnia premium: piana, szczotki, "
                          f"spłukiwanie i wosk! Auto czyste i dłużej takie "
                          f"zostanie. (-{price} zł)")
        self.dirt_resistance = 0
        return True, (pay_text + f"Myjnia: piana, szczotki, spłukiwanie... "
                      f"Auto czyste! (-{price} zł)")

    def make_car_dirty(self) -> None:
        """Auto brudnieje od śniegu/błota i z czasem jazdy.
        Wosk z myjni premium chroni je przez jakiś czas."""
        if self.dirt_resistance > 0:
            self.dirt_resistance -= 1
            return
        self.car_dirty = True

    # ---------------------------------------------------------- sprzedaż auta sąsiadowi
    def neighbour_preferences(self, neighbour_id: int) -> dict:
        """Stałe preferencje sąsiada (te same przy każdej wizycie)."""
        if not 0 <= neighbour_id < len(NEIGHBOUR_PREFS):
            return {}
        return dict(NEIGHBOUR_PREFS[neighbour_id])

    def neighbour_preferences_text(self, neighbour_id: int) -> str:
        pref = self.neighbour_preferences(neighbour_id)
        if not pref:
            return ""
        parts = [f"lubi kolor {CAR_COLORS[pref['color']]['name']}",
                 "czyste auto",
                 f"chce: {CAR_FEATURES[pref['feature']]}",
                 f"budżet {pref['budget']} zł"]
        if pref["no_debt"]:
            parts.append("bez długu/mandatów")
        if pref["min_car_level"] > 1:
            parts.append(f"poziom auta min. {pref['min_car_level']}")
        return f"{pref['name']}: " + ", ".join(parts) + "."

    def car_has_feature(self, feature: str) -> bool:
        if feature == "neony":
            return self.installed_part == "neon"
        if feature == "plug":
            return self.installed_part == "plug"
        if feature == "opony_terenowe":
            return "opony" in self.upgrades or self.installed_part == "teren"
        if feature == "silnik":
            return "silnik" in self.upgrades
        return False

    def car_level(self) -> int:
        """Poziom auta: lepszy model + ulepszenia + zamontowana część."""
        base = {"grat": 1, "volt": 2, "pickup": 3, "gt": 4}.get(self.current_car, 1)
        return base + len(self.upgrades) + (1 if self.installed_part else 0)

    def car_value(self, neighbour_id: int | None = None) -> int:
        """Cena auta: baza modelu + ulepszenia + część + czyste + kolor sąsiada."""
        price = CAR_BASE_VALUE.get(self.current_car, 1800)
        price += sum(UPGRADE_VALUE.get(u, 0) for u in self.upgrades)
        if self.installed_part:
            price += TASKS[self.installed_part]["part_price"]
        if self.conversion_id in CONVERSIONS:
            price += CONVERSIONS[self.conversion_id]["value_bonus"]
        if not self.car_dirty:
            price += CLEAN_BONUS
        if neighbour_id is not None:
            pref = self.neighbour_preferences(neighbour_id)
            if pref and self.car_color == pref["color"]:
                price += COLOR_MATCH_BONUS.get(self.current_car, 500)
        return price

    def inspect_car(self, neighbour_id: int) -> dict:
        """Sąsiad ogląda auto krok po kroku. Zwraca dict: will_buy, price,
        reasons (co mu się nie podoba), likes, messages (komunikaty PL)."""
        pref = self.neighbour_preferences(neighbour_id)
        car_name = CARS[self.current_car]["name"]
        price = self.car_value(neighbour_id)
        result = {"will_buy": False, "price": price, "reasons": [], "likes": [],
                  "messages": [], "neighbour": pref.get("name", "Sąsiad")}
        if not pref:
            result["reasons"].append("Nie ma takiego sąsiada.")
            return result
        msgs = result["messages"]
        msgs.append(f"{pref['name']} ogląda twoje auto ({car_name})...")
        if neighbour_id in self.sold_to_neighbours:
            result["reasons"].append(
                f"{pref['name']} już kupił od ciebie auto i nie potrzebuje drugiego.")
            msgs.append(result["reasons"][-1])
            return result
        if self.current_task:
            result["reasons"].append(
                "Nie kupię auta w trakcie zadania — dokończ najpierw zadanie.")
            msgs.append(result["reasons"][-1])
            return result
        # kolor
        if self.car_color == pref["color"]:
            result["likes"].append(
                f"Kolor {CAR_COLORS[self.car_color]['name']} — taki właśnie lubię!")
        else:
            result["reasons"].append(
                f"Nie lubię tego koloru ({CAR_COLORS[self.car_color]['name']}), "
                f"wolę {CAR_COLORS[pref['color']]['name']}. Przemaluj auto w sklepie "
                f"({REPAINT_PRICE} zł) i pokaż mi jeszcze raz.")
        msgs.append(f"Kolor: {CAR_COLORS[self.car_color]['name']} "
                    f"(sąsiad lubi: {CAR_COLORS[pref['color']]['name']}).")
        # czystość
        if self.car_dirty:
            result["reasons"].append(
                "Nie kupię, auto jest brudne! Umyj je na myjni albo zestawem "
                "do mycia i wróć.")
        else:
            result["likes"].append("Auto czyste, błyszczy — super!")
        msgs.append("Auto jest " + ("brudne." if self.car_dirty else "czyste."))
        # wymagana część / ulepszenie
        if self.car_has_feature(pref["feature"]):
            result["likes"].append(f"Ma to, czego chcę: {CAR_FEATURES[pref['feature']]}!")
        else:
            extra = {"silnik": "Za słaby silnik! ", "neony": "Brakuje neonów! ",
                     "plug": "Brakuje pługa śnieżnego! ",
                     "opony_terenowe": "Brakuje opon terenowych! "}[pref["feature"]]
            result["reasons"].append(
                extra + f"Chcę auto z: {CAR_FEATURES[pref['feature']]}. "
                "Zamontuj/kup to i pokaż mi auto jeszcze raz.")
        # dług / mandaty
        if pref["no_debt"] and self.fine_debt > 0:
            result["reasons"].append(
                f"Masz dług/mandaty ({self.fine_debt} zł) — nie kupię. "
                "Zapłać dług w sklepie i wróć.")
        # poziom auta
        if self.car_level() < pref["min_car_level"]:
            result["reasons"].append(
                f"Auto za słabe (poziom {self.car_level()}), chcę poziom "
                f"min. {pref['min_car_level']}. Dokup ulepszenie albo część.")
        # budżet
        if price > pref["budget"]:
            result["reasons"].append(
                f"Za drogie dla mnie: {price} zł, a mój budżet to {pref['budget']} zł. "
                "Pokaż tańsze auto.")
        msgs.append(f"Cena auta: {price} zł (budżet sąsiada: {pref['budget']} zł).")
        result["will_buy"] = not result["reasons"]
        if result["will_buy"]:
            msgs.append(f"{pref['name']}: Podoba mi się! Kupuję za {price} zł!")
        else:
            msgs.append(f"{pref['name']}: Nie kupuję. " + " ".join(result["reasons"]))
        return result

    def sell_car_to_neighbour(self, neighbour_id: int) -> tuple[bool, str]:
        """Sprzedaż auta sąsiadowi — tylko gdy oględziny wypadną dobrze.
        Po sprzedaży gracz nigdy nie zostaje bez auta: jeśli nie ma innego,
        dostaje taniego grata zastępczego."""
        pref = self.neighbour_preferences(neighbour_id)
        if not pref:
            return False, "Nie ma takiego sąsiada."
        info = self.inspect_car(neighbour_id)
        if not info["will_buy"]:
            return False, (f"{pref['name']} nie kupuje auta. "
                           + " ".join(info["reasons"]))
        price = info["price"]
        sold_name = CARS[self.current_car]["name"]
        self.money += price
        self.cars_sold += 1
        self.sold_to_neighbours.append(neighbour_id)
        leveled = self.add_xp(40)
        # sprzedane auto odjeżdża razem z ulepszeniami i zamontowaną częścią
        if self.current_car in self.owned_cars:
            self.owned_cars.remove(self.current_car)
        self.car_colors.pop(self.current_car, None)
        self.upgrades = []
        self.installed_part = None
        self.phase = "choose" if self.workbench_placed else "tutorial"
        if self.owned_cars:
            self.current_car = self.owned_cars[0]
            self.car_color = self.car_colors.get(
                self.current_car, DEFAULT_CAR_COLOR.get(self.current_car, "czerwony"))
            replacement = (f"Zostaje ci auto: {CARS[self.current_car]['name']} "
                           f"(kolor {CAR_COLORS[self.car_color]['name']}).")
        else:
            self.owned_cars = ["grat"]
            self.current_car = "grat"
            self.car_color = "szary"
            self.car_colors = {"grat": "szary"}
            self.fuel_liters = max(self.fuel_liters, 8.0)
            replacement = ("Nie zostajesz bez auta: kupujesz kolejnego taniego "
                           "grata zastępczego. Lepsze auto (np. Teslo Model 3) "
                           "kupisz w sklepie, jak uzbierasz kasę.")
        self.car_dirty = self.current_car == "grat"
        msg = (f"Sprzedane! {pref['name']} kupił {sold_name} za {price} zł. "
               f"{replacement}")
        if leveled:
            msg += f" Awans na poziom {self.level}!"
        return True, msg

    def objective_text(self) -> str:
        if self.tutorial_step < 5 and self.phase == "tutorial":
            return TUTORIAL[min(self.tutorial_step, 4)]
        if self.phase == "choose" or (self.phase == "done" and not self.current_task):
            return "Wybierz zadanie z listy (przyciski po prawej)."
        if not self.current_task:
            return "Wybierz zadanie z listy."
        task = TASKS[self.current_task]
        if self.phase == "go_shop":
            missing = self.missing_tools_for_task(self.current_task)
            extra = ""
            if missing:
                extra = " Dokup narzędzia: " + ", ".join(TOOLS[t]["name"] for t in missing) + "."
            return f"Jedź do sklepu i kup: {task['part']} ({task['part_price']} zł).{extra}"
        if self.phase == "return":
            return "Wróć do garażu i zacznij montaż (E w garażu)."
        if self.phase == "install":
            steps = task["steps"]
            if self.install_step < len(steps):
                return (f"Montaż {self.install_step + 1}/{len(steps)}: "
                        f"{steps[self.install_step][1]}")
            return "Montaż skończony."
        if self.phase == "work":
            return (f"{task['work_name']} — punkty: "
                    f"{self.checkpoints_done}/{task['checkpoints']} (jedź za strzałką)")
        return task["name"]

    # ---------------------------------------------------------- zapis
    def to_dict(self) -> dict:
        return asdict(self)

    @classmethod
    def from_dict(cls, data: dict) -> "GameState":
        known = {f for f in cls.__dataclass_fields__}
        return cls(**{k: v for k, v in data.items() if k in known})


def save_path() -> Path:
    return Path.home() / ".caredit" / "save.json"


def save_game(state: GameState, path: Path | None = None) -> Path:
    path = path or save_path()
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(state.to_dict(), ensure_ascii=False, indent=2),
                    encoding="utf-8")
    return path


def load_game(path: Path | None = None) -> GameState:
    path = path or save_path()
    try:
        return GameState.from_dict(json.loads(path.read_text(encoding="utf-8")))
    except Exception:
        return GameState()


def run_self_test() -> int:
    """Pełny przebieg: samouczek -> zadanie -> montaż narzędziami -> praca -> sprzedaż."""
    s = GameState()
    assert START_MONEY == 1000
    assert s.money == START_MONEY and not s.tools and not s.workbench_placed
    # montaż zablokowany bez stołu/narzędzi
    ok, msg = s.can_install()
    assert not ok and "stołu" in msg, msg
    # samouczek
    s.tutorial_step = 1  # dojechał do sklepu
    ok, _ = s.buy_workbench(); assert ok
    ok, _ = s.buy_basic_tools(); assert ok
    assert s.money == START_MONEY - WORKBENCH_PRICE - BASIC_SET_PRICE
    assert set(BASIC_TOOLS) <= set(s.tools)
    ok, _ = s.place_workbench(); assert ok
    # zadanie: pług wymaga wiertarki, poziomicy, szczypiec, testera
    ok, msg = s.choose_task("plug"); assert ok, msg
    assert s.tutorial_step == 5
    while s.money < TASKS["plug"]["part_price"]:  # dorób na część, jak gracz
        s.delivery_job()
    ok, _ = s.buy_part(); assert ok
    ok, msg = s.start_install()
    assert not ok and "Brakuje narzędzi" in msg, msg  # bez narzędzi montaż zablokowany
    for tool in ("wiertarka", "poziomica", "szczypce", "tester"):
        ok, msg = s.buy_tool(tool)
        if not ok:  # dorób kasę dostawami, jak gracz
            while s.money < TOOLS[tool]["price"]:
                s.delivery_job()
            ok, msg = s.buy_tool(tool)
        assert ok, msg
    ok, msg = s.start_install(); assert ok, msg
    # złe narzędzie -> komunikat co trzeba
    ok, msg = s.install_click("mlotek") if "mlotek" in s.tools else (False, "")
    if not ok:
        ok2, msg2 = s.install_click("srubokret")  # pierwszy krok to lewarek
        assert not ok2 and "Lewarek" in msg2, msg2
    # właściwe narzędzia po kolei
    for tool, _desc in TASKS["plug"]["steps"]:
        ok, msg = s.install_click(tool)
        assert ok, msg
    assert s.phase == "work" and s.installed_part == "plug"
    money_before = s.money
    for _ in range(TASKS["plug"]["checkpoints"]):
        ok, msg = s.checkpoint(); assert ok, msg
    assert s.money == money_before + TASKS["plug"]["reward"]
    assert s.current_task is None and s.completed["plug"] == 1
    # sprzedaż części
    ok, msg = s.sell_part(); assert ok, msg
    assert s.installed_part is None
    # pozostałe zadania mają kroki z istniejącymi narzędziami
    for tid, task in TASKS.items():
        assert len(task["steps"]) >= 5
        for tool, desc in task["steps"]:
            assert tool in TOOLS and desc
    # zapis/odczyt
    import tempfile
    with tempfile.TemporaryDirectory() as tmp:
        p = Path(tmp) / "save.json"
        save_game(s, p)
        s2 = load_game(p)
        assert s2.money == s.money and s2.level == s.level and s2.tools == s.tools
    # --- śnieg i błoto: zakopanie, zła łopata, odkopanie dobrą
    ok, msg = s.buy_tool("lopata_snieg"); assert ok, msg
    ok, msg = s.get_stuck("snieg"); assert ok and "Zakopałeś się" in msg, msg
    ok, msg = s.dig_out("szpadel")  # nie ma szpadla / zła łopata do śniegu
    assert not ok and "Łopata do odśnieżania" in msg, msg
    for _ in range(DIG_CLICKS):
        ok, msg = s.dig_out("lopata_snieg"); assert ok, msg
    assert s.stuck_kind is None and "Odkopane" in msg, msg
    # błoto bez szpadla -> pomoc drogowa (kasa nie schodzi poniżej 0)
    ok, _ = s.get_stuck("bloto"); assert ok
    ok, msg = s.dig_out(None); assert not ok and "Szpadel" in msg, msg
    money_before = s.money
    ok, msg = s.roadside_help(); assert ok, msg
    assert s.stuck_kind is None and s.money == money_before - ROADSIDE_HELP_PRICE
    # --- policja: mandat tylko przy przekroczeniu i policji w zasięgu
    ok, _ = s.speeding_fine(45, police_near=True); assert not ok      # przepisowo
    ok, _ = s.speeding_fine(90, police_near=False); assert not ok     # brak policji
    money_before = s.money
    assert fine_amount(65) == 200 and fine_amount(75) == 400 and fine_amount(95) == 800
    ok, msg = s.speeding_fine(65, police_near=True)  # 15 km/h ponad limit = 200 zł
    assert ok and "Mandat 200" in msg and s.money == money_before - 200, msg
    s.money = 50  # biedny kierowca: reszta mandatu to dług
    ok, msg = s.speeding_fine(95, police_near=True); assert ok, msg  # mandat 800 zł
    assert s.money == 0 and s.fine_debt == 800 - 50, (s.money, s.fine_debt)
    s.money = 1000
    ok, msg = s.pay_debt(); assert ok and s.fine_debt == 0, msg
    # --- sąsiedzi: praca wymaga narzędzia, płaci kasę
    ok, msg = s.do_neighbour_job("mycie")  # brak zestawu do mycia
    assert not ok and "Zestaw do mycia" in msg, msg
    ok, _ = s.buy_tool("mycie"); assert ok
    money_before = s.money
    ok, msg = s.do_neighbour_job("mycie"); assert ok, msg
    assert s.money == money_before + NEIGHBOUR_JOBS["mycie"]["pay"]
    ok, msg = s.do_neighbour_job("snieg_podjazd"); assert ok, msg  # łopata już jest
    # --- ulepszenia i drugie auto
    grip_before = s.car_stats()["grip"]
    while s.money < UPGRADES["opony"]["price"]:
        s.delivery_job()
    ok, msg = s.buy_upgrade("opony"); assert ok, msg
    assert s.car_stats()["grip"] > grip_before
    assert s.hazard_stuck_seconds() > 1.2
    ok, msg = s.buy_car("pickup")
    if not ok:  # dorób u sąsiadów / na dostawach, jak gracz
        while s.money < CARS["pickup"]["price"]:
            s.do_neighbour_job("zakupy")
        ok, msg = s.buy_car("pickup")
    assert ok, msg
    ok, msg = s.cycle_car(); assert ok and s.current_car == "pickup", msg
    assert s.car_stats()["grip"] >= 2.2  # terenówka + lepsze opony
    # zapis z nowymi polami
    with tempfile.TemporaryDirectory() as tmp:
        p = Path(tmp) / "save.json"
        save_game(s, p)
        s3 = load_game(p)
        assert s3.current_car == "pickup" and "opony" in s3.upgrades
        assert s3.tickets == s.tickets and s3.neighbour_jobs_done == s.neighbour_jobs_done
    # --- sprzedaż auta sąsiadowi: odmowa z powodami -> poprawki -> kupno
    s4 = GameState()
    s4.money = 5000
    s4.tutorial_step = 5
    s4.workbench_placed = True
    s4.phase = "choose"
    s4.tools = ["mycie"]
    s4.car_dirty = True
    info = s4.inspect_car(1)  # Pani Zosia: żółty, czyste, neony
    assert not info["will_buy"] and len(info["reasons"]) >= 3, info
    ok, msg = s4.sell_car_to_neighbour(1)
    assert not ok and "brudne" in msg and "żółty" in msg and "neon" in msg.lower(), msg
    ok, msg = s4.car_wash(premium=True); assert ok and not s4.car_dirty, msg
    assert s4.money == 5000 - CAR_WASH_PREMIUM_PRICE
    s4.make_car_dirty(); assert not s4.car_dirty  # wosk chroni auto
    ok, msg = s4.repaint("zolty"); assert ok, msg
    s4.installed_part = "neon"
    info = s4.inspect_car(1)
    assert info["will_buy"] and info["price"] == 2000, info  # grat tani
    ok, msg = s4.sell_car_to_neighbour(1); assert ok, msg
    assert s4.money == 5000 - CAR_WASH_PREMIUM_PRICE - REPAINT_PRICE + 2000
    assert s4.owned_cars == ["grat"] and s4.current_car == "grat"  # grat zastępczy
    assert s4.sold_to_neighbours == [1] and s4.installed_part is None
    ok, msg = s4.sell_car_to_neighbour(1)  # ten sam sąsiad drugi raz nie kupi
    assert not ok and "już kupił" in msg, msg
    # --- pukanie do drzwi: puk-puk -> drzwi -> sąsiad wychodzi -> menu
    visit = NeighbourVisit(0)
    assert visit.knock() and visit.line == "Puk, puk!" and visit.busy
    assert not visit.knock()  # nie pukamy drugi raz w trakcie animacji
    stages = []
    for _ in range(200):
        changed = visit.update(0.1)
        if changed:
            stages.append(changed)
        if visit.menu_ready:
            break
    assert stages == ["door_opening", "coming_out", "talking"], stages
    assert "Pan Marek" in visit.line and visit.neighbour_out
    # oględziny auta w chmurce, linia po linii
    visit.start_inspection(["Oglądam auto...", "Kolor ładny!", "Kupuję!"])
    assert visit.line == "Oglądam auto..." and visit.busy
    seen = [visit.line]
    for _ in range(200):
        changed = visit.update(0.1)
        if changed == "inspection_line":
            seen.append(visit.line)
        if visit.stage == "talking":
            break
    assert seen == ["Oglądam auto...", "Kolor ładny!", "Kupuję!"], seen
    visit.go_home()
    stages = []
    for _ in range(200):
        changed = visit.update(0.1)
        if changed:
            stages.append(changed)
        if visit.stage == "idle":
            break
    assert stages == ["door_closing", "idle"] and visit.line == "", stages
    # --- myjnia: automat, płatność kartą i gotówką
    s5 = GameState()
    s5.car_dirty = True
    ok, msg = s5.car_wash(payment="karta")
    assert ok and "Płatność kartą zaakceptowana" in msg and not s5.car_dirty, msg
    assert s5.money == START_MONEY - CAR_WASH_PRICE
    s5.car_dirty = True
    ok, msg = s5.car_wash(premium=True, payment="gotowka")
    assert ok and "Zapłacono gotówką" in msg and s5.dirt_resistance == 2, msg
    ok, msg = s5.car_wash(payment="blik")
    assert not ok and "kartę albo gotówkę" in msg, msg
    # --- kamera FPP: domyślna, V/F5 przełącza, menu zwalnia myszkę
    assert DEFAULT_VIEW == VIEW_FPP
    assert toggle_view(VIEW_FPP) == VIEW_THIRD
    assert toggle_view(VIEW_THIRD) == VIEW_FPP
    assert clamp_look_pitch(999) == LOOK_PITCH_LIMIT
    assert clamp_look_pitch(-999) == -LOOK_PITCH_LIMIT
    assert clamp_driver_yaw(999) == DRIVER_YAW_LIMIT
    assert should_lock_mouse(VIEW_FPP, menu_open=False)
    assert not should_lock_mouse(VIEW_FPP, menu_open=True)       # menu sklepu itd.
    assert not should_lock_mouse(VIEW_FPP, menu_open=False, released=True)  # Esc
    assert not should_lock_mouse(VIEW_THIRD, menu_open=False)
    # --- dialog z sąsiadem: praca TAK/NIE, darowizna mega rzadko (5%)
    assert ask_neighbour_work(random.Random(1)) is True
    assert ask_neighbour_work(random.Random(0)) is False
    assert ask_donation(random.Random(0)) == 0          # zwykle odmawia
    gift = ask_donation(random.Random(31))              # rzadki traf
    assert DONATION_MIN <= gift <= DONATION_MAX, gift
    gifts = [ask_donation(random.Random(i)) for i in range(1000)]
    assert 0 < sum(1 for g in gifts if g) < 120, "darowizna ma być mega rzadka"
    # --- bank: pożyczka, umowa, rata, spłata, kara po terminie
    b = GameState()
    assert loan_limit(1) == 1000 and loan_limit(3) == 3000 and loan_limit(9) == 5000
    assert loan_offer(1000) == {"amount": 1000, "total": 1100, "cost": 100,
                                "installment": 158, "term_days": 7}
    ok, msg = b.take_loan(3000)
    assert not ok and "zdolności" in msg, msg          # poziom 1 = limit 1000
    ok, msg = b.take_loan(1000)
    assert ok and b.money == 2000 and b.loan_remaining == 1100, msg
    assert b.loan_days_left == 7
    ok, msg = b.take_loan(1000)
    assert not ok and "drugiej" in msg, msg            # jedna pożyczka naraz
    msgs = b.loan_due(GAME_DAY_SECONDS)                # minął dzień gry
    assert msgs and "rata" in msgs[0] and b.loan_days_left == 6, msgs
    ok, msg = b.repay_loan(b.loan_installment)         # spłata raty
    assert ok and b.loan_remaining == 1100 - 158, msg
    msgs = b.loan_due(8 * GAME_DAY_SECONDS)            # po terminie
    assert any("po terminie" in m for m in msgs), msgs
    assert b.loan_overdue_days >= 1
    ok, msg = b.repay_loan()                           # spłata całości
    assert ok and not b.has_loan, msg
    # --- grat na start, biegi P R N D, paliwo/bateria, katalog, budowa od zera
    g = GameState()
    assert g.current_car == "grat" and not g.is_electric and g.car_dirty
    assert shift_gear("P", "D", 0)[1] == "D"
    assert not shift_gear("D", "P", 60)[0]
    assert gear_allows_drive("D", True, True)
    assert not gear_allows_drive("N", True, True)
    assert not gear_allows_drive("D", True, False)
    ok, msg = g.refuel(10, "karta"); assert ok and "kartą" in msg, msg
    ev = GameState(money=5000, owned_cars=["volt"], current_car="volt",
                   battery_pct=40)
    assert ev.is_electric
    ok, msg = ev.charge_battery(20, "karta"); assert ok, msg
    assert len(CONVERSIONS) >= 100
    assert len({c["name"] for c in CONVERSIONS.values()}) == len(CONVERSIONS)
    assert all(c["price"] > 0 and c["job_pay"] > 0 for c in CONVERSIONS.values())
    rich = GameState(money=100000, level=10, tools=list(TOOLS))
    conv = next(c for c in CONVERSIONS.values()
                if c["car"] == "grat" and c["type"] == "Taksówka")
    ok, msg = rich.buy_conversion(conv["id"]); assert ok, msg
    ok, msg = rich.conversion_job(); assert ok, msg
    for i in range(5):
        ok, msg = rich.complete_contract(random.Random(i)); assert ok, msg
        assert rich.contract is not None      # kontrakty bez końca
    for pid in ("karoseria_sedan", "silnik_benzyna_mocny", "skrzynia_automat",
                "kola_felgi_opony", "hamulce", "zawieszenie", "wnetrze",
                "swiatla", "szyby", "wydech", "akumulator", "chlodnica"):
        ok, msg = rich.buy_build_part(pid); assert ok, msg
    for _stage in BUILD_STAGES:
        ok, msg = rich.assemble_build_stage(); assert ok, msg
    assert "custom" in rich.owned_cars
    # --- mega sklep: działy, kasa, kradzież, komornik, ucieczka
    assert len(SHOP_DEPARTMENTS) == 8 and len(SHOP_SHELF_ITEMS) >= 16
    shopper = GameState(money=3000, tools=["wiertarka"])
    ok, msg = shopper.pay_at_checkout("tool:mlotek", "karta"); assert ok, msg
    ok, msg = shopper.steal_item("buildpart:silnik_benzyna_mocny")
    assert ok and "ALARM" in msg and shopper.wanted_level == 1, msg
    ok, msg = shopper.bailiff_seizure()
    assert ok and "KOMORNIK" in msg and shopper.stolen_value == 0, msg
    ok, msg = shopper.steal_item("tool:tester"); assert ok, msg
    ok, msg = shopper.escape_police()
    assert ok and shopper.wanted_level == 2 and "tester" in shopper.tools, msg
    print("CarEdit self-test OK: kamera FPP (V/F5), samouczek, sklep, narzędzia, montaż, praca, "
          "sprzedaż części i auta sąsiadowi, myjnia z płatnością kartą, "
          "lakierowanie, śnieg/błoto i łopaty, policja i mandaty, "
          "sąsiedzi: pukanie, dialog (auto/praca/darowizna), bank-budynek i pożyczka, "
          "grat na start, biegi P R N D, paliwo i bateria, katalog 100+ przeróbek, "
          "kontrakty bez końca, budowa auta od zera, mega sklep i komornik, "
          f"ulepszenia i auto, zapis. Kasa={s.money} zł, poziom={s.level}, "
          f"narzędzi={len(s.tools)}, mandatów={s.tickets}, "
          f"prac u sąsiadów={s.neighbour_jobs_done}")
    return 0


if __name__ == "__main__":
    raise SystemExit(run_self_test())
