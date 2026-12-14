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

# Konsola Windows w CI (cp1252) nie umie polskich znakow - wymus UTF-8.
for _stream in (sys.stdout, sys.stderr):
    try:
        _stream.reconfigure(encoding="utf-8", errors="replace")
    except Exception:
        pass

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

from ursina import (AmbientLight, Audio, Button, DirectionalLight, Entity,
                    InputField, Mesh, PointLight, Sky, Text, Ursina, Vec3,
                    application, camera, color, held_keys, invoke, mouse,
                    scene, time, window)

from game_logic import (BASIC_TOOLS, BUILD_PARTS, BUILD_STAGE_NAMES,
                        BUILD_STAGES, CAR_COLORS, CAR_WASH_PREMIUM_PRICE,
                        CAR_WASH_PRICE, CARS, CONVERSIONS,
                        CONVERSION_CATEGORIES, DEFAULT_VIEW, DONATION_COOLDOWN,
                        HAZARDS, LOAN_AMOUNTS, LOW_ENERGY_PCT, NEIGHBOUR_JOBS,
                        NEIGHBOUR_PREFS, NON_INSTALL_TOOLS, REPAINT_PRICE, SHOP_DEPARTMENTS, SHOP_SHELF_ITEMS,
                        SPEED_LIMIT_KMH, TASKS, TOOLS, UPGRADES, VIEW_FPP,
                        VIEW_THIRD, WORKBENCH_PRICE, WORKBENCH_PRO_PRICE,
                        WORK_ANSWER_COOLDOWN, GameState, NeighbourVisit,
                        ask_donation, ask_neighbour_work, clamp_driver_yaw,
                        clamp_look_pitch, gear_allows_drive, load_game,
                        loan_limit, loan_offer, save_game, search_conversions,
                        shelf_item_info,
                        shift_gear, should_lock_mouse, toggle_view)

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
BANK = Vec3(-26, 0, -19)      # bank: budynek z drzwiami (wejście pieszo, F+E)
FUEL_STATION = Vec3(36, 0, -19)   # stacja benzynowa (grat, 6,50 zł/l)
CHARGER = Vec3(68, 0, -19)        # ładowarka EV (1,80 zł/kWh)
CHECKPOINTS = [Vec3(-28, 0, 0), Vec3(-2, 0, 2), Vec3(24, 0, -2),
               Vec3(48, 0, 2), Vec3(68, 0, 0)]
colliders = []  # (x, z, half_w, half_d) — auto i gracz pieszo
car_only_colliders = []  # tylko auto (np. próg drzwi banku: pieszo przejdziesz)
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


# ------------------------------------------------------------------ postacie
def make_person(shirt, pants, hair, skin=color.rgb32(242, 198, 160)):
    """Prosta postać 3D z ruchomymi rękami i nogami (chodzenie, machanie,
    pukanie, praca narzędziami). Przód postaci = +Z."""
    root = Entity()
    parts = {"root": root, "body_parts": []}   # body_parts chowamy w FPP
    for side, dx in (("l", -0.17), ("r", 0.17)):       # nogi
        pivot = Entity(parent=root, position=(dx, 0.88, 0))
        box((0, -0.38, 0), (0.26, 0.76, 0.3), col=pants, parent=pivot)
        box((0, -0.82, 0.07), (0.28, 0.14, 0.44), col=color.rgb32(30, 30, 34),
            parent=pivot)                              # but
        parts[f"leg_{side}"] = pivot
        parts["body_parts"].append(pivot)
    parts["body_parts"].append(
        box((0, 1.22, 0), (0.66, 0.78, 0.4), col=shirt, parent=root))   # tułów
    parts["body_parts"].append(
        box((0, 1.02, 0.21), (0.5, 0.14, 0.03), col=color.rgb32(255, 193, 7),
            parent=root))                              # pasek/odblask
    for side, dx in (("l", -0.44), ("r", 0.44)):       # ręce (widoczne w FPP)
        pivot = Entity(parent=root, position=(dx, 1.52, 0))
        box((0, -0.32, 0), (0.22, 0.64, 0.24), col=shirt, parent=pivot)
        Entity(parent=pivot, model="sphere", position=(0, -0.72, 0), scale=0.24,
               color=skin)                             # dłoń
        parts[f"arm_{side}"] = pivot
    parts["body_parts"].append(
        Entity(parent=root, model="sphere", position=(0, 1.92, 0), scale=0.56,
               color=skin))                            # głowa
    parts["body_parts"].append(
        Entity(parent=root, model="sphere", position=(0, 2.06, -0.05),
               scale=(0.58, 0.4, 0.58), color=hair))   # włosy/czapka
    for dx in (-0.11, 0.11):                           # oczy
        parts["body_parts"].append(
            Entity(parent=root, model="sphere", position=(dx, 1.94, 0.26),
                   scale=0.07, color=color.black))
    parts["body_parts"].append(
        box((0, 1.8, 0.27), (0.18, 0.05, 0.03), col=color.rgb32(160, 80, 70),
            parent=root))                              # usta
    return parts


def animate_person(p, t, walking=False, wave=False):
    """Chodzenie (wahadło rąk i nóg + podskoki) i machanie prawą ręką."""
    if walking:
        swing = math.sin(t * 9) * 34
        p["leg_l"].rotation_x = swing
        p["leg_r"].rotation_x = -swing
        p["arm_l"].rotation_x = -swing * 0.8
        if not wave:
            p["arm_r"].rotation_x = swing * 0.8
            p["arm_r"].rotation_z = 0
        p["root"].y = abs(math.sin(t * 9)) * 0.09
    else:
        p["leg_l"].rotation_x *= 0.8
        p["leg_r"].rotation_x *= 0.8
        p["arm_l"].rotation_x *= 0.8
        p["root"].y *= 0.8
        if not wave:
            p["arm_r"].rotation_x *= 0.8
            p["arm_r"].rotation_z *= 0.8
    if wave:                                           # machanie ręką
        p["arm_r"].rotation_z = -145 + math.sin(t * 10) * 28
        p["arm_r"].rotation_x = 0


def make_bubble():
    """Chmurka z tekstem nad głową (billboard, zawsze zwrócona do kamery)."""
    root = Entity(enabled=False)
    back = plane((0, 0, -0.03), (5.0, 1.75), col=color.rgb32(40, 44, 56),
                 parent=root, rotation=(0, 0, 0))
    front = plane((0, 0, 0), (4.8, 1.58), col=color.white, parent=root,
                  rotation=(0, 0, 0))
    tail = plane((0, -1.02, -0.01), (0.55, 0.55), col=color.white, parent=root,
                 rotation=(0, 0, 45))
    for part in (back, front, tail):
        part.double_sided = True
    txt = Text(text=" ", parent=root, position=(0, 0, 0.08), scale=15,
               color=color.black, origin=(0, 0))
    txt.double_sided = True
    txt.rotation_y = 180   # billboard look_at odwraca tekst — obracamy z powrotem
    return {"root": root, "text": txt, "tail": tail, "line": None}


def set_bubble(bubble, line):
    if bubble["line"] == line:
        return
    bubble["line"] = line
    bubble["root"].enabled = bool(line)
    if line:
        bubble["text"].text = "\n".join(textwrap.wrap(line, 27))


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
        if abs(x - GARAGE.x) > 14 and abs(x - BANK.x) > 18 \
                and abs(x - CAR_WASH.x) > 14 and abs(x - FUEL_STATION.x) > 15 \
                and abs(x - CHARGER.x) > 13 and abs(x - SHOP.x) > 16:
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
        if abs(x - GARAGE.x) < 11 or abs(x - SHOP.x) < 11 \
                or abs(x - FUEL_STATION.x) < 10 or abs(x - CHARGER.x) < 9 \
                or abs(x - BANK.x) < 11 or abs(x - CAR_WASH.x) < 9:
            continue
        Entity(model=CYLINDER, position=(x, 1.1, z), scale=(0.35, 2.2, 0.35),
               color=color.rgb32(96, 66, 42))
        Entity(model="sphere", position=(x, 3.4, z), scale=(2.6, 3.0, 2.6),
               color=color.rgb32(58, 122, 54))
        Entity(model="sphere", position=(x + 0.8, 2.7, z + 0.4), scale=1.7,
               color=color.rgb32(72, 140, 62))


garage_gate = {"e": None, "closed_y": 2.6, "open01": 0.0}
shop_doors = []


def build_garage():
    gx, gz = GARAGE.x, GARAGE.z
    plane((gx, 0.04, gz), (17, 15), texture=asset("concrete.png"), texture_scale=(4, 4))
    wall = asset("garage_wall.png")
    box((gx, 3, gz - 7.5), (17, 6, 0.5), texture=wall, texture_scale=(4, 1.5), collide=True)
    box((gx - 8.5, 3, gz), (0.5, 6, 15), texture=wall, texture_scale=(4, 1.5), collide=True)
    box((gx + 8.5, 3, gz), (0.5, 6, 15), texture=wall, texture_scale=(4, 1.5), collide=True)
    box((gx, 6.2, gz), (18, 0.5, 16.5), col=color.rgb32(80, 84, 92))          # dach
    gate = box((gx, 2.6, gz + 7.5), (15.5, 5.2, 0.35),
               col=color.rgb32(110, 120, 134))   # brama garażu (zwija się w górę)
    for gy in (-1.8, -0.6, 0.6, 1.8):
        box((0, gy, 0.2), (15.5, 0.16, 0.06), col=color.rgb32(80, 88, 100), parent=gate)
    garage_gate["e"] = gate
    garage_gate["closed_y"] = 2.6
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
    """Mega sklep: budynek z halą w środku (półki i działy buduje
    build_shop_interior). Ściany z kolizjami, wejście przez drzwi."""
    sx, sz = SHOP.x, -20
    box((sx, 4, sz - 6), (20, 8, 0.6), texture=asset("facade2.png"),
        texture_scale=(3, 1.4), collide=True)                    # ściana tylna
    for dx in (-10, 10):
        box((sx + dx, 4, sz), (0.6, 8, 12), texture=asset("facade2.png"),
            texture_scale=(2, 1.4), collide=True)                # ściany boczne
    for dx in (-7.05, 7.05):                                     # front obok drzwi
        box((sx + dx, 4, sz + 6), (5.9, 8, 0.6), texture=asset("facade2.png"),
            texture_scale=(1.2, 1.4), collide=True)
    box((sx, 6.1, sz + 6), (8.4, 3.8, 0.6), texture=asset("facade2.png"),
        texture_scale=(1.6, 0.8))                                # pas nad drzwiami
    car_only_colliders.append((sx, sz + 6, 4.2, 0.4))            # auto nie wjedzie
    box((sx, 8.3, sz), (21, 0.6, 13), col=color.rgb32(52, 96, 70))
    for dx in (-7.05, 7.05):                                     # witryny
        plane((sx + dx, 2.2, sz + 6.32), (5.2, 3.6),
              col=color.rgb32(140, 215, 245), rotation=(0, 180, 0))
    for dx, side in ((-2.1, -1), (2.1, 1)):   # automatyczne drzwi sklepu
        door = box((sx + dx, 2.1, sz + 6.12), (4.0, 4.2, 0.12),
                   col=color.rgb32(140, 215, 245))
        box((side * -1.7, 0, 0.1), (0.16, 3.6, 0.08), col=color.dark_gray, parent=door)
        shop_doors.append({"e": door, "closed_x": sx + dx, "side": side})
    for dx in (-7.5, -5.2, 5.2, 7.5):
        box((sx + dx, 2.2, sz + 6.1), (0.25, 4.2, 0.1), col=color.dark_gray)
    plane((sx, 6.6, sz + 6.35), (17, 2.6), texture=asset("sign_shop.png"), rotation=(0, 180, 0))
    plane((sx, 0.05, SHOP.z), (13, 7), col=color.green, alpha=0.20)  # parking sklepu
    for i in range(4):  # skrzynie z częściami
        box((sx - 8 + i * 1.6, 0.6, sz + 7.6), (1.4, 1.2, 1.4),
            col=random.choice([color.rgb32(160, 116, 70), color.rgb32(90, 110, 140)]))



wash_brushes = []
wash_machine = {}   # automat płatniczy: ekran, czytnik karty, pozycja


def build_car_wash():
    """Myjnia samochodowa: budynek z szyldem MYJNIA, łukiem, szczotkami
    i automatem płatniczym (programy + płatność kartą/gotówką)."""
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
        for dz, c in ((2, color.rgb32(40, 170, 240)), (-1.5, color.rgb32(90, 200, 250))):
            brush = Entity(model=CYLINDER, position=(wx + dx, 2.1, wz + dz),
                           scale=(1.1, 4.2, 1.1), color=c)
            for k in range(6):  # paski szczotki, widać obrót podczas mycia
                a = k * math.pi / 3
                box((0.52 * math.cos(a), 0, 0.52 * math.sin(a)), (0.16, 4.0, 0.16),
                    col=color.white, parent=brush)
            wash_brushes.append(brush)
    plane((wx, 0.06, wz + 6.5), (9, 5), col=color.cyan, alpha=0.22)  # wjazd
    # --- automat płatniczy przy wjeździe (wysiadz z auta klawiszem F)
    mx, mz = wx - 4.6, wz + 8.2
    machine = Entity(position=(mx, 0, mz), rotation=(0, 18, 0))
    box((0, 0.95, 0), (1.05, 1.9, 0.62), col=color.rgb32(36, 44, 58), parent=machine)
    box((0, 1.98, 0), (1.2, 0.16, 0.75), col=color.rgb32(10, 110, 170), parent=machine)
    screen = plane((0, 1.5, 0.33), (0.78, 0.58), col=color.rgb32(120, 220, 255),
                   parent=machine, rotation=(0, 0, 0))
    box((0.34, 0.98, 0.33), (0.3, 0.42, 0.05), col=color.rgb32(16, 18, 22),
        parent=machine)                                # czytnik karty
    box((0.34, 1.24, 0.35), (0.34, 0.09, 0.04), col=color.rgb32(60, 220, 120),
        parent=machine)                                # zielona lampka czytnika
    box((-0.3, 1.02, 0.33), (0.34, 0.1, 0.05), col=color.black, parent=machine)
    for i, c in enumerate((color.rgb32(60, 200, 90), color.rgb32(245, 180, 30),
                           color.rgb32(220, 60, 60))):  # przyciski programów
        Entity(parent=machine, model="sphere", position=(-0.3 + i * 0.3, 0.72, 0.34),
               scale=0.17, color=c)
    box((0, 0.38, 0.33), (0.7, 0.22, 0.05), col=color.rgb32(90, 96, 106),
        parent=machine)                                # wrzutnia monet
    wash_machine.update({"root": machine, "screen": screen,
                         "pos": Vec3(mx, 0, mz)})


bank_clerk = {}   # pracownik banku za ladą w środku budynku + chmurka
bank_doors = []   # automatyczne drzwi wejściowe banku (rozsuwane)


def build_bank():
    """BANK jako prawdziwy budynek (nie budka): ściany, dach, witryny,
    automatyczne drzwi wejściowe i wnętrze — podłoga, lada z okienkami,
    pracownik z chmurką, poczekalnia, plakat pożyczki i oświetlenie.
    Gracz wchodzi pieszo przez drzwi (F wysiądź), w środku E przy ladzie."""
    bx, bz = BANK.x, BANK.z
    front, back = bz + 5.5, bz - 5.5          # fasada od strony drogi (+Z)
    wall_col = color.rgb32(228, 224, 212)
    green = color.rgb32(18, 70, 52)
    dark = color.rgb32(34, 40, 46)
    glass = color.rgb32(150, 205, 240)
    # chodnik i parking przed bankiem + podjazd/rampa do drzwi
    plane((bx, 0.04, bz + 9), (19, 7), texture=asset("concrete.png"),
          texture_scale=(4, 2))
    box((bx, 0.07, front + 0.75), (5.2, 0.14, 1.6),
        col=color.rgb32(120, 124, 128))
    # podłoga wnętrza (jasne płytki)
    box((bx, 0.04, bz), (15.6, 0.1, 10.6), col=color.rgb32(206, 210, 214),
        texture=asset("concrete.png"), texture_scale=(5, 4))
    # ściany: tylna i boczne (pełne, z kolizją dla auta i gracza pieszo)
    box((bx, 3.5, back), (16, 7, 0.5), col=wall_col, collide=True)
    for dx in (-8, 8):
        box((bx + dx, 3.5, bz), (0.5, 7, 11), col=wall_col, collide=True)
        # okna na ścianach bocznych (z zewnątrz i ze środka)
        for dz in (-3.2, 0.4, 3.6):
            box((bx + dx, 3.4, bz + dz), (0.56, 2.4, 2.2), col=glass, alpha=0.55)
            box((bx + dx, 3.4, bz + dz), (0.6, 0.14, 2.3), col=dark)
            box((bx + dx, 4.62, bz + dz), (0.6, 0.14, 2.3), col=dark)
    # fasada: filary, parapety pod witrynami i pas nad witrynami/drzwiami.
    # Otwór drzwiowy w środku (szer. 3,8) zostaje wolny — tędy wchodzi gracz.
    for dx in (-7.6, -2.25, 2.25, 7.6):
        box((bx + dx, 3.5, front), (0.8, 7, 0.5), col=wall_col, collide=True)
        box((bx + dx, 3.5, front + 0.3), (0.86, 7, 0.14), col=green)  # pilaster
    for dx in (-4.9, 4.9):                    # parapet pod witryną
        box((bx + dx, 0.5, front), (4.6, 1.0, 0.5), col=wall_col, collide=True)
    box((bx, 5.7, front), (16, 2.6, 0.5), col=wall_col)   # pas fasady nad szybami
    box((bx, 4.32, front), (16, 0.24, 0.56), col=green)   # gzyms nad witrynami
    # duże witryny po bokach drzwi (szkło + ramy + szprosy)
    for dx in (-4.9, 4.9):
        box((bx + dx, 2.7, front), (4.6, 3.4, 0.1), col=glass, alpha=0.38)
        for mx in (-1.53, 0, 1.53):
            box((bx + dx + mx, 2.7, front + 0.06), (0.14, 3.4, 0.08), col=dark)
        box((bx + dx, 2.7, front + 0.06), (4.6, 0.14, 0.08), col=dark)
        box((bx + dx, 1.02, front + 0.06), (4.7, 0.16, 0.1), col=dark)
    # automatyczne drzwi wejściowe: dwa szklane skrzydła rozsuwane na boki
    box((bx, 3.85, front), (4.4, 0.5, 0.6), col=dark)     # belka nad drzwiami
    Entity(model="sphere", position=(bx, 3.85, front + 0.36), scale=0.22,
           color=color.rgb32(255, 60, 60))                # czujnik ruchu
    for side in (-1, 1):
        door = Entity(position=(bx + side * 0.95, 0, front))
        box((0, 1.7, 0), (1.86, 3.4, 0.1), col=glass, alpha=0.45, parent=door)
        box((0, 3.36, 0), (1.9, 0.14, 0.14), col=dark, parent=door)
        box((0, 0.08, 0), (1.9, 0.16, 0.14), col=dark, parent=door)
        box((side * -0.88, 1.7, 0), (0.12, 3.4, 0.14), col=dark, parent=door)
        box((side * 0.88, 1.7, 0), (0.12, 3.4, 0.14), col=dark, parent=door)
        box((side * -0.62, 1.55, 0.12), (0.08, 0.9, 0.08),
            col=color.rgb32(190, 196, 204), parent=door)   # uchwyt
        bank_doors.append({"e": door, "closed_x": bx + side * 0.95,
                           "side": side})
    # auto nie wjedzie do środka (próg tylko dla auta, pieszo przejdziesz)
    car_only_colliders.append((bx, front, 1.9, 0.35))
    # dach z attyką i szyld BANK nad wejściem
    box((bx, 7.25, bz), (17, 0.5, 12), col=color.rgb32(44, 52, 58))
    box((bx, 7.65, front + 0.1), (17, 0.45, 0.4), col=green)
    plane((bx, 6.35, front + 0.5), (11.5, 1.7), texture=asset("sign_bank.png"),
          rotation=(0, 180, 0))
    box((bx, 6.85, bz), (15.6, 0.14, 10.6), col=color.rgb32(244, 246, 248))  # sufit
    # oświetlenie wnętrza: panele sufitowe + światło punktowe
    for dx in (-4.5, 0, 4.5):
        for dz in (-2.5, 2.5):
            box((bx + dx, 6.74, bz + dz), (2.4, 0.08, 1.1),
                col=color.rgb32(255, 244, 200))
    PointLight(position=(bx, 5.6, bz + 1), color=color.rgb32(255, 240, 210))
    PointLight(position=(bx, 5.6, bz - 3.5), color=color.rgb32(255, 240, 210))
    # zielony pas na ścianach wnętrza
    box((bx, 4.9, back + 0.3), (15.4, 0.5, 0.08), col=green)
    for dx in (-7.7, 7.7):
        box((bx + dx, 4.9, bz), (0.08, 0.5, 10.4), col=green)
    # lada z dwoma okienkami kasowymi (szyba z otworami) przy tylnej ścianie
    counter_z = bz - 2.9
    box((bx, 0.6, counter_z), (11, 1.2, 0.8), col=color.rgb32(96, 70, 44),
        collide=True)
    box((bx, 1.26, counter_z), (11.3, 0.12, 1.0), col=color.rgb32(60, 44, 28))
    for dx in (-5.2, -1.3, 1.3, 5.2):         # słupki szyby okienek
        box((bx + dx, 2.15, counter_z), (0.18, 1.7, 0.14), col=dark)
    for dx in (-3.25, 3.25):                  # szyba nad ladą (otwór okienka)
        box((bx + dx, 2.85, counter_z), (3.7, 0.35, 0.08), col=glass, alpha=0.35)
        box((bx + dx, 1.55, counter_z), (3.7, 0.45, 0.08), col=glass, alpha=0.35)
    box((bx, 3.1, counter_z), (11, 0.18, 0.2), col=green)
    plane((bx - 3.25, 3.55, counter_z + 0.12), (3.4, 0.62),
          texture=asset("sign_okienko.png"), rotation=(0, 180, 0))
    # pracownik banku za ladą (garnitur) + chmurka nad głową
    clerk = make_person(color.rgb32(34, 40, 64), color.rgb32(30, 32, 40),
                        color.rgb32(40, 30, 20))
    clerk["root"].position = Vec3(bx - 3.25, 0, bz - 4.3)
    clerk["root"].rotation_y = 0
    box((0, 1.24, 0.22), (0.16, 0.5, 0.04), col=color.rgb32(180, 30, 40),
        parent=clerk["root"])                 # krawat
    bubble = make_bubble()
    bubble["root"].position = Vec3(bx - 3.25, 3.55, bz - 4.3)
    set_bubble(bubble, "Dzień dobry! Pożyczka czy spłata?")
    bank_clerk.update({"person": clerk, "bubble": bubble,
                       "pos": Vec3(bx - 3.25, 0, bz - 1.2),
                       "door": Vec3(bx, 0, front)})
    # poczekalnia: krzesła przy lewej ścianie, stolik, rośliny
    for i in range(3):
        cz = bz + 3.4 - i * 1.7
        box((bx - 6.9, 0.55, cz), (1.0, 0.14, 1.0), col=color.rgb32(40, 90, 140))
        box((bx - 7.35, 1.05, cz), (0.14, 1.1, 1.0), col=color.rgb32(40, 90, 140))
        for lx in (-0.4, 0.4):
            for lz in (-0.4, 0.4):
                box((bx - 6.9 + lx, 0.25, cz + lz), (0.09, 0.5, 0.09), col=dark)
    box((bx - 5.4, 0.4, bz + 1.7), (1.3, 0.1, 1.3), col=color.rgb32(120, 86, 54))
    box((bx - 5.4, 0.18, bz + 1.7), (0.16, 0.36, 0.16), col=dark)
    for dx, dz in ((-7.0, 4.6), (7.0, 4.6), (7.0, -4.6)):
        Entity(model=CYLINDER, position=(bx + dx, 0.35, bz + dz),
               scale=(0.75, 0.7, 0.75), color=color.rgb32(160, 90, 60))
        Entity(model="sphere", position=(bx + dx, 1.25, bz + dz),
               scale=(1.05, 1.25, 1.05), color=color.rgb32(52, 130, 66))
    # plakat pożyczki na tylnej ścianie + zegar + sejf w rogu
    plane((bx + 4.6, 3.6, back + 0.32), (2.5, 3.6),
          texture=asset("poster_loan.png"), rotation=(0, 180, 0))
    Entity(model=CYLINDER, position=(bx + 0.5, 5.6, back + 0.35),
           rotation=(90, 0, 0), scale=(1.05, 0.12, 1.05), color=color.white)
    box((bx + 0.5, 5.78, back + 0.44), (0.07, 0.42, 0.04), col=dark)
    box((bx + 0.68, 5.6, back + 0.44), (0.36, 0.07, 0.04), col=dark)
    box((bx - 6.6, 1.1, bz - 4.4), (1.9, 2.2, 1.1), col=color.rgb32(52, 58, 66),
        collide=True)                         # sejf
    Entity(model=CYLINDER, position=(bx - 6.6, 1.25, bz - 3.82),
           rotation=(90, 0, 0), scale=(0.85, 0.14, 0.85),
           color=color.rgb32(150, 156, 164))
    # bankomat przy prawej ścianie i słupki kolejki przed ladą
    box((bx + 7.25, 1.05, bz + 1.5), (0.9, 2.1, 1.3), col=color.rgb32(36, 44, 58),
        collide=True)
    plane((bx + 6.78, 1.55, bz + 1.5), (0.85, 0.65),
          col=color.rgb32(120, 220, 255), rotation=(0, -90, 0))
    for dx in (-4.6, -1.9):
        Entity(model=CYLINDER, position=(bx + dx, 0.5, bz - 0.6),
               scale=(0.14, 1.0, 0.14), color=dark)
        Entity(model="sphere", position=(bx + dx, 1.04, bz - 0.6), scale=0.24,
               color=color.rgb32(190, 196, 204))
    box((bx - 3.25, 0.92, bz - 0.6), (2.7, 0.16, 0.08),
        col=color.rgb32(180, 30, 40))         # taśma kolejki
    # marker przed wejściem
    Entity(model=CYLINDER, position=(bx, 0.1, front + 3.2), scale=(4.6, 0.16, 4.6),
           color=color.rgba32(60, 220, 140, 110))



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


