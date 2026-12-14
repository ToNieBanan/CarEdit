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
