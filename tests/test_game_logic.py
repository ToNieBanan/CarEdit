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
        self.assertEqual(s.money, START_MONEY - WORKBENCH_PRICE - 300)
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
        s.buy_part()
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
        before = s.money
        ok, msg = s.speeding_fine(90, police_near=True)
        self.assertTrue(ok)
        self.assertIn("Mandat", msg)
        self.assertEqual(s.money, before - FINE_AMOUNT)
        s.money = 30
        s.speeding_fine(95, police_near=True)
        self.assertEqual(s.money, 0)  # kasa nie schodzi poniżej 0
        self.assertEqual(s.fine_debt, FINE_AMOUNT - 30)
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
