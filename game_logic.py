"""Logika gry CarEdit (bez silnika 3D) — testowalna w --self-test i unittest."""
from __future__ import annotations

import json
from dataclasses import dataclass, field, asdict
from pathlib import Path

# ---------------------------------------------------------------- narzędzia
TOOLS = {
    "srubokret":   {"name": "Śrubokręt",            "price": 40,  "basic": True},
    "klucze":      {"name": "Klucze nasadowe/oczkowe", "price": 80, "basic": True},
    "lewarek":     {"name": "Lewarek (podnośnik)",  "price": 120, "basic": True},
    "klucz_do_kol": {"name": "Klucz do kół",        "price": 60,  "basic": True},
    "wiertarka":   {"name": "Wiertarka",            "price": 200, "basic": False},
    "mlotek":      {"name": "Młotek",               "price": 50,  "basic": False},
    "szczypce":    {"name": "Szczypce",             "price": 60,  "basic": False},
    "tasma":       {"name": "Taśma miernicza",      "price": 30,  "basic": False},
    "poziomica":   {"name": "Poziomica",            "price": 70,  "basic": False},
    "kable":       {"name": "Zestaw kabli i złączek", "price": 90, "basic": False},
    "tester":      {"name": "Tester / sprawdzenie", "price": 90,  "basic": False},
    "lopata_snieg": {"name": "Łopata do odśnieżania", "price": 90, "basic": False},
    "szpadel":     {"name": "Szpadel (do błota)",    "price": 100, "basic": False},
    "mycie":       {"name": "Zestaw do mycia auta",   "price": 60, "basic": False},
}
# narzędzia terenowe/pomocnicze — nie pokazujemy ich na pasku montażu w garażu
NON_INSTALL_TOOLS = {"lopata_snieg", "szpadel", "mycie"}
BASIC_TOOLS = [k for k, v in TOOLS.items() if v["basic"]]
BASIC_SET_PRICE = sum(TOOLS[k]["price"] for k in BASIC_TOOLS)  # 300
WORKBENCH_PRICE = 250
WORKBENCH_PRO_PRICE = 600
START_MONEY = 1500  # starcza na stół, podstawowe narzędzia i pierwsze zadanie

# ---------------------------------------------------------------- śnieg/błoto, policja
SPEED_LIMIT_KMH = 50
FINE_AMOUNT = 200          # mandat za przekroczenie prędkości przy policji
ROADSIDE_HELP_PRICE = 150  # pomoc drogowa, gdy zakopiesz się bez łopaty
DIG_CLICKS = 4             # ile razy trzeba kopać łopatą, żeby wyjechać
HAZARDS = {
    "snieg": {"name": "głęboki śnieg", "tool": "lopata_snieg"},
    "bloto": {"name": "błoto", "tool": "szpadel"},
}

# ---------------------------------------------------------------- ulepszenia i auta
UPGRADES = {
    "silnik": {"name": "Mocniejszy silnik", "price": 800,
               "desc": "auto jedzie szybciej i lepiej przyspiesza"},
    "opony":  {"name": "Lepsze opony (zimowe/terenowe)", "price": 600,
               "desc": "auto rzadziej zakopuje się w śniegu i błocie"},
}
CARS = {
    "volt":   {"name": "Volt S", "price": 0, "max_speed": 27, "accel": 16,
               "grip": 1.0, "desc": "elektryczny sedan, twoje pierwsze auto"},
    "pickup": {"name": "Volt Pickup 4x4", "price": 2500, "max_speed": 25, "accel": 15,
               "grip": 2.2, "desc": "terenówka — prawie nie zakopuje się w śniegu/błocie"},
    "gt":     {"name": "Volt GT Sport", "price": 4000, "max_speed": 34, "accel": 21,
               "grip": 0.9, "desc": "sportowe auto — bardzo szybkie (uważaj na policję!)"},
}

# ---------------------------------------------------------------- sąsiedzi: dorabianie
NEIGHBOUR_JOBS = {
    "snieg_podjazd": {"name": "Odśnież podjazd sąsiada", "pay": 160, "xp": 20,
                      "tools": ["lopata_snieg"], "clicks": 4,
                      "desc": "Łopatą do odśnieżania odkop podjazd (E x4 przy domu)."},
    "zakupy": {"name": "Przewieź sąsiadowi zakupy", "pay": 180, "xp": 20,
               "tools": [], "clicks": 0,
               "desc": "Jedź do sklepu po zakupy i wróć z nimi do sąsiada."},
    "mycie": {"name": "Umyj auto sąsiada", "pay": 140, "xp": 15,
              "tools": ["mycie"], "clicks": 4,
              "desc": "Zestawem do mycia umyj auto sąsiada (E x4 przy domu)."},
    "kolo": {"name": "Wymień koło w aucie sąsiada", "pay": 260, "xp": 30,
             "tools": ["lewarek", "klucz_do_kol"], "clicks": 3,
             "desc": "Lewarek + klucz do kół: podnieś auto, odkręć i dokręć koło (E x3)."},
}

# ---------------------------------------------------------------- zadania
# steps: (narzędzie, opis czynności jak w prawdziwym warsztacie)
TASKS = {
    "plug": {
        "name": "Zamień Volt S w pług śnieżny",
        "part": "Pług śnieżny",
        "part_price": 400,
        "reward": 950,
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
        "reward": 750,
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
        "part_price": 500,
        "reward": 1150,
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
        return True, f"Jedziesz teraz autem: {CARS[car_id]['name']}."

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
        paid = min(self.money, FINE_AMOUNT)
        self.money -= paid
        rest = FINE_AMOUNT - paid
        if rest:
            self.fine_debt += rest
        self.tickets += 1
        msg = (f"POLICJA! Jechałeś {int(speed_kmh)} km/h, a limit to {SPEED_LIMIT_KMH} km/h. "
               f"Mandat {FINE_AMOUNT} zł (zapłacono {paid} zł).")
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
    ok, msg = s.speeding_fine(90, police_near=True)
    assert ok and "Mandat" in msg and s.money == money_before - FINE_AMOUNT, msg
    s.money = 50  # biedny kierowca: reszta mandatu to dług
    ok, msg = s.speeding_fine(95, police_near=True); assert ok, msg
    assert s.money == 0 and s.fine_debt == FINE_AMOUNT - 50, (s.money, s.fine_debt)
    s.money = 500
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
    print("CarEdit self-test OK: samouczek, sklep, narzędzia, montaż, praca, "
          "sprzedaż, śnieg/błoto i łopaty, policja i mandaty, sąsiedzi, "
          f"ulepszenia i auto, zapis. Kasa={s.money} zł, poziom={s.level}, "
          f"narzędzi={len(s.tools)}, mandatów={s.tickets}, "
          f"prac u sąsiadów={s.neighbour_jobs_done}")
    return 0


if __name__ == "__main__":
    raise SystemExit(run_self_test())
