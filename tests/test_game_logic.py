import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent.parent))

from game_logic import (BASIC_TOOLS, START_MONEY, TASKS, TOOLS,
                        WORKBENCH_PRICE, GameState, load_game, save_game)


def ready_state():
    s = GameState()
    s.tutorial_step = 1
    assert s.buy_workbench()[0]
    assert s.buy_basic_tools()[0]
    assert s.place_workbench()[0]
    return s


class TestTutorial(unittest.TestCase):
    def test_start_empty_garage(self):
        s = GameState()
        self.assertEqual(s.money, START_MONEY)
        self.assertFalse(s.workbench_placed)
        self.assertEqual(s.tools, [])

    def test_install_blocked_without_tools(self):
        s = GameState()
        ok, msg = s.can_install()
        self.assertFalse(ok)
        self.assertIn("stołu", msg)

    def test_tutorial_flow_and_money(self):
        s = ready_state()
        self.assertEqual(s.money, START_MONEY - WORKBENCH_PRICE - 440)
        self.assertEqual(START_MONEY, 1000)  # kasa startowa 1k
        self.assertTrue(set(BASIC_TOOLS) <= set(s.tools))
        self.assertEqual(s.tutorial_step, 4)


class TestTasks(unittest.TestCase):
    def test_every_task_has_real_tool_steps(self):
        for task in TASKS.values():
            self.assertGreaterEqual(len(task["steps"]), 5)
            for tool, desc in task["steps"]:
                self.assertIn(tool, TOOLS)
                self.assertTrue(desc)

    def test_wrong_tool_message_says_what_is_needed(self):
        s = ready_state()
        for tool in s.missing_tools_for_task("neon"):
            while s.money < TOOLS[tool]["price"]:
                s.delivery_job()
            self.assertTrue(s.buy_tool(tool)[0])
        self.assertTrue(s.choose_task("neon")[0])
        while s.money < TASKS["neon"]["part_price"]:
            s.delivery_job()
        self.assertTrue(s.buy_part()[0])
        self.assertTrue(s.start_install()[0])
        ok, msg = s.install_click("mlotek" if "mlotek" in s.tools else "klucze")
        self.assertFalse(ok)
        self.assertIn("Taśma", msg)  # pierwszy krok neonów to taśma miernicza

    def test_full_task_reward_and_sell(self):
        s = ready_state()
        for tool in s.missing_tools_for_task("plug"):
            while s.money < TOOLS[tool]["price"]:
                s.delivery_job()
            s.buy_tool(tool)
        s.choose_task("plug")
        while s.money < TASKS["plug"]["part_price"]:
            s.delivery_job()
        self.assertTrue(s.buy_part()[0])
        self.assertTrue(s.start_install()[0])
        for tool, _ in TASKS["plug"]["steps"]:
            self.assertTrue(s.install_click(tool)[0])
        self.assertEqual(s.phase, "work")
        before = s.money
        for _ in range(TASKS["plug"]["checkpoints"]):
            s.checkpoint()
        self.assertEqual(s.money, before + TASKS["plug"]["reward"])
        self.assertTrue(s.sell_part()[0])

    def test_level_up(self):
        s = GameState()
        self.assertTrue(s.add_xp(100))
        self.assertEqual(s.level, 2)

    def test_save_load(self):
        s = ready_state()
        s.money = 777
        with tempfile.TemporaryDirectory() as tmp:
            p = Path(tmp) / "save.json"
            save_game(s, p)
            s2 = load_game(p)
        self.assertEqual(s2.money, 777)
        self.assertEqual(s2.tools, s.tools)
        self.assertTrue(s2.workbench_placed)


if __name__ == "__main__":
    unittest.main()


from game_logic import (CARS, DIG_CLICKS, FINE_AMOUNT, NEIGHBOUR_JOBS,
                        ROADSIDE_HELP_PRICE, SPEED_LIMIT_KMH, UPGRADES)


