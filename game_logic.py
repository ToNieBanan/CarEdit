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
}
BASIC_TOOLS = [k for k, v in TOOLS.items() if v["basic"]]
BASIC_SET_PRICE = sum(TOOLS[k]["price"] for k in BASIC_TOOLS)  # 300
WORKBENCH_PRICE = 250
WORKBENCH_PRO_PRICE = 600
START_MONEY = 1500  # starcza na stół, podstawowe narzędzia i pierwsze zadanie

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
    print("CarEdit self-test OK: samouczek, sklep, narzędzia, montaż, praca, "
          f"sprzedaż, zapis. Kasa={s.money} zł, poziom={s.level}, "
          f"narzędzi={len(s.tools)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(run_self_test())
