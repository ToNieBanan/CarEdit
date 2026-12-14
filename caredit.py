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

from game_logic import (BASIC_TOOLS, CAR_COLORS, CAR_WASH_PREMIUM_PRICE,
                        CAR_WASH_PRICE, CARS, HAZARDS, NEIGHBOUR_JOBS,
                        NEIGHBOUR_PREFS, NON_INSTALL_TOOLS, REPAINT_PRICE,
                        SPEED_LIMIT_KMH, TASKS, TOOLS, UPGRADES,
                        WORKBENCH_PRICE, WORKBENCH_PRO_PRICE,
                        GameState, load_game, save_game)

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
CAR_WASH = Vec3(18, 0, -19)   # myjnia samochodowa
CHECKPOINTS = [Vec3(-28, 0, 0), Vec3(-2, 0, 2), Vec3(24, 0, -2),
               Vec3(48, 0, 2), Vec3(68, 0, 0)]
colliders = []  # (x, z, half_w, half_d)
# strefy zakopania: (rodzaj, x, z, promień_x, promień_z) — głęboki śnieg i błoto
HAZARD_ZONES = [("snieg", -14, 14, 6, 4), ("bloto", 20, -13, 7, 4.5),
                ("snieg", 66, 13, 7, 5), ("bloto", -33, -13, 5, 4),
                ("snieg", 45, 14, 6, 4)]
# domy sąsiadów (x, z) — praca dorywcza pod E
NEIGHBOURS = [(-28, 19), (2, 19), (34, 19), (-8, -20)]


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



def build_car_wash():
    """Myjnia samochodowa: budynek z szyldem MYJNIA, łukiem i szczotkami."""
    wx, wz = CAR_WASH.x, CAR_WASH.z
    box((wx, 0.05, wz + 3), (14, 0.1, 12), col=color.rgb32(90, 96, 104),
        texture=asset("concrete.png"))
    # hala myjni (ściany boczne + dach, wjazd od strony drogi)
    box((wx - 5.5, 3, wz), (0.5, 6, 11), col=color.rgb32(30, 110, 170), collide=True)
    box((wx + 5.5, 3, wz), (0.5, 6, 11), col=color.rgb32(30, 110, 170), collide=True)
    box((wx, 3, wz - 5.5), (11.5, 6, 0.5), col=color.rgb32(24, 84, 134), collide=True)
    box((wx, 6.3, wz), (12.5, 0.6, 12.5), col=color.rgb32(18, 60, 96))
    plane((wx, 5.2, wz + 6.05), (11, 2.2), texture=asset("sign_wash.png"),
          rotation=(0, 180, 0))
    # łuk myjni i niebieskie szczotki walcowe
    box((wx, 4.6, wz + 2), (8.5, 0.5, 0.5), col=color.rgb32(20, 150, 220))
    for dx in (-3.4, 3.4):
        Entity(model=CYLINDER, position=(wx + dx, 2.1, wz + 2),
               scale=(1.1, 4.2, 1.1), color=color.rgb32(40, 170, 240))
        Entity(model=CYLINDER, position=(wx + dx, 2.1, wz - 1.5),
               scale=(1.1, 4.2, 1.1), color=color.rgb32(90, 200, 250))
    plane((wx, 0.06, wz + 6.5), (9, 5), col=color.cyan, alpha=0.22)  # wjazd


def build_hazards():
    """Widoczne zaspy głębokiego śniegu i plamy błota — można się w nich zakopać."""
    for kind, x, z, rx, rz in HAZARD_ZONES:
        if kind == "snieg":
            plane((x, 0.045, z), (rx * 2, rz * 2), texture=asset("snow.png"),
                  texture_scale=(3, 2))
            for dx, dz, sc in ((-rx * 0.45, 0, 1.0), (0, rz * 0.3, 1.25),
                               (rx * 0.5, -rz * 0.25, 0.9), (rx * 0.15, -rz * 0.5, 0.7)):
                Entity(model="sphere", position=(x + dx, 0.05, z + dz),
                       scale=(rx * 0.85 * sc, 1.15 * sc, rz * 0.8 * sc),
                       color=color.white, texture=asset("snow.png"))
            sign_col = color.rgb32(40, 110, 200)
        else:
            plane((x, 0.045, z), (rx * 2, rz * 2), texture=asset("mud.png"),
                  texture_scale=(3, 2))
            for dx, dz, sc in ((-rx * 0.4, rz * 0.2, 1.0), (rx * 0.35, -rz * 0.3, 1.2),
                               (0, rz * 0.45, 0.8)):
                Entity(model="sphere", position=(x + dx, -0.28, z + dz),
                       scale=(rx * 0.8 * sc, 0.75 * sc, rz * 0.75 * sc),
                       color=color.rgb32(96, 72, 46), texture=asset("mud.png"))
            sign_col = color.rgb32(120, 80, 40)
        # znak ostrzegawczy przy strefie
        Entity(model=CYLINDER, position=(x - rx - 0.6, 1.1, z), scale=(0.12, 2.2, 0.12),
               color=color.dark_gray)
        box((x - rx - 0.6, 2.45, z), (1.5, 0.85, 0.1), col=sign_col)


