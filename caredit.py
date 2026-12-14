#!/usr/bin/env python3
"""CarEdit v1.0 — gra 3D: garaż, miasto, sklep, montaż narzędziami, zadania.

Uruchomienie:  python caredit.py
Test bez okna: python caredit.py --self-test
"""
import math
import random
import sys
import textwrap
from pathlib import Path

if "--self-test" in sys.argv:
    from game_logic import run_self_test
    raise SystemExit(run_self_test())
if "--version" in sys.argv:
    print("CarEdit 1.0")
    raise SystemExit(0)

SCREENSHOT = None
if "--screenshot" in sys.argv:
    i = sys.argv.index("--screenshot")
    SCREENSHOT = sys.argv[i + 1] if i + 1 < len(sys.argv) else "garaz"

from ursina import (AmbientLight, Button, DirectionalLight, Entity, Mesh, Sky, Text,
                    Ursina, Vec3, application, camera, color, held_keys, invoke,
                    mouse, scene, time, window)

from game_logic import (BASIC_TOOLS, TASKS, TOOLS, WORKBENCH_PRICE,
                        WORKBENCH_PRO_PRICE, GameState, load_game, save_game)

VERSION = "1.0"
BASE = Path(getattr(sys, "_MEIPASS", Path(__file__).parent))


def asset(name):
    return f"assets/{name}" if (BASE / "assets" / name).exists() else None



def _cylinder_mesh(segments=20):
    verts, tris = [], []
    for i in range(segments):
        a = 2 * math.pi * i / segments
        verts.append((0.5 * math.cos(a), -0.5, 0.5 * math.sin(a)))
        verts.append((0.5 * math.cos(a), 0.5, 0.5 * math.sin(a)))
    for i in range(segments):
        j = (i + 1) % segments
        tris.append((2 * i, 2 * j, 2 * i + 1))
        tris.append((2 * j, 2 * j + 1, 2 * i + 1))
    top = len(verts); verts.append((0, 0.5, 0))
    bot = len(verts); verts.append((0, -0.5, 0))
    for i in range(segments):
        j = (i + 1) % segments
        tris.append((top, 2 * i + 1, 2 * j + 1))
        tris.append((bot, 2 * j, 2 * i))
    normals = []
    for i in range(segments):
        a = 2 * math.pi * i / segments
        normals.append((math.cos(a), 0, math.sin(a)))
        normals.append((math.cos(a), 0, math.sin(a)))
    normals.append((0, 1, 0))
    normals.append((0, -1, 0))
    return Mesh(vertices=verts, triangles=tris, normals=normals)


CYLINDER = None  # tworzony po starcie Ursiny

state: GameState = load_game()
random.seed(11)

app = Ursina(title=f"CarEdit {VERSION}", borderless=False, fullscreen=False,
             size=(1280, 720), vsync=True, development_mode=False)
application.asset_folder = BASE
CYLINDER = _cylinder_mesh()
window.color = color.rgb32(135, 190, 235)
window.exit_button.visible = False
window.fps_counter.enabled = False
camera.fov = 72

Sky()
sun = DirectionalLight(shadows=True, color=color.rgb32(215, 205, 185))
sun.position = Vec3(40, 60, -30)
sun.look_at(Vec3(0, 0, 0))
AmbientLight(color=color.rgb32(95, 105, 125))

GARAGE = Vec3(-50, 0, -16)
SHOP = Vec3(55, 0, -10)
CHECKPOINTS = [Vec3(-28, 0, 0), Vec3(-2, 0, 2), Vec3(24, 0, -2),
               Vec3(48, 0, 2), Vec3(68, 0, 0)]
colliders = []  # (x, z, half_w, half_d)


def box(pos, scale, col=color.white, texture=None, parent=None, rotation=(0, 0, 0),
        texture_scale=(1, 1), collide=False, alpha=1.0):
    e = Entity(parent=parent, model="cube", position=pos, scale=scale,
               rotation=rotation, color=col, texture=texture)
    if texture:
        e.texture_scale = texture_scale
    if alpha < 1:
        e.color = color.rgba32(col.r * 255, col.g * 255, col.b * 255, alpha * 255)
    if collide:
        colliders.append((pos[0], pos[2], scale[0] / 2, scale[2] / 2))
    return e


def plane(pos, scale, col=color.white, texture=None, texture_scale=(1, 1),
          rotation=(90, 0, 0), parent=None, alpha=1.0):
    e = Entity(parent=parent, model="quad", position=pos, scale=scale,
               rotation=rotation, color=col, texture=texture)
    if texture:
        e.texture_scale = texture_scale
    if alpha < 1:
        e.color = color.rgba32(col.r * 255, col.g * 255, col.b * 255, alpha * 255)
    return e