class TestSnowMudPoliceNeighbours(unittest.TestCase):
    def test_stuck_and_dig_out_with_right_shovel(self):
        s = ready_state()
        self.assertTrue(s.buy_tool("lopata_snieg")[0])
        ok, msg = s.get_stuck("snieg")
        self.assertTrue(ok)
        self.assertIn("Zakopałeś się", msg)
        ok, msg = s.dig_out("szpadel")  # zła łopata / brak szpadla
        self.assertFalse(ok)
        self.assertIn("Łopata do odśnieżania", msg)
        for _ in range(DIG_CLICKS):
            ok, msg = s.dig_out("lopata_snieg")
            self.assertTrue(ok)
        self.assertIsNone(s.stuck_kind)

    def test_mud_needs_spade_and_roadside_help(self):
        s = ready_state()
        s.get_stuck("bloto")
        ok, msg = s.dig_out(None)
        self.assertFalse(ok)
        self.assertIn("Szpadel", msg)
        before = s.money
        ok, _ = s.roadside_help()
        self.assertTrue(ok)
        self.assertEqual(s.money, before - ROADSIDE_HELP_PRICE)
        self.assertIsNone(s.stuck_kind)

    def test_speeding_fine_only_with_police_and_debt(self):
        s = ready_state()
        self.assertFalse(s.speeding_fine(SPEED_LIMIT_KMH, police_near=True)[0])
        self.assertFalse(s.speeding_fine(90, police_near=False)[0])
        s.money = 2000
        before = s.money
        ok, msg = s.speeding_fine(90, police_near=True)
        self.assertTrue(ok)
        self.assertIn("Mandat", msg)
        self.assertEqual(s.money, before - 800)  # 40 ponad limit
        s.money = 30
        s.speeding_fine(95, police_near=True)
        self.assertEqual(s.money, 0)  # kasa nie schodzi poniżej 0
        self.assertEqual(s.fine_debt, 800 - 30)
        s.money = 1000
        self.assertTrue(s.pay_debt()[0])
        self.assertEqual(s.fine_debt, 0)

    def test_neighbour_job_pays_and_needs_tools(self):
        s = ready_state()
        ok, msg = s.do_neighbour_job("snieg_podjazd")
        self.assertFalse(ok)
        self.assertIn("Łopata do odśnieżania", msg)
        s.buy_tool("lopata_snieg")
        before = s.money
        ok, _ = s.do_neighbour_job("snieg_podjazd")
        self.assertTrue(ok)
        self.assertEqual(s.money, before + NEIGHBOUR_JOBS["snieg_podjazd"]["pay"])
        self.assertEqual(s.neighbour_jobs_done, 1)

    def test_upgrades_and_second_car(self):
        s = ready_state()
        grip0 = s.car_stats()["grip"]
        while s.money < UPGRADES["opony"]["price"]:
            s.delivery_job()
        self.assertTrue(s.buy_upgrade("opony")[0])
        self.assertGreater(s.car_stats()["grip"], grip0)
        while s.money < CARS["pickup"]["price"]:
            s.do_neighbour_job("zakupy")
        self.assertTrue(s.buy_car("pickup")[0])
        self.assertTrue(s.cycle_car()[0])
        self.assertEqual(s.current_car, "pickup")

    def test_shovels_are_cheap_and_early(self):
        self.assertLessEqual(TOOLS["lopata_snieg"]["price"], 120)
        self.assertLessEqual(TOOLS["szpadel"]["price"], 120)


from game_logic import (CAR_WASH_PREMIUM_PRICE, CAR_WASH_PRICE, NEIGHBOUR_PREFS,
                        REPAINT_PRICE, fine_amount)