def build_neighbours():
    """Domy sąsiadów z podjazdami i markerami — dorabianie pod E."""
    roofs = [color.rgb32(150, 60, 50), color.rgb32(80, 90, 120),
             color.rgb32(110, 80, 50), color.rgb32(70, 110, 80)]
    walls = [color.rgb32(240, 226, 196), color.rgb32(214, 232, 244),
             color.rgb32(244, 214, 200), color.rgb32(226, 240, 214)]
    for i, (x, z) in enumerate(NEIGHBOURS):
        front = -1 if z > 0 else 1          # dom patrzy na drogę (z=0)
        plane((x, 0.04, z + front * 6.5), (6, 7), texture=asset("concrete.png"),
              texture_scale=(2, 2))          # podjazd
        box((x, 2.4, z), (9, 4.8, 7), col=walls[i % 4], collide=True)
        box((x, 5.6, z), (10, 0.5, 8.4), col=roofs[i % 4], rotation=(0, 0, 0))
        box((x, 6.15, z), (7.5, 0.9, 5.5), col=roofs[i % 4])
        box((x - 1.6, 1.5, z + front * 3.56), (1.5, 3, 0.12),
            col=color.rgb32(90, 58, 36))     # drzwi
        for dx in (1.8, -3.4):
            box((x + dx, 2.9, z + front * 3.56), (1.7, 1.5, 0.12),
                col=color.rgb32(150, 205, 240))  # okna
        box((x, 3.95, z + front * 3.62), (6.4, 1.15, 0.12),
            texture=asset("sign_neighbour.png"))
        # sąsiad stoi przy podjeździe
        px, pz = x + 2.6, z + front * 5.2
        Entity(model=CYLINDER, position=(px, 0.85, pz), scale=(0.62, 1.7, 0.62),
               color=random.choice([color.rgb32(40, 90, 170), color.rgb32(180, 60, 60),
                                    color.rgb32(50, 140, 80)]))
        Entity(model="sphere", position=(px, 2.05, pz), scale=0.55,
               color=color.rgb32(242, 198, 160))
        # marker pracy
        Entity(model=CYLINDER, position=(x, 0.1, z + front * 6.5),
               scale=(4.6, 0.16, 4.6), color=color.rgba32(190, 110, 255, 130))
        if i == 0:  # zaspa na podjeździe pierwszego sąsiada (praca: odśnieżanie)
            Entity(model="sphere", position=(x - 1.4, 0.05, z + front * 6.8),
                   scale=(3.6, 1.0, 2.4), color=color.white, texture=asset("snow.png"))


# ------------------------------------------------------------------ auto Volt S
class Car:
    def __init__(self, pos, paint=color.rgb32(196, 24, 36), simple=False):
        self.root = Entity(position=pos)
        self.body = Entity(parent=self.root)
        self.paint_entities = []
        def paint_e(p, s, r=(0, 0, 0)):
            e = box(p, s, col=paint, parent=self.body, rotation=r)
            self.paint_entities.append(e)
            return e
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
        # warianty kupowanych aut
        self.pickup_bed = Entity(parent=self.root, enabled=False)
        box((0, 1.02, -1.55), (1.86, 0.55, 1.9), col=color.rgb32(36, 70, 130),
            parent=self.pickup_bed)
        box((0, 1.32, -1.55), (1.7, 0.1, 1.75), col=color.rgb32(28, 30, 34),
            parent=self.pickup_bed)
        self.gt_spoiler = Entity(parent=self.root, enabled=False)
        box((0, 1.32, -2.25), (1.95, 0.1, 0.55), col=color.rgb32(24, 24, 28),
            parent=self.gt_spoiler)
        for dx in (-0.75, 0.75):
            box((dx, 1.1, -2.25), (0.12, 0.4, 0.3), col=color.rgb32(24, 24, 28),
                parent=self.gt_spoiler)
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

    def set_model(self, car_id, color_id=None, dirty=False):
        default = {"volt": "czerwony", "pickup": "niebieski", "gt": "zolty"}
        rgb = CAR_COLORS.get(color_id or default.get(car_id, "czerwony"),
                             CAR_COLORS["czerwony"])["rgb"]
        if dirty:  # brudne auto: lakier przygaszony i błotnisty
            rgb = tuple(int(c * 0.55 + b * 0.45) for c, b in zip(rgb, (96, 72, 46)))
        paint = color.rgb32(*rgb)
        for e in self.paint_entities:
            e.color = paint
        self.pickup_bed.enabled = car_id == "pickup"
        self.gt_spoiler.enabled = car_id == "gt"
        self.body.scale_y = 1.12 if car_id == "pickup" else 0.92 if car_id == "gt" else 1.0
        self.sync()

    def show_part(self, part_id):
        self.plow.enabled = part_id == "plug"
        self.neon.enabled = part_id == "neon"
        self.offroad.enabled = part_id == "teren"
        self.sync()