# ------------------------------------------------------------------ miasto
def build_city():
    plane((0, -0.05, 0), (190, 110), texture=asset("grass.png"), texture_scale=(24, 14))
    # drogi: główna wzdłuż X i poprzeczna przy sklepie
    plane((5, 0.01, 0), (170, 13), texture=asset("asphalt.png"), texture_scale=(22, 1))
    plane((55, 0.012, 0), (12, 84), texture=asset("asphalt.png"),
          texture_scale=(1, 11), rotation=(90, 0, 90))
    # chodniki
    for z in (-8.2, 8.2):
        plane((5, 0.03, z), (170, 3), texture=asset("concrete.png"), texture_scale=(30, 1))
    # budynki
    facades = ["facade1.png", "facade2.png", "facade3.png"]
    spots = []
    for x in range(-72, 82, 17):
        if abs(x - GARAGE.x) > 14:
            spots.append((x + random.uniform(-2, 2), -24 - random.uniform(0, 5)))
        if abs(x - SHOP.x) > 15:
            spots.append((x + random.uniform(-2, 2), 24 + random.uniform(0, 5)))
    for x, z in spots:
        w, d, h = random.uniform(10, 15), random.uniform(10, 14), random.uniform(12, 30)
        tint = random.choice([color.white, color.rgb32(235, 225, 210),
                              color.rgb32(210, 222, 238), color.rgb32(240, 220, 200)])
        box((x, h / 2, z), (w, h, d), col=tint, texture=asset(random.choice(facades)),
            texture_scale=(max(1, int(w / 7)), max(1, int(h / 7))), collide=True)
        box((x, h + 0.3, z), (w + 0.6, 0.6, d + 0.6), col=color.rgb32(70, 72, 80))
    # latarnie i drzewa
    for x in range(-70, 81, 15):
        for z in (-7.6, 7.6):
            Entity(model=CYLINDER, position=(x, 2.6, z), scale=(0.18, 5.2, 0.18),
                   color=color.rgb32(60, 64, 70))
            Entity(model="sphere", position=(x, 5.3, z), scale=0.45,
                   color=color.rgb32(255, 226, 150))
    for x in range(-66, 79, 11):
        z = random.choice([-11.5, 11.5]) + random.uniform(-1, 1)
        if abs(x - GARAGE.x) < 11 or abs(x - SHOP.x) < 11:
            continue
        Entity(model=CYLINDER, position=(x, 1.1, z), scale=(0.35, 2.2, 0.35),
               color=color.rgb32(96, 66, 42))
        Entity(model="sphere", position=(x, 3.4, z), scale=(2.6, 3.0, 2.6),
               color=color.rgb32(58, 122, 54))
        Entity(model="sphere", position=(x + 0.8, 2.7, z + 0.4), scale=1.7,
               color=color.rgb32(72, 140, 62))


def build_garage():
    gx, gz = GARAGE.x, GARAGE.z
    plane((gx, 0.04, gz), (17, 15), texture=asset("concrete.png"), texture_scale=(4, 4))
    wall = asset("garage_wall.png")
    box((gx, 3, gz - 7.5), (17, 6, 0.5), texture=wall, texture_scale=(4, 1.5), collide=True)
    box((gx - 8.5, 3, gz), (0.5, 6, 15), texture=wall, texture_scale=(4, 1.5), collide=True)
    box((gx + 8.5, 3, gz), (0.5, 6, 15), texture=wall, texture_scale=(4, 1.5), collide=True)
    box((gx, 6.2, gz), (18, 0.5, 16.5), col=color.rgb32(80, 84, 92))          # dach
    box((gx, 5.1, gz + 7.5), (17, 1.9, 0.5), col=color.rgb32(96, 104, 116))    # zwinięta brama
    box((gx - 8.2, 2.5, gz + 7.5), (0.7, 5, 0.7), col=color.rgb32(96, 104, 116), collide=True)
    box((gx + 8.2, 2.5, gz + 7.5), (0.7, 5, 0.7), col=color.rgb32(96, 104, 116), collide=True)
    plane((gx, 6.9, gz + 7.9), (13, 2.2), texture=asset("sign_garage.png"), rotation=(0, 0, 0))
    # marker strefy garażu
    plane((gx, 0.06, gz + 4), (10, 6), col=color.yellow, alpha=0.18)
    return build_workbench(gx, gz)


def build_workbench(gx, gz):
    """Stół warsztatowy — na starcie NIE ma go w garażu (samouczek)."""
    bench = Entity(position=(gx - 5.6, 0, gz - 4.5))
    box((0, 1.0, 0), (4.6, 0.22, 1.6), col=color.rgb32(150, 104, 62), parent=bench)
    for dx in (-2.1, 2.1):
        for dz in (-0.65, 0.65):
            box((dx, 0.45, dz), (0.18, 0.9, 0.18), col=color.rgb32(70, 74, 82), parent=bench)
    box((0, 2.5, -0.85), (4.6, 2.6, 0.12), col=color.rgb32(120, 86, 54), parent=bench)  # tablica
    tool_cols = [color.red, color.orange, color.yellow, color.azure,
                 color.green, color.violet, color.gray, color.pink]
    for i, c in enumerate(tool_cols):  # narzędzia wiszące na tablicy
        box((-1.9 + i * 0.55, 2.6, -0.72), (0.16, 0.9, 0.1), col=c, parent=bench)
        box((-1.9 + i * 0.55, 3.15, -0.72), (0.3, 0.22, 0.1), col=color.dark_gray, parent=bench)
    box((-1.6, 1.35, 0), (1.1, 0.45, 0.9), col=color.rgb32(190, 40, 40), parent=bench)  # skrzynka
    box((1.5, 1.3, 0), (0.9, 0.35, 0.7), col=color.rgb32(50, 90, 160), parent=bench)
    Entity(parent=bench, model="sphere", position=(0, 4.1, 0.4), scale=0.4,
           color=color.rgb32(255, 232, 170))
    bench.enabled = False
    return bench


