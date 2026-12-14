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
    "silnik": {"name": "Mocniejszy silnik", "price": 1800,
               "desc": "auto jedzie szybciej i lepiej przyspiesza"},
    "opony":  {"name": "Lepsze opony (zimowe/terenowe)", "price": 1200,
               "desc": "auto rzadziej zakopuje się w śniegu i błocie"},
}
CARS = {
    "volt":   {"name": "Volt S", "price": 0, "max_speed": 27, "accel": 16,
               "grip": 1.0, "desc": "elektryczny sedan, twoje pierwsze auto"},
    "pickup": {"name": "Volt Pickup 4x4", "price": 9000, "max_speed": 25, "accel": 15,
               "grip": 2.2, "desc": "terenówka — prawie nie zakopuje się w śniegu/błocie"},
    "gt":     {"name": "Volt GT Sport", "price": 14000, "max_speed": 34, "accel": 21,
               "grip": 0.9, "desc": "sportowe auto — bardzo szybkie (uważaj na policję!)"},
}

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
}
DEFAULT_CAR_COLOR = {"volt": "czerwony", "pickup": "niebieski", "gt": "zolty"}
REPAINT_PRICE = 1800        # lakierowanie auta w sklepie (z myciem)
CAR_WASH_PRICE = 40
CAR_WASH_PREMIUM_PRICE = 60  # program premium z woskiem — auto dłużej czyste        # myjnia samochodowa na mapie
CAR_BASE_VALUE = {"volt": 5000, "pickup": 10500, "gt": 16500}  # cena sprzedaży bazowa
UPGRADE_VALUE = {"silnik": 1400, "opony": 900}   # ile ulepszenie dokłada do ceny
CLEAN_BONUS = 300          # czyste auto jest warte więcej
COLOR_MATCH_BONUS = 2200  # kolor sąsiada — lakierowanie (1800) się opłaca    # kolor taki, jak lubi sąsiad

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
    {"name": "Pan Marek", "budget": 10000, "color": "niebieski", "clean": True,
     "feature": "opony_terenowe", "no_debt": False, "min_car_level": 1},
    {"name": "Pani Zosia", "budget": 8500, "color": "zolty", "clean": True,
     "feature": "neony", "no_debt": False, "min_car_level": 1},
    {"name": "Pan Tomek", "budget": 19000, "color": "czarny", "clean": True,
     "feature": "silnik", "no_debt": True, "min_car_level": 1},
    {"name": "Pani Ania", "budget": 10000, "color": "czerwony", "clean": True,
     "feature": "plug", "no_debt": False, "min_car_level": 2},
]

# ---------------------------------------------------------------- zadania
# steps: (narzędzie, opis czynności jak w prawdziwym warsztacie)
TASKS = {
    "plug": {
        "name": "Zamień Volt S w pług śnieżny",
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
    owned_cars: list = field(default_factory=lambda: ["volt"])
    current_car: str = "volt"
    fine_debt: int = 0        # niezapłacona część mandatów (kasa nie schodzi poniżej 0)
    tickets: int = 0          # ile mandatów dostałeś
    stuck_kind: str | None = None   # "snieg" | "bloto" | None
    dig_progress: int = 0
    neighbour_jobs_done: int = 0
    car_color: str = "czerwony"     # aktualny lakier auta
    car_colors: dict = field(default_factory=dict)  # lakier każdego posiadanego auta
    car_dirty: bool = False         # auto brudne (np. po zakopaniu w błocie/śniegu)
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
        return {"max_speed": max_speed, "accel": accel, "grip": grip,
                "max_kmh": round(max_speed * 3.6)}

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

    def buy_car(self, car_id: str) -> tuple[bool, str]:
        if car_id not in CARS:
            return False, "Nie ma takiego auta."
        car = CARS[car_id]
        if car_id in self.owned_cars:
            return False, f"Masz już auto: {car['name']}."
        if self.money < car["price"]:
            return False, (f"Brakuje kasy na {car['name']} ({car['price']} zł). "
                           "Dorób u sąsiadów, na zadaniach i dostawach.")
        self.money -= car["price"]
        self.owned_cars.append(car_id)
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
        base = {"volt": 1, "pickup": 2, "gt": 3}.get(self.current_car, 1)
        return base + len(self.upgrades) + (1 if self.installed_part else 0)

    def car_value(self, neighbour_id: int | None = None) -> int:
        """Cena auta: baza modelu + ulepszenia + część + czyste + kolor sąsiada."""
        price = CAR_BASE_VALUE.get(self.current_car, 1800)
        price += sum(UPGRADE_VALUE.get(u, 0) for u in self.upgrades)
        if self.installed_part:
            price += TASKS[self.installed_part]["part_price"]
        if not self.car_dirty:
            price += CLEAN_BONUS
        if neighbour_id is not None:
            pref = self.neighbour_preferences(neighbour_id)
            if pref and self.car_color == pref["color"]:
                price += COLOR_MATCH_BONUS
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
        dostaje podstawowe auto zastępcze Volt S."""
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
            self.owned_cars = ["volt"]
            self.current_car = "volt"
            self.car_color = "czerwony"
            self.car_colors = {"volt": "czerwony"}
            replacement = ("Nie zostajesz bez auta: dostajesz podstawowe auto "
                           "zastępcze Volt S (czerwone). Lepsze kupisz w sklepie.")
        self.car_dirty = False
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
    assert info["will_buy"] and info["price"] == 7800, info
    ok, msg = s4.sell_car_to_neighbour(1); assert ok, msg
    assert s4.money == 5000 - CAR_WASH_PREMIUM_PRICE - REPAINT_PRICE + 7800
    assert s4.owned_cars == ["volt"] and s4.current_car == "volt"  # auto zastępcze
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
    print("CarEdit self-test OK: kamera FPP (V/F5), samouczek, sklep, narzędzia, montaż, praca, "
          "sprzedaż części i auta sąsiadowi, myjnia z płatnością kartą, "
          "lakierowanie, śnieg/błoto i łopaty, policja i mandaty, "
          "sąsiedzi: pukanie, dialog (auto/praca/darowizna), bank i pożyczka, "
          f"ulepszenia i auto, zapis. Kasa={s.money} zł, poziom={s.level}, "
          f"narzędzi={len(s.tools)}, mandatów={s.tickets}, "
          f"prac u sąsiadów={s.neighbour_jobs_done}")
    return 0


if __name__ == "__main__":
    raise SystemExit(run_self_test())