neighbour_actors = []   # drzwi (pivot), postać sąsiada, chmurka — per dom
NEIGHBOUR_LOOKS = [(color.rgb32(40, 90, 170), color.rgb32(50, 52, 70), color.rgb32(60, 40, 24)),
                   (color.rgb32(210, 90, 140), color.rgb32(90, 60, 120), color.rgb32(230, 200, 90)),
                   (color.rgb32(50, 140, 80), color.rgb32(40, 40, 44), color.rgb32(25, 25, 25)),
                   (color.rgb32(230, 140, 40), color.rgb32(70, 90, 140), color.rgb32(150, 90, 50))]


def neighbour_front(i):
    return -1 if NEIGHBOURS[i][1] > 0 else 1   # dom patrzy na drogę (z=0)


def neighbour_door_pos(i):
    x, z = NEIGHBOURS[i]
    return Vec3(x - 1.6, 0, z + neighbour_front(i) * 3.56)


def build_neighbours():
    """Domy sąsiadów: drzwi na zawiasach, sąsiad w środku (wychodzi po
    zapukaniu), chmurka z tekstem nad głową, podjazd i marker."""
    roofs = [color.rgb32(150, 60, 50), color.rgb32(80, 90, 120),
             color.rgb32(110, 80, 50), color.rgb32(70, 110, 80)]
    walls = [color.rgb32(240, 226, 196), color.rgb32(214, 232, 244),
             color.rgb32(244, 214, 200), color.rgb32(226, 240, 214)]
    for i, (x, z) in enumerate(NEIGHBOURS):
        front = neighbour_front(i)
        plane((x, 0.04, z + front * 6.5), (6, 7), texture=asset("concrete.png"),
              texture_scale=(2, 2))          # podjazd
        box((x, 2.4, z), (9, 4.8, 7), col=walls[i % 4], collide=True)
        box((x, 5.6, z), (10, 0.5, 8.4), col=roofs[i % 4], rotation=(0, 0, 0))
        box((x, 6.15, z), (7.5, 0.9, 5.5), col=roofs[i % 4])
        # otwór drzwiowy (ciemny) + drzwi na zawiasach (animacja otwierania)
        box((x - 1.6, 1.5, z + front * 3.52), (1.6, 3.05, 0.1),
            col=color.rgb32(28, 22, 18))
        door_pivot = Entity(position=(x - 2.35, 0, z + front * 3.58))
        door = box((0.75, 1.5, 0), (1.5, 3, 0.12), col=color.rgb32(110, 66, 38),
                   parent=door_pivot)
        box((0.75, 2.15, front * 0.08), (0.9, 0.9, 0.05),
            col=color.rgb32(150, 205, 240), parent=door_pivot)   # szybka w drzwiach
        Entity(parent=door_pivot, model="sphere", position=(1.32, 1.45, front * 0.14),
               scale=0.17, color=color.rgb32(240, 200, 70))      # klamka
        for dx in (1.8, -3.4):
            box((x + dx, 2.9, z + front * 3.56), (1.7, 1.5, 0.12),
                col=color.rgb32(150, 205, 240))  # okna
        # normalny dom, bez szyldu: tylko skrzynka z nazwiskiem przy drzwiach
        box((x - 3.1, 1.05, z + front * 4.3), (0.55, 0.4, 0.8),
            col=color.rgb32(60, 90, 60))
        box((x - 3.1, 0.45, z + front * 4.3), (0.12, 0.9, 0.12),
            col=color.dark_gray)
        plane((x - 3.1, 1.32, z + front * 4.72), (1.5, 0.42),
              texture=asset(f"name_{i}.png"),
              rotation=(0, 180 if front > 0 else 0, 0))
        # sąsiad czeka w domu — wychodzi dopiero po zapukaniu do drzwi
        shirt, pants, hair = NEIGHBOUR_LOOKS[i % 4]
        person = make_person(shirt, pants, hair)
        person["root"].position = Vec3(x - 1.6, 0, z + front * 2.6)
        person["root"].rotation_y = 0 if front > 0 else 180
        person["root"].enabled = False
        bubble = make_bubble()
        # marker pracy na podjeździe
        Entity(model=CYLINDER, position=(x, 0.1, z + front * 6.5),
               scale=(4.6, 0.16, 4.6), color=color.rgba32(190, 110, 255, 130))
        if i == 0:  # zaspa na podjeździe pierwszego sąsiada (praca: odśnieżanie)
            Entity(model="sphere", position=(x - 1.4, 0.05, z + front * 6.8),
                   scale=(3.6, 1.0, 2.4), color=color.white, texture=asset("snow.png"))
        neighbour_actors.append({"door_pivot": door_pivot, "door_angle": 0.0,
                                 "person": person, "bubble": bubble,
                                 "target": None, "wave_until": 0.0})


# ------------------------------------------------------------------ auto Volt S
class Car:
    """Auto z detalami: opony z bieżnikiem, felgi z 5 śrubami, tarcze
    hamulcowe z zaciskami, kokpit z zegarami, kontrolkami, ekranem,
    lusterkami, pedałami i dźwignią automatu P R N D.
    Modele wzorowane na IRL: Golfik (stary hatchback), Teslo Model 3
    (opływowy elektryk bez grilla), Fordzik Pickup, Porsze GT."""

    def __init__(self, pos, paint=color.rgb32(196, 24, 36), simple=False):
        self.root = Entity(position=pos)
        self.body = Entity(parent=self.root)
        self.simple = simple
        self.model_id = "volt"
        self.paint_entities = []

        def paint_e(p, s, r=(0, 0, 0), parent=None):
            e = box(p, s, col=paint, parent=parent or self.body, rotation=r)
            self.paint_entities.append(e)
            return e

        # --- nadwozie bazowe
        paint_e((0, 0.62, 0), (1.92, 0.62, 4.7))
        paint_e((0, 0.92, 1.85), (1.86, 0.34, 1.15), (10, 0, 0))       # maska
        paint_e((0, 0.98, -2.05), (1.86, 0.4, 0.8), (-8, 0, 0))        # tył
        self.cabin = box((0, 1.18, -0.25), (1.72, 0.62, 2.35),
                         col=color.rgb32(22, 34, 48), parent=self.body)
        self.roof = paint_e((0, 1.52, -0.3), (1.6, 0.12, 1.9))
        # zderzaki, światła, lusterka, klamki, linie drzwi
        box((0, 0.42, 2.38), (1.8, 0.34, 0.14), col=color.rgb32(30, 32, 38), parent=self.body)
        box((0, 0.42, -2.38), (1.8, 0.34, 0.14), col=color.rgb32(30, 32, 38), parent=self.body)
        self.headlights = []
        for dx in (-0.62, 0.62):
            self.headlights.append(box((dx, 0.82, 2.36), (0.52, 0.16, 0.08),
                                       col=color.rgb32(255, 246, 200), parent=self.body))
        self.tail_light = box((0, 0.92, -2.37), (1.7, 0.14, 0.08),
                              col=color.rgb32(255, 40, 50), parent=self.body)
        self.indicators = []
        for dx in (-0.92, 0.92):
            for dz in (2.36, -2.36):
                self.indicators.append(box((dx, 0.82, dz), (0.16, 0.14, 0.08),
                                           col=color.rgb32(120, 70, 10), parent=self.body))
        for dx in (-1.02, 1.02):
            box((dx, 1.12, 0.72), (0.24, 0.16, 0.1), col=paint, parent=self.body)
        for dx in (-0.97, 0.97):
            box((dx, 0.78, 0.15), (0.03, 0.5, 0.05), col=color.rgb32(90, 14, 20), parent=self.body)
            box((dx, 0.78, -1.05), (0.03, 0.5, 0.05), col=color.rgb32(90, 14, 20), parent=self.body)
            box((dx, 0.95, -0.25), (0.05, 0.06, 0.34), col=color.rgb32(30, 30, 34),
                parent=self.body)  # klamka
        # tablice rejestracyjne
        box((0, 0.52, 2.46), (0.62, 0.17, 0.03), col=color.white, parent=self.body)
        box((0, 0.62, -2.46), (0.62, 0.17, 0.03), col=color.white, parent=self.body)

        # --- warianty modeli (detale jak prawdziwe auta)
        self.variants = {k: Entity(parent=self.body, enabled=False)
                         for k in ("grat", "volt", "pickup", "gt", "custom")}
        g = self.variants["grat"]   # Golfik: stary hatchback, rdza, wgniecenia
        box((0, 1.06, -1.72), (1.78, 0.62, 1.15), col=color.rgb32(118, 124, 132),
            parent=g, rotation=(-26, 0, 0))                     # klapa hatchbacka
        box((0, 0.86, 2.34), (1.1, 0.22, 0.07), col=color.rgb32(26, 26, 30), parent=g)  # grill
        for dx in (-0.68, 0.68):                                # prostokątne lampy
            box((dx, 0.84, 2.38), (0.44, 0.2, 0.06), col=color.rgb32(240, 230, 180), parent=g)
            box((dx, 0.9, -2.4), (0.4, 0.2, 0.06), col=color.rgb32(190, 30, 30), parent=g)
        self.rust = Entity(parent=g)
        for px, py, pz, sx, sz in ((-0.97, 0.5, 1.2, 0.04, 0.7), (0.97, 0.44, -0.6, 0.04, 0.9),
                                   (-0.97, 0.42, -1.7, 0.04, 0.6), (0.5, 0.36, 2.42, 0.7, 0.04),
                                   (-0.6, 0.95, 1.9, 0.5, 0.4), (0.97, 0.6, 0.9, 0.04, 0.5)):
            box((px, py, pz), (sx, 0.3, sz), col=color.rgb32(150, 78, 34), parent=self.rust)
        for px, py, pz in ((-0.98, 0.72, 0.4), (0.98, 0.66, -1.2), (-0.4, 1.02, 2.1)):
            box((px, py, pz), (0.03, 0.16, 0.5), col=color.rgb32(70, 70, 76),
                parent=self.rust)                               # rysy i wgniecenia
        box((0.55, 0.3, -2.5), (0.16, 0.16, 0.3), col=color.rgb32(60, 58, 56),
            parent=g)                                           # wydech grata
        box((-0.68, 0.84, 2.42), (0.4, 0.16, 0.03), col=color.rgb32(90, 90, 96),
            parent=g)                                           # pęknięta lampa
        box((-0.68, 0.84, 2.44), (0.36, 0.03, 0.02), col=color.rgb32(30, 30, 34),
            parent=g, rotation=(0, 0, 28))
        v = self.variants["volt"]   # Teslo Model 3: bez grilla, opływowy
        box((0, 0.72, 2.4), (1.66, 0.3, 0.06), col=color.rgb32(30, 32, 38), parent=v)
        for dx in (-0.66, 0.66):                                # wąskie lampy LED
            box((dx, 0.9, 2.38), (0.5, 0.1, 0.06), col=color.rgb32(210, 240, 255), parent=v)
        for dx in (-0.98, 0.98):                                # klamki schowane
            box((dx, 0.98, -0.25), (0.03, 0.04, 0.3), col=color.rgb32(20, 20, 24), parent=v)
        box((0, 1.0, -2.4), (1.72, 0.09, 0.06), col=color.rgb32(255, 30, 45), parent=v)
        pk = self.variants["pickup"]  # Fordzik Pickup: wielki grill, paka
        box((0, 0.86, 2.42), (1.7, 0.62, 0.1), col=color.rgb32(28, 30, 36), parent=pk)
        box((0, 0.92, 2.48), (1.2, 0.16, 0.04), col=color.rgb32(200, 205, 215), parent=pk)
        for dx in (-0.78, 0.78):
            box((dx, 0.92, 2.46), (0.3, 0.42, 0.06), col=color.rgb32(255, 246, 200), parent=pk)
        gt = self.variants["gt"]    # Porsze GT: okrągłe lampy, szeroki tył
        for dx in (-0.64, 0.64):
            Entity(parent=gt, model="sphere", position=(dx, 0.94, 2.3), scale=(0.34, 0.3, 0.2),
                   color=color.rgb32(235, 245, 255))
            box((dx * 0.55, 0.34, -2.52), (0.2, 0.18, 0.26), col=color.rgb32(50, 50, 56),
                parent=gt)                                      # wydechy
        box((0, 0.98, -2.42), (1.86, 0.1, 0.06), col=color.rgb32(255, 25, 40), parent=gt)
        paint_e((0, 0.78, -1.95), (2.02, 0.5, 0.9), parent=gt)  # szerokie błotniki

        # --- kokpit FPP: deska, zegary, ekran, kierownica, lusterka, pedały
        self.cockpit = Entity(parent=self.body, enabled=False)
        box((0, 0.84, 1.04), (1.74, 0.30, 0.34), col=color.rgb32(32, 34, 42), parent=self.cockpit)
        box((0, 1.0, 1.0), (1.74, 0.07, 0.42), col=color.rgb32(48, 52, 64),
            parent=self.cockpit, rotation=(-14, 0, 0))
        for dx in (-0.72, 0.72):
            box((dx, 0.95, 0.84), (0.3, 0.1, 0.04), col=color.rgb32(18, 20, 26), parent=self.cockpit)
        # zegary: prędkościomierz + drugi zegar (obroty / moc / bateria)
        self.dial_speed = plane((-0.60, 1.10, 0.86), (0.27, 0.27),
                                texture=asset("dial_speed.png"), parent=self.cockpit, rotation=(0, 0, 0))
        self.dial_second = plane((-0.27, 1.10, 0.86), (0.27, 0.27),
                                 texture=asset("dial_rpm.png"), parent=self.cockpit, rotation=(0, 0, 0))
        self.dial_small = plane((0.02, 0.94, 0.86), (0.2, 0.2),
                                texture=asset("dial_fuel.png"), parent=self.cockpit, rotation=(0, 0, 0))
        def needle(x, y, length=0.13):
            pivot = Entity(parent=self.cockpit, position=(x, y, 0.845))
            box((0, length / 2, 0), (0.016, length, 0.008), col=color.rgb32(255, 60, 40),
                parent=pivot)
            Entity(parent=pivot, model="sphere", scale=0.035, color=color.rgb32(30, 30, 34))
            return pivot
        self.needle_speed = needle(-0.60, 1.10, 0.105)
        self.needle_second = needle(-0.27, 1.10, 0.105)
        self.needle_small = needle(0.02, 0.94, 0.075)
        # kontrolki: kierunkowskazy, światła, ręczny, drzwi, pasy, check, temp.
        self.warning = {}
        warn_defs = [("left", -0.72, (40, 220, 80)), ("right", -0.14, (40, 220, 80)),
                     ("lights", -0.58, (60, 160, 255)), ("handbrake", -0.43, (255, 50, 50)),
                     ("doors", -0.28, (255, 60, 60)), ("seatbelt", -0.72, (255, 60, 60)),
                     ("check", -0.58, (255, 170, 30)), ("temp", -0.43, (255, 80, 40))]
        for i, (name, x, rgb) in enumerate(warn_defs):
            y = 1.335 if i < 5 else 0.9
            e = box((x, y, 0.85), (0.075, 0.05, 0.012), col=color.rgb32(38, 40, 46),
                    parent=self.cockpit)
            self.warning[name] = (e, color.rgb32(*rgb))
        # wskaźnik biegu P R N D na zegarach
        self.gear_lights = {}
        for i, gname in enumerate(("P", "R", "N", "D")):
            e = box((-0.78 + i * 0.11, 0.9, 0.85), (0.09, 0.07, 0.012),
                    col=color.rgb32(38, 40, 46), parent=self.cockpit)
            self.gear_lights[gname] = e
        # ekran środkowy z mapą (Teslo ma większy)
        self.screen = plane((0.30, 1.10, 0.88), (0.44, 0.29),
                            texture=asset("screen_map.png"), parent=self.cockpit,
                            rotation=(-10, 0, 0))
        box((0.30, 1.10, 0.905), (0.48, 0.33, 0.03), col=color.rgb32(14, 14, 18),
            parent=self.cockpit, rotation=(-10, 0, 0))
        # kierownica z logo i przyciskami
        self.steering = Entity(parent=self.cockpit, position=(-0.44, 1.02, 0.56),
                               rotation=(-18, 0, 0))
        for k in range(16):
            a = 2 * math.pi * k / 16
            box((0.15 * math.cos(a), 0.15 * math.sin(a), 0), (0.08, 0.04, 0.04),
                col=color.rgb32(24, 25, 30), parent=self.steering,
                rotation=(0, 0, math.degrees(a) + 90))
        box((0, 0, 0.02), (0.32, 0.07, 0.05), col=color.rgb32(24, 25, 30), parent=self.steering)
        box((0, -0.12, 0.02), (0.08, 0.26, 0.05), col=color.rgb32(24, 25, 30), parent=self.steering)
        Entity(parent=self.steering, model="sphere", position=(0, 0, 0.06), scale=0.1,
               color=color.rgb32(245, 200, 40))                 # stylizowane logo
        for dx in (-0.13, 0.13):                                # przyciski na kierownicy
            box((dx, 0.02, 0.055), (0.07, 0.05, 0.02), col=color.rgb32(70, 76, 90),
                parent=self.steering)
        # lusterka: wsteczne + boczne (prosty odblask drogi)
        plane((0, 1.44, 0.92), (0.44, 0.14), texture=asset("mirror.png"), parent=self.cockpit, rotation=(0, 0, 0))
        box((0, 1.44, 0.94), (0.48, 0.18, 0.03), col=color.rgb32(20, 20, 24), parent=self.cockpit)
        for dx in (-0.98, 0.98):
            plane((dx, 1.14, 0.72), (0.22, 0.15), texture=asset("mirror.png"),
                  parent=self.cockpit, rotation=(0, -25 if dx > 0 else 25, 0))
        # fotele, pedały, dźwignia automatu, przycisk START
        self.seats = []
        for dx in (-0.44, 0.44):
            self.seats.append(box((dx, 0.62, -0.15), (0.62, 0.22, 0.62),
                                  col=color.rgb32(52, 56, 68), parent=self.cockpit))
            self.seats.append(box((dx, 1.02, -0.48), (0.62, 0.75, 0.18),
                                  col=color.rgb32(52, 56, 68), parent=self.cockpit,
                                  rotation=(12, 0, 0)))
        box((-0.58, 0.42, 0.92), (0.16, 0.3, 0.05), col=color.rgb32(30, 30, 34),
            parent=self.cockpit, rotation=(-24, 0, 0))          # hamulec
        box((-0.34, 0.42, 0.94), (0.13, 0.34, 0.05), col=color.rgb32(30, 30, 34),
            parent=self.cockpit, rotation=(-24, 0, 0))          # gaz
        box((0.05, 0.72, 0.42), (0.34, 0.3, 0.85), col=color.rgb32(36, 38, 46),
            parent=self.cockpit)                                # tunel środkowy
        plane((0.05, 0.88, 0.42), (0.2, 0.55), texture=asset("gear_gate.png"),
              parent=self.cockpit, rotation=(90, 0, 0))         # bramka P R N D
        self.gear_knob = Entity(parent=self.cockpit, position=(0.05, 0.98, 0.6))
        box((0, -0.05, 0), (0.05, 0.14, 0.05), col=color.rgb32(30, 30, 34), parent=self.gear_knob)
        Entity(parent=self.gear_knob, model="sphere", scale=0.11,
               color=color.rgb32(24, 25, 30))
        self.start_button = Entity(parent=self.cockpit, model=CYLINDER,
                                   position=(0.14, 0.92, 0.86), rotation=(90, 0, 0),
                                   scale=(0.11, 0.04, 0.11), color=color.rgb32(200, 40, 40))

        # --- koła: skręt (przód) -> obrót -> opona/felga/śruby/hamulec
        self.wheels = []        # pivots obrotu (spin)
        self.steer_pivots = []  # przednie pivots skrętu
        self.tyre_entities = []
        tread_n = 10 if simple else 18
        for dx, dz in ((-0.92, 1.55), (0.92, 1.55), (-0.92, -1.55), (0.92, -1.55)):
            side = 1 if dx > 0 else -1
            steer = Entity(parent=self.root, position=(dx, 0.42, dz))
            if dz > 0:
                self.steer_pivots.append(steer)
            spin = Entity(parent=steer)
            tyre = Entity(parent=spin, model=CYLINDER, rotation=(0, 0, 90),
                          scale=(0.84, 0.34, 0.84), color=color.rgb32(24, 24, 27))
            self.tyre_entities.append(tyre)
            for k in range(tread_n):                            # bieżnik
                a = 2 * math.pi * k / tread_n
                box((0, 0.42 * math.cos(a), 0.42 * math.sin(a)), (0.36, 0.07, 0.16),
                    col=color.rgb32(36, 36, 40), parent=spin,
                    rotation=(math.degrees(a), 0, 0))
            Entity(parent=spin, model=CYLINDER, rotation=(0, 0, 90),   # ścianka boczna
                   scale=(0.66, 0.36, 0.66), color=color.rgb32(40, 40, 44))
            Entity(parent=spin, model=CYLINDER, rotation=(0, 0, 90),   # tarcza hamulcowa
                   scale=(0.46, 0.3, 0.46), color=color.rgb32(150, 155, 162))
            for k in range(8):                                  # otwory w tarczy
                a = 2 * math.pi * k / 8
                Entity(parent=spin, model=CYLINDER, rotation=(0, 0, 90),
                       position=(side * 0.16, 0.16 * math.cos(a), 0.16 * math.sin(a)),
                       scale=(0.055, 0.03, 0.055), color=color.rgb32(40, 42, 48))
            Entity(parent=spin, model=CYLINDER, rotation=(0, 0, 90),   # bęben felgi
                   scale=(0.34, 0.3, 0.34), color=color.rgb32(52, 55, 62))
            for k in range(5):                                  # ramiona felgi
                a = 2 * math.pi * k / 5
                box((side * 0.18, 0.16 * math.cos(a), 0.16 * math.sin(a)),
                    (0.06, 0.36, 0.085), col=color.rgb32(205, 210, 218), parent=spin,
                    rotation=(math.degrees(a) + 90, 0, 0))
            Entity(parent=spin, model=CYLINDER, rotation=(0, 0, 90),   # piasta
                   position=(side * 0.18, 0, 0), scale=(0.2, 0.08, 0.2),
                   color=color.rgb32(170, 176, 185))
            for k in range(5):                                  # 5 ŚRUB koła
                a = 2 * math.pi * k / 5 + 0.3
                Entity(parent=spin, model=CYLINDER, rotation=(0, 0, 90),
                       position=(side * 0.25, 0.08 * math.cos(a), 0.08 * math.sin(a)),
                       scale=(0.06, 0.06, 0.06), color=color.rgb32(70, 75, 85))
            box((side * 0.1, 0.17, -0.14), (0.14, 0.2, 0.16),   # zacisk hamulca
                col=color.rgb32(220, 40, 40), parent=steer)     # (nie kręci się z kołem)
            box((-side * 0.32, 0.12, 0), (0.55, 0.09, 0.14),    # wahacz zawieszenia
                col=color.rgb32(60, 64, 72), parent=steer)
            box((-side * 0.2, 0.34, 0), (0.12, 0.5, 0.12),      # amortyzator
                col=color.rgb32(240, 180, 40), parent=steer)
            for k in range(6):                                   # napis rozmiaru opony
                a = 2 * math.pi * k / 6 + 0.5
                box((side * 0.185, 0.3 * math.cos(a), 0.3 * math.sin(a)),
                    (0.015, 0.045, 0.1), col=color.rgb32(210, 212, 215),
                    parent=spin, rotation=(math.degrees(a), 0, 0))
            self.wheels.append(spin)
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
        # --- MEGA detale nadwozia: przetłoczenia, linie, klamki, progi
        for dx in (-0.975, 0.975):
            box((dx, 0.62, 0), (0.025, 0.05, 4.3), col=color.rgb32(40, 42, 48),
                parent=self.body)                       # przetłoczenie boku
            box((dx, 0.34, 0), (0.06, 0.16, 3.1), col=color.rgb32(28, 30, 36),
                parent=self.body)                       # próg
            for dz in (-0.28, -1.28):                   # klamki drzwi
                box((dx, 0.96, dz), (0.05, 0.055, 0.32),
                    col=color.rgb32(24, 25, 30), parent=self.body)
            box((dx, 1.02, 0.72), (0.05, 0.05, 0.2),   # kierunkowskaz w lusterku
                col=color.rgb32(255, 170, 30), parent=self.body)
            box((dx * 0.9, 1.47, -0.25), (0.05, 0.06, 2.3),
                col=color.rgb32(24, 25, 30), parent=self.body)  # ramka szyb
        for dx in (-0.7, 0.7):                          # linie maski
            box((dx, 1.1, 1.85), (0.035, 0.03, 1.15), col=color.rgb32(40, 42, 48),
                parent=self.body, rotation=(10, 0, 0))
        box((0, 1.12, -2.02), (1.6, 0.03, 0.05), col=color.rgb32(40, 42, 48),
            parent=self.body)                           # linia bagażnika
        # grill/atrapa, soczewki reflektorów, pasek LED, światła tylne
        box((0, 0.78, 2.43), (1.05, 0.26, 0.05), col=color.rgb32(22, 24, 30),
            parent=self.body)
        for k in range(5):
            box((-0.4 + k * 0.2, 0.78, 2.46), (0.07, 0.2, 0.03),
                col=color.rgb32(150, 158, 170), parent=self.body)
        self.led_strip = box((0, 0.94, 2.45), (1.72, 0.055, 0.04),
                             col=color.rgb32(190, 225, 255), parent=self.body)
        for dx in (-0.62, 0.62):
            for off in (-0.13, 0.13):                   # soczewki
                Entity(parent=self.body, model="sphere",
                       position=(dx + off, 0.82, 2.42), scale=(0.17, 0.15, 0.08),
                       color=color.rgb32(215, 240, 255))
            box((dx, 0.92, -2.42), (0.55, 0.13, 0.05),  # tylne światła
                col=color.rgb32(230, 30, 45), parent=self.body)
        # antena, wycieraczki, końcówka wydechu, napis rozmiaru na oponie
        Entity(parent=self.body, model=CYLINDER, position=(0.55, 1.78, -1.15),
               scale=(0.025, 0.5, 0.025), color=color.rgb32(24, 25, 30))
        Entity(parent=self.body, model="sphere", position=(0.55, 1.56, -1.15),
               scale=(0.16, 0.09, 0.3), color=color.rgb32(24, 25, 30))  # płetwa
        self.wipers = []
        for dx in (-0.42, 0.42):
            pivot = Entity(parent=self.body, position=(dx, 1.08, 0.98))
            box((0, 0.3, 0.03), (0.035, 0.62, 0.02), col=color.rgb32(20, 20, 24),
                parent=pivot)
            pivot.rotation_x = -32
            self.wipers.append(pivot)
        Entity(parent=self.body, model=CYLINDER, position=(-0.58, 0.32, -2.52),
               rotation=(90, 0, 0), scale=(0.17, 0.3, 0.17),
               color=color.rgb32(185, 190, 198))        # końcówka wydechu
        # maska i bagażnik na zawiasach (klawisze K / T)
        self.hood_pivot = Entity(parent=self.root, position=(0, 1.02, 1.28))
        hood = box((0, 0.06, 0.58), (1.72, 0.07, 1.2), col=paint,
                   parent=self.hood_pivot, rotation=(8, 0, 0))
        self.paint_entities.append(hood)
        box((0, -0.08, 0.62), (1.15, 0.3, 0.85), col=color.rgb32(46, 50, 58),
            parent=self.hood_pivot)                     # silnik pod maską
        box((0, 0.1, 0.62), (0.8, 0.12, 0.6), col=color.rgb32(200, 60, 40),
            parent=self.hood_pivot)
        self.hood_target = 0.0
        self.trunk_pivot = Entity(parent=self.root, position=(0, 1.08, -1.55))
        trunk = box((0, 0.04, -0.48), (1.7, 0.07, 1.0), col=paint,
                    parent=self.trunk_pivot, rotation=(-7, 0, 0))
        self.paint_entities.append(trunk)
        self.trunk_target = 0.0
        # wiązka świateł (L): półprzezroczyste stożki przed autem
        self.light_beams = Entity(parent=self.root, enabled=False)
        for dx in (-0.62, 0.62):
            beam = Entity(parent=self.light_beams, model=CYLINDER,
                          position=(dx, 0.72, 5.6), rotation=(90, 0, 0),
                          scale=(1.7, 6.4, 1.7),
                          color=color.rgba32(255, 246, 190, 42))
        # wnętrze detale: zagłówki, szwy, pasy, podsufitka, dywaniki
        for dx in (-0.44, 0.44):
            box((dx, 1.48, -0.58), (0.34, 0.24, 0.14), col=color.rgb32(52, 56, 68),
                parent=self.cockpit, rotation=(12, 0, 0))       # zagłówek
            for sx in (-0.2, 0.2):                              # szwy fotela
                box((dx + sx, 0.74, -0.15), (0.025, 0.02, 0.55),
                    col=color.rgb32(190, 195, 205), parent=self.cockpit)
            box((dx + 0.28, 1.05, -0.42), (0.07, 0.72, 0.03),  # pas bezpieczeństwa
                col=color.rgb32(30, 30, 36), parent=self.cockpit,
                rotation=(0, 0, 24))
            box((dx, 0.34, 0.45), (0.55, 0.03, 0.8),           # dywanik
                col=color.rgb32(36, 38, 46), parent=self.cockpit)
        box((0, 1.58, -0.3), (1.6, 0.05, 1.9), col=color.rgb32(205, 208, 214),
            parent=self.cockpit)                                # podsufitka
        box((0, 1.52, 0.55), (0.5, 0.04, 0.3), col=color.rgb32(180, 184, 192),
            parent=self.cockpit)                                # lampka sufitowa
        # przeróbka z katalogu: szyld/tablica na aucie (np. TAXI, KARETKA)
        self.conversion_sign = Entity(parent=self.root, enabled=False)
        box((0, 1.78, -0.3), (1.15, 0.34, 0.5), col=color.rgb32(245, 200, 40),
            parent=self.conversion_sign)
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
        # drzwi kierowcy na zawiasach (wsiadanie/wysiadanie klawiszem F)
        self.door_pivot = Entity(parent=self.root, position=(-0.97, 0, 0.72))
        door_panel = box((0, 0.82, -0.62), (0.07, 0.72, 1.24), col=paint,
                         parent=self.door_pivot)
        self.paint_entities.append(door_panel)
        box((0, 1.28, -0.62), (0.07, 0.34, 1.1), col=color.rgb32(22, 34, 48),
            parent=self.door_pivot)
        self.door_target = 0.0
        self.speed = 0.0
        self.heading = 0.0  # stopnie, 0 = +Z
        self.steer_angle = 0.0

    def open_driver_door(self, open_it=True):
        self.door_target = -68 if open_it else 0.0

    def set_cockpit_view(self, fpp_driver):
        """FPP z fotela kierowcy: widać deskę, zegary i kierownicę,
        a pełna kabina z szybami znika, żeby nie zasłaniała widoku."""
        self.cockpit.enabled = bool(fpp_driver)
        self.cabin.enabled = not fpp_driver
        self.roof.enabled = not fpp_driver

    def set_gauges(self, speed_kmh, second_value, small_pct, gear,
                   warnings_on, engine_on):
        """Wskazówki i kontrolki: prędkość, obroty/moc, paliwo/bateria,
        bieg P R N D, kontrolki. Kąt wskazówki: -120..120 stopni."""
        def angle(frac):
            return 120 - 240 * max(0.0, min(1.0, frac))
        self.needle_speed.rotation_z = angle(abs(speed_kmh) / 200)
        self.needle_second.rotation_z = angle(second_value)
        self.needle_small.rotation_z = angle(small_pct / 100)
        for gname, e in self.gear_lights.items():
            e.color = (color.rgb32(40, 220, 90) if gname == gear and engine_on
                       else color.rgb32(38, 40, 46))
        for name, (e, on_color) in self.warning.items():
            e.color = on_color if name in warnings_on else color.rgb32(38, 40, 46)
        self.start_button.color = (color.rgb32(40, 200, 80) if engine_on
                                   else color.rgb32(200, 40, 40))
        gear_z = {"P": 0.62, "R": 0.5, "N": 0.38, "D": 0.24}
        self.gear_knob.z = gear_z.get(gear, 0.62)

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
        for steer in self.steer_pivots:
            steer.y = 0.55 if self.offroad.enabled else 0.42
            steer.rotation_y = self.steer_angle
        # tylne koła też wyżej przy lifcie
        self.wheels[2].parent.y = self.wheels[3].parent.y = (
            0.55 if self.offroad.enabled else 0.42)

    def set_model(self, car_id, color_id=None, dirty=False, upgrades=()):
        self.model_id = car_id
        default = {"grat": "szary", "volt": "czerwony", "pickup": "niebieski",
                   "gt": "zolty", "custom": "zielony"}
        rgb = CAR_COLORS.get(color_id or default.get(car_id, "czerwony"),
                             CAR_COLORS["czerwony"])["rgb"]
        if dirty:  # brudne auto: lakier przygaszony i błotnisty
            rgb = tuple(int(c * 0.72 + b * 0.28) for c, b in zip(rgb, (96, 72, 46)))
        paint = color.rgb32(*rgb)
        for e in self.paint_entities:
            e.color = paint
        for name, ent in self.variants.items():
            ent.enabled = name == car_id or (car_id == "custom" and name == "volt")
        # grat: rdza i wgniecenia znikają po blacharce; zużyte opony jaśniejsze
        if hasattr(self, "rust"):
            self.rust.enabled = car_id == "grat" and "blacharka" not in upgrades
        worn = car_id == "grat" and "opony" not in upgrades
        for tyre in self.tyre_entities:
            tyre.color = color.rgb32(96, 94, 90) if worn else color.rgb32(24, 24, 27)
        self.pickup_bed.enabled = car_id == "pickup"
        self.gt_spoiler.enabled = car_id == "gt"
        self.body.scale_y = (1.12 if car_id == "pickup" else
                             0.92 if car_id == "gt" else 1.0)
        # zegary zależne od auta: grat obroty+paliwo, elektryk moc+bateria
        electric = car_id in ("volt", "pickup", "gt")
        self.dial_second.texture = asset("dial_power.png" if electric else "dial_rpm.png")
        self.dial_small.texture = asset("dial_battery.png" if electric else "dial_fuel.png")
        # Teslo: duży ekran; grat: mały ekran i zniszczone fotele
        self.screen.scale = (0.56, 0.37) if car_id == "volt" else (0.36, 0.24) \
            if car_id == "grat" else (0.44, 0.29)
        seat_col = color.rgb32(110, 84, 58) if car_id == "grat" else color.rgb32(52, 56, 68)
        for seat in self.seats:
            seat.color = seat_col
        self.sync()

    def show_part(self, part_id):
        self.plow.enabled = part_id == "plug"
        self.neon.enabled = part_id == "neon"
        self.offroad.enabled = part_id == "teren"
        self.sync()