class TestSellCarToNeighbour(unittest.TestCase):
    def seller_state(self):
        s = ready_state()
        s.money = 5000
        s.tutorial_step = 5
        s.phase = "choose"
        return s

    def test_neighbour_refuses_and_says_what_is_wrong(self):
        s = self.seller_state()
        s.car_dirty = True
        info = s.inspect_car(1)  # Pani Zosia: żółty, czyste, neony
        self.assertFalse(info["will_buy"])
        reasons = " ".join(info["reasons"])
        self.assertIn("brudne", reasons)
        self.assertIn("żółty", reasons)
        self.assertIn("neon", reasons.lower())
        ok, msg = s.sell_car_to_neighbour(1)
        self.assertFalse(ok)
        self.assertIn("nie kupuje", msg)
        self.assertEqual(s.owned_cars, ["grat"])  # auto nadal twoje (startowy grat)

    def test_fix_car_then_neighbour_buys_at_fair_price(self):
        s = self.seller_state()
        s.car_dirty = True
        self.assertTrue(s.car_wash()[0])              # myjnia 40 zł
        self.assertFalse(s.car_dirty)
        self.assertTrue(s.repaint("zolty")[0])        # lakierowanie IRL 1800 zł
        s.installed_part = "neon"
        info = s.inspect_car(1)
        self.assertTrue(info["will_buy"], info)
        # grat tani: 900 baza + 300 neony + 300 czyste + 500 kolor
        self.assertEqual(info["price"], 2000)
        before = s.money
        ok, msg = s.sell_car_to_neighbour(1)
        self.assertTrue(ok, msg)
        self.assertEqual(s.money, before + 2000)
        # nie zostajesz bez auta: tani grat zastępczy, Teslo kupisz w sklepie
        self.assertEqual(s.owned_cars, ["grat"])
        self.assertEqual(s.current_car, "grat")
        self.assertIsNone(s.installed_part)
        # ten sam sąsiad drugi raz nie kupi
        ok, msg = s.sell_car_to_neighbour(1)
        self.assertFalse(ok)
        self.assertIn("już kupił", msg)

    def test_preferences_are_fixed_and_different(self):
        s = self.seller_state()
        prefs = [s.neighbour_preferences(i) for i in range(4)]
        self.assertEqual(len({p["name"] for p in prefs}), 4)
        self.assertEqual(len({p["color"] for p in prefs}), 4)
        self.assertEqual(s.neighbour_preferences(0), NEIGHBOUR_PREFS[0])
        self.assertIn("Pan Marek", s.neighbour_preferences_text(0))

    def test_debt_and_budget_can_block_sale(self):
        s = self.seller_state()
        s.repaint("czarny")
        s.upgrades = ["silnik"]
        s.fine_debt = 400
        info = s.inspect_car(2)  # Pan Tomek: czarny, silnik, bez długu
        self.assertFalse(info["will_buy"])
        self.assertIn("dług", " ".join(info["reasons"]))
        s.fine_debt = 0
        self.assertTrue(s.inspect_car(2)["will_buy"])

    def test_car_wash_prices_and_wax(self):
        s = self.seller_state()
        self.assertEqual(CAR_WASH_PRICE, 40)
        self.assertEqual(CAR_WASH_PREMIUM_PRICE, 60)
        s.car_dirty = True
        before = s.money
        self.assertTrue(s.car_wash(premium=True)[0])
        self.assertEqual(s.money, before - 60)
        self.assertFalse(s.car_dirty)
        s.make_car_dirty()
        self.assertFalse(s.car_dirty)  # wosk chroni
        s.make_car_dirty(); s.make_car_dirty()
        self.assertTrue(s.car_dirty)   # wosk się skończył
        # zestaw do mycia = tańsza opcja
        s.tools.append("mycie")
        self.assertTrue(s.wash_car()[0])
        self.assertFalse(s.car_dirty)

    def test_irl_prices_and_fine_tiers(self):
        self.assertEqual(TOOLS["srubokret"]["price"], 30)
        self.assertEqual(TOOLS["klucze"]["price"], 150)
        self.assertEqual(TOOLS["lewarek"]["price"], 180)
        self.assertEqual(TOOLS["lopata_snieg"]["price"], 60)
        self.assertEqual(TOOLS["szpadel"]["price"], 70)
        self.assertEqual(REPAINT_PRICE, 1800)
        self.assertEqual(fine_amount(65), 200)   # do 20 ponad limit
        self.assertEqual(fine_amount(75), 400)
        self.assertEqual(fine_amount(95), 800)
        # 1000 zł startu starcza na stół + podstawowe narzędzia + łopatę
        s = GameState()
        s.tutorial_step = 1
        self.assertTrue(s.buy_workbench()[0])
        self.assertTrue(s.buy_basic_tools()[0])
        self.assertTrue(s.buy_tool("lopata_snieg")[0])
        self.assertGreaterEqual(s.money, 0)

    def test_sale_state_survives_save_load(self):
        s = self.seller_state()
        s.repaint("niebieski")
        s.upgrades = ["opony"]
        self.assertTrue(s.sell_car_to_neighbour(0)[0])  # Pan Marek
        with tempfile.TemporaryDirectory() as tmp:
            p = Path(tmp) / "save.json"
            save_game(s, p)
            s2 = load_game(p)
        self.assertEqual(s2.sold_to_neighbours, [0])
        self.assertEqual(s2.cars_sold, 1)
        self.assertEqual(s2.current_car, "grat")