def build_shop():
    sx, sz = SHOP.x, -20
    box((sx, 4, sz), (20, 8, 12), texture=asset("facade2.png"),
        texture_scale=(3, 1.4), collide=True)
    box((sx, 8.3, sz), (21, 0.6, 13), col=color.rgb32(52, 96, 70))
    plane((sx, 2.2, sz + 6.06), (16, 4.2), col=color.rgb32(120, 200, 235), rotation=(0, 0, 0))
    for dx in (-6, -2, 2, 6):
        box((sx + dx, 2.2, sz + 6.1), (0.25, 4.2, 0.1), col=color.dark_gray)
    plane((sx, 6.6, sz + 6.1), (17, 2.6), texture=asset("sign_shop.png"), rotation=(0, 0, 0))
    plane((sx, 0.05, SHOP.z), (13, 7), col=color.green, alpha=0.20)  # parking sklepu
    for i in range(4):  # skrzynie z częściami
        box((sx - 8 + i * 1.6, 0.6, sz + 7.6), (1.4, 1.2, 1.4),
            col=random.choice([color.rgb32(160, 116, 70), color.rgb32(90, 110, 140)]))


# ------------------------------------------------------------------ auto Volt S
class Car:
    def __init__(self, pos, paint=color.rgb32(196, 24, 36), simple=False):
        self.root = Entity(position=pos)
        self.body = Entity(parent=self.root)
        paint_e = lambda p, s, r=(0, 0, 0): box(p, s, col=paint, parent=self.body, rotation=r)
        paint_e((0, 0.62, 0), (1.92, 0.62, 4.7))                       # nadwozie
        paint_e((0, 0.92, 1.85), (1.86, 0.34, 1.15), (10, 0, 0))       # maska
        paint_e((0, 0.98, -2.05), (1.86, 0.4, 0.8), (-8, 0, 0))        # tył
        box((0, 1.18, -0.25), (1.72, 0.62, 2.35), col=color.rgb32(22, 34, 48),
            parent=self.body)                                          # szyby/kabina
        paint_e((0, 1.52, -0.3), (1.6, 0.12, 1.9))                     # dach
        box((0, 0.42, 2.38), (1.8, 0.34, 0.14), col=color.rgb32(30, 32, 38), parent=self.body)
        box((0, 0.42, -2.38), (1.8, 0.34, 0.14), col=color.rgb32(30, 32, 38), parent=self.body)
        for dx in (-0.62, 0.62):                                       # reflektory
            box((dx, 0.82, 2.36), (0.52, 0.16, 0.08),
                col=color.rgb32(255, 246, 200), parent=self.body)
        box((0, 0.92, -2.37), (1.7, 0.14, 0.08), col=color.rgb32(255, 40, 50),
            parent=self.body)                                          # listwa tylna
        for dx in (-1.02, 1.02):                                       # lusterka
            box((dx, 1.12, 0.72), (0.24, 0.16, 0.1), col=paint, parent=self.body)
        for dx in (-0.97, 0.97):                                       # linie drzwi
            box((dx, 0.78, 0.15), (0.03, 0.5, 0.05), col=color.rgb32(90, 14, 20),
                parent=self.body)
            box((dx, 0.78, -1.05), (0.03, 0.5, 0.05), col=color.rgb32(90, 14, 20),
                parent=self.body)
        self.wheels = []
        for dx, dz in ((-0.92, 1.55), (0.92, 1.55), (-0.92, -1.55), (0.92, -1.55)):
            pivot = Entity(parent=self.root, position=(dx, 0.42, dz))
            Entity(parent=pivot, model=CYLINDER, rotation=(0, 0, 90),
                   scale=(0.84, 0.34, 0.84), color=color.rgb32(24, 24, 27))
            Entity(parent=pivot, model=CYLINDER, rotation=(0, 0, 90),
                   scale=(0.5, 0.37, 0.5), color=color.rgb32(185, 190, 198))
            self.wheels.append(pivot)
        # części do zamontowania (widoczne po montażu)
        self.plow = Entity(parent=self.root, enabled=False)
        box((0, 0.55, 3.05), (2.7, 0.95, 0.16), col=color.rgb32(245, 140, 20),
            parent=self.plow, rotation=(-14, 0, 0))
        box((0, 0.98, 3.0), (2.7, 0.14, 0.2), col=color.rgb32(60, 62, 68), parent=self.plow)
        for dx in (-0.7, 0.7):
            box((dx, 0.5, 2.62), (0.16, 0.16, 0.9), col=color.dark_gray, parent=self.plow)
        self.neon = Entity(parent=self.root, enabled=False)
        plane((0, 0.06, 0), (3.0, 5.6), col=color.cyan, parent=self.neon, alpha=0.4)
        for dx in (-0.99, 0.99):
            box((dx, 0.3, 0), (0.06, 0.09, 3.6), col=color.rgb32(0, 255, 255), parent=self.neon)
        box((0, 0.3, 2.42), (1.8, 0.09, 0.06), col=color.rgb32(255, 0, 200), parent=self.neon)
        self.offroad = Entity(parent=self.root, enabled=False)
        box((0, 1.78, -0.3), (1.5, 0.34, 2.0), col=color.rgb32(42, 46, 54), parent=self.offroad)
        self.speed = 0.0
        self.heading = 0.0  # stopnie, 0 = +Z

    @property
    def position(self):
        return self.root.position

    def forward(self):
        r = math.radians(self.heading)
        return Vec3(math.sin(r), 0, math.cos(r))

    def sync(self):
        self.root.rotation_y = self.heading
        lift = 0.34 if self.offroad.enabled else 0.0
        self.body.y = lift
        for w in self.wheels:
            w.scale = 1.32 if self.offroad.enabled else 1.0
            w.y = 0.55 if self.offroad.enabled else 0.42

    def show_part(self, part_id):
        self.plow.enabled = part_id == "plug"
        self.neon.enabled = part_id == "neon"
        self.offroad.enabled = part_id == "teren"
        self.sync()