# ------------------------------------------------- stacja benzynowa i ładowarka
fuel_pump = {}     # dystrybutor: pozycja, pistolet, ekran
charger_stand = {}  # ładowarka EV: pozycja, kabel, ekran


def build_fuel_station():
    """Stacja benzynowa dla grata: wiata, dystrybutory z pistoletami,
    sklepik, szyld, cena 6,50 zł/l. Tankowanie pistoletem + karta."""
    fx, fz = FUEL_STATION.x, FUEL_STATION.z
    plane((fx, 0.04, fz + 3), (17, 13), col=color.rgb32(120, 124, 130))
    box((fx, 5.6, fz + 2), (16, 0.5, 10), col=color.rgb32(190, 40, 34))  # wiata
    box((fx, 5.95, fz + 2), (16.6, 0.25, 10.6), col=color.white)
    for dx in (-7, 7):
        for dz in (-2, 6):
            box((fx + dx, 2.7, fz + dz), (0.45, 5.4, 0.45), col=color.rgb32(230, 232, 236),
                collide=True)
    plane((fx, 6.7, fz + 7.1), (13, 1.7), texture=asset("sign_fuel.png"),
          rotation=(0, 180, 0))
    # sklepik stacji z tyłu
    box((fx - 4.5, 2.2, fz - 5.5), (9, 4.4, 5), texture=asset("facade2.png"),
        collide=True)
    plane((fx - 4.5, 1.8, fz - 2.95), (7.5, 2.6), col=color.rgb32(120, 200, 230),
          rotation=(0, 180, 0))
    box((fx + 4.5, 2.6, fz - 5.5), (3.2, 5.2, 0.4), col=color.rgb32(190, 40, 34),
        collide=True)  # totem cenowy
    plane((fx + 4.5, 3.6, fz - 5.25), (2.8, 1.6), col=color.rgb32(20, 24, 30),
          rotation=(0, 180, 0))
    # dystrybutory z pistoletami i wężami
    for i, dx in enumerate((-3.4, 3.4)):
        box((fx + dx, 0.12, fz + 2), (2.6, 0.24, 1.4), col=color.rgb32(90, 94, 100))
        pump = box((fx + dx, 1.05, fz + 2), (0.95, 1.9, 0.65),
                   col=color.rgb32(225, 228, 232), collide=True)
        box((fx + dx, 1.62, fz + 2.36), (0.7, 0.5, 0.06), col=color.rgb32(30, 120, 200))
        screen = box((fx + dx, 1.62, fz + 2.4), (0.55, 0.36, 0.03),
                     col=color.rgb32(140, 230, 255))
        box((fx + dx - 0.55, 1.15, fz + 2), (0.14, 0.5, 0.3),
            col=color.rgb32(30, 30, 34))                       # pistolet
        for k in range(6):                                     # wąż
            box((fx + dx - 0.62, 1.35 - k * 0.16, fz + 2 + 0.12 * math.sin(k)),
                (0.07, 0.18, 0.07), col=color.rgb32(24, 24, 28))
        if i == 0:
            fuel_pump["pos"] = Vec3(fx + dx, 0, fz + 3.4)
            fuel_pump["screen"] = screen
    for dx in (-6.5, 6.5):                                     # pachołki
        Entity(model=CYLINDER, position=(fx + dx, 0.35, fz + 6.5),
               scale=(0.4, 0.7, 0.4), color=color.rgb32(245, 120, 30))


def build_charger():
    """Ładowarka EV: stanowiska z kablem i wtyczką, szyld, cena 1,80 zł/kWh.
    Podłączanie kabla animacją, płatność kartą jak na myjni."""
    cx, cz = CHARGER.x, CHARGER.z
    plane((cx, 0.04, cz + 3), (13, 12), col=color.rgb32(105, 115, 122))
    box((cx, 4.6, cz + 1), (12, 0.45, 8), col=color.rgb32(18, 110, 74))  # wiata
    for dx in (-5.2, 5.2):
        box((cx + dx, 2.2, cz + 4), (0.4, 4.4, 0.4), col=color.rgb32(230, 232, 236),
            collide=True)
    plane((cx, 5.5, cz + 5.1), (11, 1.6), texture=asset("sign_charger.png"),
          rotation=(0, 180, 0))
    box((cx, 2.0, cz - 4.5), (10, 4.0, 4), texture=asset("facade3.png"), collide=True)
    plane((cx, 1.7, cz - 2.45), (8.5, 2.4), col=color.rgb32(110, 210, 200),
          rotation=(0, 180, 0))
    for i, dx in enumerate((-2.8, 2.8)):
        box((cx + dx, 0.1, cz + 3.2), (3.4, 0.2, 5.6), col=color.rgb32(40, 90, 70))
        stand = box((cx + dx, 1.0, cz + 0.6), (0.8, 2.0, 0.55),
                    col=color.rgb32(235, 238, 240), collide=True)
        box((cx + dx, 1.55, cz + 0.92), (0.58, 0.62, 0.05), col=color.rgb32(18, 110, 74))
        screen = box((cx + dx, 1.6, cz + 0.96), (0.44, 0.44, 0.03),
                     col=color.rgb32(150, 255, 205))
        box((cx + dx + 0.52, 1.25, cz + 0.6), (0.16, 0.42, 0.24),
            col=color.rgb32(24, 26, 30))                       # wtyczka
        for k in range(7):                                     # kabel
            box((cx + dx + 0.58, 1.45 - k * 0.17, cz + 0.6 + 0.14 * math.sin(k * 1.3)),
                (0.08, 0.19, 0.08), col=color.rgb32(20, 60, 44))
        if i == 0:
            charger_stand["pos"] = Vec3(cx + dx, 0, cz + 2.0)
            charger_stand["screen"] = screen
    plane((cx, 0.06, cz + 7.5), (10, 2.2), col=color.rgb32(60, 220, 140), alpha=0.25)


def near_fuel_station():
    return dist2d(car.position, FUEL_STATION) < 13


def near_charger():
    return dist2d(car.position, CHARGER) < 13


def near_fuel_pump():
    return on_foot and fuel_pump and dist2d(player["root"].position,
                                            fuel_pump["pos"]) < 4.2


def near_charger_stand():
    return on_foot and charger_stand and dist2d(player["root"].position,
                                                charger_stand["pos"]) < 4.2


# menu tankowania / ładowania (karta albo gotówka, jak automat myjni)
energy_buttons = []
energy_open = None   # "fuel" albo "charge"


def close_energy():
    global energy_open
    energy_open = None
    for b in energy_buttons:
        b.enabled = False
    energy_buttons.clear()
    refresh_task_buttons()


def open_energy(kind):
    global energy_open
    close_shop(); close_install(); close_neighbour(); close_wash(); close_bank()
    energy_open = kind
    if on_foot:
        face_player_towards(fuel_pump["pos"] if kind == "fuel"
                            else charger_stand["pos"])
    refresh_task_buttons()
    rebuild_energy()


def rebuild_energy():
    for b in energy_buttons:
        b.enabled = False
    energy_buttons.clear()
    if not energy_open:
        return
    if energy_open == "fuel":
        title = (f"STACJA BENZYNOWA — benzyna 6,50 zł/l\n"
                 f"W baku: {state.fuel_liters:.0f} l   kasa: {state.money} zł")
        options = [("Tankuj 10 l pistoletem — 65 zł (karta)", 10, "karta"),
                   ("Tankuj 10 l pistoletem — 65 zł (gotówka)", 10, "gotowka"),
                   ("Tankuj do pełna pistoletem (karta)", 99, "karta"),
                   ("Tankuj do pełna pistoletem (gotówka)", 99, "gotowka")]
        col = color.rgb32(180, 50, 40)
    else:
        title = (f"ŁADOWARKA EV — 1,80 zł/kWh\n"
                 f"Bateria: {state.battery_pct:.0f}%  zasięg {state.range_km()} km"
                 f"   kasa: {state.money} zł")
        options = [("Ładuj +20 kWh kablem — 36 zł (karta)", 20, "karta"),
                   ("Ładuj +20 kWh kablem — 36 zł (gotówka)", 20, "gotowka"),
                   ("Ładuj do pełna kablem (karta)", 999, "karta"),
                   ("Ładuj do pełna kablem (gotówka)", 999, "gotowka")]
        col = color.rgb32(18, 110, 74)
    energy_buttons.append(Button(text=title, scale=(0.58, 0.085), position=(0, 0.34),
                                 color=col, text_color=color.white))
    y = 0.24
    for label, amount, payment in options:
        energy_buttons.append(Button(
            text=label, scale=(0.58, 0.055), position=(0, y),
            color=color.rgb32(34, 44, 60), text_color=color.white,
            on_click=lambda a=amount, p=payment: pay_energy(a, p)))
        y -= 0.065
    energy_buttons.append(Button(text="Zamknij (E)", scale=(0.58, 0.05),
                                 position=(0, y - 0.01),
                                 color=color.rgb32(60, 60, 72),
                                 text_color=color.white, on_click=close_energy))


def pay_energy(amount, payment):
    """Animacja: pistolet do baku / kabel do auta + płatność kartą."""
    kind = energy_open
    close_energy()
    if kind == "fuel":
        label = "Wkładasz pistolet do baku i tankujesz..."
        tool = "pistolet"
    else:
        label = "Podłączasz kabel ładowarki do auta..."
        tool = "kabel"

    def done():
        if kind == "fuel":
            ok, msg = state.refuel(amount, payment)
            fuel_pump["screen"].color = color.rgb32(90, 230, 140)
        else:
            ok, msg = state.charge_battery(amount, payment)
            charger_stand["screen"].color = color.rgb32(90, 230, 140)
        play_sound("beep.wav")
        show_message(msg, 6)
        if ok:
            persist()
        refresh_hud()

    start_action("energia", tool, label, 2.4, done)


# ------------------------------------------------- silnik, biegi, kontrolki
engine_on = False
gear = "P"                 # automat: P R N D (klawisze 1-4 albo rolka myszy)
gauge_test_until = 0.0     # animacja testu zegarów po starcie
starter_until = 0.0        # kręcenie rozrusznikiem grata
lights_on = False
seatbelt_on = False
indicator = None           # "left" / "right" / None
wipers_on = False
stall_timer = 0.0
smoke_entities = []


def start_engine():
    """Przycisk START (klawisz I): test kontrolek i zegarów, grat czasem
    nie odpala za pierwszym razem (rozrusznik kręci)."""
    global engine_on, gauge_test_until, starter_until
    if on_foot:
        show_message("Najpierw wsiądź do auta (F), potem START (I).", 4)
        return
    if engine_on:
        engine_on = False
        car.speed = 0
        show_message("Silnik wyłączony. Bieg P i hamulec ręczny (Spacja).", 4)
        refresh_hud()
        return
    ok, msg = state.try_start_engine()
    gauge_test_until = frame_count * 0.016 + 1.4
    if not state.is_electric:
        starter_until = frame_count * 0.016 + 1.1
    show_message(("Test zegarów i kontrolek... " if ok else "") + msg, 6)
    if ok:
        engine_on = True
        play_sound("beep.wav")
    refresh_hud()


def set_gear(target):
    global gear
    if on_foot:
        return
    ok, new_gear, msg = shift_gear(gear, target, car.speed * 3.6)
    gear = new_gear
    show_message(msg + "  Biegi: 1=P 2=R 3=N 4=D albo rolka myszy.", 3.5)
    refresh_hud()


def scroll_gear(direction):
    order = ["P", "R", "N", "D"]
    i = order.index(gear)
    set_gear(order[max(0, min(3, i + direction))])


def update_gauges(dt):
    """Wskazówki, kontrolki i dym z wydechu grata."""
    kmh = abs(car.speed) * 3.6
    now = frame_count * 0.016
    testing = now < gauge_test_until
    cranking = now < starter_until
    if testing:      # test: wskazówki lecą do końca i wracają
        frac = 1 - abs(0.5 - (gauge_test_until - now) / 1.4) * 2
        car.set_gauges(200 * frac, frac, 100 * frac, gear,
                       {"left", "right", "lights", "handbrake", "doors",
                        "seatbelt", "check", "temp"}, True)
        return
    if state.is_electric:
        # moc: przyspieszanie +, hamowanie rekuperacja -
        power = 0.5
        if engine_on and abs(car.speed) > 0.5:
            power = 0.5 + (0.42 if held_keys["w"] else
                           -0.3 if held_keys["s"] or held_keys["space"] else 0.08)
        second = power
    else:
        rpm = 0.0
        if cranking:
            rpm = 0.18 + 0.1 * math.sin(now * 30)   # rozrusznik kręci
        elif engine_on:
            rpm = 0.16 + min(0.75, kmh / 130) + (0.12 if held_keys["w"] else 0)
        second = rpm
    warnings = set()
    blink = int(now * 2.2) % 2 == 0
    if indicator == "left" and blink:
        warnings.add("left")
    if indicator == "right" and blink:
        warnings.add("right")
    if lights_on:
        warnings.add("lights")
    if held_keys["space"] or gear == "P":
        warnings.add("handbrake")
    if car.door_target != 0:
        warnings.add("doors")
    if engine_on and not seatbelt_on:
        warnings.add("seatbelt")
    if engine_on and state.current_car == "grat" \
            and "naprawa_silnika" not in state.upgrades:
        warnings.add("check")
    if state.energy_pct() < LOW_ENERGY_PCT:
        warnings.add("temp")
    car.set_gauges(kmh, second, state.energy_pct(), gear, warnings, engine_on)
    for lamp in car.headlights:
        lamp.color = (color.rgb32(255, 255, 220) if lights_on
                      else color.rgb32(255, 246, 200))
    for i, lamp in enumerate(car.indicators):
        side = "left" if i % 2 == 0 else "right"
        lamp.color = (color.rgb32(255, 170, 30)
                      if indicator == side and blink
                      else color.rgb32(120, 70, 10))
    # dym z wydechu grata (mniej po naprawie silnika)
    if engine_on and not state.is_electric and frame_count % 6 == 0:
        back = car.position - car.forward() * 2.6 + Vec3(0.55, 0.32, 0)
        puff = Entity(model="sphere", position=back, scale=0.22,
                      color=color.rgba32(120, 120, 125, 150))
        smoke_entities.append([puff, 0.0])
    for item in list(smoke_entities):
        item[1] += dt
        item[0].y += dt * 0.9
        item[0].scale = 0.22 + item[1] * 0.55
        if item[1] > 1.1:
            item[0].enabled = False
            smoke_entities.remove(item)


# ------------------------------------------------- budowa auta od zera (wizual)
build_car_root = None
build_stage_entities = {}