class TestNeighbourVisitAndCardPayment(unittest.TestCase):
    def test_knock_door_neighbour_comes_out_then_menu(self):
        from game_logic import NeighbourVisit
        visit = NeighbourVisit(1)  # Pani Zosia
        self.assertFalse(visit.menu_ready)
        self.assertTrue(visit.knock())
        self.assertEqual(visit.line, "Puk, puk!")
        self.assertTrue(visit.busy)
        stages = []
        for _ in range(300):
            changed = visit.update(0.1)
            if changed:
                stages.append(changed)
            if visit.menu_ready:
                break
        self.assertEqual(stages, ["door_opening", "coming_out", "talking"])
        self.assertIn("Pani Zosia", visit.line)
        self.assertTrue(visit.neighbour_out)

    def test_inspection_bubble_lines_and_go_home(self):
        from game_logic import NeighbourVisit
        visit = NeighbourVisit(0)
        visit.knock()
        for _ in range(300):
            visit.update(0.1)
            if visit.menu_ready:
                break
        visit.start_inspection(["Oglądam auto...", "Nie kupię, auto jest brudne!"])
        self.assertEqual(visit.line, "Oglądam auto...")
        lines = [visit.line]
        for _ in range(300):
            if visit.update(0.1) == "inspection_line":
                lines.append(visit.line)
            if visit.stage == "talking":
                break
        self.assertEqual(lines[-1], "Nie kupię, auto jest brudne!")
        visit.go_home("Do zobaczenia!")
        for _ in range(300):
            visit.update(0.1)
            if visit.stage == "idle":
                break
        self.assertEqual(visit.stage, "idle")
        self.assertEqual(visit.line, "")

    def test_car_wash_machine_card_and_cash(self):
        s = GameState()
        s.car_dirty = True
        ok, msg = s.car_wash(payment="karta")
        self.assertTrue(ok)
        self.assertIn("Płatność kartą zaakceptowana", msg)
        self.assertFalse(s.car_dirty)
        s.car_dirty = True
        ok, msg = s.car_wash(premium=True, payment="gotowka")
        self.assertTrue(ok)
        self.assertIn("Zapłacono gotówką", msg)
        ok, msg = s.car_wash(payment="czek")
        self.assertFalse(ok)


class TestCameraFpp(unittest.TestCase):
    def test_fpp_is_default_and_v_f5_toggles(self):
        from game_logic import DEFAULT_VIEW, VIEW_FPP, VIEW_THIRD, toggle_view
        self.assertEqual(DEFAULT_VIEW, VIEW_FPP)
        self.assertEqual(toggle_view(VIEW_FPP), VIEW_THIRD)
        self.assertEqual(toggle_view(VIEW_THIRD), VIEW_FPP)

    def test_look_limits(self):
        from game_logic import (DRIVER_YAW_LIMIT, LOOK_PITCH_LIMIT,
                                clamp_driver_yaw, clamp_look_pitch)
        self.assertEqual(clamp_look_pitch(999), LOOK_PITCH_LIMIT)
        self.assertEqual(clamp_look_pitch(-999), -LOOK_PITCH_LIMIT)
        self.assertEqual(clamp_look_pitch(10), 10)
        self.assertEqual(clamp_driver_yaw(999), DRIVER_YAW_LIMIT)
        self.assertEqual(clamp_driver_yaw(-999), -DRIVER_YAW_LIMIT)

    def test_mouse_locked_only_in_fpp_gameplay(self):
        from game_logic import VIEW_FPP, VIEW_THIRD, should_lock_mouse
        self.assertTrue(should_lock_mouse(VIEW_FPP, menu_open=False))
        self.assertFalse(should_lock_mouse(VIEW_FPP, menu_open=True))
        self.assertFalse(should_lock_mouse(VIEW_FPP, menu_open=False,
                                           released=True))   # Esc
        self.assertFalse(should_lock_mouse(VIEW_THIRD, menu_open=False))
        self.assertFalse(should_lock_mouse(VIEW_FPP, menu_open=False,
                                           screenshot=True))