build_city()
workbench = build_garage()
build_shop()
car = Car(Vec3(GARAGE.x, 0, GARAGE.z + 1))
car.show_part(state.installed_part)
workbench.enabled = state.workbench_placed
# zaparkowane auta dla klimatu miasta
for px, pz, ry, c in [(-18, -6.2, 90, color.rgb32(60, 90, 170)),
                      (16, 6.2, -90, color.rgb32(220, 220, 224)),
                      (70, -6.2, 90, color.rgb32(40, 140, 90)),
                      (-64, 6.2, -90, color.rgb32(240, 170, 30))]:
    parked = Car(Vec3(px, 0, pz), paint=c, simple=True)
    parked.heading = ry
    parked.sync()
    colliders.append((px, pz, 2.4, 1.2))

# markery celu / punktów pracy
target_marker = Entity(model=CYLINDER, scale=(3.4, 6, 3.4),
                       color=color.rgba32(255, 210, 40, 70), y=3)
target_ring = Entity(model=CYLINDER, scale=(3.8, 0.18, 3.8),
                     color=color.rgba32(255, 210, 40, 160), y=0.12)
snow_piles = []
for i, cp in enumerate(CHECKPOINTS):
    pile = Entity(model="sphere", position=(cp.x, 0.1, cp.z + 3.4),
                  scale=(4.2, 1.1, 2.2), color=color.white, texture=asset("snow.png"),
                  enabled=False)
    snow_piles.append(pile)
delivery_box = box((0, 0.7, 0), (1.2, 1.2, 1.2), col=color.rgb32(190, 140, 80))
delivery_box.enabled = False


# ------------------------------------------------------------------ HUD / UI
def ui_text(txt, pos, scale=1.0, col=color.white, origin=(-0.5, 0.5), wrap=0):
    t = Text(text=txt or " ", parent=camera.ui, position=pos, scale=scale,
             color=col, origin=origin, background=True)
    if wrap:
        t.wordwrap = wrap
        t.text = txt
    return t


hud_money = ui_text("", (-0.86, 0.47), 1.25, color.yellow)
hud_objective = ui_text("", (-0.86, 0.415), 0.95, color.white, wrap=62)
hud_controls = ui_text(
    "WASD/strzałki: jazda • Spacja: hamulec • E: sklep/garaż/montaż • "
    "J: dostawa paczki (+150 zł) • R: powrót do garażu • F9: nowa gra • Esc: wyjście",
    (-0.86, -0.47), 0.72, color.rgb32(230, 238, 248))
hud_message = ui_text("", (-0.86, -0.34), 1.0, color.rgb32(255, 236, 160), wrap=70)
hud_arrow = Text(text="", parent=camera.ui, position=(0, 0.34), scale=2.6,
                 color=color.yellow, origin=(0, 0))
hud_prompt = ui_text("", (-0.86, -0.27), 1.1, color.green)
# minimapa
map_bg = Entity(parent=camera.ui, model="quad", position=(0.76, 0.36),
                scale=(0.2, 0.2), color=color.rgba32(18, 28, 40, 205))


def map_dot(col, scale=0.014):
    return Entity(parent=camera.ui, model="quad", scale=scale, color=col, z=-0.01)


dot_car, dot_shop, dot_garage, dot_target = (map_dot(color.red, 0.018),
                                             map_dot(color.green),
                                             map_dot(color.yellow),
                                             map_dot(color.orange, 0.018))