def build_build_car_visual():
    """Auto w budowie w garażu: najpierw karoseria na kozłach, potem koła,
    silnik itd. Etapy pokazują się po montażu."""
    global build_car_root
    gx, gz = GARAGE.x + 6.5, GARAGE.z - 3.5
    build_car_root = Entity(position=(gx, 0, gz), rotation_y=90)
    plane((gx, 0.05, gz), (7, 5), col=color.rgb32(70, 90, 120), alpha=0.35)
    stages = {}
    body = Entity(parent=build_car_root, enabled=False)
    box((0, 0.85, 0), (1.9, 0.62, 4.6), col=color.rgb32(70, 170, 90), parent=body)
    box((0, 1.35, -0.25), (1.7, 0.55, 2.3), col=color.rgb32(60, 150, 80), parent=body)
    for dx in (-0.8, 0.8):   # kozły pod karoserią
        for dz in (-1.6, 1.6):
            box((dx, 0.28, dz), (0.22, 0.56, 0.22), col=color.rgb32(200, 90, 30),
                parent=body)
    stages["karoseria"] = body
    susp = Entity(parent=build_car_root, enabled=False)
    for dx in (-0.85, 0.85):
        box((dx, 0.45, 1.55), (0.18, 0.5, 0.18), col=color.rgb32(240, 200, 40), parent=susp)
        box((dx, 0.45, -1.55), (0.18, 0.5, 0.18), col=color.rgb32(240, 200, 40), parent=susp)
    stages["zawieszenie"] = susp
    wheels = Entity(parent=build_car_root, enabled=False)
    for dx, dz in ((-0.92, 1.55), (0.92, 1.55), (-0.92, -1.55), (0.92, -1.55)):
        Entity(parent=wheels, model=CYLINDER, position=(dx, 0.42, dz),
               rotation=(0, 0, 90), scale=(0.84, 0.34, 0.84),
               color=color.rgb32(24, 24, 27))
        Entity(parent=wheels, model=CYLINDER, position=(dx, 0.42, dz),
               rotation=(0, 0, 90), scale=(0.52, 0.37, 0.52),
               color=color.rgb32(195, 200, 208))
        for k in range(5):   # śruby
            a = 2 * math.pi * k / 5
            Entity(parent=wheels, model=CYLINDER,
                   position=(dx + (0.2 if dx > 0 else -0.2),
                             0.42 + 0.08 * math.cos(a), dz + 0.08 * math.sin(a)),
                   rotation=(0, 0, 90), scale=(0.05, 0.05, 0.05),
                   color=color.rgb32(90, 95, 105))
    stages["kola"] = wheels
    brakes = Entity(parent=build_car_root, enabled=False)
    for dx, dz in ((-0.92, 1.55), (0.92, 1.55), (-0.92, -1.55), (0.92, -1.55)):
        box((dx, 0.6, dz - 0.18), (0.16, 0.22, 0.18), col=color.rgb32(220, 40, 40),
            parent=brakes)
    stages["hamulce"] = brakes
    engine = Entity(parent=build_car_root, enabled=False)
    box((0, 0.95, 1.75), (1.25, 0.55, 1.05), col=color.rgb32(52, 56, 64), parent=engine)
    box((0, 1.3, 1.75), (0.9, 0.18, 0.8), col=color.rgb32(200, 60, 40), parent=engine)
    stages["silnik"] = engine
    gearbox = Entity(parent=build_car_root, enabled=False)
    box((0, 0.55, 0.9), (0.6, 0.45, 0.9), col=color.rgb32(150, 155, 162), parent=gearbox)
    stages["skrzynia"] = gearbox
    cooling = Entity(parent=build_car_root, enabled=False)
    box((0, 0.85, 2.32), (1.5, 0.65, 0.12), col=color.rgb32(40, 90, 160), parent=cooling)
    stages["chlodnica"] = cooling
    exhaust = Entity(parent=build_car_root, enabled=False)
    box((0.5, 0.3, -1.2), (0.16, 0.16, 2.4), col=color.rgb32(160, 165, 172), parent=exhaust)
    stages["wydech"] = exhaust
    battery = Entity(parent=build_car_root, enabled=False)
    box((-0.6, 0.95, 2.0), (0.42, 0.3, 0.32), col=color.rgb32(26, 26, 30), parent=battery)
    stages["akumulator"] = battery
    interior = Entity(parent=build_car_root, enabled=False)
    for dx in (-0.44, 0.44):
        box((dx, 0.85, -0.2), (0.62, 0.5, 0.62), col=color.rgb32(52, 56, 68),
            parent=interior)
    box((0, 1.15, 0.95), (1.7, 0.35, 0.35), col=color.rgb32(32, 34, 42), parent=interior)
    stages["wnetrze"] = interior
    lights = Entity(parent=build_car_root, enabled=False)
    for dx in (-0.62, 0.62):
        box((dx, 0.9, 2.34), (0.52, 0.18, 0.08), col=color.rgb32(255, 246, 200),
            parent=lights)
    box((0, 0.95, -2.34), (1.7, 0.14, 0.08), col=color.rgb32(255, 40, 50), parent=lights)
    stages["swiatla"] = lights
    glass = Entity(parent=build_car_root, enabled=False)
    box((0, 1.38, -0.25), (1.74, 0.58, 2.34), col=color.rgb32(90, 160, 200), parent=glass)
    stages["szyby"] = glass
    build_stage_entities.update(stages)
    refresh_build_visual()


def refresh_build_visual():
    for stage, ent in build_stage_entities.items():
        ent.enabled = stage in state.build_done


def near_build_car():
    return (on_foot and build_car_root is not None
            and dist2d(player["root"].position, build_car_root.position) < 5.5)


def assemble_next_stage():
    """Montaż kolejnego etapu budowy narzędziami (animacja + logika)."""
    stage = state.next_build_stage()
    if stage is None:
        show_message("Auto od zera jest zbudowane! Wsiądź klawiszem C w garażu.", 5)
        return
    part_id = next((pid for pid in state.build_parts
                    if BUILD_PARTS[pid]["stage"] == stage), None)
    tool = BUILD_PARTS[part_id]["tools"][0] if part_id else "klucze"
    face_player_towards(build_car_root.position)

    def done():
        ok, msg = state.assemble_build_stage()
        show_message(msg, 7)
        refresh_build_visual()
        if ok:
            burst_sparks(build_car_root.position + Vec3(0, 1.2, 0))
            persist()
        refresh_hud()

    start_action("montaz", tool,
                 f"Montujesz etap: {BUILD_STAGE_NAMES[stage]}...", 2.2, done)


def mount_conversion(conversion_id):
    """Montaż przeróbki etapami narzędziami (3 kroki), potem praca/sprzedaż."""
    conv = CONVERSIONS[conversion_id]
    steps = [("Przygotowujesz auto i części przeróbki...", "lewarek"),
             (f"Montujesz: {conv['type']}...", conv["tools"][0]),
             ("Dokręcasz śruby i sprawdzasz przeróbkę...", "klucze")]
    place_player_beside_car()
    face_player_towards(car.position)

    def run_step(i):
        if i >= len(steps):
            ok, msg = state.buy_conversion(conversion_id)
            show_message(msg, 8)
            if ok:
                persist()
            refresh_hud()
            return
        label, tool = steps[i]
        start_action("montaz", tool, label, 1.6, lambda: run_step(i + 1))

    run_step(0)


# ------------------------------------------------- mega sklep: wnętrze z półkami
shop_shelves = []      # {pos, action, dept, name, price}
shop_cashier = {}      # kasjer: pozycja, osoba, chmurka
carried_item = None    # część niesiona z półki (jeszcze niezapłacona)
carry_crate = None
chase_active = False   # policja ściga po kradzieży
chase_escape_timer = 0.0
alarm_light = None


def _shelf_item_visual(parent, action, x, y, z):
    """Widoczna część na półce: silnik, koło, fotel, karoseria, narzędzie..."""
    kind, _, ident = action.partition(":")
    if "silnik" in ident or ident == "silnik":
        box((x, y, z), (0.72, 0.42, 0.55), col=color.rgb32(52, 56, 64), parent=parent)
        box((x, y + 0.28, z), (0.55, 0.14, 0.42), col=color.rgb32(200, 60, 40), parent=parent)
    elif "kola" in ident or ident == "opony":
        Entity(parent=parent, model=CYLINDER, position=(x, y + 0.1, z),
               rotation=(90, 0, 0), scale=(0.62, 0.24, 0.62),
               color=color.rgb32(24, 24, 27))
        Entity(parent=parent, model=CYLINDER, position=(x, y + 0.1, z + 0.13),
               rotation=(90, 0, 0), scale=(0.36, 0.04, 0.36),
               color=color.rgb32(195, 200, 208))
    elif "wnetrze" in ident:
        box((x, y, z), (0.55, 0.18, 0.55), col=color.rgb32(52, 56, 68), parent=parent)
        box((x, y + 0.32, z - 0.22), (0.55, 0.6, 0.14), col=color.rgb32(52, 56, 68),
            parent=parent)
    elif "karoseria" in ident:
        box((x, y + 0.05, z), (0.95, 0.34, 0.6), col=color.rgb32(70, 150, 90), parent=parent)
        box((x, y + 0.36, z), (0.7, 0.3, 0.5), col=color.rgb32(60, 130, 80), parent=parent)
    elif "hamulce" in ident or "zawieszenie" in ident:
        Entity(parent=parent, model=CYLINDER, position=(x, y + 0.08, z),
               rotation=(90, 0, 0), scale=(0.5, 0.08, 0.5),
               color=color.rgb32(160, 165, 172))
        box((x + 0.2, y + 0.22, z + 0.06), (0.16, 0.2, 0.12),
            col=color.rgb32(220, 40, 40), parent=parent)
    elif kind == "tool":
        box((x, y, z), (0.6, 0.3, 0.4), col=color.rgb32(220, 140, 30), parent=parent)
        box((x, y + 0.2, z), (0.4, 0.1, 0.08), col=color.rgb32(40, 40, 44), parent=parent)
    elif "blacharka" in ident:
        for dx, c in ((-0.22, (200, 40, 40)), (0, (40, 90, 200)), (0.22, (240, 200, 40))):
            Entity(parent=parent, model=CYLINDER, position=(x + dx, y + 0.05, z),
                   scale=(0.2, 0.42, 0.2), color=color.rgb32(*c))
    else:
        box((x, y, z), (0.58, 0.4, 0.45), col=color.rgb32(90, 130, 180), parent=parent)


def build_shop_interior():
    """Mega sklep w środku: hala, półki, działy z szyldami, części na
    półkach, kasa z kasjerem. Gracz chodzi pieszo FPP, bierze część (E),
    niesie do kasy i płaci kartą/gotówką — albo kradnie (alarm!)."""
    global carry_crate, alarm_light
    sx, sz = SHOP.x, -20
    # podłoga i sufit hali
    plane((sx, 0.06, sz), (19.6, 11.6), col=color.rgb32(205, 210, 216))
    box((sx, 6.4, sz), (19.6, 0.18, 11.6), col=color.rgb32(238, 240, 244))
    for dx in (-6, 0, 6):
        for dz in (-3, 2):
            box((sx + dx, 6.28, sz + dz), (3.2, 0.08, 1.1),
                col=color.rgb32(255, 246, 205))
    PointLight(position=(sx, 5.4, sz), color=color.rgb32(255, 244, 220))
    # półki z działami: 2 rzędy × 4 działy
    dept_items = {d: [a for dept, a in SHOP_SHELF_ITEMS if dept == d]
                  for d in SHOP_DEPARTMENTS}
    for i, dept in enumerate(SHOP_DEPARTMENTS):
        row, col_i = divmod(i, 4)
        cx = sx - 7.2 + col_i * 4.8
        cz = sz + 1.8 - row * 4.6
        # regał: boki, plecy, 3 półki
        for dx in (-2.1, 2.1):
            box((cx + dx, 1.7, cz), (0.16, 3.4, 1.1), col=color.rgb32(70, 76, 88),
                collide=True)
        box((cx, 1.7, cz - 0.52), (4.4, 3.4, 0.1), col=color.rgb32(175, 185, 198))
        for level_y in (0.45, 1.55, 2.65):
            box((cx, level_y, cz), (4.4, 0.12, 1.1), col=color.rgb32(150, 158, 170))
        box((cx, 3.55, cz), (4.4, 0.14, 1.1), col=color.rgb32(24, 62, 110))
        plane((cx, 3.98, cz + 0.2), (4.2, 0.85), texture=asset(f"sign_dept_{i}.png"),
              rotation=(0, 180, 0))   # szyld działu
        colliders.append((cx, cz, 2.2, 0.62))
        items = dept_items.get(dept, [])
        # półki pełne części (wizualnie), kupowalne akcje poniżej
        for j in range(9):
            action = items[j % len(items)] if items else "tool:mlotek"
            level_y = (0.72, 1.82, 2.92)[j // 3]
            ix = cx - 1.35 + (j % 3) * 1.35
            _shelf_item_visual(scene, action, ix, level_y, cz + 0.18)
        for j, action in enumerate(items):
            name, price = shelf_item_info(action)
            shop_shelves.append({"pos": Vec3(cx, 0, cz + 1.35), "action": action,
                                 "dept": dept, "name": name, "price": price})
    # kasa przy wejściu: lada, kasjer z chmurką, szyld KASA, alarm
    kx, kz = sx + 6.8, sz + 4.4
    box((kx, 0.55, kz), (3.6, 1.1, 1.0), col=color.rgb32(24, 92, 60), collide=True)
    box((kx, 1.16, kz), (3.8, 0.12, 1.2), col=color.rgb32(230, 232, 236))
    box((kx - 1.1, 1.5, kz), (0.65, 0.55, 0.08), col=color.rgb32(24, 30, 40))
    box((kx - 1.1, 1.5, kz + 0.06), (0.52, 0.42, 0.03), col=color.rgb32(140, 230, 255))
    box((kx + 0.9, 1.32, kz + 0.3), (0.4, 0.22, 0.3), col=color.rgb32(30, 30, 34))
    plane((kx, 3.1, kz + 0.4), (3.2, 1.0), texture=asset("sign_kasa.png"),
          rotation=(0, 180, 0))
    alarm_light = box((kx, 4.3, kz), (0.5, 0.35, 0.5), col=color.rgb32(120, 30, 30))
    cashier = make_person(color.rgb32(24, 110, 70), color.rgb32(40, 44, 54),
                          color.rgb32(90, 55, 30))
    cashier["root"].position = Vec3(kx, 0, kz - 1.15)
    cashier["root"].rotation_y = 0
    bubble = make_bubble()
    bubble["root"].position = Vec3(kx, 3.15, kz - 1.15)
    set_bubble(bubble, "Dzień dobry! Zapraszam do kasy.")
    shop_cashier.update({"pos": Vec3(kx, 0, kz + 1.5), "person": cashier,
                         "bubble": bubble})
    # skrzynia niesiona przed sobą po wzięciu części z półki
    carry_crate = box((0, -5, 0), (0.85, 0.62, 0.85), col=color.rgb32(190, 140, 80))
    box((0, 0.36, 0), (0.92, 0.1, 0.92), col=color.rgb32(150, 105, 55),
        parent=carry_crate)
    carry_crate.enabled = False


def inside_shop(pos=None):
    pos = pos or player["root"].position
    return abs(pos.x - SHOP.x) < 9.8 and -26 < pos.z < -13.8


def near_shelf_item():
    if not on_foot or carried_item:
        return None
    best, best_d = None, 3.2
    for item in shop_shelves:
        d = dist2d(player["root"].position, item["pos"])
        if d < best_d:
            best, best_d = item, d
    return best


def near_checkout():
    return (on_foot and shop_cashier
            and dist2d(player["root"].position, shop_cashier["pos"]) < 3.4)


def take_from_shelf(item):
    """Bierzesz część z półki i niesiesz ją przed sobą do kasy.
    UWAGA: wyjście bez płacenia = kradzież, alarm i policja!"""
    global carried_item
    carried_item = item["action"]
    carry_crate.enabled = True
    show_message(f"Niesiesz: {item['name']} ({item['price']} zł, dział "
                 f"{item['dept']}). Idź do KASY i zapłać (E). UWAGA: wyjście "
                 "ze sklepu bez płacenia to KRADZIEŻ — alarm, policja "
                 "i komornik!", 8)
    set_bubble(shop_cashier["bubble"], "Zapraszam do kasy!")


checkout_buttons = []
checkout_open = False


def close_checkout():
    global checkout_open
    checkout_open = False
    for b in checkout_buttons:
        b.enabled = False
    checkout_buttons.clear()
    refresh_task_buttons()


def open_checkout():
    global checkout_open
    if not carried_item:
        show_message("Kasjer: najpierw weź część z półki (E przy regale), "
                     "potem przyjdź do kasy.", 5)
        set_bubble(shop_cashier["bubble"], "Najpierw weź część z półki!")
        return
    close_shop(); close_install(); close_neighbour(); close_wash(); close_bank()
    close_energy()
    checkout_open = True
    face_player_towards(shop_cashier["pos"])
    refresh_task_buttons()
    rebuild_checkout()


def rebuild_checkout():
    for b in checkout_buttons:
        b.enabled = False
    checkout_buttons.clear()
    if not checkout_open or not carried_item:
        return
    name, price = shelf_item_info(carried_item)
    checkout_buttons.append(Button(
        text=f"KASA — {name}: {price} zł   twoja kasa: {state.money} zł\nJak płacisz?",
        scale=(0.58, 0.085), position=(0, 0.32),
        color=color.rgb32(16, 92, 52), text_color=color.white))
    for label, payment, y in (("Zapłać KARTĄ zbliżeniową", "karta", 0.225),
                              ("Zapłać GOTÓWKĄ", "gotowka", 0.155),
                              ("Odłóż część na półkę", "odloz", 0.085)):
        checkout_buttons.append(Button(
            text=label, scale=(0.58, 0.055), position=(0, y),
            color=color.rgb32(34, 44, 60), text_color=color.white,
            on_click=lambda p=payment: pay_checkout(p)))


def pay_checkout(payment):
    global carried_item
    if payment == "odloz":
        carried_item = None
        carry_crate.enabled = False
        close_checkout()
        show_message("Odłożyłeś część z powrotem na półkę.", 4)
        return
    action = carried_item
    close_checkout()

    def done():
        global carried_item
        ok, msg = state.pay_at_checkout(action, payment)
        show_message(msg, 7)
        set_bubble(shop_cashier["bubble"],
                   "Dziękujemy za zakupy!" if ok else msg)
        if ok:
            carried_item = None
            carry_crate.enabled = False
            play_sound("beep.wav")
            persist()
        refresh_hud()

    start_action("platnosc", "karta" if payment == "karta" else None,
                 "Płacisz przy kasie...", 1.8, done)


def trigger_steal():
    """Wyszedłeś ze sklepu z częścią bez płacenia: alarm + pościg policji."""
    global carried_item, chase_active, chase_escape_timer
    action = carried_item
    carried_item = None
    carry_crate.enabled = False
    ok, msg = state.steal_item(action)
    show_message(msg, 10)
    set_bubble(shop_cashier["bubble"], "ALARM! Złodziej! Wzywam policję!")
    if ok:
        chase_active = True
        chase_escape_timer = 0.0
        globals()["police_alert"] = 30
        play_sound("beep.wav")
        persist()
    refresh_hud()

build_city()
workbench = build_garage()
build_shop()
build_shop_interior()
build_car_wash()
build_hazards()
build_neighbours()
build_bank()
build_fuel_station()
build_charger()
car = Car(Vec3(GARAGE.x, 0, GARAGE.z + 1))
car.show_part(state.installed_part)
car.set_model(state.current_car, state.car_color, state.car_dirty, state.upgrades)
build_build_car_visual()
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

# postać gracza — wysiada z auta klawiszem F przy myjni i sąsiadach,
# chodzi pieszo WASD, puka do drzwi i pracuje narzędziami przy aucie
player = make_person(color.rgb32(245, 180, 20), color.rgb32(40, 70, 140),
                     color.rgb32(30, 30, 34))
player["root"].enabled = False
on_foot = False
player_heading = 0.0
# narzędzie w prawej ręce gracza (widoczne podczas animacji czynności)
tool_holder = Entity(parent=player["arm_r"], position=(0, -0.72, 0.12))
tool_models = {}


def _tool_model(name, build):
    root = Entity(parent=tool_holder, enabled=False)
    build(root)
    tool_models[name] = root
    return root


def _build_tools():
    steel, dark, wood = (color.rgb32(190, 195, 205), color.rgb32(50, 52, 58),
                         color.rgb32(150, 104, 62))
    _tool_model("mlotek", lambda r: (box((0, 0.28, 0), (0.09, 0.62, 0.09), col=wood, parent=r),
                                     box((0, 0.62, 0), (0.42, 0.18, 0.18), col=steel, parent=r)))
    _tool_model("srubokret", lambda r: (box((0, 0.14, 0), (0.13, 0.3, 0.13), col=color.red, parent=r),
                                        box((0, 0.48, 0), (0.05, 0.42, 0.05), col=steel, parent=r)))
    _tool_model("klucze", lambda r: (box((0, 0.3, 0), (0.09, 0.62, 0.05), col=steel, parent=r),
                                     Entity(parent=r, model="sphere", position=(0, 0.66, 0),
                                            scale=0.24, color=steel)))
    _tool_model("klucz_do_kol", lambda r: (box((0, 0.3, 0), (0.08, 0.66, 0.08), col=dark, parent=r),
                                           box((0, 0.3, 0), (0.66, 0.08, 0.08), col=dark, parent=r)))
    _tool_model("wiertarka", lambda r: (box((0, 0.3, 0.12), (0.2, 0.24, 0.55),
                                            col=color.rgb32(20, 130, 90), parent=r),
                                        box((0, 0.3, 0.52), (0.05, 0.05, 0.3), col=steel, parent=r),
                                        box((0, 0.05, 0), (0.16, 0.3, 0.2), col=dark, parent=r)))
    _tool_model("szczypce", lambda r: (box((-0.07, 0.3, 0), (0.07, 0.55, 0.05), col=steel,
                                           parent=r, rotation=(0, 0, 10)),
                                       box((0.07, 0.3, 0), (0.07, 0.55, 0.05), col=steel,
                                           parent=r, rotation=(0, 0, -10))))
    _tool_model("poziomica", lambda r: (box((0, 0.25, 0), (0.85, 0.13, 0.06),
                                            col=color.rgb32(245, 200, 30), parent=r),
                                        box((0, 0.25, 0.04), (0.2, 0.07, 0.02),
                                            col=color.rgb32(90, 220, 120), parent=r)))
    _tool_model("tasma", lambda r: (box((0, 0.12, 0), (0.26, 0.26, 0.14),
                                        col=color.rgb32(245, 200, 30), parent=r),
                                    box((0.45, 0.2, 0), (0.7, 0.04, 0.09),
                                        col=color.rgb32(250, 240, 180), parent=r)))
    _tool_model("kable", lambda r: (box((0, 0.25, 0.1), (0.07, 0.5, 0.07), col=color.red, parent=r),
                                    box((0.14, 0.25, 0.1), (0.07, 0.5, 0.07), col=color.black, parent=r)))
    _tool_model("tester", lambda r: (box((0, 0.22, 0), (0.24, 0.42, 0.1),
                                         col=color.rgb32(245, 140, 20), parent=r),
                                     box((0, 0.32, 0.06), (0.16, 0.14, 0.02),
                                         col=color.rgb32(120, 255, 160), parent=r)))
    for name, blade in (("lopata_snieg", color.rgb32(40, 110, 220)),
                        ("szpadel", steel)):
        _tool_model(name, lambda r, blade=blade: (
            box((0, 0.45, 0), (0.08, 0.95, 0.08), col=wood, parent=r),
            box((0, 1.05, 0.03), (0.46, 0.42, 0.05), col=blade, parent=r)))
    _tool_model("gabka", lambda r: box((0, 0.14, 0.08), (0.34, 0.2, 0.26),
                                       col=color.rgb32(250, 220, 80), parent=r))
    _tool_model("karta", lambda r: box((0, 0.16, 0.05), (0.34, 0.22, 0.03),
                                       col=color.rgb32(30, 90, 200), parent=r))
    _tool_model("lewarek", lambda r: (box((0, 0.35, 0), (0.08, 0.75, 0.08), col=steel,
                                          parent=r, rotation=(18, 0, 0)),))


_build_tools()


def show_tool(name):
    for key, model in tool_models.items():
        model.enabled = key == name


# piana na aucie podczas mycia + iskry/opiłki przy pracy narzędziami
foam = Entity(parent=car.root, enabled=False)
for _ in range(26):
    Entity(parent=foam, model="sphere",
           position=(random.uniform(-0.85, 0.85), random.uniform(0.75, 1.65),
                     random.uniform(-2.2, 2.2)),
           scale=random.uniform(0.28, 0.55), color=color.white)
sparks = []
for _ in range(14):
    s = box((0, -5, 0), (0.07, 0.07, 0.07), col=color.rgb32(255, 200, 60))
    s.enabled = False
    sparks.append({"e": s, "vel": Vec3(0, 0, 0), "life": 0.0})


def burst_sparks(pos, col=color.rgb32(255, 200, 60)):
    for s in sparks:
        s["e"].enabled = True
        s["e"].position = Vec3(pos.x, pos.y, pos.z)
        s["e"].color = col
        s["vel"] = Vec3(random.uniform(-2.2, 2.2), random.uniform(1.5, 3.6),
                        random.uniform(-2.2, 2.2))
        s["life"] = random.uniform(0.35, 0.6)


def play_sound(name):
    try:
        if (BASE / "assets" / name).exists():
            Audio(f"assets/{name}", autoplay=True, volume=0.8)
    except Exception:
        pass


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
    "I: START silnika • 1-4/rolka: biegi P R N D • WASD: jazda/chodzenie • "
    "V/F5: widok • F: wysiądź/wsiądź • E: sklep/montaż/bank/stacja/ładowarka • "
    "J: praca/kontrakt • Q/Z,X: kierunkowskazy • L: światła • B: pasy • "
    "K: maska • T: bagażnik • G: klakson • Y: wycieraczki • "
    "H: pomoc • C: auto • R: garaż • Esc: myszka/wyjście",
    (-0.86, -0.47), 0.72, color.rgb32(230, 238, 248))