class TestNeighbourDialog(unittest.TestCase):
    def test_work_answer_yes_and_no_with_seed(self):
        import random
        from game_logic import ask_neighbour_work
        self.assertTrue(ask_neighbour_work(random.Random(1)))    # TAK
        self.assertFalse(ask_neighbour_work(random.Random(0)))   # NIE

    def test_donation_is_mega_rare_with_seed(self):
        import random
        from game_logic import (DONATION_CHANCE, DONATION_MAX, DONATION_MIN,
                                ask_donation)
        self.assertEqual(DONATION_CHANCE, 0.05)
        self.assertEqual(ask_donation(random.Random(0)), 0)      # zwykle nie
        gift = ask_donation(random.Random(31))                   # rzadki traf
        self.assertTrue(DONATION_MIN <= gift <= DONATION_MAX)
        gifts = [ask_donation(random.Random(i)) for i in range(1000)]
        self.assertLess(sum(1 for g in gifts if g), 120)         # ok. 5%


class TestBankLoan(unittest.TestCase):
    def test_offer_terms(self):
        from game_logic import loan_offer
        self.assertEqual(loan_offer(1000),
                         {"amount": 1000, "total": 1100, "cost": 100,
                          "installment": 158, "term_days": 7})
        self.assertEqual(loan_offer(5000)["total"], 5500)

    def test_limit_by_level_and_one_loan_only(self):
        from game_logic import loan_limit
        s = GameState()
        self.assertEqual(loan_limit(1), 1000)
        self.assertEqual(loan_limit(3), 3000)
        self.assertEqual(loan_limit(9), 5000)
        ok, msg = s.take_loan(3000)          # poziom 1: brak zdolności
        self.assertFalse(ok)
        self.assertIn("zdolności", msg)
        ok, _ = s.take_loan(1000)
        self.assertTrue(ok)
        self.assertEqual(s.money, 2000)
        self.assertEqual(s.loan_remaining, 1100)
        self.assertEqual(s.loan_days_left, 7)
        ok, msg = s.take_loan(1000)          # druga pożyczka zablokowana
        self.assertFalse(ok)
        self.assertIn("drugiej", msg)

    def test_repay_installment_and_all(self):
        s = GameState()
        s.take_loan(1000)
        ok, _ = s.repay_loan(s.loan_installment)
        self.assertTrue(ok)
        self.assertEqual(s.loan_remaining, 1100 - 158)
        ok, msg = s.repay_loan()
        self.assertTrue(ok)
        self.assertFalse(s.has_loan)
        self.assertIn("spłacona w całości", msg)

    def test_late_penalty_and_bank_seizes_cash(self):
        from game_logic import GAME_DAY_SECONDS
        s = GameState()
        s.take_loan(1000)
        msgs = s.loan_due(GAME_DAY_SECONDS)  # minął dzień gry: rata
        self.assertTrue(any("rata" in m for m in msgs))
        self.assertEqual(s.loan_days_left, 6)
        money_before = s.money
        msgs = s.loan_due(8 * GAME_DAY_SECONDS)   # po terminie
        self.assertTrue(any("po terminie" in m for m in msgs))
        self.assertGreaterEqual(s.loan_overdue_days, 1)
        self.assertLess(s.money, money_before)    # bank zabrał część kasy


from game_logic import (BUILD_PARTS, BUILD_STAGES, CARS, CONVERSIONS,
                        CONVERSION_CATEGORIES, gear_allows_drive,
                        search_conversions, shift_gear)
import random as _random