def to_map(p):
    x = 0.76 + max(-0.095, min(0.095, (p.x - 5) / 170 * 0.2))
    y = 0.36 + max(-0.095, min(0.095, p.z / 95 * 0.2))
    return (x, y)


message_timer = 0.0
selected_tool = None
shop_open = False
install_open = False
delivery_target = None
reset_armed = False


def show_message(msg, seconds=4.5):
    global message_timer
    hud_message.text = "\n".join(textwrap.wrap(msg, 88))
    message_timer = seconds


def persist():
    try:
        save_game(state)
    except Exception:
        pass


def refresh_hud():
    hud_money.text = (f"Kasa: {state.money} zł   Poziom {state.level} "
                      f"(XP {state.xp}/{state.level * 100})")
    hud_objective.text = "\n".join(textwrap.wrap("Cel: " + state.objective_text(), 76))
    workbench.enabled = state.workbench_placed
    car.show_part(state.installed_part)


# przyciski wyboru zadania (prawa strona)
task_buttons = []


def refresh_task_buttons():
    for b in task_buttons:
        b.enabled = False
    task_buttons.clear()
    show = (not state.current_task and state.workbench_placed
            and not shop_open and not install_open)
    if not show:
        return
    y = 0.16
    header = Button(text="WYBIERZ ZADANIE:", scale=(0.34, 0.045),
                    position=(0.67, y + 0.055), color=color.dark_gray,
                    text_color=color.yellow)
    task_buttons.append(header)
    for tid, task in TASKS.items():
        done = state.completed.get(tid, 0)
        label = (f"{task['name']}\nczęść {task['part_price']} zł → "
                 f"nagroda {task['reward']} zł" + (f"  (zrobione x{done})" if done else ""))
        b = Button(text=label, scale=(0.36, 0.085), position=(0.66, y),
                   color=color.rgb32(28, 72, 120), text_color=color.white,
                   on_click=lambda tid=tid: choose_task(tid))
        b.text_entity.scale = 0.78
        task_buttons.append(b)
        y -= 0.1


def choose_task(tid):
    ok, msg = state.choose_task(tid)
    show_message(msg, 6)
    if ok:
        persist()
    refresh_hud(); refresh_task_buttons()


# ------------------------------------------------------------------ sklep
shop_buttons = []


def close_shop():
    global shop_open
    shop_open = False
    for b in shop_buttons:
        b.enabled = False
    shop_buttons.clear()
    refresh_task_buttons()


def open_shop():
    global shop_open
    close_install()
    shop_open = True
    refresh_task_buttons()
    rebuild_shop()


def rebuild_shop():
    for b in shop_buttons:
        b.enabled = False
    shop_buttons.clear()
    if not shop_open:
        return
    items = []
    if not state.has_workbench and not state.workbench_placed:
        items.append((f"Stół warsztatowy — {WORKBENCH_PRICE} zł", "bench"))
    missing_basic = [t for t in BASIC_TOOLS if t not in state.tools]
    if missing_basic:
        price = sum(TOOLS[t]["price"] for t in missing_basic)
        items.append((f"Podstawowe narzędzia (śrubokręt, klucze, lewarek, "
                      f"klucz do kół) — {price} zł", "basic"))
    if state.current_task and state.phase == "go_shop" and not state.part_bought:
        t = TASKS[state.current_task]
        items.append((f"{t['part']} — {t['part_price']} zł", "part"))
    for tid, tool in TOOLS.items():
        if tid not in state.tools and not tool["basic"]:
            items.append((f"{tool['name']} — {tool['price']} zł", f"tool:{tid}"))
    if state.workbench_placed and not state.workbench_pro:
        items.append((f" Stół PRO (+10% nagród) — {WORKBENCH_PRO_PRICE} zł", "pro"))
    if state.installed_part and not state.current_task:
        t = TASKS[state.installed_part]
        items.append((f"Sprzedaj: {t['part']} — +{t['part_price'] // 2} zł", "sell"))
    title = Button(text=f"SKLEP AUTO-CZĘŚCI   {state.money} zł   (E = zamknij)",
                   scale=(0.52, 0.055), position=(0, 0.34),
                   color=color.rgb32(16, 92, 52), text_color=color.white)
    shop_buttons.append(title)
    y = 0.27
    for label, action in items[:9]:
        b = Button(text=label, scale=(0.52, 0.052), position=(0, y),
                   color=color.rgb32(34, 44, 60), text_color=color.white,
                   on_click=lambda a=action: shop_buy(a))
        shop_buttons.append(b)
        y -= 0.062
    if not items:
        b = Button(text="Nic tu nie musisz kupować. Powodzenia!",
                   scale=(0.52, 0.052), position=(0, y), color=color.dark_gray)
        shop_buttons.append(b)