hud_view = ui_text("", (0.58, -0.30), 0.95, color.rgb32(160, 230, 255))
crosshair = Entity(parent=camera.ui, model="quad", scale=(0.008, 0.008),
                   color=color.white, rotation_z=45, enabled=False)
hud_message = ui_text("", (-0.86, -0.34), 1.0, color.rgb32(255, 236, 160), wrap=70)
hud_arrow = Text(text="", parent=camera.ui, position=(0, 0.34), scale=2.6,
                 color=color.yellow, origin=(0, 0))
hud_prompt = ui_text("", (-0.86, -0.27), 1.1, color.green)
hud_speed = ui_text("", (0.47, -0.38), 1.15, color.white)
# pasek postępu czynności (montaż, praca, kopanie, mycie, płatność kartą)
progress_bg = Entity(parent=camera.ui, model="quad", position=(0, -0.20),
                     scale=(0.46, 0.045), color=color.rgba32(20, 24, 34, 220),
                     enabled=False)
progress_fill = Entity(parent=camera.ui, model="quad", position=(-0.225, -0.20),
                       scale=(0.01, 0.032), color=color.rgb32(80, 220, 110),
                       enabled=False)
progress_label = Text(text="", parent=camera.ui, position=(0, -0.145), scale=1.05,
                      color=color.white, origin=(0, 0), background=True)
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
dot_bank = map_dot(color.rgb32(60, 220, 140), 0.018)
dot_fuel = map_dot(color.rgb32(255, 90, 60), 0.018)
dot_charger = map_dot(color.rgb32(120, 255, 170), 0.018)
dot_neighbours = [map_dot(color.rgb32(200, 120, 255)) for _ in NEIGHBOURS]


def to_map(p):
    x = 0.76 + max(-0.095, min(0.095, (p.x - 5) / 170 * 0.2))
    y = 0.36 + max(-0.095, min(0.095, p.z / 95 * 0.2))
    return (x, y)


message_timer = 0.0
# kamera: domyślnie FPP (z pierwszej osoby), V/F5 przełącza na widok zza auta
view_mode = DEFAULT_VIEW
look_yaw = 0.0        # obrót głowy kierowcy względem przodu auta (stopnie)
look_pitch = 0.0      # rozglądanie w górę/dół (stopnie, + = w górę)
mouse_released = False  # Esc zwalnia myszkę, kliknięcie łapie ją z powrotem
snap_camera = True      # po przełączeniu widoku kamera od razu jest na miejscu
current_steer = 0.0   # skręt kierownicy w kokpicie FPP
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
    if state.has_loan:
        debt += (f"   POŻYCZKA: {state.loan_remaining} zł do spłaty, "
                 f"termin za {state.loan_days_left} dni gry")
    clean = "BRUDNE (myjnia!)" if state.car_dirty else "czyste"
    if state.wanted_level:
        debt += f"   POSZUKIWANY poz. {state.wanted_level} (komornik!)"
    hud_money.text = (f"Kasa: {state.money} zł   Poziom {state.level} "
                      f"(XP {state.xp}/{state.level * 100})   "
                      f"Auto: {CARS[state.current_car]['name']} "
                      f"{CAR_COLORS[state.car_color]['name']}, {clean}{debt}")
    contract = state.current_contract()
    conv = CONVERSIONS.get(state.conversion_id or "")
    extra = (f"Kontrakt (bez końca): {contract['name']} — {contract['pay']} zł (J)"
             + (f" • Przeróbka: {conv['type']} (praca J: +{conv['job_pay']} zł)"
                if conv else ""))
    hud_objective.text = "\n".join(textwrap.wrap(
        "Cel: " + state.objective_text() + "  " + extra, 76))
    hud_view.text = ("Widok: FPP (pierwsza osoba)\nV/F5 — widok zza auta"
                     if view_mode == VIEW_FPP else
                     "Widok: zza auta/postaci\nV/F5 — widok FPP")
    workbench.enabled = state.workbench_placed
    conv = CONVERSIONS.get(state.conversion_id or "")
    visual = conv["visual"] if conv else state.installed_part
    car.show_part(visual if visual in ("plug", "neon", "teren") else None)
    car.conversion_sign.enabled = bool(conv and conv["visual"] == "sign")
    car.set_model(state.current_car, state.car_color, state.car_dirty,
                  state.upgrades)


# przyciski wyboru zadania (prawa strona)
task_buttons = []


def refresh_task_buttons():
    for b in task_buttons:
        b.enabled = False
    task_buttons.clear()
    show = (not state.current_task and state.workbench_placed
            and not shop_open and not install_open and neighbour_open is None and not wash_open and not bank_open)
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


# ------------------------------------------------- kamera FPP / myszka
def any_menu_open():
    """Menu z przyciskami: myszka musi być wolna do klikania."""
    return bool(shop_open or install_open or neighbour_open is not None
                or wash_open or bank_open or energy_open or checkout_open or task_buttons)


def update_mouse_lock():
    """W FPP myszka jest złapana i ukryta (rozglądanie), a w menu sklepu,
    sąsiada, automatu i montażu zwolniona do klikania przycisków."""
    want = should_lock_mouse(view_mode, any_menu_open(), mouse_released,
                             screenshot=bool(SCREENSHOT))
    if bool(mouse.locked) != want:
        mouse.locked = want
    mouse.visible = not want
    crosshair.enabled = want


def set_view_mode(mode):
    global view_mode, look_yaw, look_pitch, mouse_released, snap_camera
    view_mode = mode
    look_yaw = 0.0
    look_pitch = 0.0
    mouse_released = False
    snap_camera = True
    refresh_hud()
    update_mouse_lock()


def toggle_camera_view():
    set_view_mode(toggle_view(view_mode))
    show_message("Widok FPP — z pierwszej osoby. Rozglądasz się myszką, "
                 "V/F5 zmienia widok." if view_mode == VIEW_FPP else
                 "Widok zza auta/postaci. V/F5 wraca do FPP.", 4)


def update_look(dt):
    """Rozglądanie myszką w FPP: pieszo obraca postać, w aucie głowę kierowcy."""
    global look_yaw, look_pitch, player_heading
    if view_mode != VIEW_FPP or not mouse.locked or SCREENSHOT:
        return
    sensitivity = 42.0
    dx = mouse.velocity.x * sensitivity
    dy = mouse.velocity.y * sensitivity
    look_pitch = clamp_look_pitch(look_pitch + dy)
    if on_foot:
        if not action_anim and neighbour_open is None and not wash_open and not bank_open:
            player_heading += dx
            player["root"].rotation_y = player_heading
    else:
        look_yaw = clamp_driver_yaw(look_yaw + dx)


def apply_fpp_visibility():
    """W FPP pieszo nie widać własnego ciała (tylko ręce z narzędziem),
    a w aucie widać kokpit z kierownicą zamiast pełnej kabiny."""
    fpp = view_mode == VIEW_FPP
    for part in player["body_parts"]:
        part.enabled = not (fpp and on_foot)
    # ręce w FPP bliżej środka i niżej, żeby narzędzie było widać przed kamerą
    arm_x, arm_y = (0.33, 1.40) if fpp and on_foot else (0.44, 1.52)
    player["arm_l"].position = (-arm_x, arm_y, 0.06 if fpp and on_foot else 0)
    player["arm_r"].position = (arm_x, arm_y, 0.06 if fpp and on_foot else 0)
    arm_scale = 0.72 if fpp and on_foot else 1.0
    player["arm_l"].scale = arm_scale
    player["arm_r"].scale = arm_scale
    car.set_cockpit_view(fpp and not on_foot)



# ------------------------------------------------- animacje czynności
# Każda czynność ma widoczną animację i pasek postępu: montaż narzędziami,
# praca u sąsiada, kopanie łopatą, pukanie, płatność kartą, mycie auta,
# wsiadanie/wysiadanie, stawianie stołu, podnoszenie części.
action_anim = None   # {"kind","tool","t","dur","label","on_done","hit_done"}


def start_action(kind, tool, label, duration, on_done):
    global action_anim
    if action_anim:
        return False
    action_anim = {"kind": kind, "tool": tool, "t": 0.0, "dur": duration,
                   "label": label, "on_done": on_done, "hit_done": set()}
    show_tool(tool)
    progress_bg.enabled = progress_fill.enabled = True
    progress_label.text = label
    return True


def _action_pose(kind, tool, phase, t):
    """Pozycja prawej ręki gracza per narzędzie/czynność (phase 0..1)."""
    arm = player["arm_r"]
    arm.rotation_z = 0
    player["root"].rotation_x = 0
    if tool == "mlotek":            # zamach i uderzenie młotkiem
        arm.rotation_x = -35 - 85 * abs(math.sin(phase * math.pi * 3))
    elif tool == "srubokret":       # obracanie śrubokręta
        arm.rotation_x = -72
        arm.rotation_z = math.sin(t * 14) * 26
    elif tool == "klucze":          # dokręcanie ruchem wahadłowym
        arm.rotation_x = -68 + math.sin(t * 6.5) * 30
    elif tool == "klucz_do_kol":    # kręcenie kluczem do kół
        arm.rotation_x = -70 + math.sin(t * 9) * 38
        arm.rotation_z = math.cos(t * 9) * 24
    elif tool == "wiertarka":       # wibracje wiertarki
        arm.rotation_x = -78 + random.uniform(-4, 4)
        arm.rotation_z = random.uniform(-4, 4)
    elif tool == "lewarek":         # pompowanie lewarka
        arm.rotation_x = -30 - 55 * abs(math.sin(phase * math.pi * 4))
        player["root"].rotation_x = 8 * abs(math.sin(phase * math.pi * 4))
    elif tool == "szczypce":        # zaciskanie szczypiec
        arm.rotation_x = -66
        arm.rotation_z = math.sin(t * 10) * 13
    elif tool == "poziomica":       # przykładanie poziomicy (spokojnie)
        arm.rotation_x = -82
        arm.rotation_z = math.sin(t * 2.2) * 4
    elif tool in ("lopata_snieg", "szpadel"):   # kopanie / odśnieżanie
        arm.rotation_x = -25 - 62 * abs(math.sin(phase * math.pi * 3))
        player["root"].rotation_x = 14 * abs(math.sin(phase * math.pi * 3))
    elif tool == "gabka":           # mycie auta gąbką na boki
        arm.rotation_x = -70
        arm.rotation_z = math.sin(t * 8) * 34
    elif tool == "karta":           # ręka z kartą do automatu
        arm.rotation_x = -88
    elif kind == "pukanie":         # pukanie ręką do drzwi
        arm.rotation_x = -78 - 22 * abs(math.sin(phase * math.pi * 3))
    elif tool == "tasma":
        arm.rotation_x = -80
    elif tool == "kable":
        arm.rotation_x = -70 + math.sin(t * 5) * 12
    elif tool == "tester":
        arm.rotation_x = -74
    else:
        arm.rotation_x = -60 + math.sin(t * 7) * 18


def update_action(dt):
    global action_anim
    # iskry / opiłki zawsze aktualizujemy
    for s in sparks:
        if s["life"] > 0:
            s["life"] -= dt
            s["vel"].y -= 9.5 * dt
            s["e"].position += s["vel"] * dt
            if s["life"] <= 0:
                s["e"].enabled = False
    if not action_anim:
        return
    a = action_anim
    a["t"] += dt
    phase = min(1.0, a["t"] / a["dur"])
    progress_fill.scale_x = max(0.01, 0.45 * phase)
    progress_fill.x = -0.225 + 0.225 * phase
    _action_pose(a["kind"], a["tool"], phase, a["t"])
    # efekty w momentach uderzeń / pracy narzędzia
    hits = {"mlotek": 3, "lopata_snieg": 3, "szpadel": 3, "lewarek": 4,
            "pukanie": 3}
    for k in range(1, hits.get(a["tool"] or a["kind"], 0) + 1):
        if phase >= k / (hits.get(a["tool"] or a["kind"], 1) + 0.5) \
                and k not in a["hit_done"]:
            a["hit_done"].add(k)
            fwd = Vec3(math.sin(math.radians(player_heading)), 0,
                       math.cos(math.radians(player_heading)))
            at = player["root"].position + fwd * 0.85 + Vec3(0, 0.85, 0)
            if a["tool"] == "mlotek":
                burst_sparks(at)
                play_sound("knock.wav")
            elif a["tool"] in ("lopata_snieg", "szpadel"):
                burst_sparks(at, color.white if a["tool"] == "lopata_snieg"
                             else color.rgb32(120, 90, 55))
    if a["tool"] == "wiertarka" and random.random() < 0.55:
        fwd = Vec3(math.sin(math.radians(player_heading)), 0,
                   math.cos(math.radians(player_heading)))
        burst_sparks(player["root"].position + fwd * 0.9 + Vec3(0, 0.9, 0),
                     color.rgb32(200, 205, 215))
    if a["tool"] == "lewarek":      # auto naprawdę się podnosi na lewarku
        car.root.y = 0.34 * phase
    if phase >= 1.0:
        done = a["on_done"]
        action_anim = None
        progress_bg.enabled = progress_fill.enabled = False
        progress_label.text = ""
        show_tool(None)
        player["arm_r"].rotation_x = 0
        player["arm_r"].rotation_z = 0
        player["root"].rotation_x = 0
        if done:
            done()


# ------------------------------------------------- tryb pieszy (F)
def player_forward():
    r = math.radians(player_heading)
    return Vec3(math.sin(r), 0, math.cos(r))


def face_player_towards(pos):
    global player_heading
    d = pos - player["root"].position
    if abs(d.x) + abs(d.z) > 0.01:
        player_heading = math.degrees(math.atan2(d.x, d.z))
        player["root"].rotation_y = player_heading


def exit_car(place=None, heading=None):
    """Wysiadanie z auta: drzwi kierowcy się otwierają, postać wstaje
    obok auta (animacja z paskiem postępu, bez teleportu)."""
    global on_foot, player_heading
    if on_foot:
        return
    car.speed = 0
    side = Vec3(math.cos(math.radians(car.heading)), 0,
                -math.sin(math.radians(car.heading)))
    spot = place or (car.position - side * 2.1)
    player["root"].position = Vec3(car.position.x, 0.25, car.position.z)
    player["root"].enabled = True
    player_heading = heading if heading is not None else car.heading - 90
    player["root"].rotation_y = player_heading
    on_foot = True
    car.open_driver_door(True)
    start_pos = Vec3(player["root"].position.x, 0, player["root"].position.z)

    def step_out():
        car.open_driver_door(False)
        show_message("Wysiadłeś z auta. Chodzisz WASD, wsiadasz z powrotem F "
                     "przy aucie.", 4)

    def move_out():
        # postać przesuwa się z fotela na zewnątrz i wstaje
        player["root"].position = spot
        player["root"].y = 0
        start_action("wysiadanie", None, "Wysiadasz z auta...", 0.7, step_out)

    start_action("wysiadanie", None, "Otwierasz drzwi auta...", 0.7, move_out)


def enter_car():
    """Wsiadanie do auta: drzwi się otwierają, postać siada, drzwi zamyka."""
    global on_foot
    if not on_foot or action_anim:
        return
    if dist2d(player["root"].position, car.position) > 4.5:
        show_message("Podejdź bliżej auta, żeby wsiąść (F).", 3.5)
        return
    face_player_towards(car.position)
    car.open_driver_door(True)

    def sit():
        player["root"].position = Vec3(car.position.x, 0.25, car.position.z)
        start_action("wsiadanie", None, "Siadasz za kierownicą...", 0.7, finish)

    def finish():
        car.open_driver_door(False)
        player["root"].enabled = False
        globals()["on_foot"] = False
        show_message("Jesteś w aucie. START silnika: I, biegi P R N D: 1-4/rolka, jazda WASD.", 5)

    start_action("wsiadanie", None, "Otwierasz drzwi auta...", 0.7, sit)


def near_on_foot_zone():
    return (near_car_wash() or near_neighbour() is not None or near_bank()
            or near_fuel_station() or near_charger() or near_shop()
            or state.stuck_kind or near_garage())


def toggle_foot():
    if action_anim or (visit and visit.busy):
        show_message("Chwileczkę, dokończ najpierw to, co robisz.", 3)
        return
    if on_foot:
        enter_car()
        return
    if abs(car.speed) > 1.5:
        show_message("Najpierw zatrzymaj auto, potem wysiadaj (F).", 3.5)
        return
    if not near_on_foot_zone():
        show_message("Wysiąść możesz przy banku, myjni, stacji, ładowarce, domu sąsiada albo w garażu (F).", 4)
        return
    exit_car()


# ------------------------------------------------------------------ sklep
shop_buttons = []
shop_page = 0
shop_tab = "sklep"        # sklep / przerobki / budowa
shop_category = ""        # kategoria przeróbek (pusta = wszystkie)
shop_query = ""           # wyszukiwarka przeróbek
shop_search_field = None