class TestGratStartAndEnergy(unittest.TestCase):
    def test_start_from_grat_not_tesla(self):
        s = GameState()
        self.assertEqual(s.current_car, "grat")
        self.assertEqual(s.owned_cars, ["grat"])
        self.assertEqual(s.money, 1000)
        self.assertTrue(s.car_dirty)               # grat brudny na starcie
        self.assertFalse(s.is_electric)            # benzyna: paliwo + obroty
        self.assertGreater(CARS["volt"]["price"], 10000)  # Teslo do kupienia

    def test_gearbox_prnd_rules(self):
        self.assertEqual(shift_gear("P", "D", 0)[1], "D")
        self.assertFalse(shift_gear("D", "P", 60)[0])     # P tylko na postoju
        self.assertFalse(shift_gear("D", "R", 40)[0])
        self.assertTrue(gear_allows_drive("D", True, True))
        self.assertFalse(gear_allows_drive("N", True, True))   # bez D nie jedzie
        self.assertFalse(gear_allows_drive("D", True, False))  # bez R nie cofa
        self.assertTrue(gear_allows_drive("R", True, False))
        self.assertFalse(gear_allows_drive("D", False, True))  # silnik wyłączony

    def test_grat_fuel_and_refuel_card(self):
        s = GameState(money=1000)
        before = s.fuel_liters
        ok, msg = s.refuel(10, "karta")
        self.assertTrue(ok, msg)
        self.assertAlmostEqual(s.fuel_liters, before + 10)
        self.assertEqual(s.money, 1000 - 65)       # 6,50 zł/l jak IRL
        self.assertIn("kartą", msg)
        self.assertFalse(s.charge_battery(10)[0])  # grat nie ładuje się

    def test_electric_battery_charge_and_regen(self):
        s = GameState(money=5000, owned_cars=["grat", "volt"], current_car="volt",
                      battery_pct=50)
        self.assertTrue(s.is_electric)
        ok, msg = s.charge_battery(20, "karta")
        self.assertTrue(ok, msg)
        self.assertEqual(s.money, 5000 - 36)       # 1,80 zł/kWh jak IRL
        self.assertGreater(s.battery_pct, 80)
        self.assertFalse(s.refuel(10)[0])          # elektryk nie tankuje
        s.battery_pct = 50
        s.drive_energy(1000, 50, braking=False)
        drained = s.battery_pct
        s.battery_pct = 50
        s.drive_energy(1000, 50, braking=True)     # rekuperacja
        self.assertGreater(s.battery_pct, drained)

    def test_low_and_empty_energy(self):
        s = GameState(owned_cars=["volt"], current_car="volt", battery_pct=16)
        warn = s.drive_energy(3000, 60)
        self.assertIn("Niska bateria", warn or "")
        self.assertLess(s.car_stats()["accel"], CARS["volt"]["accel"])
        s.battery_pct = 0.1
        warn = s.drive_energy(20000, 60)
        self.assertIn("pusta", warn or "")
        s.money = 1000
        self.assertTrue(s.emergency_energy()[0])
        self.assertGreaterEqual(s.battery_pct, 25)

    def test_grat_start_sometimes_fails_then_repair_fixes(self):
        s = GameState()
        results = [s.try_start_engine(_random.Random(i))[0] for i in range(20)]
        self.assertIn(False, results)              # czasem nie odpala
        s.upgrades.append("naprawa_silnika")
        for i in range(10):
            self.assertTrue(s.try_start_engine(_random.Random(i))[0])


class TestConversionsAndContracts(unittest.TestCase):
    def test_catalog_at_least_100_unique_positive(self):
        self.assertGreaterEqual(len(CONVERSIONS), 100)
        names = [c["name"] for c in CONVERSIONS.values()]
        self.assertEqual(len(names), len(set(names)))
        for c in CONVERSIONS.values():
            self.assertGreater(c["price"], 0)
            self.assertGreater(c["job_pay"], 0)
            self.assertGreaterEqual(c["level"], 1)
            self.assertTrue(c["tools"])
        self.assertTrue(search_conversions("taksówka"))
        self.assertTrue(search_conversions("", "Praca"))
        self.assertIn("Sport", CONVERSION_CATEGORIES)

    def test_conversion_work_or_sell(self):
        s = GameState(money=5000, level=3, tools=list(TOOLS))
        conv = next(c for c in CONVERSIONS.values()
                    if c["car"] == "grat" and c["type"] == "Taksówka")
        value_before = s.car_value()
        ok, msg = s.buy_conversion(conv["id"])
        self.assertTrue(ok, msg)
        self.assertGreater(s.car_value(), value_before)   # sprzedaż drożej
        before = s.money
        ok, msg = s.conversion_job()                      # albo praca nią
        self.assertTrue(ok, msg)
        self.assertEqual(s.money, before + conv["job_pay"])

    def test_contracts_never_end_and_grow(self):
        s = GameState(level=2)
        pays = []
        for i in range(8):
            ok, msg = s.complete_contract(_random.Random(i))
            self.assertTrue(ok, msg)
            self.assertIsNotNone(s.contract)       # zawsze nowy kontrakt
            pays.append(s.contract["pay"])
        self.assertEqual(s.contracts_done, 8)
        self.assertGreater(max(pays), 220)