def shop_buy(action):
    if action == "bench":
        ok, msg = state.buy_workbench()
        if ok and state.tutorial_step == 2:
            pass
    elif action == "basic":
        ok, msg = state.buy_basic_tools()
    elif action == "part":
        ok, msg = state.buy_part()
    elif action == "pro":
        ok, msg = state.buy_workbench_pro()
    elif action == "sell":
        ok, msg = state.sell_part()
    elif action.startswith("tool:"):
        ok, msg = state.buy_tool(action[5:])
    else:
        ok, msg = False, "?"
    show_message(msg, 5)
    if ok:
        persist()
    refresh_hud(); rebuild_shop(); refresh_task_buttons()


# ------------------------------------------------------------------ montaż (narzędzia IRL)
install_buttons = []
TOOL_SHORT = {"srubokret": "Śrubokręt", "klucze": "Klucze", "lewarek": "Lewarek",
              "klucz_do_kol": "Klucz do kół", "wiertarka": "Wiertarka",
              "mlotek": "Młotek", "szczypce": "Szczypce", "tasma": "Taśma",
              "poziomica": "Poziomica", "kable": "Kable", "tester": "Tester"}


def close_install():
    global install_open
    install_open = False
    for b in install_buttons:
        b.enabled = False
    install_buttons.clear()


def open_install():
    global install_open, selected_tool
    ok, msg = state.start_install()
    show_message(msg, 6)
    if not ok:
        refresh_hud()
        return
    close_shop()
    install_open = True
    selected_tool = None
    car.root.position = Vec3(GARAGE.x, 0, GARAGE.z + 1)
    car.heading = 90
    car.speed = 0
    car.sync()
    rebuild_install()
    refresh_task_buttons()


def rebuild_install():
    for b in install_buttons:
        b.enabled = False
    install_buttons.clear()
    if not install_open or not state.current_task:
        return
    task = TASKS[state.current_task]
    steps = task["steps"]
    step = min(state.install_step, len(steps) - 1)
    title = Button(
        text=(f"MONTAŻ: {task['part']}   krok {state.install_step + 1}/{len(steps)}\n"
              f"{steps[step][1]}"),
        scale=(0.62, 0.09), position=(0, 0.36), color=color.rgb32(24, 34, 56),
        text_color=color.yellow)
    install_buttons.append(title)
    # pasek narzędzi (jak na stole warsztatowym)
    x = -0.70
    for tid, tool in TOOLS.items():
        owned = tid in state.tools
        chosen = tid == selected_tool
        label = TOOL_SHORT.get(tid, tool['name'])
        if not owned:
            label += f"\n{tool['price']} zł"
        b = Button(text=label, scale=(0.132, 0.115), position=(x, -0.34),
                   color=(color.rgb32(190, 140, 20) if chosen else
                          color.rgb32(38, 84, 52) if owned else color.rgb32(70, 70, 76)),
                   text_color=color.white,
                   on_click=lambda tid=tid: select_tool(tid))
        install_buttons.append(b)
        x += 0.14
    hint = ("1) Kliknij narzędzie z paska na dole   "
            "2) Kliknij element auta po prawej")
    if selected_tool:
        hint = f"Wybrane narzędzie: {TOOLS[selected_tool]['name']} — teraz kliknij element auta!"
    hb = Button(text=hint, scale=(0.62, 0.045), position=(0, 0.265),
                color=color.dark_gray, text_color=color.white)
    install_buttons.append(hb)
    element = Button(text="ELEMENT AUTA\n(kliknij, żeby pracować)",
                     scale=(0.24, 0.3), position=(0.66, 0.02),
                     color=color.rgb32(140, 30, 40), text_color=color.white,
                     on_click=install_click_element)
    install_buttons.append(element)


def select_tool(tid):
    global selected_tool
    if tid not in state.tools:
        show_message(f"Nie masz narzędzia: {TOOLS[tid]['name']}. "
                     f"Kup je w sklepie za {TOOLS[tid]['price']} zł.", 5)
        return
    selected_tool = tid
    rebuild_install()


def install_click_element():
    if not selected_tool:
        show_message("Najpierw wybierz narzędzie z paska na dole!", 4)
        return
    ok, msg = state.install_click(selected_tool)
    show_message(msg, 6)
    if state.phase == "work":  # montaż skończony
        close_install()
        car.show_part(state.installed_part)
        for pile in snow_piles:
            pile.enabled = state.installed_part == "plug"
        persist()
    else:
        rebuild_install()
    refresh_hud(); refresh_task_buttons()


# ------------------------------------------------------------------ cel / jazda
def current_target():
    if delivery_target is not None:
        return delivery_target
    if state.tutorial_step == 0:
        return SHOP
    if state.tutorial_step in (1, 2):
        return SHOP
    if state.tutorial_step == 3:
        return GARAGE
    if state.phase == "go_shop":
        return SHOP
    if state.phase == "return":
        return GARAGE
    if state.phase == "work" and state.current_task:
        idx = min(state.checkpoints_done, len(CHECKPOINTS) - 1)
        return CHECKPOINTS[idx]
    return None


def dist2d(a, b):
    return math.hypot(a.x - b.x, a.z - b.z)


def near_shop():
    return dist2d(car.position, SHOP) < 9