build_city()
workbench = build_garage()
build_shop()
build_car_wash()
build_hazards()
build_neighbours()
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

# radiowóz policji — jeździ po głównej drodze, daje mandaty za prędkość
police = Car(Vec3(-30, 0, 3.2), paint=color.white, simple=True)
for dx in (-0.99, 0.99):  # niebieskie pasy na bokach
    box((dx, 0.72, 0), (0.05, 0.34, 4.4), col=color.rgb32(18, 52, 160),
        parent=police.body)
for dx in (1.0, -1.0):  # napis POLICJA na bokach
    box((dx, 0.95, -0.2), (0.06, 0.55, 2.6), texture=asset("sign_police.png"),
        parent=police.root)
box((0, 1.66, -0.3), (1.7, 0.14, 0.62), col=color.rgb32(24, 24, 28), parent=police.root)
police_lights = []
for dx, c in ((-0.44, color.rgb32(255, 40, 40)), (0.44, color.rgb32(40, 90, 255))):
    police_lights.append(box((dx, 1.84, -0.3), (0.8, 0.3, 0.56), col=c,
                             parent=police.root))
police.heading = 90
police.sync()
police_dir = 1
police_cooldown = 0.0
police_alert = 0.0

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
    "WASD: jazda • Spacja: hamulec • E: sklep/garaż/montaż/sąsiad/myjnia • "
    "J: dostawa (+150 zł) • H: pomoc drogowa • C: auto (garaż) • R: garaż • Esc: wyjście",
    (-0.86, -0.47), 0.72, color.rgb32(230, 238, 248))
hud_message = ui_text("", (-0.86, -0.34), 1.0, color.rgb32(255, 236, 160), wrap=70)
hud_arrow = Text(text="", parent=camera.ui, position=(0, 0.34), scale=2.6,
                 color=color.yellow, origin=(0, 0))
hud_prompt = ui_text("", (-0.86, -0.27), 1.1, color.green)
hud_speed = ui_text("", (0.60, -0.40), 1.35, color.white)
# minimapa
map_bg = Entity(parent=camera.ui, model="quad", position=(0.76, 0.36),
                scale=(0.2, 0.2), color=color.rgba32(18, 28, 40, 205))


def map_dot(col, scale=0.014):
    return Entity(parent=camera.ui, model="quad", scale=scale, color=col, z=-0.01)


dot_car, dot_shop, dot_garage, dot_target = (map_dot(color.red, 0.018),
                                             map_dot(color.green),
                                             map_dot(color.yellow),
                                             map_dot(color.orange, 0.018))
dot_police = map_dot(color.rgb32(60, 120, 255), 0.018)
dot_wash = map_dot(color.cyan, 0.018)
dot_neighbours = [map_dot(color.rgb32(200, 120, 255)) for _ in NEIGHBOURS]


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
    if SCREENSHOT:
        return
    try:
        save_game(state)
    except Exception:
        pass


def refresh_hud():
    debt = f"   DŁUG: {state.fine_debt} zł (zapłać w sklepie)" if state.fine_debt else ""
    clean = "BRUDNE (myjnia!)" if state.car_dirty else "czyste"
    hud_money.text = (f"Kasa: {state.money} zł   Poziom {state.level} "
                      f"(XP {state.xp}/{state.level * 100})   "
                      f"Auto: {CARS[state.current_car]['name']} "
                      f"{CAR_COLORS[state.car_color]['name']}, {clean}{debt}")
    hud_objective.text = "\n".join(textwrap.wrap("Cel: " + state.objective_text(), 76))
    workbench.enabled = state.workbench_placed
    car.show_part(state.installed_part)
    car.set_model(state.current_car, state.car_color, state.car_dirty)


# przyciski wyboru zadania (prawa strona)
task_buttons = []


def refresh_task_buttons():
    for b in task_buttons:
        b.enabled = False
    task_buttons.clear()
    show = (not state.current_task and state.workbench_placed
            and not shop_open and not install_open and neighbour_open is None and not wash_open)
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
shop_page = 0


def close_shop():
    global shop_open
    shop_open = False
    for b in shop_buttons:
        b.enabled = False
    shop_buttons.clear()
    refresh_task_buttons()