def close_shop():
    global shop_open
    shop_open = False
    for b in shop_buttons:
        b.enabled = False
    shop_buttons.clear()
    if shop_search_field is not None:
        shop_search_field.enabled = False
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
    if shop_tab == "przerobki":
        # katalog ponad 100 przeróbek: kategorie + wyszukiwanie
        for conv in search_conversions(shop_query, shop_category):
            mark = " ✓MASZ" if state.conversion_id == conv["id"] else ""
            items.append((f"{conv['name']} [{conv['category']}] — {conv['price']} zł, "
                          f"poz. {conv['level']}, praca: {conv['job']} "
                          f"+{conv['job_pay']} zł{mark}",
                          f"conversion:{conv['id']}"))
    elif shop_tab == "budowa":
        # części do budowy auta od zera
        for pid, part in BUILD_PARTS.items():
            owned = " ✓KUPIONE" if pid in state.build_parts else ""
            done = " ✓ZAMONTOWANE" if part["stage"] in state.build_done else ""
            tools = ", ".join(TOOLS[t]["name"] for t in part["tools"])
            items.append((f"{part['name']} — {part['price']} zł, poz. {part['level']}, "
                          f"narzędzia: {tools}{owned}{done}", f"buildpart:{pid}"))
        stage = state.next_build_stage()
        items.append((f"Etapy budowy: {len(state.build_done)}/{len(BUILD_STAGES)}"
                      + (f", następny: {BUILD_STAGE_NAMES[stage]} "
                         "(montaż E przy aucie w garażu)" if stage
                         else " — AUTO GOTOWE!"), "info"))
    elif not state.has_workbench and not state.workbench_placed:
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
        if cid in ("volt", "pickup", "gt") and cid not in state.owned_cars:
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
    titles = {"sklep": "SKLEP AUTO-CZĘŚCI",
              "przerobki": f"KATALOG PRZERÓBEK ({len(CONVERSIONS)} opcji)",
              "budowa": "BUDOWA AUTA OD ZERA — części"}
    title = Button(text=f"{titles[shop_tab]}   {state.money} zł   (E = zamknij)",
                   scale=(0.62, 0.055), position=(0, 0.40),
                   color=color.rgb32(16, 92, 52), text_color=color.white)
    shop_buttons.append(title)
    for i, (tab, label) in enumerate((("sklep", "Sklep"),
                                      ("przerobki", "Przeróbki 100+"),
                                      ("budowa", "Budowa od zera"))):
        b = Button(text=("▶ " if shop_tab == tab else "") + label,
                   scale=(0.2, 0.045), position=(-0.21 + i * 0.21, 0.345),
                   color=color.rgb32(30, 130, 80) if shop_tab == tab
                   else color.rgb32(52, 60, 74),
                   text_color=color.white,
                   on_click=lambda t=tab: shop_set_tab(t))
        shop_buttons.append(b)
    if shop_tab == "przerobki":
        cats = [""] + CONVERSION_CATEGORIES
        for i, cat in enumerate(cats):
            label = cat or "Wszystkie"
            b = Button(text=("▶ " if shop_category == cat else "") + label,
                       scale=(0.125, 0.04),
                       position=(-0.375 + i * 0.125, 0.295),
                       color=color.rgb32(30, 100, 160) if shop_category == cat
                       else color.rgb32(52, 60, 74),
                       text_color=color.white,
                       on_click=lambda c=cat: shop_set_category(c))
            shop_buttons.append(b)
        global shop_search_field
        if shop_search_field is None:
            shop_search_field = InputField(default_value="",
                                          position=(-0.14, 0.245),
                                          scale=(0.34, 0.045))
        shop_search_field.enabled = True
        shop_search_field.text = shop_query
        b = Button(text="Szukaj przeróbki", scale=(0.2, 0.045),
                   position=(0.2, 0.245), color=color.rgb32(30, 100, 160),
                   text_color=color.white, on_click=shop_search)
        shop_buttons.append(b)
    elif shop_search_field is not None:
        shop_search_field.enabled = False
    global shop_page
    pages = max(1, (len(items) + 7) // 8)
    shop_page = max(0, min(shop_page, pages - 1))
    y = 0.19 if shop_tab == "przerobki" else 0.27
    for label, action in items[shop_page * 8:(shop_page + 1) * 8]:
        b = Button(text=label, scale=(0.66, 0.052), position=(0, y),
                   color=color.rgb32(34, 44, 60), text_color=color.white,
                   on_click=lambda a=action: shop_buy(a))
        b.text_entity.scale = 0.78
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


def shop_set_tab(tab):
    global shop_tab, shop_page
    shop_tab = tab
    shop_page = 0
    rebuild_shop()


def shop_set_category(cat):
    global shop_category, shop_page
    shop_category = cat
    shop_page = 0
    rebuild_shop()


def shop_search():
    global shop_query, shop_page
    shop_query = shop_search_field.text.strip() if shop_search_field else ""
    shop_page = 0
    rebuild_shop()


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
    elif action.startswith("conversion:"):
        cid = action[11:]
        conv = CONVERSIONS[cid]
        # sprawdź warunki przed animacją montażu etapami
        if conv["car"] != state.current_car:
            show_message(f"Ta przeróbka jest na {CARS[conv['car']]['name']}, "
                         f"a jedziesz {CARS[state.current_car]['name']}. "
                         "Przesiądź się w garażu (C) albo wybierz inną.", 6)
            return
        if state.level < conv["level"] or state.money < conv["price"]:
            show_message(f"Przeróbka wymaga poziomu {conv['level']} "
                         f"i {conv['price']} zł.", 5)
            return
        close_shop()
        mount_conversion(cid)
        return
    elif action.startswith("buildpart:"):
        ok, msg = state.buy_build_part(action[10:])
    elif action == "info":
        ok, msg = True, "Części montujesz etapami w garażu: podejdź pieszo do auta w budowie i naciśnij E."
    else:
        ok, msg = False, "?"
    show_message(msg, 5)
    if ok:
        persist()
    refresh_hud(); rebuild_shop(); refresh_task_buttons()


part_crate = box((0, -5, 0), (1.5, 1.1, 1.5), col=color.rgb32(170, 124, 74))
box((0, 0.58, 0), (1.56, 0.12, 1.56), col=color.rgb32(130, 92, 52), parent=part_crate)
part_crate.enabled = False


def place_player_beside_car():
    """Postać gracza staje obok auta (montaż, kopanie, praca) — bez teleportu
    auta; gracz wychodzi z auta, jeśli jeszcze w nim siedział."""
    global on_foot, player_heading
    side = Vec3(math.cos(math.radians(car.heading)), 0,
                -math.sin(math.radians(car.heading)))
    spot = car.position - side * 2.3 + car.forward() * 0.6
    if not on_foot:
        on_foot = True
        player["root"].enabled = True
        car.speed = 0
    player["root"].position = Vec3(spot.x, 0, spot.z)
    face_player_towards(car.position)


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
    # gracz wysiada i podnosi skrzynię z częścią przy aucie (animacja)
    place_player_beside_car()
    part_crate.position = Vec3(GARAGE.x + 3.4, 0.55, GARAGE.z + 3.6)
    part_crate.enabled = True
    face_player_towards(part_crate.position)
    def lifted():
        part_crate.position = Vec3(GARAGE.x + 1.2, 0.55, GARAGE.z + 3.2)
        face_player_towards(car.position)
        show_message("Część podniesiona i postawiona przy aucie. "
                     "Wybierz narzędzie i kliknij ELEMENT AUTA.", 5)
    start_action("podnoszenie", None,
                 f"Podnosisz część: {TASKS[state.current_task]['part']}...",
                 1.5, lifted)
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
    if action_anim:
        show_message("Poczekaj, aż skończysz tę czynność...", 2.5)
        return
    if not selected_tool:
        show_message("Najpierw wybierz narzędzie z paska na dole!", 4)
        return
    steps = TASKS[state.current_task]["steps"]
    need_tool, need_desc = steps[min(state.install_step, len(steps) - 1)]
    if selected_tool != need_tool:
        ok, msg = state.install_click(selected_tool)   # komunikat co trzeba
        show_message(msg, 6)
        refresh_hud()
        return
    # dobre narzędzie: animacja pracy przy aucie, etap zaliczony po niej
    place_player_beside_car()
    face_player_towards(car.position)
    tool = selected_tool
    label = {"mlotek": "Uderzasz młotkiem!", "srubokret": "Kręcisz śrubokrętem...",
             "klucze": "Dokręcasz kluczami...", "wiertarka": "Wiercisz wiertarką!",
             "lewarek": "Pompujesz lewarek — auto się podnosi!",
             "klucz_do_kol": "Kręcisz kluczem do kół...",
             "szczypce": "Zaciskasz szczypce...", "poziomica": "Przykładasz poziomicę...",
             "tasma": "Odmierzasz taśmą...", "kable": "Podłączasz kable...",
             "tester": "Sprawdzasz testerem..."}.get(tool, "Pracujesz przy aucie...")
    if tool == "tester":
        play_sound("beep.wav")
    start_action("montaz", tool, label, 1.7,
                 lambda: finish_install_step(tool))


def finish_install_step(tool):
    ok, msg = state.install_click(tool)
    show_message(msg, 6)
    if state.phase == "work":  # montaż skończony
        part_crate.enabled = False
        car.root.y = 0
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
donation_cooldown = {}       # indeks domu -> sekundy do kolejnego pytania o darowiznę
work_answer = {}             # indeks domu -> (czy ma pracę, sekundy ważności odpowiedzi)
visit = None                 # NeighbourVisit: pukanie/drzwi/rozmowa/oględziny
visit_house = None
visit_after_knock = "menu"   # menu / finish_job
inspection_info = None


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


def close_neighbour(send_home=True):
    global neighbour_open
    neighbour_open = None
    for b in neighbour_buttons:
        b.enabled = False
    neighbour_buttons.clear()
    if send_home and visit and visit.stage in ("talking", "watching"):
        visit.go_home("Do zobaczenia! Wpadnij jeszcze kiedyś.")
    refresh_task_buttons()


def open_neighbour(i, mode="dialog"):
    """Dialog z sąsiadem po zapukaniu: trzy pytania do wyboru.
    mode="dialog": pytania; mode="praca": oferta pracy po odpowiedzi TAK."""
    global neighbour_open
    close_shop(); close_install(); close_bank()
    neighbour_open = i
    refresh_task_buttons()
    for b in neighbour_buttons:
        b.enabled = False
    neighbour_buttons.clear()
    pref = NEIGHBOUR_PREFS[i]

    def btn(text, y, col, action=None, h=0.06):
        b = Button(text=text, scale=(0.56, h), position=(0, y), color=col,
                   text_color=color.white,
                   on_click=action if action else (lambda: None))
        neighbour_buttons.append(b)
        return b

    if mode == "praca":
        job_id = offered_job(i)
        job = NEIGHBOUR_JOBS[job_id]
        missing = state.neighbour_job_missing_tools(job_id)
        need = ""
        if job["tools"]:
            need = " Potrzeba: " + ", ".join(TOOLS[t]["name"] for t in job["tools"]) + "."
        btn(f"{pref['name'].upper()}: {job['name']}  (+{job['pay']} zł)",
            0.36, color.rgb32(96, 52, 140))
        btn("\n".join(textwrap.wrap(job["desc"] + need, 46)), 0.29,
            color.dark_gray, h=0.07)
        if missing:
            btn("Brakuje narzędzi — kup w sklepie: " + ", ".join(
                TOOLS[t]["name"] for t in missing), 0.205,
                color.rgb32(80, 80, 88))
        else:
            btn(f"Zrób pracę (+{job['pay']} zł)", 0.205,
                color.rgb32(38, 110, 60),
                lambda: accept_neighbour_job(i, job_id))
        btn("Wróć do rozmowy", 0.13, color.rgb32(60, 60, 72),
            lambda: open_neighbour(i))
        return

    # --- dialog: trzy pytania jak w prawdziwym życiu
    btn(f"Rozmowa: {pref['name']}", 0.36, color.rgb32(96, 52, 140))
    btn("Wybierz, o co chcesz zapytać sąsiada:", 0.30, color.dark_gray, h=0.05)
    if i in state.sold_to_neighbours:
        btn("Czy chcesz kupić ode mnie auto? (już kupił)", 0.225,
            color.rgb32(80, 80, 88))
    else:
        btn("Czy chcesz kupić ode mnie auto?", 0.225, color.rgb32(170, 110, 20),
            lambda: show_car_to_neighbour(i))
    btn("Czy masz dla mnie pracę?", 0.155, color.rgb32(38, 110, 60),
        lambda: ask_work(i))
    cd = donation_cooldown.get(i, 0)
    if cd > 0:
        btn(f"Czy dasz darowiznę? (nie pytaj znowu, {int(cd)} s)", 0.085,
            color.rgb32(80, 80, 88))
    else:
        btn("Czy dasz darowiznę?", 0.085, color.rgb32(52, 100, 170),
            lambda: ask_donation_dialog(i))
    btn("Zamknij (E)", 0.02, color.rgb32(60, 60, 72), close_neighbour, h=0.05)


def ask_work(i):
    """„Czy masz dla mnie pracę?” — sąsiad odpowiada TAK albo NIE w chmurce."""
    pref = NEIGHBOUR_PREFS[i]
    if neighbour_cooldown.get(i, 0) > 0:
        has = False
    elif i in work_answer and work_answer[i][1] > 0:
        has = work_answer[i][0]          # ta sama odpowiedź, bez spamowania
    else:
        has = ask_neighbour_work()
        work_answer[i] = (has, WORK_ANSWER_COOLDOWN)
    if has:
        job = NEIGHBOUR_JOBS[offered_job(i)]
        if visit:
            visit.say(f"Tak! Mam pracę: {job['name']} za {job['pay']} zł. "
                      "Bierzesz ją?")
        open_neighbour(i, mode="praca")
    else:
        if visit:
            visit.say("Dziś nie mam pracy, przyjdź później.")
        show_message(f"{pref['name']}: dziś nie ma pracy. "
                     "Zapytaj innego sąsiada albo wróć później.", 5)
        open_neighbour(i)


def ask_donation_dialog(i):
    """„Czy dasz darowiznę?” — mega mała szansa (5%), cooldown na spam."""
    if donation_cooldown.get(i, 0) > 0:
        return
    donation_cooldown[i] = DONATION_COOLDOWN
    amount = ask_donation()
    if amount:
        state.money += amount
        if visit:
            visit.say(f"No dobrze... masz {amount} zł. Tylko nikomu nie mów!")
        show_message(f"Sąsiad dał ci darowiznę {amount} zł! (mega rzadkie)", 6)
        persist()
    else:
        if visit:
            visit.say("Nie dam, sam ledwo wiążę koniec z końcem.")
        show_message("Sąsiad odmówił darowizny. Zarób na pracy albo zadaniu!", 5)
    refresh_hud()
    open_neighbour(i)


def accept_neighbour_job(i, job_id):
    global active_neighbour_job
    job = NEIGHBOUR_JOBS[job_id]
    active_neighbour_job = {"job": job_id, "house": i, "clicks": 0,
                            "stage": "shop" if job_id == "zakupy" else "work"}
    close_neighbour(send_home=False)
    if visit:
        if job_id == "zakupy":
            visit.go_home("Czekam na zakupy, wracaj szybko!")
        else:
            visit.watch_job(f"Powodzenia! {job['name']} — będę patrzeć.")
    if job_id == "zakupy":
        show_message("Praca u sąsiada: jedź do sklepu po zakupy (zielony punkt), "
                     "potem wróć do sąsiada.", 6)
    else:
        show_message(f"Praca u sąsiada: {job['desc']} Naciskaj E przy domu sąsiada.", 6)
    refresh_hud()


def start_knock(i, after="menu"):
    """Pukanie do drzwi sąsiada (pieszo): ręka puka, słychać puk-puk,
    drzwi się otwierają, sąsiad wychodzi i macha, chmurka nad głową."""
    global visit, visit_house, visit_after_knock
    if visit and visit.stage != "idle":
        show_message("Sąsiad już wychodzi, chwileczkę...", 3)
        return
    visit = NeighbourVisit(i)
    visit_house = i
    visit_after_knock = after
    door = neighbour_door_pos(i)
    face_player_towards(door)
    play_sound("knock.wav")
    visit.knock()
    show_message("Puk, puk! Pukasz do drzwi sąsiada...", 3.5)
    start_action("pukanie", None, "Pukasz do drzwi: puk, puk!", 1.5, None)


def neighbour_interact(i):
    """E pieszo przy drzwiach sąsiada: pukanie, praca albo menu."""
    global active_neighbour_job
    if action_anim or (visit and visit.busy):
        show_message("Chwileczkę, sąsiad już idzie...", 2.5)
        return
    job = active_neighbour_job
    if job and job["house"] == i:
        if job["stage"] == "shop":
            show_message("Najpierw jedź do sklepu po zakupy sąsiada!", 4)
            return
        if job["stage"] == "return":
            if visit and visit.stage in ("talking", "watching"):
                finish_neighbour_job()
            else:
                start_knock(i, after="finish_job")
            return
        # praca przy domu: animacja narzędziem, klik zaliczony po niej
        tool = {"snieg_podjazd": "lopata_snieg", "mycie": "gabka",
                "kolo": ["lewarek", "klucz_do_kol", "klucz_do_kol"][
                    min(job["clicks"], 2)]}.get(job["job"], "gabka")
        label = {"lopata_snieg": "Odśnieżasz podjazd łopatą...",
                 "gabka": "Myjesz auto sąsiada gąbką...",
                 "lewarek": "Podnosisz auto sąsiada lewarkiem...",
                 "klucz_do_kol": "Kręcisz kluczem do kół..."}[tool]
        face_player_towards(neighbour_pos(i))
        start_action("praca_sasiad", tool, label, 1.6,
                     lambda: neighbour_work_click(i))
        return
    if neighbour_open is not None:
        close_neighbour()
    elif visit and visit.stage in ("talking", "watching"):
        open_neighbour(i)
    else:
        start_knock(i, after="menu")


def neighbour_work_click(i):
    job = active_neighbour_job
    if not job:
        return
    job["clicks"] += 1
    total = NEIGHBOUR_JOBS[job["job"]]["clicks"]
    steps = {"snieg_podjazd": "Odśnieżasz podjazd łopatą",
             "mycie": "Myjesz auto sąsiada",
             "kolo": ["Podnosisz auto lewarkiem", "Odkręcasz koło kluczem do kół",
                      "Zakładasz koło i dokręcasz na krzyż"][min(job["clicks"] - 1, 2)]}
    label = steps.get(job["job"], "Pracujesz")
    if visit:
        visit.say(f"Ładnie idzie! {label}... {job['clicks']}/{total}")
    if job["clicks"] >= total:
        finish_neighbour_job()
    else:
        show_message(f"{label}... {job['clicks']}/{total} (E jeszcze raz)", 3.5)


def finish_neighbour_job():
    global active_neighbour_job
    job = active_neighbour_job
    active_neighbour_job = None
    neighbour_cooldown[job["house"]] = 45  # sąsiad odpoczywa, inni mają prace
    ok, msg = state.do_neighbour_job(job["job"])
    show_message(msg + " U innych sąsiadów też jest praca!", 6)
    if visit:
        visit.say(f"Dziękuję! Masz tu {NEIGHBOUR_JOBS[job['job']]['pay']} zł. "
                  "Do zobaczenia!")
        invoke(lambda: visit and visit.go_home(
            "Do zobaczenia! Wpadnij jeszcze kiedyś."), delay=2.6)
    if ok:
        persist()
    refresh_hud(); refresh_task_buttons()


def show_car_to_neighbour(i):
    """Sąsiad chodzi wokół auta i ogląda je, chmurka z komentarzem:
    powitanie, co lubi, odmowa z powodem albo kupno."""
    global inspection_info
    info = state.inspect_car(i)
    inspection_info = info
    close_neighbour(send_home=False)
    pref = NEIGHBOUR_PREFS[i]
    lines = [f"Oglądam twoje auto... {CARS[state.current_car]['name']}, "
             f"kolor {CAR_COLORS[state.car_color]['name']}."]
    lines += info["likes"]
    lines += info["reasons"]
    lines.append(f"Cena {info['price']} zł, mój budżet {pref['budget']} zł.")
    if info["will_buy"]:
        lines.append(f"Podoba mi się! Kupuję za {info['price']} zł!")
    else:
        lines.append("Nie kupuję. Popraw to i pokaż mi auto jeszcze raz!")
    if visit:
        visit.start_inspection(lines)
    show_message(f"{pref['name']} chodzi wokół auta i ogląda je — "
                 "czytaj chmurkę nad jego głową.", 5)


def finish_inspection():
    """Po oględzinach: kupno (sąsiad dziękuje i wraca) albo odmowa (menu)."""
    info, i = inspection_info, visit_house
    if not info or i is None:
        return
    if info["will_buy"]:
        ok, msg = state.sell_car_to_neighbour(i)
        show_message(msg, 9)
        if visit:
            visit.say("Dziękuję! Auto jest super. Do zobaczenia!")
            invoke(lambda: visit and visit.go_home("Do zobaczenia!"), delay=2.8)
        if ok:
            persist()
        refresh_hud(); refresh_task_buttons()
    else:
        if visit:
            visit.say("Popraw to, co mi się nie podoba, i pokaż auto jeszcze raz!")
        show_message("Popraw to, co sąsiadowi się nie podoba (myjnia, "
                     "lakierowanie i ulepszenia w sklepie) i pokaż auto "
                     "jeszcze raz!", 7)
        open_neighbour(i)


def neighbour_walk_target(i):
    """Dokąd idzie sąsiad: do gracza, wokół auta albo z powrotem do drzwi."""
    actor = neighbour_actors[i]
    if not visit:
        return None
    if visit.stage == "coming_out":
        # staje przed drzwiami, naprzeciw gracza
        door = neighbour_door_pos(i)
        return Vec3(door.x + 1.2, 0, door.z + neighbour_front(i) * 2.6)
    if visit.stage == "inspecting":
        # chodzi wokół auta: róg auta zależy od etapu oględzin
        corners = [(2.6, 2.6), (-2.6, 2.6), (-2.6, -2.6), (2.6, -2.6),
                   (3.0, 0), (-3.0, 0)]
        dx, dz = corners[visit.inspection_index % len(corners)]
        return Vec3(car.position.x + dx, 0, car.position.z + dz)
    if visit.stage == "returning":
        door = neighbour_door_pos(i)
        return Vec3(door.x, 0, door.z - neighbour_front(i) * 0.9)
    return None


def update_visit(dt, t_now):
    """Animacja wizyty: drzwi, wychodzenie, machanie, chmurka, powrót."""
    if not visit or visit_house is None:
        return
    i = visit_house
    actor = neighbour_actors[i]
    person, bubble = actor["person"], actor["bubble"]
    changed = visit.update(dt)
    # drzwi domu otwierają się / zamykają płynnie
    door_open = visit.stage in ("door_opening", "coming_out", "talking",
                                "watching", "inspecting", "returning")
    target_angle = -105 * neighbour_front(i) if door_open else 0.0
    actor["door_angle"] += (target_angle - actor["door_angle"]) * min(1, dt * 3.5)
    actor["door_pivot"].rotation_y = actor["door_angle"]
    if changed == "coming_out":
        person["root"].enabled = True
        door = neighbour_door_pos(i)
        person["root"].position = Vec3(door.x, 0, door.z - neighbour_front(i) * 0.8)
        actor["wave_until"] = t_now + 3.2
    if changed == "talking" and visit_after_knock == "menu" \
            and neighbour_open is None and not inspection_info:
        open_neighbour(i)
    elif changed == "talking" and visit_after_knock == "finish_job":
        visit_after_knock_done()
    elif changed == "talking" and inspection_info:
        finish_inspection()
        globals()["inspection_info"] = None
    if changed == "idle":
        person["root"].enabled = False
        set_bubble(bubble, "")
        globals()["visit"] = None
        globals()["visit_house"] = None
        return
    # chodzenie sąsiada do celu
    target = neighbour_walk_target(i)
    walking = False
    if target is not None and person["root"].enabled:
        d = target - person["root"].position
        d.y = 0
        dist = d.length()
        if dist > 0.25:
            step = min(dist, 2.6 * dt)
            person["root"].position += d.normalized() * step
            person["root"].rotation_y = math.degrees(math.atan2(d.x, d.z))
            walking = True
        elif visit.stage in ("talking", "watching"):
            face = player["root"].position if on_foot else car.position
            d2 = face - person["root"].position
            person["root"].rotation_y = math.degrees(math.atan2(d2.x, d2.z))
    animate_person(person, t_now, walking=walking,
                   wave=t_now < actor["wave_until"])
    # chmurka nad głową sąsiada (billboard do kamery, mniejsza z bliska w FPP)
    if person["root"].enabled:
        bubble["root"].position = person["root"].position + Vec3(0, 3.15, 0)
        bubble["root"].look_at(camera.position)
        dist = (camera.position - bubble["root"].position).length()
        bubble["root"].scale = max(0.42, min(1.0, dist / 10))
        set_bubble(bubble, visit.line)
    elif visit.stage == "knocking":
        door = neighbour_door_pos(i)
        bubble["root"].position = Vec3(door.x, 3.4, door.z + neighbour_front(i) * 0.6)
        bubble["root"].look_at(camera.position)
        dist = (camera.position - bubble["root"].position).length()
        bubble["root"].scale = max(0.42, min(1.0, dist / 10))
        set_bubble(bubble, visit.line)


def visit_after_knock_done():
    global visit_after_knock
    visit_after_knock = "menu"
    if active_neighbour_job and active_neighbour_job["stage"] == "return":
        finish_neighbour_job()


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


wash_program = None   # wybrany program w automacie: False/True (premium)


def open_wash():
    """Automat płatniczy myjni: najpierw program, potem płatność."""
    global wash_open, wash_program
    close_shop(); close_install(); close_neighbour()
    wash_open = True
    wash_program = None
    if on_foot:
        face_player_towards(wash_machine["pos"])  # FPP: patrzysz na automat
    refresh_task_buttons()
    rebuild_wash()


def rebuild_wash():
    for b in wash_buttons:
        b.enabled = False
    wash_buttons.clear()
    if not wash_open:
        return
    clean = "BRUDNE" if state.car_dirty else "czyste"
    if wash_program is None:
        title = Button(text=f"AUTOMAT MYJNI   auto: {clean}   kasa: {state.money} zł\n"
                            "Wybierz program mycia:",
                       scale=(0.56, 0.085), position=(0, 0.32),
                       color=color.rgb32(10, 110, 170), text_color=color.white)
        wash_buttons.append(title)
        for label, premium, y in (
                (f"Program podstawowy — {CAR_WASH_PRICE} zł (piana i szczotki)", False, 0.225),
                (f"Program PREMIUM z woskiem — {CAR_WASH_PREMIUM_PRICE} zł "
                 "(auto dłużej czyste)", True, 0.155)):
            b = Button(text=label, scale=(0.56, 0.06), position=(0, y),
                       color=color.rgb32(24, 130, 190), text_color=color.white,
                       on_click=lambda premium=premium: choose_wash_program(premium))
            wash_buttons.append(b)
    else:
        price = CAR_WASH_PREMIUM_PRICE if wash_program else CAR_WASH_PRICE
        name = "PREMIUM z woskiem" if wash_program else "podstawowy"
        title = Button(text=f"Program {name}: {price} zł\nJak płacisz?",
                       scale=(0.56, 0.085), position=(0, 0.32),
                       color=color.rgb32(10, 110, 170), text_color=color.white)
        wash_buttons.append(title)
        for label, payment, y, col in (
                ("Zapłać KARTĄ zbliżeniową", "karta", 0.225, color.rgb32(30, 90, 200)),
                ("Zapłać GOTÓWKĄ", "gotowka", 0.155, color.rgb32(38, 140, 70))):
            b = Button(text=label, scale=(0.56, 0.06), position=(0, y),
                       color=col, text_color=color.white,
                       on_click=lambda payment=payment: pay_wash(payment))
            wash_buttons.append(b)
    b2 = Button(text="Zamknij (E)", scale=(0.56, 0.05), position=(0, 0.085),
                color=color.rgb32(60, 60, 72), text_color=color.white,
                on_click=close_wash)
    wash_buttons.append(b2)


def choose_wash_program(premium):
    global wash_program
    price = CAR_WASH_PREMIUM_PRICE if premium else CAR_WASH_PRICE
    if not state.car_dirty and not premium:
        show_message("Auto już jest czyste — myjnia niepotrzebna.", 4)
        return
    if state.money < price:
        show_message(f"Brakuje kasy na myjnię ({price} zł). "
                     "Zestawem do mycia umyjesz auto za darmo.", 5)
        return
    wash_program = premium
    rebuild_wash()


def pay_wash(payment):
    """Płatność w automacie: ręka z kartą do czytnika / gotówka do wrzutni,
    potem myjnia rusza (szczotki i piana), auto czyste."""
    premium = bool(wash_program)
    price = CAR_WASH_PREMIUM_PRICE if premium else CAR_WASH_PRICE
    close_wash()
    face_player_towards(wash_machine["pos"])
    if payment == "karta":
        show_message("Przyłóż kartę do czytnika automatu...", 3)
        wash_machine["screen"].color = color.rgb32(255, 210, 90)

        def card_done():
            play_sound("beep.wav")
            wash_machine["screen"].color = color.rgb32(90, 230, 140)
            show_message("Płatność kartą zaakceptowana! Myjnia rusza...", 4)
            run_car_wash(premium, payment)
        start_action("platnosc", "karta",
                     f"Przyłóż kartę... ({price} zł)", 1.8, card_done)
    else:
        show_message("Wrzucasz gotówkę do automatu...", 3)
        wash_machine["screen"].color = color.rgb32(255, 210, 90)

        def cash_done():
            play_sound("beep.wav")
            wash_machine["screen"].color = color.rgb32(90, 230, 140)
            show_message("Zapłacono gotówką! Myjnia rusza...", 4)
            run_car_wash(premium, payment)
        start_action("platnosc", None, f"Wrzucasz gotówkę ({price} zł)...",
                     1.4, cash_done)


wash_running = 0.0   # sekundy pracy szczotek myjni


def run_car_wash(premium, payment):
    global wash_running
    wash_running = 3.2
    foam.enabled = True
    show_message("Myjnia: piana! Szczotki myją auto...", 4)

    def finish():
        global wash_running
        wash_running = 0.0
        foam.enabled = False
        ok, msg = state.car_wash(premium=premium, payment=payment)
        show_message(msg + " Wróć do auta i wsiądź klawiszem F.", 8)
        if ok:
            persist()
        refresh_hud(); refresh_task_buttons()
    start_action("myjnia", None, "Myjnia myje auto: piana i szczotki...",
                 3.2, finish)


# ------------------------------------------------------------------ bank
bank_buttons = []
bank_open = False
bank_contract = None   # kwota pożyczki w umowie do podpisania


def bank_say(line):
    if bank_clerk:
        set_bubble(bank_clerk["bubble"], line)


def close_bank():
    global bank_open, bank_contract
    bank_open = False
    bank_contract = None
    for b in bank_buttons:
        b.enabled = False
    bank_buttons.clear()
    refresh_task_buttons()


def open_bank(contract=None):
    """Okienko banku: wybór kwoty pożyczki, umowa do podpisania, spłata."""
    global bank_open, bank_contract
    close_shop(); close_install(); close_neighbour(send_home=False); close_wash()
    bank_open = True
    bank_contract = contract
    refresh_task_buttons()
    for b in bank_buttons:
        b.enabled = False
    bank_buttons.clear()

    def btn(text, y, col, action=None, h=0.06):
        b = Button(text=text, scale=(0.58, h), position=(0, y), color=col,
                   text_color=color.white,
                   on_click=action if action else (lambda: None))
        bank_buttons.append(b)
        return b

    if contract is not None:
        offer = loan_offer(contract)
        btn("UMOWA POŻYCZKI — przeczytaj przed podpisaniem", 0.38,
            color.rgb32(18, 70, 52))
        terms = (f"Kwota pożyczki: {offer['amount']} zł\n"
                 f"Oprocentowanie: 10% łącznie (koszt {offer['cost']} zł)\n"
                 f"Do spłaty razem: {offer['total']} zł\n"
                 f"Rata: {offer['installment']} zł co dzień gry "
                 f"(dzień gry = 3 minuty)\n"
                 f"Termin spłaty: {offer['term_days']} dni gry\n"
                 "Po terminie odsetki karne +2% dziennie, a bank zabiera "
                 "część kasy z konta.")
        btn(terms, 0.24, color.dark_gray, h=0.20)
        btn("Podpisz umowę", 0.09, color.rgb32(38, 110, 60),
            lambda: sign_loan(contract))
        btn("Nie, rezygnuję", 0.02, color.rgb32(140, 50, 50),
            lambda: open_bank())
        bank_say("Oto umowa. Podpisujesz?")
        return

    btn("BANK — okienko pożyczek", 0.38, color.rgb32(18, 70, 52))
    if state.has_loan:
        overdue = " PO TERMINIE!" if state.loan_seconds_left <= 0 else ""
        btn(f"Twoja pożyczka: do spłaty {state.loan_remaining} zł, "
            f"rata {state.loan_installment} zł/dzień, "
            f"termin za {state.loan_days_left} dni gry{overdue}",
            0.315, color.dark_gray, h=0.07)
        btn(f"Spłać ratę ({state.loan_installment} zł)", 0.235,
            color.rgb32(38, 110, 60),
            lambda: repay_bank(state.loan_installment))
        btn(f"Spłać całość ({state.loan_remaining} zł)", 0.165,
            color.rgb32(52, 100, 170), lambda: repay_bank(None))
        btn("Nowa pożyczka: najpierw spłać obecną", 0.095,
            color.rgb32(80, 80, 88))
    else:
        btn(f"Zdolność kredytowa (poziom {state.level}): "
            f"limit {loan_limit(state.level)} zł. Wybierz kwotę:",
            0.315, color.dark_gray, h=0.07)
        y = 0.235
        for amount in LOAN_AMOUNTS:
            offer = loan_offer(amount)
            if amount <= loan_limit(state.level):
                btn(f"Pożycz {amount} zł (do spłaty {offer['total']} zł, "
                    f"rata {offer['installment']} zł/dzień)", y,
                    color.rgb32(38, 110, 60),
                    lambda a=amount: open_bank(contract=a))
            else:
                btn(f"Pożycz {amount} zł — za mały poziom "
                    f"(limit {loan_limit(state.level)} zł)", y,
                    color.rgb32(80, 80, 88))
            y -= 0.07
    btn("Zamknij (E)", 0.02, color.rgb32(60, 60, 72), close_bank, h=0.05)
    bank_say("Dzień dobry! Pożyczka czy spłata?")


def sign_loan(amount):
    ok, msg = state.take_loan(amount)
    show_message(msg, 8)
    bank_say("Umowa podpisana, pieniądze na koncie!" if ok else msg)
    if ok:
        persist()
    refresh_hud()
    open_bank()


def repay_bank(amount):
    ok, msg = state.repay_loan(amount)
    show_message(msg, 7)
    bank_say("Dziękujemy za wpłatę!" if ok else msg)
    if ok:
        persist()
    refresh_hud()
    open_bank()


def near_bank_window():
    """Przy ladzie W ŚRODKU banku (nie przez ścianę z zewnątrz)."""
    pos = player["root"].position
    return (on_foot and inside_bank()
            and dist2d(pos, bank_clerk["pos"]) < 3.4)


def inside_bank():
    pos = player["root"].position
    return (abs(pos.x - BANK.x) < 7.6 and BANK.z - 5.2 < pos.z < BANK.z + 5.5)


def near_bank_door():
    return on_foot and dist2d(player["root"].position, bank_clerk["door"]) < 4.5


def near_bank():
    return dist2d(car.position, BANK) < 14


def near_car_wash():
    return dist2d(car.position, CAR_WASH) < 11


def near_wash_machine():
    return on_foot and dist2d(player["root"].position, wash_machine["pos"]) < 3.6


def near_neighbour_door():
    if not on_foot:
        return None
    for i in range(len(NEIGHBOURS)):
        if dist2d(player["root"].position, neighbour_door_pos(i)) < 4.2:
            return i
    return None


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
    if action_anim:
        return
    need = HAZARDS[state.stuck_kind]["tool"]
    if need in state.tools:
        tool = need
    else:  # ma tylko złą łopatę albo żadnej — gra powie, co trzeba
        tool = next((t for t in ("lopata_snieg", "szpadel") if t in state.tools), None)
    place_player_beside_car()       # wysiadasz i kopiesz łopatą przy aucie
    face_player_towards(car.position)
    label = ("Odkopujesz auto łopatą do śniegu..." if need == "lopata_snieg"
             else "Wykopujesz auto szpadlem z błota...")
    def dug():
        ok, msg = state.dig_out(tool)
        show_message(msg, 5)
        if ok and not state.stuck_kind:
            persist()
        refresh_hud()
    start_action("kopanie", tool or need, label, 1.6, dug)


def interact():
    if action_anim:
        show_message("Poczekaj, aż skończysz tę czynność...", 2.5)
        return
    if state.stuck_kind:
        dig_attempt()
        return
    if neighbour_open is not None:
        close_neighbour()
        return
    if wash_open:
        close_wash()
        return
    if bank_open:
        close_bank()
        return
    if energy_open:
        close_energy()
        return
    if checkout_open:
        close_checkout()
        return
    if shop_open:
        close_shop()
        return
    if install_open:
        return
    if on_foot:
        # pieszo: automat myjni, drzwi sąsiada, praca przy domu
        if near_wash_machine():
            open_wash()
            return
        if near_bank_window():
            face_player_towards(bank_clerk["pos"])
            open_bank()
            return
        if near_fuel_pump():
            if state.is_electric:
                show_message("To elektryk! Benzyny nie tankujesz — jedź na "
                             "ładowarkę EV (zielona wiata na wschodzie).", 6)
            else:
                open_energy("fuel")
            return
        if near_charger_stand():
            if not state.is_electric:
                show_message("Grat jest na benzynę! Jedź na stację benzynową "
                             "(czerwona wiata). Ładowarka jest dla elektryków.", 6)
            else:
                open_energy("charge")
            return
        if near_build_car():
            assemble_next_stage()
            return
        if near_checkout():
            open_checkout()
            return
        shelf = near_shelf_item()
        if shelf is not None:
            take_from_shelf(shelf)
            return
        if inside_shop():
            show_message("Mega sklep: podejdź do półki działu i naciśnij E, "
                         "żeby wziąć część. Potem idź do KASY. Wyjście bez "
                         "płacenia = kradzież, alarm i komornik!", 7)
            return
        ni = near_neighbour_door()
        if ni is not None:
            neighbour_interact(ni)
            return
        if active_neighbour_job and visit and visit.stage == "watching":
            neighbour_interact(active_neighbour_job["house"])
            return
        if dist2d(player["root"].position, car.position) < 4.5:
            show_message("Naciśnij F, żeby wsiąść do auta.", 3.5)
            return
        show_message("Podejdź pieszo do automatu myjni, drzwi sąsiada, "
                     "drzwi banku (wejdź do środka do lady), dystrybutora "
                     "albo ładowarki i naciśnij E. Do auta wsiadasz F.", 4)
        return
    # w aucie
    if near_shop():
        if state.tutorial_step == 0:
            state.tutorial_step = 1
            persist(); refresh_hud()
        open_shop()
        return
    if near_garage():
        if not state.workbench_placed:
            place_workbench_anim()
            return
        if state.phase == "return" and state.current_task:
            open_install()
            return
        show_message("Garaż: wybierz zadanie z listy po prawej. "
                     "C — przesiądź się na inne auto, F — wysiądź.", 4)
        return
    if near_bank():
        show_message("Bank: wysiądź z auta klawiszem F, wejdź pieszo przez "
                     "automatyczne drzwi do środka i podejdź do lady (E) — "
                     "pożyczka albo spłata.", 5)
        return
    if near_car_wash():
        show_message("Myjnia: wysiądź z auta klawiszem F i podejdź pieszo "
                     "do automatu płatniczego (E).", 5)
        return
    if near_fuel_station():
        show_message("Stacja benzynowa: wysiądź (F) i podejdź do dystrybutora "
                     "(E) — tankowanie pistoletem 6,50 zł/l, karta/gotówka.", 6)
        return
    if near_charger():
        show_message("Ładowarka EV: wysiądź (F) i podejdź do stanowiska (E) — "
                     "podłącz kabel, 1,80 zł/kWh, karta/gotówka.", 6)
        return
    if near_neighbour() is not None:
        show_message("Dom sąsiada: wysiądź z auta klawiszem F, podejdź "
                     "pieszo do drzwi i zapukaj (E).", 5)
        return
    show_message("Podjedź do sklepu, garażu, myjni, banku, stacji, ładowarki albo domu sąsiada.", 3.5)


def place_workbench_anim():
    """Stawianie stołu warsztatowego: gracz wysiada, wnosi stół do garażu
    i przykręca go (animacja z paskiem postępu)."""
    if not state.has_workbench:
        ok, msg = state.place_workbench()
        show_message(msg, 6)
        refresh_hud(); refresh_task_buttons()
        return
    place_player_beside_car()
    face_player_towards(Vec3(GARAGE.x - 5.6, 0, GARAGE.z - 4.5))
    workbench.enabled = True
    workbench.position = Vec3(GARAGE.x - 2.5, 0, GARAGE.z + 2.5)

    def placed():
        workbench.position = Vec3(GARAGE.x - 5.6, 0, GARAGE.z - 4.5)
        ok, msg = state.place_workbench()
        show_message(msg, 6)
        if ok:
            persist()
        refresh_hud(); refresh_task_buttons()
    start_action("stol", "srubokret",
                 "Wnosisz i przykręcasz stół warsztatowy...", 2.0, placed)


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
    global reset_armed, mouse_released
    if key in ("v", "f5"):
        toggle_camera_view()
    elif key == "left mouse down" and view_mode == VIEW_FPP \
            and mouse_released and not any_menu_open():
        mouse_released = False      # kliknięcie łapie myszkę z powrotem
        update_mouse_lock()
    elif key == "e":
        interact()
    elif key == "i":
        start_engine()
    elif key in ("1", "2", "3", "4"):
        set_gear({"1": "P", "2": "R", "3": "N", "4": "D"}[key])
    elif key == "scroll up":
        scroll_gear(1)
    elif key == "scroll down":
        scroll_gear(-1)
    elif key == "z":
        globals()["indicator"] = None if indicator == "left" else "left"
        show_message("Kierunkowskaz lewy " + ("włączony." if indicator else "wyłączony."), 2.5)
    elif key == "x":
        globals()["indicator"] = None if indicator == "right" else "right"
        show_message("Kierunkowskaz prawy " + ("włączony." if indicator else "wyłączony."), 2.5)
    elif key == "l":
        globals()["lights_on"] = not lights_on
        show_message("Światła " + ("włączone." if lights_on else "wyłączone."), 2.5)
    elif key == "q":
        globals()["indicator"] = None if indicator == "left" else "left"
        show_message("Kierunkowskaz lewy " + ("włączony." if indicator else "wyłączony."), 2.5)
    elif key == "k":
        car.hood_target = -52 if car.hood_target == 0 else 0.0
        show_message("Maska " + ("otwarta — widać silnik!" if car.hood_target
                                 else "zamknięta."), 3)
    elif key == "t":
        car.trunk_target = 48 if car.trunk_target == 0 else 0.0
        show_message("Bagażnik " + ("otwarty!" if car.trunk_target else "zamknięty."), 3)
    elif key == "g":
        play_sound("beep.wav")
        show_message("PIIIP! Klakson!", 2)
    elif key == "y":
        globals()["wipers_on"] = not wipers_on
        show_message("Wycieraczki " + ("pracują." if wipers_on else "wyłączone."), 2.5)
    elif key == "b":
        globals()["seatbelt_on"] = not seatbelt_on
        show_message("Pasy " + ("zapięte. Bezpiecznej jazdy!" if seatbelt_on
                               else "odpięte — kontrolka pasów świeci!"), 3)
    elif key == "f":
        toggle_foot()
    elif key == "j":
        if state.conversion_id:
            ok, msg = state.conversion_job()
            show_message(msg, 6)
            if ok:
                persist()
            refresh_hud()
        elif delivery_target is not None:
            start_delivery()
        else:
            ok, msg = state.complete_contract()
            show_message(msg, 7)
            if ok:
                persist()
            refresh_hud()
    elif key == "h":
        if state.energy_pct() <= 0:
            ok, msg = state.emergency_energy()
        else:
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
        if on_foot:
            show_message("Najpierw wsiądź do auta (F przy aucie).", 3.5)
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
        elif bank_open:
            close_bank()
        elif energy_open:
            close_energy()
        elif checkout_open:
            close_checkout()
        elif neighbour_open is not None:
            close_neighbour()
        elif install_open:
            show_message("Dokończ montaż — wybierz dobre narzędzie do każdego kroku.", 4)
        elif view_mode == VIEW_FPP and mouse.locked:
            mouse_released = True   # Esc najpierw zwalnia myszkę
            update_mouse_lock()
            show_message("Myszka zwolniona. Kliknij w grę, żeby rozglądać się "
                         "dalej, albo Esc jeszcze raz = wyjście.", 5)
        else:
            persist()
            application.quit()


cam_pos = Vec3(GARAGE.x - 0.44, 1.34, GARAGE.z + 1.18)  # fotel kierowcy (FPP)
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
    global dirt_timer, player_heading, wash_running
    global active_neighbour_job, current_steer
    frame_count += 1
    dt = min(time.dt, 0.05)
    if message_timer > 0:
        message_timer -= dt
        if message_timer <= 0:
            hud_message.text = ""
    # --- jazda
    if (not on_foot and not action_anim and not shop_open and not install_open
            and neighbour_open is None and not wash_open and not bank_open
            and not energy_open and not SCREENSHOT):
        stats = state.car_stats()
        hazard = hazard_at(car.position)
        accel = 0
        # automat P R N D: bez D auto nie jedzie do przodu, bez R nie cofa;
        # silnik musi być włączony przyciskiem START (I)
        if held_keys["w"] or held_keys["up arrow"]:
            if gear_allows_drive(gear, engine_on, True):
                accel = stats["accel"]
            elif frame_count % 90 == 0:
                show_message("Auto nie jedzie! Włącz silnik (I) i bieg D (4)." 
                             if not engine_on else
                             f"Bieg {gear}: do przodu jedziesz tylko na D (4).", 3)
        if held_keys["s"] or held_keys["down arrow"]:
            if gear_allows_drive(gear, engine_on, False):
                accel = -11
            elif car.speed > 1:
                accel = -14          # hamowanie pedałem hamulca
            elif frame_count % 90 == 0:
                show_message("Cofasz tylko na biegu R (2) i włączonym silniku (I).", 3)
        if gear == "P":
            car.speed *= max(0, 1 - 6 * dt)   # parkowanie trzyma auto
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
        current_steer += (steer - current_steer) * min(1, dt * 7)
        if abs(car.speed) > 0.4:
            car.heading += steer * 52 * dt * (1 if car.speed > 0 else -1) \
                * min(1, abs(car.speed) / 9)
        move = car.forward() * car.speed * dt
        car.root.position += move
        # paliwo/bateria schodzą od jazdy; elektryk odzyskuje przy hamowaniu
        if engine_on and abs(car.speed) > 0.5:
            braking = bool(held_keys["space"] or held_keys["s"])
            warn = state.drive_energy(abs(car.speed) * dt, abs(car.speed) * 3.6,
                                      braking=braking)
            if warn:
                show_message(warn, 7)
                persist(); refresh_hud()
            if state.energy_pct() <= 0:
                globals()["engine_on"] = False
                show_message("Auto staje — brak energii! Pomoc drogowa: H.", 7)
        # grat czasem gaśnie na postoju (po naprawie silnika już nie)
        if engine_on and state.current_car == "grat" \
                and "naprawa_silnika" not in state.upgrades \
                and abs(car.speed) < 1:
            globals()["stall_timer"] = stall_timer + dt
            if stall_timer > 25 and random.random() < 0.01:
                globals()["stall_timer"] = 0.0
                globals()["engine_on"] = False
                show_message("Grat zgasł! Odpal jeszcze raz przyciskiem START (I). "
                             "Naprawa silnika w sklepie pomoże.", 6)
        else:
            globals()["stall_timer"] = 0.0
        # kolizje z budynkami (AABB, wypchnięcie)
        for cx, cz, hw, hd in colliders + car_only_colliders:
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
        car.steer_angle = current_steer * 32   # przednie koła skręcają
        car.sync()
        for w in car.wheels:
            w.rotation_x += car.speed * dt * 130   # koła kręcą się przy jeździe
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
    # --- chodzenie pieszo WASD (myjnia, sąsiedzi, garaż)
    if on_foot and not SCREENSHOT:
        walking = False
        if (not action_anim and not shop_open and not install_open
                and neighbour_open is None and not wash_open and not bank_open
                and not (visit and visit.busy)):
            move = 0
            if held_keys["w"] or held_keys["up arrow"]:
                move = 4.6
            if held_keys["s"] or held_keys["down arrow"]:
                move = -3.2
            if view_mode == VIEW_FPP:
                # FPP: myszka obraca postać, A/D = krok w bok (strafe)
                side = Vec3(math.cos(math.radians(player_heading)), 0,
                            -math.sin(math.radians(player_heading)))
                strafe = 0
                if held_keys["d"] or held_keys["right arrow"]:
                    strafe += 3.8
                if held_keys["a"] or held_keys["left arrow"]:
                    strafe -= 3.8
                if move or strafe:
                    player["root"].position += player_forward() * move * dt
                    player["root"].position += side * strafe * dt
                    walking = True
            else:
                # widok zza postaci: A/D obraca postać, jak dotychczas
                if held_keys["a"] or held_keys["left arrow"]:
                    player_heading -= 130 * dt
                if held_keys["d"] or held_keys["right arrow"]:
                    player_heading += 130 * dt
                if move:
                    player["root"].position += player_forward() * move * dt
                    walking = True
            player["root"].x = max(-78, min(84, player["root"].x))
            player["root"].z = max(-40, min(40, player["root"].z))
            # kolizje pieszo ze ścianami budynków (bank, garaż, domy...)
            for cx, cz, hw, hd in colliders:
                dx, dz = player["root"].x - cx, player["root"].z - cz
                if abs(dx) < hw + 0.38 and abs(dz) < hd + 0.38:
                    push_x = hw + 0.38 - abs(dx)
                    push_z = hd + 0.38 - abs(dz)
                    if push_x < push_z:
                        player["root"].x = cx + (hw + 0.38) * (1 if dx >= 0 else -1)
                    else:
                        player["root"].z = cz + (hd + 0.38) * (1 if dz >= 0 else -1)
            player["root"].rotation_y = player_heading
        if not action_anim:
            animate_person(player, frame_count * dt, walking=walking)
    update_action(dt)
    update_visit(dt, frame_count * 0.016)
    # drzwi auta, brama garażu i drzwi sklepu otwierają się płynnie
    car.door_pivot.rotation_y += (car.door_target - car.door_pivot.rotation_y) \
        * min(1, dt * 6)
    car.hood_pivot.rotation_x += (car.hood_target - car.hood_pivot.rotation_x) \
        * min(1, dt * 5)
    car.trunk_pivot.rotation_x += (car.trunk_target - car.trunk_pivot.rotation_x) \
        * min(1, dt * 5)
    if wipers_on:
        sweep = math.sin(frame_count * 0.09) * 52
        for wiper in car.wipers:
            wiper.rotation_z = sweep
    car.light_beams.enabled = lights_on
    car.led_strip.color = (color.rgb32(230, 248, 255) if lights_on
                           else color.rgb32(190, 225, 255))
    if garage_gate["e"] is not None:
        gate_open = 1.0 if dist2d(car.position, GARAGE) < 17 else 0.0
        garage_gate["open01"] += (gate_open - garage_gate["open01"]) * min(1, dt * 2.2)
        garage_gate["e"].y = garage_gate["closed_y"] + garage_gate["open01"] * 4.4
    shop_near = (dist2d(car.position, SHOP) < 13 or shop_open
                 or (on_foot and dist2d(player["root"].position,
                                        Vec3(SHOP.x, 0, -14)) < 5))
    for d in shop_doors:
        goal = d["closed_x"] + (d["side"] * 3.4 if shop_near else 0)
        d["e"].x += (goal - d["e"].x) * min(1, dt * 4)
    # automatyczne drzwi banku: rozsuwają się, gdy gracz pieszo podchodzi
    bank_door_near = bool(on_foot and bank_clerk
                          and dist2d(player["root"].position,
                                     bank_clerk["door"]) < 4.2)
    for d in bank_doors:
        goal = d["closed_x"] + (d["side"] * 1.78 if bank_door_near else 0)
        d["e"].x += (goal - d["e"].x) * min(1, dt * 5)
    if wash_running > 0:            # szczotki myjni się kręcą
        for brush in wash_brushes:
            brush.rotation_y += 260 * dt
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
    if not chase_active:   # podczas pościgu policja jedzie za złodziejem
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
    energy = (f"Bateria {state.battery_pct:.0f}% • zasięg {state.range_km()} km"
              if state.is_electric else
              f"Paliwo {state.fuel_liters:.0f} l • zasięg {state.range_km()} km")
    hud_speed.text = (f"{int(kmh)} km/h  bieg {gear}"
                      f"{' • silnik ON' if engine_on else ' • START: I'}\n"
                      f"limit {SPEED_LIMIT_KMH} km/h\n{energy}")
    hud_speed.color = color.red if kmh > SPEED_LIMIT_KMH + 5 else color.white
    # --- bank: upływ czasu pożyczki (raty, termin, odsetki karne)
    for msg in state.loan_due(dt):
        show_message(msg, 8)
        bank_say(msg)
        persist(); refresh_hud()
    if bank_clerk:
        bubble = bank_clerk["bubble"]
        bubble["root"].look_at(camera.position)
        dist = (camera.position - bubble["root"].position).length()
        bubble["root"].scale = max(0.42, min(1.0, dist / 10))
        animate_person(bank_clerk["person"], frame_count * 0.016)
    # --- sąsiedzi: cooldowny i zakupy (sklep -> powrót)
    for i in list(neighbour_cooldown):
        neighbour_cooldown[i] = max(0.0, neighbour_cooldown[i] - dt)
    for i in list(donation_cooldown):
        donation_cooldown[i] = max(0.0, donation_cooldown[i] - dt)
    for i in list(work_answer):
        has, left = work_answer[i]
        work_answer[i] = (has, max(0.0, left - dt))
    if active_neighbour_job and active_neighbour_job["stage"] == "shop" and near_shop():
        active_neighbour_job["stage"] = "return"
        show_message("Zakupy kupione! Wróć do sąsiada i naciśnij E przy jego domu.", 6)
    # podpowiedź E
    if state.stuck_kind:
        need = HAZARDS[state.stuck_kind]["tool"]
        hud_prompt.text = (f"ZAKOPANY ({HAZARDS[state.stuck_kind]['name']}) — "
                           f"E: kop łopatą ({state.dig_progress}/4) • H: pomoc drogowa")
    elif action_anim:
        hud_prompt.text = action_anim["label"]
    elif shop_open or install_open or neighbour_open is not None or wash_open or bank_open or energy_open or checkout_open:
        hud_prompt.text = ""
    elif on_foot and near_checkout():
        hud_prompt.text = ("E — KASA: zapłać kartą albo gotówką za niesioną część"
                           if carried_item else "E — KASA (najpierw weź część z półki)")
    elif on_foot and near_shelf_item() is not None:
        _item = near_shelf_item()
        hud_prompt.text = (f"E — weź z półki: {_item['name']} ({_item['price']} zł) "
                           f"[{_item['dept']}]")
    elif carried_item:
        _name, _price = shelf_item_info(carried_item)
        hud_prompt.text = (f"Niesiesz {_name} ({_price} zł) — idź do KASY! "
                           "Wyjście bez płacenia = KRADZIEŻ!")
    elif on_foot and near_fuel_pump():
        hud_prompt.text = "E — DYSTRYBUTOR: tankowanie pistoletem 6,50 zł/l"
    elif on_foot and near_charger_stand():
        hud_prompt.text = "E — ŁADOWARKA EV: podłącz kabel, 1,80 zł/kWh"
    elif on_foot and near_build_car():
        stage = state.next_build_stage()
        hud_prompt.text = (f"E — montuj etap budowy: {BUILD_STAGE_NAMES[stage]}"
                           if stage else "Auto od zera gotowe! C w garażu = wsiądź")
    elif on_foot and near_bank_window():
        hud_prompt.text = "E — OKIENKO BANKU: pożyczka albo spłata"
    elif on_foot and near_wash_machine():
        hud_prompt.text = (f"E — AUTOMAT MYJNI: program {CAR_WASH_PRICE} zł / "
                           f"premium {CAR_WASH_PREMIUM_PRICE} zł, karta albo gotówka")
    elif on_foot and near_neighbour_door() is not None:
        hud_prompt.text = "E — zapukaj do drzwi sąsiada (puk, puk!)"
    elif on_foot:
        hud_prompt.text = "WASD — chodzenie • F przy aucie — wsiądź"
    elif near_shop():
        hud_prompt.text = "E — otwórz sklep (drzwi same się otwierają)"
    elif near_garage() and not state.workbench_placed and state.has_workbench:
        hud_prompt.text = "E — postaw stół warsztatowy w garażu"
    elif near_garage() and state.phase == "return":
        hud_prompt.text = "E — zacznij montaż w garażu"
    elif near_fuel_station():
        hud_prompt.text = "F — wysiądź i tankuj pistoletem przy dystrybutorze"
    elif near_charger():
        hud_prompt.text = "F — wysiądź i podłącz kabel ładowarki"
    elif near_bank():
        hud_prompt.text = "F — wysiądź z auta i wejdź do banku przez drzwi"
    elif near_car_wash():
        hud_prompt.text = "F — wysiądź z auta i idź do automatu myjni"
    elif near_neighbour() is not None:
        hud_prompt.text = "F — wysiądź z auta i zapukaj do drzwi sąsiada"
    else:
        hud_prompt.text = ""
    # minimapa
    dot_car.position = to_map(car.position)
    dot_police.position = to_map(police.position)
    for dot, (nx, nz) in zip(dot_neighbours, NEIGHBOURS):
        dot.position = to_map(Vec3(nx, 0, nz))
    dot_shop.position = to_map(SHOP)
    dot_wash.position = to_map(CAR_WASH)
    dot_bank.position = to_map(BANK)
    dot_fuel.position = to_map(FUEL_STATION)
    dot_charger.position = to_map(CHARGER)
    dot_garage.position = to_map(GARAGE)
    if target is not None:
        dot_target.enabled = True
        dot_target.position = to_map(target)
    else:
        dot_target.enabled = False
    # --- mega sklep: niesiona część, kradzież, pościg, komornik
    if carried_item and on_foot:
        fwd = player_forward()
        carry_crate.position = (player["root"].position + fwd * 0.75
                                + Vec3(0, 1.05, 0))
        carry_crate.rotation_y = player_heading
        if not inside_shop():
            trigger_steal()
    if alarm_light is not None:
        alarm_light.color = (color.rgb32(255, 40, 40)
                             if chase_active and int(frame_count / 8) % 2 == 0
                             else color.rgb32(120, 30, 30))
    if shop_cashier:
        bubble = shop_cashier["bubble"]
        bubble["root"].look_at(camera.position)
        animate_person(shop_cashier["person"], frame_count * 0.016)
    if chase_active and not SCREENSHOT:
        target_pos = player["root"].position if on_foot else car.position
        chase_speed = 12 + state.wanted_level * 2.2
        to_target = target_pos - police.position
        dist_police = math.hypot(to_target.x, to_target.z)
        if dist_police > 0.1:
            police.root.position += Vec3(to_target.x / dist_police, 0,
                                         to_target.z / dist_police) \
                * chase_speed * dt
            police.heading = math.degrees(math.atan2(to_target.x, to_target.z))
        if dist_police < 3.6:
            globals()["chase_active"] = False
            car.speed = 0
            ok, msg = state.bailiff_seizure()
            show_message(msg, 12)
            persist(); refresh_hud()
        elif dist_police > 48:
            globals()["chase_escape_timer"] = chase_escape_timer + dt
            if chase_escape_timer > 6:
                globals()["chase_active"] = False
                ok, msg = state.escape_police()
                show_message(msg, 10)
                persist(); refresh_hud()
        else:
            globals()["chase_escape_timer"] = 0.0
    update_gauges(dt)
    # --- kamera: domyślnie FPP, V/F5 przełącza na widok zza auta/postaci
    global cam_pos, snap_camera
    update_look(dt)
    update_mouse_lock()
    apply_fpp_visibility()
    car.steering.rotation = (-18, 0, current_steer * 115)
    if SCREENSHOT and not str(SCREENSHOT).startswith("fpp"):
        pass  # kamera ustawiona w trybie zrzutu
    elif view_mode == VIEW_FPP:
        if on_foot:
            # oczy postaci: nie widać własnego ciała, widać ręce z narzędziem
            eye = (player["root"].position + player_forward() * 0.08
                   + Vec3(0, 1.78, 0))
            yaw = player_heading
            pitch = look_pitch
            if action_anim:      # przy czynności patrzysz trochę w dół na ręce
                pitch = pitch * 0.35 - 13
        else:
            # fotel kierowcy: maska, deska rozdzielcza i kierownica przed tobą
            side = Vec3(math.cos(math.radians(car.heading)), 0,
                        -math.sin(math.radians(car.heading)))
            eye = (car.position + side * -0.44 + car.forward() * -0.38
                   + Vec3(0, 1.50 + car.body.y + car.root.y, 0))
            yaw = car.heading + look_yaw
            pitch = look_pitch
        if snap_camera:
            cam_pos = eye
            snap_camera = False
        else:
            # szybkie podążanie: płynne wsiadanie/wysiadanie, bez opóźnienia jazdy
            cam_pos = cam_pos + (eye - cam_pos) * min(1, dt * 24)
        camera.position = cam_pos
        a, p = math.radians(yaw), math.radians(pitch)
        look_dir = Vec3(math.sin(a) * math.cos(p), math.sin(p),
                        math.cos(a) * math.cos(p))
        camera.look_at(cam_pos + look_dir * 12)
    elif install_open:
        desired = Vec3(GARAGE.x + 2, 3.4, GARAGE.z + 10)
        look = Vec3(GARAGE.x, 1, GARAGE.z)
        cam_pos = cam_pos + (desired - cam_pos) * min(1, dt * 4)
        camera.position = cam_pos
        camera.look_at(look)
    elif on_foot:
        desired = player["root"].position - player_forward() * 7.5 + Vec3(0, 4.2, 0)
        cam_pos = cam_pos + (desired - cam_pos) * min(1, dt * 3.5)
        camera.position = cam_pos
        camera.look_at(player["root"].position + player_forward() * 4 + Vec3(0, 1.4, 0))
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
def setup_visit_scene(i, line):
    """Scena podglądu: gracz pieszo przy drzwiach, drzwi otwarte, sąsiad
    na zewnątrz macha, chmurka z tekstem nad głową."""
    global visit, visit_house, on_foot, player_heading
    visit = NeighbourVisit(i)
    visit_house = i
    visit.stage = "talking"
    visit.line = line
    actor = neighbour_actors[i]
    actor["door_angle"] = -105 * neighbour_front(i)
    actor["door_pivot"].rotation_y = actor["door_angle"]
    door = neighbour_door_pos(i)
    person = actor["person"]
    person["root"].enabled = True
    person["root"].position = Vec3(door.x + 1.2, 0,
                                   door.z + neighbour_front(i) * 2.6)
    person["root"].rotation_y = 180 if neighbour_front(i) < 0 else 0
    actor["wave_until"] = 9999
    animate_person(person, 0.35, walking=False, wave=True)
    on_foot = True
    player["root"].enabled = True
    player["root"].position = Vec3(door.x - 1.4, 0,
                                   door.z + neighbour_front(i) * 3.4)
    face_player_towards(person["root"].position)
    bubble = actor["bubble"]
    bubble["root"].position = person["root"].position + Vec3(0, 3.15, 0)
    set_bubble(bubble, line)


def setup_wash_scene():
    """Scena podglądu: gracz pieszo przy automacie myjni z kartą w ręce,
    menu automatu (program + płatność kartą/gotówką)."""
    global on_foot
    on_foot = True
    player["root"].enabled = True
    mp = wash_machine["pos"]
    player["root"].position = Vec3(mp.x + 0.4, 0, mp.z + 2.0)
    face_player_towards(mp)
    show_tool("karta")
    player["arm_r"].rotation_x = -88
    open_wash()
    choose_wash_program(False)
    show_message("Automat myjni: wybierz program i zapłać kartą albo gotówką.", 9)


def setup_screenshot(kind):
    global cam_pos, install_open, selected_tool, view_mode, look_yaw, look_pitch
    global current_steer, snap_camera
    # stare podglądy pokazują widok zza auta/postaci, fpp-* widok z oczu
    view_mode = VIEW_FPP if kind.startswith("fpp") else VIEW_THIRD
    snap_camera = True
    if kind.startswith("fpp"):
        for b in task_buttons:
            b.enabled = False
        task_buttons.clear()
    if kind == "fpp-auto":
        state.workbench_placed = True
        state.tutorial_step = 5
        state.phase = "go_shop"
        state.current_task = "plug"
        car.root.position = Vec3(14, 0, 1)
        car.heading = 88
        car.speed = 14
        car.sync()
        current_steer = 0.18
        look_yaw = -7
        look_pitch = 0
        refresh_hud()
        hud_speed.text = f"50 km/h\nlimit {SPEED_LIMIT_KMH} km/h"
        show_message("Widok FPP z fotela kierowcy: maska, deska i kierownica. "
                     "Rozglądasz się myszką, V/F5 zmienia widok.", 9)
    elif kind in ("fpp-sasiad", "fpp-pieszo"):
        # rozmowa z sąsiadem z kamery pierwszej osoby + opcje dialogu
        state.workbench_placed = True
        state.tutorial_step = 5
        state.phase = "choose"
        state.tools = list(TOOLS)
        car.root.position = Vec3(-21, 0, 8)
        car.heading = 65
        car.sync()
        refresh_hud()
        setup_visit_scene(0, "Cześć! Jestem Pan Marek. W czym mogę pomóc?")
        person = neighbour_actors[0]["person"]
        player["root"].position = Vec3(-32.2, 0, 7.2)
        face_player_towards(person["root"].position)
        d = player["root"].position - person["root"].position
        person["root"].rotation_y = math.degrees(math.atan2(d.x, d.z))
        animate_person(person, 0.35, walking=False, wave=True)
        player["arm_r"].rotation_x = -70     # ręka gracza w kadrze FPP
        globals()["player_heading"] = player_heading + 23
        player["root"].rotation_y = player_heading
        look_pitch = 6
        open_neighbour(0)                    # opcje: auto / praca / darowizna
        show_message("Rozmowa z sąsiadem w FPP: wybierz pytanie z przycisków.",
                     9)
    elif kind == "fpp-bank":
        # bank z kamery pierwszej osoby: szyld, okienko, pracownik, menu
        state.workbench_placed = True
        state.tutorial_step = 5
        state.phase = "choose"
        state.level = 3
        state.tools = list(TOOLS)
        car.root.position = Vec3(-19, 0, -8)
        car.heading = 100
        car.sync()
        refresh_hud()
        globals()["on_foot"] = True
        player["root"].enabled = True
        player["root"].position = Vec3(BANK.x - 1.5, 0, BANK.z + 12.5)
        face_player_towards(Vec3(BANK.x, 0, BANK.z + 2.6))
        look_pitch = 7
        for d in bank_doors:   # drzwi rozsunięte, bo gracz stoi blisko
            d["e"].x = d["closed_x"] + d["side"] * 1.78
        show_message("Bank-budynek w FPP: szyld BANK, witryny, automatyczne "
                     "drzwi. Wejdź do środka do lady (E).", 9)
    elif kind in ("bank", "fpp-bank-srodek", "kolo", "grat", "fpp-grat",
                  "fpp-elektryk", "wsiadanie", "stacja", "ladowarka",
                  "przerobki", "budowa", "auto-grat", "auto-teslo",
                  "auto-pickup", "auto-porsze", "fpp-teslo", "fpp-pickup",
                  "fpp-porsze", "fpp-sklep", "kasa", "komornik", "detal-przod",
                  "detal-wnetrze"):
        state.workbench_placed = True
        state.has_workbench = True
        state.tutorial_step = 5
        state.phase = "choose"
        state.level = 6
        state.money = 9000
        state.tools = list(TOOLS)
        globals()["engine_on"] = True
        globals()["gear"] = "D"
        globals()["seatbelt_on"] = True
        globals()["lights_on"] = True
        refresh_hud()
        if kind == "bank":
            car.root.position = Vec3(BANK.x - 9, 0, BANK.z + 12)
            car.heading = 70
            car.sync(); refresh_hud()
            camera.position = Vec3(BANK.x - 15, 6.5, BANK.z + 24)
            camera.look_at(Vec3(BANK.x, 2.5, BANK.z))
            show_message("Bank to prawdziwy budynek z drzwiami automatycznymi, "
                         "witrynami i szyldem BANK. Wejdź pieszo (F+E).", 9)
        elif kind == "fpp-bank-srodek":
            car.root.position = Vec3(BANK.x - 9, 0, BANK.z + 12)
            car.heading = 70
            car.sync(); refresh_hud()
            globals()["on_foot"] = True
            player["root"].enabled = True
            player["root"].position = Vec3(bank_clerk["pos"][0], 0,
                                           bank_clerk["pos"][2] + 2.6)
            face_player_towards(Vec3(bank_clerk["pos"][0], 0,
                                     bank_clerk["pos"][2] - 2))
            look_pitch = 4
            open_bank()
            show_message("W środku banku: lada, okienko kasowe, pracownik, "
                         "poczekalnia i plakat pożyczki. E przy ladzie.", 9)
        elif kind in ("kolo", "grat", "auto-grat", "auto-teslo", "auto-pickup",
                      "auto-porsze", "wsiadanie"):
            model = {"auto-teslo": "volt", "auto-pickup": "pickup",
                     "auto-porsze": "gt"}.get(kind, "grat")
            state.current_car = model
            state.owned_cars = [model]
            state.car_color = {"grat": "szary", "volt": "czerwony",
                               "pickup": "niebieski", "gt": "zolty"}[model]
            state.car_dirty = model == "grat"
            car.root.position = Vec3(0, 0, 0)
            car.heading = 35
            car.steer_angle = 24
            car.sync(); refresh_hud()
            if kind == "kolo":
                camera.position = Vec3(-3.4, 1.15, 3.6)
                camera.look_at(Vec3(-0.85, 0.45, 1.35))
                show_message("Koło z bliska: bieżnik, ścianka boczna, felga "
                             "z ramionami, 5 śrub, tarcza i czerwony zacisk.", 9)
            elif kind == "wsiadanie":
                car.open_driver_door(True)
                car.door_pivot.rotation_y = -68
                globals()["on_foot"] = True
                player["root"].enabled = True
                player["root"].position = Vec3(-2.5, 0, 0.4)
                face_player_towards(car.position)
                camera.position = Vec3(-6.5, 3.2, 6.5)
                camera.look_at(Vec3(-0.5, 0.9, 0))
                show_message("Wsiadanie: drzwi się otwierają, postać siada, "
                             "drzwi zamykają się, FPP przechodzi do fotela.", 9)
            else:
                camera.position = Vec3(-7.5, 3.4, 8.5)
                camera.look_at(Vec3(0, 0.8, 0))
                names = {"grat": "Golfik — stary grat: rdza, wgniecenia, rysy, "
                                  "zużyte opony, brudny lakier.",
                         "volt": "Teslo Model 3 — opływowy elektryk bez grilla, "
                                 "schowane klamki, wąskie lampy LED.",
                         "pickup": "Fordzik Pickup 4x4 — wielki grill i paka.",
                         "gt": "Porsze GT — okrągłe lampy, szeroki tył, spoiler."}
                show_message(names[model], 9)
        elif kind in ("fpp-grat", "fpp-elektryk", "fpp-teslo", "fpp-pickup",
                      "fpp-porsze"):
            model = {"fpp-grat": "grat", "fpp-elektryk": "volt",
                     "fpp-teslo": "volt", "fpp-pickup": "pickup",
                     "fpp-porsze": "gt"}[kind]
            state.current_car = model
            state.owned_cars = [model]
            state.car_color = {"grat": "szary", "volt": "czerwony",
                               "pickup": "niebieski", "gt": "zolty"}[model]
            state.car_dirty = model == "grat"
            state.battery_pct = 76
            state.fuel_liters = 18
            car.root.position = Vec3(14, 0, 1)
            car.heading = 88
            car.speed = 11
            car.sync(); refresh_hud()
            current_steer = 0.12
            look_pitch = -4
            hud_speed.text = ("40 km/h  bieg D • silnik ON\nlimit 50 km/h\n"
                              + ("Bateria 76% • zasięg 304 km"
                                 if model != "grat" else
                                 "Paliwo 18 l • zasięg 216 km"))
            show_message("Kokpit grata: prędkościomierz, obrotomierz, paliwo, "
                         "kontrolki, bieg D, dźwignia automatu, START (I)."
                         if model == "grat" else
                         "Kokpit elektryka: bateria %, zasięg, moc/rekuperacja, "
                         "duży ekran z mapą, bieg D, cicha jazda.", 9)
        elif kind == "stacja":
            car.root.position = Vec3(FUEL_STATION.x - 3.4, 0, FUEL_STATION.z + 6)
            car.heading = 0
            car.sync(); refresh_hud()
            camera.position = Vec3(FUEL_STATION.x - 14, 6.5, FUEL_STATION.z + 22)
            camera.look_at(Vec3(FUEL_STATION.x, 1.8, FUEL_STATION.z + 2))
            show_message("Stacja benzynowa: tankowanie grata pistoletem, "
                         "6,50 zł/l, płatność kartą albo gotówką (F+E).", 9)
        elif kind == "ladowarka":
            state.current_car = "volt"
            state.owned_cars = ["volt"]
            state.car_color = "czerwony"
            state.car_dirty = False
            state.battery_pct = 42
            car.root.position = Vec3(CHARGER.x - 2.8, 0, CHARGER.z + 5)
            car.heading = 0
            car.sync(); refresh_hud()
            camera.position = Vec3(CHARGER.x - 13, 6.0, CHARGER.z + 21)
            camera.look_at(Vec3(CHARGER.x, 1.8, CHARGER.z + 1))
            show_message("Ładowarka EV: podłącz kabel animacją, bateria "
                         "ładuje się w czasie, 1,80 zł/kWh, karta (F+E).", 9)
        elif kind == "przerobki":
            car.root.position = Vec3(SHOP.x, 0, SHOP.z)
            car.heading = 180
            car.sync(); refresh_hud()
            globals()["shop_tab"] = "przerobki"
            globals()["shop_category"] = "Praca"
            open_shop()
            camera.position = Vec3(SHOP.x - 10, 5.5, SHOP.z + 16)
            camera.look_at(Vec3(SHOP.x, 2, SHOP.z - 6))
            show_message("Katalog przeróbek: ponad 100 opcji, kategorie "
                         "i wyszukiwanie. Pracuj przeróbką albo sprzedaj drożej.", 9)
        elif kind in ("fpp-sklep", "kasa"):
            car.root.position = Vec3(SHOP.x - 6, 0, SHOP.z + 4)
            car.heading = 180
            car.sync(); refresh_hud()
            globals()["on_foot"] = True
            player["root"].enabled = True
            if kind == "fpp-sklep":
                player["root"].position = Vec3(SHOP.x, 0, -15.2)
                face_player_towards(Vec3(SHOP.x - 5, 0, -21))
                look_pitch = 3
                show_message("Mega sklep w środku: hale z półkami i działami "
                             "SILNIKI, KOŁA, HAMULCE, NARZĘDZIA... E = weź część.", 9)
            else:
                globals()["carried_item"] = "buildpart:silnik_benzyna_mocny"
                carry_crate.enabled = True
                player["root"].position = Vec3(shop_cashier["pos"].x - 0.5, 0,
                                               shop_cashier["pos"].z + 0.8)
                face_player_towards(shop_cashier["pos"])
                look_pitch = 2
                open_checkout()
                show_message("Kasa: kasjer z chmurką, płacisz kartą albo "
                             "gotówką. Wyjście bez płacenia = kradzież!", 9)
        elif kind == "komornik":
            state.wanted_level = 2
            state.stolen_value = 4200
            car.root.position = Vec3(20, 0, 0)
            car.heading = 90
            car.speed = 0
            car.sync(); refresh_hud()
            police.root.position = Vec3(26.5, 0, 2.5)
            police.heading = -110
            police.sync()
            globals()["chase_active"] = True
            camera.position = Vec3(10, 5.5, 12)
            camera.look_at(Vec3(23, 1.2, 0))
            show_message("Policja złapała złodzieja! Nie ma więzienia — "
                         "przychodzi KOMORNIK i zabiera cenne rzeczy "
                         "o wartości kradzieży plus kara.", 9)
        elif kind in ("detal-przod", "detal-wnetrze"):
            state.current_car = "volt"
            state.owned_cars = ["volt"]
            state.car_color = "czerwony"
            state.car_dirty = False
            car.root.position = Vec3(0, 0, 0)
            car.heading = 28
            car.steer_angle = 26
            car.hood_target = -52
            car.hood_pivot.rotation_x = -52
            car.sync(); refresh_hud()
            if kind == "detal-przod":
                camera.position = Vec3(-4.6, 2.0, 6.8)
                camera.look_at(Vec3(0, 0.85, 1.2))
                show_message("Detale przodu: soczewki, pasek LED, grill, "
                             "tablica, wycieraczki, otwarta maska z silnikiem, "
                             "koło skręcone z zawieszeniem.", 9)
            else:
                globals()["view_mode"] = VIEW_FPP
                car.speed = 8
                look_pitch = -9
                show_message("Wnętrze: fotele z zagłówkami i szwami, pasy, "
                             "kierownica z przyciskami, zegary, ekran, nawiewy, "
                             "dźwignia P R N D, pedały, lusterko, dywaniki.", 9)
        elif kind == "budowa":
            state.build_done = ["karoseria", "zawieszenie", "kola", "hamulce",
                                "silnik"]
            state.build_parts = ["karoseria_sedan", "silnik_benzyna_mocny",
                                 "kola_felgi_opony", "hamulce", "zawieszenie"]
            refresh_build_visual()
            car.root.position = Vec3(GARAGE.x, 0, GARAGE.z + 1)
            car.heading = 90
            car.sync(); refresh_hud()
            globals()["on_foot"] = True
            player["root"].enabled = True
            player["root"].position = Vec3(GARAGE.x + 3.2, 0, GARAGE.z - 0.5)
            face_player_towards(build_car_root.position)
            show_tool("klucze")
            player["arm_r"].rotation_x = -70
            camera.position = Vec3(GARAGE.x + 11, 4.6, GARAGE.z + 7)
            camera.look_at(Vec3(GARAGE.x + 5, 0.9, GARAGE.z - 3))
            show_message("Budowa auta od zera: karoseria na kozłach, koła, "
                         "silnik... Montaż etapami narzędziami (E).", 9)
    elif kind == "garaz":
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
        car.root.position = Vec3(14, 0, 1)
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
        setup_visit_scene(0, "Nie kupię, auto jest brudne! Wolę niebieski "
                             "kolor i opony terenowe.")
        open_neighbour(0)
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
        setup_wash_scene()
        camera.position = Vec3(CAR_WASH.x - 13, 6.5, CAR_WASH.z + 20)
        camera.look_at(Vec3(CAR_WASH.x - 2, 1.5, CAR_WASH.z + 6))
    elif kind == "pukanie":
        state.workbench_placed = True
        state.tutorial_step = 5
        state.phase = "choose"
        state.tools = list(TOOLS)
        car.root.position = Vec3(-24, 0, 11)
        car.heading = 15
        car.sync()
        refresh_hud()
        setup_visit_scene(0, "Cześć! Jestem Pan Marek. W czym mogę pomóc?")
        camera.position = Vec3(-35, 5.0, 2)
        camera.look_at(Vec3(-26.5, 1.8, 15.5))
    elif kind == "automat":
        state.workbench_placed = True
        state.tutorial_step = 5
        state.phase = "choose"
        state.tools = list(TOOLS)
        state.car_dirty = True
        car.root.position = Vec3(CAR_WASH.x, 0, CAR_WASH.z + 8)
        car.heading = 180
        car.sync()
        refresh_hud()
        setup_wash_scene()
        camera.position = Vec3(CAR_WASH.x - 10, 4.5, CAR_WASH.z + 17)
        camera.look_at(Vec3(CAR_WASH.x - 3.5, 1.4, CAR_WASH.z + 7))
    elif kind == "mlotek":
        state.workbench_placed = True
        state.has_workbench = True
        state.tutorial_step = 5
        state.tools = list(TOOLS)
        state.current_task = "teren"
        state.part_bought = True
        state.phase = "return"
        state.install_step = 3
        car.root.position = Vec3(GARAGE.x, 0, GARAGE.z + 1)
        car.heading = 90
        car.sync()
        refresh_hud()
        install_open = True
        selected_tool = "mlotek"
        place_player_beside_car()
        face_player_towards(car.position)
        rebuild_install()
        start_action("montaz", "mlotek", "Uderzasz młotkiem!", 6.0, None)
        action_anim["t"] = 1.9
        _action_pose("montaz", "mlotek", 0.32, 1.9)
        progress_fill.scale_x = 0.45 * 0.32
        progress_fill.x = -0.225 + 0.225 * 0.32
        fwd = player_forward()
        burst_sparks(player["root"].position + fwd * 0.85 + Vec3(0, 0.85, 0))
        camera.position = Vec3(GARAGE.x + 6.5, 3.4, GARAGE.z + 9)
        camera.look_at(Vec3(GARAGE.x - 1, 1.0, GARAGE.z + 1))
    cam_pos = camera.position


refresh_hud()
refresh_task_buttons()
if state.tutorial_step < 5:
    show_message("Witaj w CarEdit! Widok FPP z fotela kierowcy — rozglądasz się "
                 "myszką, V/F5 zmienia widok. Garaż jest pusty, masz tylko starego "
                 "grata Golfik i 1000 zł. START silnika: I, biegi P R N D: 1-4. "
                 "Samouczek poprowadzi cię do sklepu.", 9)
else:
    show_message("Witaj z powrotem w CarEdit! Widok FPP, rozglądanie myszką, "
                 "V/F5 zmienia widok. Zadania, dostawa (J), praca u sąsiadów (E), "
                 "uważaj na śnieg/błoto i policję — limit 50 km/h!", 7)
if SCREENSHOT:
    setup_screenshot(SCREENSHOT)
    hud_message.text = ''

app.run()