class TestBuildCarFromZero(unittest.TestCase):
    def test_build_stages_to_finished_car(self):
        s = GameState(money=100000, level=10, tools=list(TOOLS))
        parts = ["karoseria_sedan", "silnik_elektryczny", "skrzynia_automat",
                 "kola_felgi_opony", "hamulce", "zawieszenie", "wnetrze",
                 "swiatla", "szyby", "wydech", "akumulator", "chlodnica"]
        for pid in parts:
            self.assertTrue(s.buy_build_part(pid)[0], pid)
        self.assertFalse(s.buy_build_part("karoseria_pickup")[0])  # jedna karoseria
        for _ in BUILD_STAGES:
            self.assertTrue(s.assemble_build_stage()[0])
        self.assertIn("custom", s.owned_cars)
        self.assertTrue(s.select_car("custom")[0])
        self.assertTrue(s.is_electric)             # silnik elektryczny z baterii
        self.assertGreater(s.car_value(), 10000)   # sprzeda się drożej

    def test_build_requires_parts_and_tools(self):
        s = GameState(money=100000, level=10, tools=[])
        ok, msg = s.assemble_build_stage()
        self.assertFalse(ok)
        self.assertIn("Karoseria", msg)
        s.buy_build_part("karoseria_hatchback")
        ok, msg = s.assemble_build_stage()
        self.assertFalse(ok)
        self.assertIn("Spawarka", msg)


from game_logic import SHOP_DEPARTMENTS, SHOP_SHELF_ITEMS, shelf_item_info


class TestMegaShopStealBailiff(unittest.TestCase):
    def test_departments_and_shelf_items(self):
        self.assertEqual(len(SHOP_DEPARTMENTS), 8)
        for dept in ("SILNIKI", "KOŁA I OPONY", "HAMULCE", "WNĘTRZE",
                     "NARZĘDZIA", "LAKIERY", "ELEKTRYKA", "KAROSERIE"):
            self.assertIn(dept, SHOP_DEPARTMENTS)
        for dept, action in SHOP_SHELF_ITEMS:
            name, price = shelf_item_info(action)
            self.assertTrue(name)
            self.assertGreater(price, 0)

    def test_pay_at_checkout_card_and_cash(self):
        s = GameState(money=2000)
        ok, msg = s.pay_at_checkout("tool:mlotek", "karta")
        self.assertTrue(ok, msg)
        self.assertIn("kartą", msg)
        self.assertIn("mlotek", s.tools)
        ok, msg = s.pay_at_checkout("tool:tester", "gotowka")
        self.assertTrue(ok, msg)
        self.assertIn("gotówką", msg)

    def test_steal_then_bailiff_seizes_value_plus_penalty(self):
        s = GameState(money=3000, tools=["wiertarka", "spawarka"])
        ok, msg = s.steal_item("buildpart:silnik_benzyna_mocny")
        self.assertTrue(ok, msg)
        self.assertIn("ALARM", msg)
        self.assertEqual(s.wanted_level, 1)
        ok, msg = s.bailiff_seizure()
        self.assertTrue(ok, msg)
        self.assertIn("KOMORNIK", msg)
        self.assertIn("zabrał", msg)
        self.assertEqual(s.stolen_value, 0)
        self.assertEqual(s.wanted_level, 0)

    def test_escape_keeps_item_but_wanted_grows(self):
        s = GameState(money=100)
        self.assertTrue(s.steal_item("tool:tester")[0])
        ok, msg = s.escape_police()
        self.assertTrue(ok, msg)
        self.assertIn("tester", s.tools)          # część zostaje
        self.assertEqual(s.wanted_level, 2)       # policja szybsza następnym razem