def open_shop():
    global shop_open, shop_page
    shop_page = 0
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
    for uid, up in UPGRADES.items():
        if uid not in state.upgrades:
            items.append((f"Ulepszenie: {up['name']} ({up['desc']}) — {up['price']} zł",
                          f"upgrade:{uid}"))
    for cid, c in CARS.items():
        if cid not in state.owned_cars:
            items.append((f"AUTO: {c['name']} ({c['desc']}) — {c['price']} zł",
                          f"car:{cid}"))
    if state.fine_debt > 0:
        items.append((f"Zapłać dług/mandaty — {state.fine_debt} zł", "debt"))
    if state.workbench_placed and not state.workbench_pro:
        items.append((f" Stół PRO (+10% nagród) — {WORKBENCH_PRO_PRICE} zł", "pro"))
    if state.car_dirty:
        items.append((f"Umyj swoje auto zestawem do mycia — 0 zł "
                      f"(zestaw {TOOLS['mycie']['price']} zł) albo myjnia "
                      f"{CAR_WASH_PRICE} zł", "wash_own"))
    for cid, col in CAR_COLORS.items():
        if cid != state.car_color:
            items.append((f"Lakierowanie auta na kolor {col['name']} "
                          f"(z myciem) — {REPAINT_PRICE} zł", f"repaint:{cid}"))
    if state.installed_part and not state.current_task:
        t = TASKS[state.installed_part]
        items.append((f"Sprzedaj: {t['part']} — +{t['part_price'] // 2} zł", "sell"))
    title = Button(text=f"SKLEP AUTO-CZĘŚCI   {state.money} zł   (E = zamknij)",
                   scale=(0.52, 0.055), position=(0, 0.34),
                   color=color.rgb32(16, 92, 52), text_color=color.white)
    shop_buttons.append(title)
    global shop_page
    pages = max(1, (len(items) + 7) // 8)
    shop_page = max(0, min(shop_page, pages - 1))
    y = 0.27
    for label, action in items[shop_page * 8:(shop_page + 1) * 8]:
        b = Button(text=label, scale=(0.52, 0.052), position=(0, y),
                   color=color.rgb32(34, 44, 60), text_color=color.white,
                   on_click=lambda a=action: shop_buy(a))
        shop_buttons.append(b)
        y -= 0.062
    if not items:
        b = Button(text="Nic tu nie musisz kupować. Powodzenia!",
                   scale=(0.52, 0.052), position=(0, y), color=color.dark_gray)
        shop_buttons.append(b)
    if pages > 1:
        for label, dx, delta in (("◀ Poprzednia strona", -0.14, -1),
                                 (f"Strona {shop_page + 1}/{pages} ▶", 0.14, 1)):
            b = Button(text=label, scale=(0.25, 0.05), position=(dx, y - 0.01),
                       color=color.rgb32(70, 70, 84), text_color=color.white,
                       on_click=lambda d=delta: shop_turn_page(d))
            shop_buttons.append(b)


def shop_turn_page(delta):
    global shop_page
    shop_page += delta
    rebuild_shop()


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
    elif action.startswith("upgrade:"):
        ok, msg = state.buy_upgrade(action[8:])
    elif action.startswith("car:"):
        ok, msg = state.buy_car(action[4:])
    elif action == "debt":
        ok, msg = state.pay_debt()
    elif action == "wash_own":
        ok, msg = state.wash_car()
    elif action.startswith("repaint:"):
        ok, msg = state.repaint(action[8:])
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
        if tid in NON_INSTALL_TOOLS:
            continue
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



# ------------------------------------------------------------------ sąsiedzi
neighbour_buttons = []
neighbour_open = None        # indeks domu sąsiada z otwartym menu
active_neighbour_job = None  # {"job": id, "house": i, "clicks": n, "stage": str}
neighbour_cooldown = {}      # indeks domu -> sekundy do następnej pracy


def neighbour_pos(i):
    x, z = NEIGHBOURS[i]
    return Vec3(x, 0, z + (-6.5 if z > 0 else 6.5))


def near_neighbour():
    for i in range(len(NEIGHBOURS)):
        if dist2d(car.position, neighbour_pos(i)) < 8:
            return i
    return None


def offered_job(i):
    ids = list(NEIGHBOUR_JOBS)
    return ids[(i + state.neighbour_jobs_done) % len(ids)]


def close_neighbour():
    global neighbour_open
    neighbour_open = None
    for b in neighbour_buttons:
        b.enabled = False
    neighbour_buttons.clear()
    refresh_task_buttons()


def open_neighbour(i):
    global neighbour_open
    close_shop(); close_install()
    neighbour_open = i
    refresh_task_buttons()
    for b in neighbour_buttons:
        b.enabled = False
    neighbour_buttons.clear()
    job_id = offered_job(i)
    job = NEIGHBOUR_JOBS[job_id]
    missing = state.neighbour_job_missing_tools(job_id)
    need = ""
    if job["tools"]:
        need = " Potrzeba: " + ", ".join(TOOLS[t]["name"] for t in job["tools"]) + "."
    pref = NEIGHBOUR_PREFS[i]
    title = Button(text=f"{pref['name'].upper()}: {job['name']}  (+{job['pay']} zł)",
                   scale=(0.56, 0.06), position=(0, 0.36),
                   color=color.rgb32(96, 52, 140), text_color=color.white)
    neighbour_buttons.append(title)
    desc = Button(text="\n".join(textwrap.wrap(job["desc"] + need, 46)),
                  scale=(0.56, 0.07), position=(0, 0.29),
                  color=color.dark_gray, text_color=color.white)
    neighbour_buttons.append(desc)
    pref_btn = Button(text="\n".join(textwrap.wrap(
                          state.neighbour_preferences_text(i), 46)),
                      scale=(0.56, 0.06), position=(0, 0.225),
                      color=color.rgb32(52, 44, 72), text_color=color.yellow)
    neighbour_buttons.append(pref_btn)
    if neighbour_cooldown.get(i, 0) > 0:
        label = f"Sąsiad odpoczywa — wróć za {int(neighbour_cooldown[i])} s"
        action = None
    elif missing:
        label = "Brakuje narzędzi — kup w sklepie: " + ", ".join(
            TOOLS[t]["name"] for t in missing)
        action = None
    else:
        label = f"Zrób pracę (+{job['pay']} zł)"
        action = lambda: accept_neighbour_job(i, job_id)
    b = Button(text=label, scale=(0.56, 0.06), position=(0, 0.155),
               color=color.rgb32(38, 110, 60) if action else color.rgb32(80, 80, 88),
               text_color=color.white, on_click=action)
    neighbour_buttons.append(b)
    if i in state.sold_to_neighbours:
        sell_label = f"{pref['name']} już kupił od ciebie auto"
        sell_action = None
    else:
        sell_label = (f"Pokaż auto / Sprzedaj auto sąsiadowi "
                      f"(cena ok. {state.car_value(i)} zł)")
        sell_action = lambda: show_car_to_neighbour(i)
    bs = Button(text=sell_label, scale=(0.56, 0.06), position=(0, 0.09),
                color=color.rgb32(170, 110, 20) if sell_action else color.rgb32(80, 80, 88),
                text_color=color.white, on_click=sell_action)
    neighbour_buttons.append(bs)
    b2 = Button(text="Zamknij (E)", scale=(0.56, 0.05), position=(0, 0.025),
                color=color.rgb32(60, 60, 72), text_color=color.white,
                on_click=close_neighbour)
    neighbour_buttons.append(b2)


def accept_neighbour_job(i, job_id):
    global active_neighbour_job
    job = NEIGHBOUR_JOBS[job_id]
    active_neighbour_job = {"job": job_id, "house": i, "clicks": 0,
                            "stage": "shop" if job_id == "zakupy" else "work"}
    close_neighbour()
    if job_id == "zakupy":
        show_message("Praca u sąsiada: jedź do sklepu po zakupy (zielony punkt), "
                     "potem wróć do sąsiada.", 6)
    else:
        show_message(f"Praca u sąsiada: {job['desc']} Naciskaj E przy domu sąsiada.", 6)
    refresh_hud()


def neighbour_interact(i):
    """E przy domu sąsiada: postęp aktywnej pracy albo menu pracy."""
    global active_neighbour_job
    job = active_neighbour_job
    if job and job["house"] == i:
        if job["stage"] == "shop":
            show_message("Najpierw jedź do sklepu po zakupy sąsiada!", 4)
            return
        if job["stage"] == "return":
            finish_neighbour_job()
            return
        job["clicks"] += 1
        total = NEIGHBOUR_JOBS[job["job"]]["clicks"]
        steps = {"snieg_podjazd": "Odśnieżasz podjazd łopatą",
                 "mycie": "Myjesz auto sąsiada",
                 "kolo": ["Podnosisz auto lewarkiem", "Odkręcasz koło kluczem do kół",
                          "Zakładasz koło i dokręcasz na krzyż"][min(job["clicks"] - 1, 2)]}
        label = steps.get(job["job"], "Pracujesz")
        if job["clicks"] >= total:
            finish_neighbour_job()
        else:
            show_message(f"{label}... {job['clicks']}/{total}", 3.5)
        return
    if neighbour_open is not None:
        close_neighbour()
    else:
        open_neighbour(i)


def finish_neighbour_job():
    global active_neighbour_job
    job = active_neighbour_job
    active_neighbour_job = None
    neighbour_cooldown[job["house"]] = 45  # sąsiad odpoczywa, inni mają prace
    ok, msg = state.do_neighbour_job(job["job"])
    show_message(msg + " U innych sąsiadów też jest praca!", 6)
    if ok:
        persist()
    refresh_hud(); refresh_task_buttons()

def show_car_to_neighbour(i):
    """Sąsiad ogląda auto krok po kroku; kupuje tylko, jak wszystko pasuje."""
    info = state.inspect_car(i)
    close_neighbour()
    steps = info["messages"]
    for n, step in enumerate(steps):
        invoke(show_message, step, 4.5, delay=n * 2.2)
    if info["will_buy"]:
        def do_sale():
            ok, msg = state.sell_car_to_neighbour(i)
            show_message(msg, 9)
            if ok:
                persist()
            refresh_hud(); refresh_task_buttons()
        invoke(do_sale, delay=len(steps) * 2.2)
    else:
        invoke(show_message,
               "Popraw to, co sąsiadowi się nie podoba (myjnia/zestaw do mycia, "
               "lakierowanie i ulepszenia w sklepie) i pokaż auto jeszcze raz!",
               7, delay=len(steps) * 2.2)


# ------------------------------------------------------------------ myjnia
wash_buttons = []
wash_open = False


def close_wash():
    global wash_open
    wash_open = False
    for b in wash_buttons:
        b.enabled = False
    wash_buttons.clear()
    refresh_task_buttons()


def open_wash():
    global wash_open
    close_shop(); close_install(); close_neighbour()
    wash_open = True
    refresh_task_buttons()
    for b in wash_buttons:
        b.enabled = False
    wash_buttons.clear()
    clean = "BRUDNE" if state.car_dirty else "czyste"
    title = Button(text=f"MYJNIA SAMOCHODOWA   auto: {clean}   kasa: {state.money} zł",
                   scale=(0.56, 0.06), position=(0, 0.32),
                   color=color.rgb32(10, 110, 170), text_color=color.white)
    wash_buttons.append(title)
    for label, premium, y in (
            (f"Program podstawowy — {CAR_WASH_PRICE} zł (piana i szczotki)", False, 0.24),
            (f"Program PREMIUM z woskiem — {CAR_WASH_PREMIUM_PRICE} zł "
             "(auto dłużej czyste)", True, 0.17)):
        b = Button(text=label, scale=(0.56, 0.06), position=(0, y),
                   color=color.rgb32(24, 130, 190), text_color=color.white,
                   on_click=lambda premium=premium: do_car_wash(premium))
        wash_buttons.append(b)
    b2 = Button(text="Zamknij (E)", scale=(0.56, 0.05), position=(0, 0.10),
                color=color.rgb32(60, 60, 72), text_color=color.white,
                on_click=close_wash)
    wash_buttons.append(b2)


def do_car_wash(premium):
    show_message("Myjnia: wjeżdżasz... piana! Szczotki myją auto...", 3)
    def finish():
        ok, msg = state.car_wash(premium=premium)
        show_message(msg, 7)
        if ok:
            persist()
        close_wash()
        refresh_hud(); refresh_task_buttons()
    invoke(finish, delay=1.6)


def near_car_wash():
    return dist2d(car.position, CAR_WASH) < 10


# ------------------------------------------------------------------ cel / jazda
def current_target():
    if delivery_target is not None:
        return delivery_target
    if active_neighbour_job:
        if active_neighbour_job["stage"] == "shop":
            return SHOP
        return neighbour_pos(active_neighbour_job["house"])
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


def dig_attempt():
    need = HAZARDS[state.stuck_kind]["tool"]
    if need in state.tools:
        tool = need
    else:  # ma tylko złą łopatę albo żadnej — gra powie, co trzeba
        tool = next((t for t in ("lopata_snieg", "szpadel") if t in state.tools), None)
    ok, msg = state.dig_out(tool)
    show_message(msg, 5)
    if ok and not state.stuck_kind:
        persist()
    refresh_hud()


def interact():
    if state.stuck_kind:
        dig_attempt()
        return
    if neighbour_open is not None:
        close_neighbour()
        return
    if wash_open:
        close_wash()
        return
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
        show_message("Garaż: wybierz zadanie z listy po prawej. "
                     "C — przesiądź się na inne auto.", 4)
        return
    if near_car_wash():
        open_wash()
        return
    ni = near_neighbour()
    if ni is not None:
        neighbour_interact(ni)
        return
    show_message("Podjedź do sklepu, garażu, myjni albo domu sąsiada i naciśnij E.", 3.5)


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
    elif key == "h":
        ok, msg = state.roadside_help()
        show_message(msg, 6)
        if ok:
            persist()
        refresh_hud()
    elif key == "c":
        if not near_garage():
            show_message("Auto zmienisz tylko w garażu (podjedź do garażu i naciśnij C).", 4)
        else:
            ok, msg = state.cycle_car()
            show_message(msg, 4)
            if ok:
                persist()
            refresh_hud()
    elif key == "r":
        if state.stuck_kind:
            show_message("Jesteś zakopany! Odkop się łopatą (E) albo wezwij "
                         "pomoc drogową (H).", 5)
            return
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
        elif wash_open:
            close_wash()
        elif neighbour_open is not None:
            close_neighbour()
        elif install_open:
            show_message("Dokończ montaż — wybierz dobre narzędzie do każdego kroku.", 4)
        else:
            persist()
            application.quit()


cam_pos = Vec3(GARAGE.x, 5, GARAGE.z - 10)
frame_count = 0
hazard_timer = 0.0
hazard_warned = None
dirt_timer = 0.0


def hazard_at(pos):
    for kind, x, z, rx, rz in HAZARD_ZONES:
        if ((pos.x - x) / rx) ** 2 + ((pos.z - z) / rz) ** 2 <= 1:
            return kind
    return None


def update():
    global message_timer, delivery_target, frame_count
    global hazard_timer, hazard_warned, police_dir, police_cooldown, police_alert
    global dirt_timer
    global active_neighbour_job
    frame_count += 1
    dt = min(time.dt, 0.05)
    if message_timer > 0:
        message_timer -= dt
        if message_timer <= 0:
            hud_message.text = ""
    # --- jazda
    if not shop_open and not install_open and neighbour_open is None and not wash_open and not SCREENSHOT:
        stats = state.car_stats()
        hazard = hazard_at(car.position)
        accel = 0
        if held_keys["w"] or held_keys["up arrow"]:
            accel = stats["accel"]
        if held_keys["s"] or held_keys["down arrow"]:
            accel = -11
        if state.stuck_kind:
            accel = 0
            car.speed = 0
        car.speed += accel * dt
        if held_keys["space"]:
            car.speed *= max(0, 1 - 3.2 * dt)
        drag = 0.55
        if hazard and not state.stuck_kind:
            drag = 2.6 / stats["grip"]     # śnieg/błoto mocno hamuje auto
            if hazard_warned != hazard:
                hazard_warned = hazard
                show_message(f"Uwaga: {HAZARDS[hazard]['name']}! Auto zwalnia — "
                             "nie zatrzymuj się, bo się zakopiesz!", 4)
        if not hazard:
            hazard_warned = None
            hazard_timer = 0.0
        car.speed *= max(0, 1 - drag * dt)          # opór / tarcie
        car.speed = max(-11, min(stats["max_speed"], car.speed))
        if hazard and not state.stuck_kind and abs(car.speed) < 5:
            hazard_timer += dt
            if hazard_timer >= state.hazard_stuck_seconds():
                hazard_timer = 0.0
                ok, msg = state.get_stuck(hazard)
                if ok:
                    car.speed = 0
                    show_message(msg, 8)
                    persist(); refresh_hud()
        elif hazard:
            hazard_timer = max(0.0, hazard_timer - dt)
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
        # auto brudnieje z czasem jazdy (wosk z myjni premium chroni dłużej)
        if abs(car.speed) > 3 and not state.car_dirty:
            dirt_timer += dt
            if dirt_timer > 150:
                dirt_timer = 0.0
                state.make_car_dirty()
                if state.car_dirty:
                    show_message("Auto zrobiło się brudne od jazdy. "
                                 "Umyj je na myjni albo zestawem do mycia!", 5)
                    persist()
                refresh_hud()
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
    # --- policja: patrol po głównej drodze i mandaty za prędkość
    police_cooldown = max(0.0, police_cooldown - dt)
    police_alert = max(0.0, police_alert - dt)
    police_speed = 0 if SCREENSHOT else (13 if police_alert > 0 else 9)
    police.root.x += police_dir * police_speed * dt
    police.root.z += ((3.2 if police_dir > 0 else -3.2) - police.root.z) * min(1, dt * 1.5)
    if police.root.x > 76:
        police_dir = -1
    elif police.root.x < -68:
        police_dir = 1
    target_heading = 90 if police_dir > 0 else -90
    diff = (target_heading - police.heading + 180) % 360 - 180
    police.heading += max(-70 * dt, min(70 * dt, diff))
    police.sync()
    for w in police.wheels:
        w.rotation_x += police_speed * dt * 130
    flash = int(frame_count / 9) % 2 == 0
    police_lights[0].color = color.rgb32(255, 40, 40) if flash else color.rgb32(110, 20, 20)
    police_lights[1].color = color.rgb32(30, 40, 110) if flash else color.rgb32(40, 90, 255)
    if SCREENSHOT == "policja":
        car.speed = 22
    kmh = abs(car.speed) * 3.6
    if police_cooldown <= 0 and not shop_open and not install_open:
        ok, msg = state.speeding_fine(kmh, dist2d(car.position, police.position) < 30)
        if ok:
            police_cooldown = 25     # żeby mandaty nie spamowały
            police_alert = 6
            show_message(msg, 8)
            persist(); refresh_hud()
    hud_speed.text = f"{int(kmh)} km/h\nlimit {SPEED_LIMIT_KMH} km/h"
    hud_speed.color = color.red if kmh > SPEED_LIMIT_KMH + 5 else color.white
    # --- sąsiedzi: cooldowny i zakupy (sklep -> powrót)
    for i in list(neighbour_cooldown):
        neighbour_cooldown[i] = max(0.0, neighbour_cooldown[i] - dt)
    if active_neighbour_job and active_neighbour_job["stage"] == "shop" and near_shop():
        active_neighbour_job["stage"] = "return"
        show_message("Zakupy kupione! Wróć do sąsiada i naciśnij E przy jego domu.", 6)
    # podpowiedź E
    if state.stuck_kind:
        need = HAZARDS[state.stuck_kind]["tool"]
        hud_prompt.text = (f"ZAKOPANY ({HAZARDS[state.stuck_kind]['name']}) — "
                           f"E: kop łopatą ({state.dig_progress}/4) • H: pomoc drogowa")
    elif shop_open or install_open or neighbour_open is not None or wash_open:
        hud_prompt.text = ""
    elif near_shop():
        hud_prompt.text = "E — otwórz sklep"
    elif near_garage() and not state.workbench_placed and state.has_workbench:
        hud_prompt.text = "E — postaw stół warsztatowy"
    elif near_garage() and state.phase == "return":
        hud_prompt.text = "E — zacznij montaż w garażu"
    elif near_car_wash():
        hud_prompt.text = (f"E — MYJNIA: mycie {CAR_WASH_PRICE} zł / "
                           f"premium z woskiem {CAR_WASH_PREMIUM_PRICE} zł")
    elif near_neighbour() is not None:
        hud_prompt.text = "E — sąsiad: praca albo pokaż / sprzedaj auto"
    else:
        hud_prompt.text = ""
    # minimapa
    dot_car.position = to_map(car.position)
    dot_police.position = to_map(police.position)
    for dot, (nx, nz) in zip(dot_neighbours, NEIGHBOURS):
        dot.position = to_map(Vec3(nx, 0, nz))
    dot_shop.position = to_map(SHOP)
    dot_wash.position = to_map(CAR_WASH)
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
    elif kind == "policja":
        state.workbench_placed = True
        state.tutorial_step = 5
        state.phase = "choose"
        state.tools = list(TOOLS)
        car.root.position = Vec3(-2, 0, 0)
        car.heading = 88
        car.speed = 22
        car.sync()
        police.root.position = Vec3(7, 0, 3.2)
        police.heading = 90
        police.sync()
        refresh_hud()
        hud_speed.text = f"79 km/h\nlimit {SPEED_LIMIT_KMH} km/h"
        hud_speed.color = color.red
        show_message("POLICJA! Jechałeś 79 km/h, a limit to 50 km/h. Mandat 400 zł.", 9)
        camera.position = Vec3(-11, 5.0, 10)
        camera.look_at(Vec3(5, 1.2, 0))
    elif kind == "sasiad":
        state.workbench_placed = True
        state.tutorial_step = 5
        state.phase = "choose"
        state.tools = list(TOOLS)
        car.root.position = Vec3(-24, 0, 6)
        car.heading = 35
        car.sync()
        refresh_hud()
        show_message("Sąsiad ma pracę: odśnież podjazd łopatą (+200 zł). "
                     "Uważaj na głęboki śnieg obok!", 9)
        camera.position = Vec3(-38, 7.5, -2)
        camera.look_at(Vec3(-22, 1.2, 16))
    elif kind == "sprzedaz":
        state.workbench_placed = True
        state.tutorial_step = 5
        state.phase = "choose"
        state.tools = list(TOOLS)
        state.money = 5000
        state.car_dirty = True
        car.root.position = Vec3(-24, 0, 12.5)
        car.heading = 20
        car.sync()
        refresh_hud()
        open_neighbour(0)
        show_message("Pan Marek ogląda auto: Nie kupię, auto jest brudne! "
                     "Wolę niebieski kolor i opony terenowe.", 9)
        camera.position = Vec3(-36, 6.5, 0)
        camera.look_at(Vec3(-24, 1.2, 16))
    elif kind == "myjnia":
        state.workbench_placed = True
        state.tutorial_step = 5
        state.phase = "choose"
        state.tools = list(TOOLS)
        state.car_dirty = True
        car.root.position = Vec3(CAR_WASH.x, 0, CAR_WASH.z + 8)
        car.heading = 180
        car.sync()
        refresh_hud()
        open_wash()
        show_message("Myjnia: program podstawowy 40 zł, premium z woskiem 60 zł.", 9)
        camera.position = Vec3(CAR_WASH.x - 14, 7.5, CAR_WASH.z + 21)
        camera.look_at(Vec3(CAR_WASH.x, 1.5, CAR_WASH.z))
    cam_pos = camera.position


refresh_hud()
refresh_task_buttons()
if state.tutorial_step < 5:
    show_message("Witaj w CarEdit! Garaż jest pusty — masz tylko auto Volt S. "
                 "Samouczek poprowadzi cię do sklepu po stół i narzędzia.", 8)
else:
    show_message("Witaj z powrotem w CarEdit! Zadania, dostawa (J), praca u sąsiadów (E), "
                 "uważaj na śnieg/błoto i policję — limit 50 km/h!", 7)
if SCREENSHOT:
    setup_screenshot(SCREENSHOT)
    hud_message.text = ''

app.run()