def near_garage():
    return dist2d(car.position, GARAGE) < 11


def interact():
    if shop_open:
        close_shop()
        return
    if install_open:
        return
    if near_shop():
        if state.tutorial_step == 0:
            state.tutorial_step = 1
            persist(); refresh_hud()
        open_shop()
        return
    if near_garage():
        if not state.workbench_placed:
            ok, msg = state.place_workbench()
            show_message(msg, 6)
            if ok:
                persist()
            refresh_hud(); refresh_task_buttons()
            return
        if state.phase == "return" and state.current_task:
            open_install()
            return
        show_message("Garaż: wybierz zadanie z listy po prawej.", 4)
        return
    show_message("Podjedź do sklepu albo garażu i naciśnij E.", 3.5)


def start_delivery():
    global delivery_target
    if delivery_target is not None:
        delivery_target = None
        delivery_box.enabled = False
        show_message("Dostawa anulowana.", 3)
        return
    spots = [Vec3(-30, 0, 5), Vec3(10, 0, -5), Vec3(66, 0, 5), Vec3(30, 0, 5)]
    delivery_target = random.choice([s for s in spots if dist2d(s, car.position) > 25]
                                    or spots)
    delivery_box.position = Vec3(delivery_target.x, 0.7, delivery_target.z)
    delivery_box.enabled = True
    show_message("Praca dorywcza: zawieź paczkę do pomarańczowego punktu (+150 zł).", 5)


def input(key):
    global reset_armed
    if key == "e":
        interact()
    elif key == "j":
        start_delivery()
    elif key == "r":
        car.root.position = Vec3(GARAGE.x, 0, GARAGE.z + 1)
        car.heading = 0
        car.speed = 0
        car.sync()
        show_message("Wróciłeś do garażu.", 3)
    elif key == "f9":
        if reset_armed:
            from game_logic import save_path
            try:
                save_path().unlink()
            except Exception:
                pass
            show_message("Zapis usunięty. Uruchom grę ponownie, żeby zacząć od nowa.", 6)
            reset_armed = False
        else:
            reset_armed = True
            show_message("Na pewno nowa gra? Naciśnij F9 jeszcze raz (kasuje zapis).", 5)
    elif key == "escape":
        if shop_open:
            close_shop()
        elif install_open:
            show_message("Dokończ montaż — wybierz dobre narzędzie do każdego kroku.", 4)
        else:
            persist()
            application.quit()


cam_pos = Vec3(GARAGE.x, 5, GARAGE.z - 10)
frame_count = 0


def update():
    global message_timer, delivery_target, frame_count
    frame_count += 1
    dt = min(time.dt, 0.05)
    if message_timer > 0:
        message_timer -= dt
        if message_timer <= 0:
            hud_message.text = ""
    # --- jazda
    if not shop_open and not install_open:
        accel = 0
        if held_keys["w"] or held_keys["up arrow"]:
            accel = 16
        if held_keys["s"] or held_keys["down arrow"]:
            accel = -11
        car.speed += accel * dt
        if held_keys["space"]:
            car.speed *= max(0, 1 - 3.2 * dt)
        car.speed *= max(0, 1 - 0.55 * dt)          # opór / tarcie
        car.speed = max(-11, min(27, car.speed))
        steer = 0
        if held_keys["a"] or held_keys["left arrow"]:
            steer = 1
        if held_keys["d"] or held_keys["right arrow"]:
            steer = -1
        if abs(car.speed) > 0.4:
            car.heading += steer * 52 * dt * (1 if car.speed > 0 else -1) \
                * min(1, abs(car.speed) / 9)
        move = car.forward() * car.speed * dt
        car.root.position += move
        # kolizje z budynkami (AABB, wypchnięcie)
        for cx, cz, hw, hd in colliders:
            dx, dz = car.position.x - cx, car.position.z - cz
            if abs(dx) < hw + 1.15 and abs(dz) < hd + 1.15:
                push_x = hw + 1.15 - abs(dx)
                push_z = hd + 1.15 - abs(dz)
                if push_x < push_z:
                    car.root.x = cx + (hw + 1.15) * (1 if dx >= 0 else -1)
                else:
                    car.root.z = cz + (hd + 1.15) * (1 if dz >= 0 else -1)
                car.speed *= 0.35
        car.root.x = max(-78, min(84, car.root.x))
        car.root.z = max(-40, min(40, car.root.z))
        car.sync()
        for w in car.wheels:
            w.rotation_x += car.speed * dt * 130
        car.body.rotation_z = -steer * min(1, abs(car.speed) / 20) * 2.2
    # --- cele i punkty pracy
    target = current_target()
    if target is not None:
        target_marker.enabled = target_ring.enabled = True
        target_marker.position = Vec3(target.x, 3, target.z)
        target_ring.position = Vec3(target.x, 0.12, target.z)
        pulse = 1 + 0.12 * math.sin(frame_count * 0.12)
        target_ring.scale = (3.8 * pulse, 0.18, 3.8 * pulse)
        bearing = math.degrees(math.atan2(target.x - car.position.x,
                                          target.z - car.position.z))
        hud_arrow.enabled = True
        hud_arrow.rotation_z = -(bearing - car.heading)
        hud_arrow.text = f"{int(dist2d(car.position, target))} m"
    else:
        target_marker.enabled = target_ring.enabled = False
        hud_arrow.enabled = False
    if delivery_target is not None and dist2d(car.position, delivery_target) < 4:
        delivery_target = None
        delivery_box.enabled = False
        ok, msg = state.delivery_job()
        show_message(msg, 5)
        persist(); refresh_hud()
    if state.phase == "work" and state.current_task:
        idx = min(state.checkpoints_done, len(CHECKPOINTS) - 1)
        if dist2d(car.position, CHECKPOINTS[idx]) < 4.2:
            if idx < len(snow_piles):
                snow_piles[idx].enabled = False
            ok, msg = state.checkpoint()
            show_message(msg, 6)
            persist(); refresh_hud(); refresh_task_buttons()
    # podpowiedź E
    if shop_open or install_open:
        hud_prompt.text = ""
    elif near_shop():
        hud_prompt.text = "E — otwórz sklep"
    elif near_garage() and not state.workbench_placed and state.has_workbench:
        hud_prompt.text = "E — postaw stół warsztatowy"
    elif near_garage() and state.phase == "return":
        hud_prompt.text = "E — zacznij montaż w garażu"
    else:
        hud_prompt.text = ""
    # minimapa
    dot_car.position = to_map(car.position)
    dot_shop.position = to_map(SHOP)
    dot_garage.position = to_map(GARAGE)
    if target is not None:
        dot_target.enabled = True
        dot_target.position = to_map(target)
    else:
        dot_target.enabled = False
    # --- kamera
    global cam_pos
    if install_open:
        desired = Vec3(GARAGE.x + 2, 3.4, GARAGE.z + 10)
        look = Vec3(GARAGE.x, 1, GARAGE.z)
        cam_pos = cam_pos + (desired - cam_pos) * min(1, dt * 4)
        camera.position = cam_pos
        camera.look_at(look)
    elif SCREENSHOT:
        pass  # kamera ustawiona w trybie zrzutu
    else:
        desired = car.position - car.forward() * 10.5 + Vec3(0, 5.2, 0)
        cam_pos = cam_pos + (desired - cam_pos) * min(1, dt * 3.2)
        camera.position = cam_pos
        camera.look_at(car.position + car.forward() * 7 + Vec3(0, 1.2, 0))
    if SCREENSHOT and frame_count == 70:
        take_screenshot()


def take_screenshot():
    out = Path(__file__).parent / f"podglad-{SCREENSHOT}.png"
    try:
        from panda3d.core import Filename
        application.base.win.saveScreenshot(Filename(str(out)))
        print("screenshot:", out)
    except Exception as e:
        print("screenshot failed:", e)
    invoke(application.quit, delay=0.4)


# ------------------------------------------------------------------ start
def setup_screenshot(kind):
    global cam_pos
    if kind == "garaz":
        state.workbench_placed = True
        state.has_workbench = True
        state.tutorial_step = 5
        state.phase = "choose"
        state.tools = list(TOOLS)
        car.root.position = Vec3(GARAGE.x + 2, 0, GARAGE.z + 1)
        car.heading = 25
        car.sync()
        refresh_hud(); refresh_task_buttons()
        camera.position = Vec3(GARAGE.x + 9, 4.2, GARAGE.z + 13)
        camera.look_at(Vec3(GARAGE.x - 2, 1, GARAGE.z - 2))
    elif kind == "miasto":
        state.workbench_placed = True
        state.tutorial_step = 5
        state.phase = "go_shop"
        state.current_task = "plug"
        car.root.position = Vec3(8, 0, 1)
        car.heading = 88
        car.sync()
        refresh_hud()
        camera.position = Vec3(-6, 6.5, 13)
        camera.look_at(Vec3(30, 1.5, -4))
    elif kind == "montaz":
        state.workbench_placed = True
        state.has_workbench = True
        state.tutorial_step = 5
        state.tools = list(TOOLS)
        state.current_task = "teren"
        state.part_bought = True
        state.phase = "return"
        car.show_part("teren")
        refresh_hud()
        open_install()
        camera.position = Vec3(GARAGE.x + 2, 3.4, GARAGE.z + 10)
        camera.look_at(Vec3(GARAGE.x, 1, GARAGE.z))
    cam_pos = camera.position


refresh_hud()
refresh_task_buttons()
if state.tutorial_step < 5:
    show_message("Witaj w CarEdit! Garaż jest pusty — masz tylko auto Volt S. "
                 "Samouczek poprowadzi cię do sklepu po stół i narzędzia.", 8)
else:
    show_message("Witaj z powrotem w CarEdit! Wybierz zadanie albo jedź na dostawę (J).", 6)
if SCREENSHOT:
    setup_screenshot(SCREENSHOT)
    hud_message.text = ''

app.run()
