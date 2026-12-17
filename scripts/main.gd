extends Node3D
## CarEdit v1.0 (Godot 4) — cała scena budowana proceduralnie kodem.
## Grafika: Forward+, światło ze cieniami, niebo, mgła, metaliczny lakier,
## przezroczyste szyby. Rozgrywka przeniesiona z wersji Ursina.

const Logic := preload("res://scripts/logic.gd")
const Factory := preload("res://scripts/car_factory.gd")
const Updater := preload("res://scripts/updater.gd")

var rng := RandomNumberGenerator.new()
# --- Stan gry ---
var money: int = 1000
var debt: int = 0
var level: int = 1
var xp: int = 0
var tools_owned: Dictionary = {}
var has_table: bool = false
var table_placed: bool = false
var table_pro: bool = false
var tutorial_step: int = 0
var car_id: String = "golfik"
var owned_cars: Array = ["golfik"]
var car_color_name: String = "szary"
var car_dirty: bool = true
var car_rust: bool = true
var engine_fixed: bool = false
var body_fixed: bool = false
var upgrades: Dictionary = {"silnik": false, "opony_terenowe": false, "neony": false, "plug": false, "opony": false}
var conversion_id: String = ""
var conversion_name: String = ""
var fuel: float = 18.0 # litry albo kWh zależnie od auta
var odometer: float = 0.0
var loan: Dictionary = {}
var game_day_time: float = 0.0
var contract: Dictionary = {}
var neighbor_job: Dictionary = {}
var build_stage: int = -1 # -1 brak budowy, 0..16 etapy, 17 gotowe
var parts_owned: Array = []
var carried_item: Dictionary = {}
var wanted: int = 0
var has_phone: bool = false
var phone_out: bool = false
var phone_node: Node3D
var phone_label: Label3D
var sold_to: Array = []
var neighbor_state: Dictionary = {} # imie -> {donation_refused_until, work_until, work_yes, rest_until}
var play_time: float = 0.0
var session_time: float = 0.0 # czas tej sesji; pasek kontrolek i panel powitalny tylko pierwsze 3 min
var time_of_day: float = 10.0 # godzina gry 0-24, pełny cykl 240 s
var sun_light: DirectionalLight3D
var sky_material: ProceduralSkyMaterial
var game_env: Environment
var lamp_material: StandardMaterial3D
var window_material: StandardMaterial3D
var last_loan_day: int = 0

# --- Świat / obiekty ---
var car: Dictionary = {}
var car_root: Node3D
var car_pos: Vector3 = Vector3(-45, 0, 12)
var car_yaw: float = 0.0
var speed: float = 0.0 # m/s, znak = kierunek
var steer: float = 0.0
var gear: int = 0 # 0=P 1=R 2=N 3=D
var engine_on: bool = false
var lights_on: bool = false
var stuck: bool = false
var stuck_timer: float = 0.0
var dig_count: int = 0
var player: Node3D
var player_pos: Vector3 = Vector3(-43, 0, 12)
var player_yaw: float = 0.0
var pitch: float = -0.08
var shot_mode: bool = false
var in_car: bool = true
var fpp: bool = true
var camera: Camera3D
var colliders: Array = [] # Rect2 w XZ
var interactables: Array = [] # {pos, radius, label, action, data}
var shop_shelf_items: Array = [] # {pos, item, node}
var houses: Array = [] # {pos, door_pos, neighbor, npc, bubble}
var police_root: Node3D
var police_pos: Vector3 = Vector3(60, 0, 2.6)
var police_dir: float = -1.0
var police_cooldown: float = 0.0
var chase: bool = false
var chase_timer: float = 0.0
var bailiff_root: Node3D
var snow_zones: Array = []
var mud_zones: Array = []
var garage_table_node: Node3D
var build_car_node: Node3D
var carried_node: Node3D
var action_prop: Node3D
var action_prop_kind: String = ""
var auto_doors: Array = []
var touch_held: Dictionary = {}
var touch_layer: CanvasLayer
var touch_buttons: Array = [] # {button, group: car/foot/common}
var gear_buttons: Array = []
var engine_start_attempts: int = 0
var drive_hint_timer: float = 0.0
var task_reward_pending: int = 0
var walk_anim_t: float = 0.0
var audio_players: Array = []
var show_touch: bool = false
var sequence: Dictionary = {} # animowana czynność {t, dur, kind, data}
var menu_open: bool = false
var tasks_visible: bool = true
var save_timer: float = 0.0
var message_timer: float = 0.0
var hover_item: Dictionary = {}
var aim_target: Dictionary = {}
var shop_container_kind: String = "" # "" / "koszyk" / "wozek"
var shop_container_items: Array = [] # niezapłacone produkty
var shop_paid_items: Array = [] # zapłacone zakupy w koszyku/wózku
var shop_container_node: Node3D
var shop_container_contents: Node3D
var shop_container_wheels: Array = []
var shop_container_pickup_t: float = 1.0
var shop_container_from: Vector3 = Vector3.ZERO
var shop_container_prev_pos: Vector3 = Vector3.ZERO
var cart_return_timer: float = 300.0
var cart_outside_shop: bool = false
var dropped_shop_items: Array = [] # {item,node,pos,paid}
var flying_shop_item: Dictionary = {}
var checkout_nodes: Array = []
var checkout_scanned: int = 0
var cashier_node: Node3D
var till_pos: Vector3 = Vector3.ZERO
var till_total_label: Label3D
var scanner_beam: MeshInstance3D
var shop_basket_stand_pos: Vector3 = Vector3.ZERO
var shop_cart_stand_pos: Vector3 = Vector3.ZERO
# Zakupy po zapłacie: półka w garażu (od startu), bagażnik i ręce gracza.
var garage_shelf_items: Array = [] # zapłacone rzeczy leżące na półce w garażu
var garage_shelf_node: Node3D
var garage_shelf_contents: Node3D
var garage_shelf_pos: Vector3 = Vector3.ZERO
var trunk_items: Array = [] # zapłacone rzeczy w bagażniku auta
var held_item: Dictionary = {} # jedna zapłacona rzecz niesiona w rękach
var held_node: Node3D
var shopping_list_open: bool = false # lista zakupów budowy — nie znika sama

# --- HUD ---
var hud_money: Label
var hud_goal: Label
var hud_speed: Label
var hud_message: Label
var hud_tooltip: Label
var hud_tasks: Label
var hud_controls: Label
var hud_nav: Label
var hud_crosshair: Label
var shop_panel: PanelContainer
var shop_panel_label: Label
var shopping_list_panel: PanelContainer
var shopping_list_label: Label
var shopping_list_close: Button
var tutorial_panel: PanelContainer
var tutorial_label: Label
var minimap: Control
var menu_panel: PanelContainer
var menu_title: Label
var menu_box: VBoxContainer
var progress_bar: ProgressBar
var update_banner: PanelContainer
var update_label: Label
var update_url: String = ""

const COLORS := {
	"szary": Color(0.55, 0.56, 0.58), "niebieski": Color(0.1, 0.35, 0.9),
	"żółty": Color(0.98, 0.8, 0.08), "czarny": Color(0.06, 0.06, 0.08),
	"czerwony": Color(0.85, 0.08, 0.1), "zielony": Color(0.12, 0.6, 0.25),
	"biały": Color(0.94, 0.94, 0.96), "pomarańczowy": Color(0.95, 0.45, 0.05),
	"fioletowy": Color(0.5, 0.2, 0.85),
}
const POS_GARAGE := Vector3(-45, 0, 20)
const POS_SHOP := Vector3(-45, 0, -24)
const POS_BANK := Vector3(-15, 0, -22)
const POS_WASH := Vector3(8, 0, -22)
const POS_STATION := Vector3(34, 0, 20)

func _ready() -> void:
	rng.randomize()
	load_game()
	build_environment()
	build_city()
	spawn_car()
	build_player()
	build_police()
	build_hud()
	build_audio()
	if contract.is_empty():
		contract = Logic.make_contract(rng, level)
	update_hud()
	check_for_updates(false)
	show_message("Witaj w CarEdit! Po lewej masz SAMOUCZEK krok po kroku — rób po kolei to, co jest przy strzałce ▶.")
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a == "--self-test":
			run_self_test()
		if a.begins_with("--shot="):
			setup_screenshot(a.trim_prefix("--shot="))

func mat(color: Color, metallic: float = 0.0, roughness: float = 0.7, emission: float = 0.0) -> StandardMaterial3D:
	return Factory.mat(color, metallic, roughness, emission)

func box(parent: Node3D, pos: Vector3, size: Vector3, material: Material, node_name: String = "Box", rot: Vector3 = Vector3.ZERO, collide: bool = false) -> MeshInstance3D:
	var mi := Factory.box(parent, pos, size, material, node_name, rot)
	if collide:
		colliders.append(Rect2(pos.x - size.x / 2.0, pos.z - size.z / 2.0, size.x, size.z))
	return mi

func cyl(parent: Node3D, pos: Vector3, radius: float, height: float, material: Material, node_name: String = "Cyl", rot: Vector3 = Vector3.ZERO, sides: int = 24) -> MeshInstance3D:
	return Factory.cyl(parent, pos, radius, height, material, node_name, rot, sides)

func sign_label(parent: Node3D, pos: Vector3, text: String, size: int = 128, color: Color = Color.WHITE, rot: Vector3 = Vector3.ZERO) -> Label3D:
	return Factory.label(parent, pos, text, size, color, rot)

func build_environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.25, 0.5, 0.9)
	sky_mat.sky_horizon_color = Color(0.75, 0.85, 0.95)
	sky_mat.ground_bottom_color = Color(0.3, 0.35, 0.3)
	sky_mat.ground_horizon_color = Color(0.75, 0.85, 0.95)
	sky_mat.sun_angle_max = 30.0
	sky.sky_material = sky_mat
	sky_material = sky_mat
	game_env = env
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.62, 0.72)
	env.ambient_light_energy = 0.34
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.98
	env.fog_enabled = true
	env.fog_light_color = Color(0.78, 0.86, 0.94)
	env.fog_density = 0.0005
	env.glow_enabled = true
	env.glow_intensity = 0.25
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.06
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun_light = sun
	sun.rotation_degrees = Vector3(-52, -35, 0)
	sun.light_energy = 1.35
	sun.shadow_opacity = 0.72
	sun.directional_shadow_split_1 = 0.08
	sun.directional_shadow_split_2 = 0.22
	sun.directional_shadow_split_3 = 0.5
	sun.light_color = Color(1, 0.96, 0.88)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 220.0
	add_child(sun)
	camera = Camera3D.new()
	camera.fov = 74.0
	camera.far = 500.0
	add_child(camera)

func build_city() -> void:
	var world := Node3D.new()
	world.name = "Miasto"
	add_child(world)
	var grass := mat(Color(0.14, 0.38, 0.16), 0, 1)
	var asphalt := mat(Color(0.09, 0.09, 0.11), 0, 0.95)
	var sidewalk := mat(Color(0.45, 0.45, 0.47), 0, 0.9)
	box(world, Vector3(0, -0.06, 0), Vector3(280, 0.1, 200), grass, "Trawa")
	# Drogi: główna wzdłuż X i poprzeczna wzdłuż Z.
	box(world, Vector3(0, 0.0, 0), Vector3(260, 0.06, 11), asphalt, "DrogaGlowna")
	box(world, Vector3(58, 0.0, 0), Vector3(11, 0.06, 170), asphalt, "DrogaPoprzeczna")
	box(world, Vector3(0, 0.01, 6.2), Vector3(260, 0.07, 1.6), sidewalk, "Chodnik")
	box(world, Vector3(0, 0.01, -6.2), Vector3(260, 0.07, 1.6), sidewalk, "Chodnik")
	var line_m := mat(Color(0.95, 0.95, 0.9), 0, 0.6)
	for ez in [-5.15, 5.15]:
		box(world, Vector3(0, 0.045, ez), Vector3(260, 0.02, 0.18), line_m, "LiniaKrawedzi")
	for ex in [52.85, 63.15]:
		box(world, Vector3(ex, 0.045, 0), Vector3(0.18, 0.02, 170), line_m, "LiniaKrawedzi")
	for cz in [-7.05, 7.05]:
		box(world, Vector3(0, 0.09, cz), Vector3(260, 0.16, 0.22), mat(Color(0.48, 0.48, 0.5), 0, 0.9), "Krawężnik")
	for jx in range(-128, 129, 4):
		for jz in [-6.2, 6.2]:
			box(world, Vector3(jx, 0.055, jz), Vector3(0.06, 0.012, 1.55), mat(Color(0.42, 0.42, 0.44), 0, 0.95), "FugaChodnika")
	var grass_rng := RandomNumberGenerator.new()
	grass_rng.seed = 991
	for i in range(90):
		var gx := grass_rng.randf_range(-130, 130)
		var gz := grass_rng.randf_range(-92, 92)
		if absf(gz) < 8.5 or absf(gx - 58) < 8.5:
			continue
		box(world, Vector3(gx, 0.015, gz), Vector3(grass_rng.randf_range(2.0, 5.0), 0.025, grass_rng.randf_range(1.5, 4.0)), mat(Color(0.16 + grass_rng.randf() * 0.1, 0.42 + grass_rng.randf() * 0.16, 0.18), 0, 1), "LatkaTrawy")
	for x in range(-125, 126, 6):
		box(world, Vector3(x, 0.045, 0), Vector3(2.6, 0.02, 0.22), line_m, "LiniaDrogi")
	for z in range(-80, 81, 6):
		box(world, Vector3(58, 0.045, z), Vector3(0.22, 0.02, 2.6), line_m, "LiniaDrogi")
	# Zaspy śniegu i błoto na drodze (zaklinowanie).
	var snow_m := mat(Color(0.95, 0.97, 1), 0, 0.85)
	for p in [Vector3(16, 0, 9.2), Vector3(-68, 0, -9.2), Vector3(67.5, 0, -38)]:
		snow_zones.append(p)
		Factory.sphere(world, p + Vector3(0, 0.05, 0), 1.5, snow_m, "Zaspa", Vector3(1.4, 0.42, 1.0))
		Factory.sphere(world, p + Vector3(1.3, 0.02, 0.5), 1.0, snow_m, "Zaspa", Vector3(1.2, 0.4, 0.9))
		Factory.sphere(world, p + Vector3(-1.2, 0.02, -0.4), 0.9, snow_m, "Zaspa", Vector3(1.1, 0.38, 0.9))
		cyl(world, p + Vector3(0, 0.75, 2.2 if p.z > 0 else -2.2), 0.04, 1.5, mat(Color(0.4, 0.42, 0.46), 0.7, 0.4), "SlupekZnaku")
		sign_label(world, p + Vector3(0, 1.7, 2.2 if p.z > 0 else -2.2), "⚠ GŁĘBOKI ŚNIEG", 56, Color(0.2, 0.4, 0.9))
	var mud_m := mat(Color(0.32, 0.22, 0.13), 0, 1)
	for p in [Vector3(-24, 0, -9.2), Vector3(67.5, 0, 34)]:
		mud_zones.append(p)
		cyl(world, p + Vector3(0, 0.04, 0), 2.6, 0.08, mud_m, "Bloto")
		cyl(world, p + Vector3(0.8, 0.09, 0.4), 1.1, 0.04, mat(Color(0.42, 0.3, 0.18), 0, 0.7), "KaluzaBlota")
		cyl(world, p + Vector3(0, 0.75, -2.4), 0.04, 1.5, mat(Color(0.4, 0.42, 0.46), 0.7, 0.4), "SlupekZnaku")
		sign_label(world, p + Vector3(0, 1.7, -2.4), "⚠ BŁOTO", 56, Color(0.5, 0.3, 0.1))
	# Drzewa STOJĄCE NA ZIEMI: pień od y=0 do korony.
	var trunk_m := mat(Color(0.35, 0.22, 0.12), 0, 1)
	var leaf_m := mat(Color(0.18, 0.55, 0.22), 0, 0.9)
	var leaf2_m := mat(Color(0.25, 0.65, 0.28), 0, 0.9)
	var tree_rng := RandomNumberGenerator.new()
	tree_rng.seed = 777
	for i in range(46):
		var tx := tree_rng.randf_range(-120, 120)
		var tz := tree_rng.randf_range(-85, 85)
		if absf(tz) < 10 or absf(tx - 58) < 10:
			continue
		var in_building := false
		for bp in [POS_GARAGE, POS_SHOP, POS_BANK, POS_WASH, POS_STATION]:
			if absf(tx - bp.x) < 17.0 and absf(tz - bp.z) < 14.0:
				in_building = true
		if in_building or (tz > 12.0 and tx > -32.0 and tx < 40.0 and tz < 44.0) or (tz < -28.0 and tx > 16.0 and tx < 88.0 and tz > -46.0):
			continue
		var h := tree_rng.randf_range(2.2, 3.4)
		cyl(world, Vector3(tx, h / 2.0, tz), 0.16, h, trunk_m, "PienDrzewa")
		if i % 4 == 3:
			for lvl in range(3):
				cyl(world, Vector3(tx, h * 0.62 + float(lvl) * 0.85, tz), 1.25 - float(lvl) * 0.32, 1.15, leaf_m, "Choinka", Vector3.ZERO, 14)
		else:
			cyl(world, Vector3(tx + 0.28, h - 0.25, tz), 0.07, 1.1, trunk_m, "GalazDrzewa", Vector3(0, 0, -0.65))
			cyl(world, Vector3(tx - 0.28, h - 0.35, tz + 0.1), 0.06, 1.0, trunk_m, "GalazDrzewa", Vector3(0.3, 0, 0.65))
			Factory.sphere(world, Vector3(tx, h + 1.0, tz), tree_rng.randf_range(1.2, 1.7), leaf_m if i % 2 == 0 else leaf2_m, "KoronaDrzewa", Vector3(1.08, 0.92, 1.0))
			Factory.sphere(world, Vector3(tx + 0.75, h + 0.55, tz + 0.3), 0.85, leaf2_m, "KoronaDrzewa")
			Factory.sphere(world, Vector3(tx - 0.72, h + 0.62, tz - 0.28), 0.78, leaf_m, "KoronaDrzewa")
	# Lampy uliczne.
	var lamp_m := mat(Color(0.25, 0.27, 0.3), 0.7, 0.4)
	for x in range(-110, 121, 22):
		for sz in [-1.0, 1.0]:
			cyl(world, Vector3(x, 2.6, sz * 6.8), 0.07, 5.2, lamp_m, "SlupLampy")
			box(world, Vector3(x, 5.25, sz * 6.1), Vector3(0.14, 0.12, 1.5), lamp_m, "RamieLampy")
			if lamp_material == null:
				lamp_material = mat(Color(1, 0.95, 0.8), 0, 0.4, 0.2)
			box(world, Vector3(x, 5.18, sz * 5.5), Vector3(0.3, 0.1, 0.55), lamp_material, "Lampa")
	# Dekoracyjne bloki mieszkalne w tle.
	var block_colors := [Color(0.85, 0.75, 0.62), Color(0.7, 0.75, 0.85), Color(0.88, 0.7, 0.6), Color(0.75, 0.82, 0.72)]
	for i in range(10):
		var bx := -115.0 + float(i) * 26.0
		var bz := -62.0 if i % 2 == 0 else 64.0
		var bh := 16.0 + float(i % 4) * 5.0
		box(world, Vector3(bx, bh / 2.0, bz), Vector3(16, bh, 13), mat(block_colors[i % 4], 0, 0.85), "Blok", Vector3.ZERO, true)
		box(world, Vector3(bx, bh + 0.28, bz), Vector3(16.7, 0.55, 13.7), mat(Color(0.34, 0.32, 0.34), 0, 0.9), "DachBloku")
		box(world, Vector3(bx, 1.35, bz + (6.58 if bz < 0 else -6.58)), Vector3(2.2, 2.7, 0.12), mat(Color(0.28, 0.2, 0.14), 0, 0.8), "WejscieBloku")
		box(world, Vector3(bx, 2.95, bz + (6.95 if bz < 0 else -6.95)), Vector3(3.0, 0.16, 1.0), mat(Color(0.45, 0.45, 0.48), 0, 0.85), "DaszekBloku")
		if window_material == null:
			window_material = mat(Color(0.65, 0.8, 0.95), 0.6, 0.2, 0.15)
		var win_m := window_material
		for wy in range(2, int(bh) - 1, 3):
			for wx in range(-6, 7, 3):
				var wz := bz + (6.56 if bz < 0 else -6.56)
				box(world, Vector3(bx + wx, wy, wz), Vector3(1.66, 1.86, 0.06), mat(Color(0.94, 0.94, 0.92), 0, 0.75), "RamaOknaBloku")
				box(world, Vector3(bx + wx, wy, wz + (0.03 if bz < 0 else -0.03)), Vector3(1.5, 1.7, 0.08), win_m, "OknoBloku")
				box(world, Vector3(bx + wx, wy, wz + (0.075 if bz < 0 else -0.075)), Vector3(0.07, 1.7, 0.03), mat(Color(0.94, 0.94, 0.92), 0, 0.75), "SzczeblinaBloku")
				if (wx + wy + i) % 3 == 0:
					box(world, Vector3(bx + wx, wy - 1.02, wz + (0.42 if bz < 0 else -0.42)), Vector3(2.1, 0.12, 0.85), mat(Color(0.55, 0.55, 0.58), 0, 0.85), "BalkonBloku")
					box(world, Vector3(bx + wx, wy - 0.58, wz + (0.82 if bz < 0 else -0.82)), Vector3(2.1, 0.78, 0.06), mat(Color(0.3, 0.32, 0.36), 0.6, 0.5), "BalustradaBalkonu")
	# Przejścia dla pieszych, znaki 50, pachołki, krzewy i chmury.
	for cx in [-52.0, -6.0, 34.0]:
		for i in range(6):
			box(world, Vector3(cx, 0.05, -4.2 + float(i) * 1.65), Vector3(2.6, 0.02, 0.85), line_m, "Pasy")
	for sx in [-70.0, -20.0, 20.0, 80.0]:
		cyl(world, Vector3(sx, 1.5, 7.4), 0.045, 3.0, lamp_m, "SlupekZnaku50")
		cyl(world, Vector3(sx, 3.25, 7.4), 0.55, 0.06, mat(Color.WHITE, 0, 0.5), "Znak50", Vector3(PI / 2.0, 0, 0), 28)
		cyl(world, Vector3(sx, 3.25, 7.36), 0.58, 0.03, mat(Color(0.85, 0.08, 0.08), 0, 0.5), "Znak50Ramka", Vector3(PI / 2.0, 0, 0), 28)
		sign_label(world, Vector3(sx, 3.25, 7.3), "50", 72, Color.BLACK, Vector3(0, PI, 0))
	for i in range(14):
		var bx2 := -105.0 + float(i) * 16.0
		Factory.sphere(world, Vector3(bx2, 0.55, 9.6 if i % 2 == 0 else -9.6), 0.75, leaf2_m, "Krzew", Vector3(1.25, 0.75, 1))
	for i in range(9):
		var cone_pos := Vector3(-58.0 + float(i) * 3.0, 0, -8.4)
		cyl(world, cone_pos + Vector3(0, 0.32, 0), 0.2, 0.64, mat(Color(0.95, 0.45, 0.08), 0, 0.7), "Pacholek", Vector3.ZERO, 14)
		cyl(world, cone_pos + Vector3(0, 0.36, 0), 0.14, 0.14, mat(Color.WHITE, 0, 0.6), "PacholekPas", Vector3.ZERO, 14)
	var cloud_m := mat(Color(1, 1, 1, 0.88), 0, 1)
	for i in range(12):
		var cloud := Vector3(-120.0 + float(i) * 22.0, 34.0 + float(i % 3) * 4.0, -55.0 + float(i % 4) * 32.0)
		Factory.sphere(world, cloud, 3.2, cloud_m, "Chmura", Vector3(1.7, 0.42, 1))
		Factory.sphere(world, cloud + Vector3(3.4, -0.3, 0.6), 2.3, cloud_m, "Chmura", Vector3(1.5, 0.4, 1))
	build_garage(world)
	build_shop(world)
	build_bank(world)
	build_carwash(world)
	build_station(world)
	build_houses(world)

func building_shell(world: Node3D, center: Vector3, size: Vector3, wall: Material, roof_m: Material, door_side: float = 1.0, door_w: float = 2.4) -> void:
	# Ściany z otworem drzwiowym od strony drogi (door_side: +1 drzwi na +Z).
	var t := 0.35
	var hx := size.x / 2.0
	var hz := size.z / 2.0
	box(world, center + Vector3(0, size.y / 2.0, -door_side * hz), Vector3(size.x, size.y, t), wall, "Sciana", Vector3.ZERO, true)
	for sx in [-1.0, 1.0]:
		box(world, center + Vector3(sx * hx, size.y / 2.0, 0), Vector3(t, size.y, size.z), wall, "Sciana", Vector3.ZERO, true)
	var seg := (size.x - door_w) / 2.0
	for sx in [-1.0, 1.0]:
		box(world, center + Vector3(sx * (door_w / 2.0 + seg / 2.0), size.y / 2.0, door_side * hz), Vector3(seg, size.y, t), wall, "Sciana", Vector3.ZERO, true)
	box(world, center + Vector3(0, size.y - 0.5, door_side * hz), Vector3(door_w, 1.0, t), wall, "Nadproze")
	box(world, center + Vector3(0, size.y + 0.18, 0), Vector3(size.x + 0.8, 0.36, size.z + 0.8), roof_m, "Dach")
	box(world, center + Vector3(0, 0.04, 0), Vector3(size.x, 0.08, size.z), mat(Color(0.55, 0.55, 0.57), 0, 0.9), "PodlogaBudynku")

func build_garage(world: Node3D) -> void:
	var brick := mat(Color(0.62, 0.36, 0.28), 0, 0.9)
	building_shell(world, POS_GARAGE, Vector3(13, 4.6, 11), brick, mat(Color(0.3, 0.3, 0.34), 0, 0.8), -1.0, 4.6)
	sign_label(world, POS_GARAGE + Vector3(0, 5.35, -5.85), "🔧 GARAŻ CarEdit", 128, Color(1, 0.85, 0.2), Vector3(0, PI, 0))
	box(world, POS_GARAGE + Vector3(0, 0.03, -9), Vector3(11, 0.06, 7), mat(Color(0.5, 0.5, 0.52), 0, 0.95), "PodjazdGarazu")
	# Brama rolowana (otwarta, zwinięta u góry).
	for i in range(4):
		box(world, POS_GARAGE + Vector3(0, 4.35 - float(i) * 0.16, -5.4), Vector3(4.6, 0.15, 0.1), mat(Color(0.6, 0.63, 0.68), 0.7, 0.4), "BramaRolowana")
	var garage_lamp := OmniLight3D.new()
	garage_lamp.position = POS_GARAGE + Vector3(0, 4.0, 0)
	garage_lamp.light_energy = 1.2
	garage_lamp.omni_range = 15.0
	world.add_child(garage_lamp)
	for lx in [-3.5, 3.5]:
		box(world, POS_GARAGE + Vector3(lx, 4.35, 0), Vector3(2.2, 0.08, 0.45), mat(Color(1, 0.98, 0.9), 0, 0.4, 1.5), "LampaGarazu")
	interactables.append({"pos": POS_GARAGE, "radius": 6.5, "label": "Garaż\n[E] menu: montaż / budowa / lista zakupów • [C] zmień auto", "action": "garage"})
	# Półka w garażu jest od samego startu gry — tu odkładasz zakupy
	# z koszyka/wózka/bagażnika i bierzesz je z powrotem w ręce.
	garage_shelf_pos = POS_GARAGE + Vector3(3.9, 1.25, 4.65)
	garage_shelf_node = Node3D.new()
	garage_shelf_node.position = POS_GARAGE + Vector3(3.9, 0, 4.65)
	world.add_child(garage_shelf_node)
	var shelf_frame := mat(Color(0.32, 0.35, 0.42), 0.75, 0.4)
	var shelf_board := mat(Color(0.62, 0.44, 0.26), 0, 0.8)
	for sx in [-1.0, 1.0]:
		box(garage_shelf_node, Vector3(sx * 1.95, 1.25, 0), Vector3(0.12, 2.5, 0.72), shelf_frame, "SlupPolkiGarazu")
		box(garage_shelf_node, Vector3(sx * 1.95, 0.06, 0), Vector3(0.34, 0.12, 0.9), shelf_frame, "StopaPolkiGarazu")
	for lvl in range(3):
		box(garage_shelf_node, Vector3(0, 0.42 + float(lvl) * 0.82, 0), Vector3(4.0, 0.09, 0.78), shelf_board, "PolkaGarazu")
		box(garage_shelf_node, Vector3(0, 0.42 + float(lvl) * 0.82, -0.41), Vector3(4.0, 0.14, 0.04), mat(Color(1, 0.82, 0.15), 0, 0.5), "KrawedzPolkiGarazu")
	box(garage_shelf_node, Vector3(0, 2.62, 0), Vector3(4.0, 0.1, 0.78), shelf_frame, "GoraPolkiGarazu")
	sign_label(garage_shelf_node, Vector3(0, 2.92, -0.2), "📦 PÓŁKA W GARAŻU\nceluj + [E] połóż / [F] weź", 62, Color(1, 0.9, 0.4), Vector3(0, PI, 0))
	garage_shelf_contents = Node3D.new()
	garage_shelf_contents.name = "ZawartoscPolki"
	garage_shelf_node.add_child(garage_shelf_contents)
	refresh_garage_shelf()
	garage_table_node = Node3D.new()
	garage_table_node.position = POS_GARAGE + Vector3(-4.2, 0, 2.5)
	world.add_child(garage_table_node)
	refresh_garage_table()

func refresh_garage_table() -> void:
	if garage_table_node == null:
		return
	for c in garage_table_node.get_children():
		c.queue_free()
	if not table_placed:
		return
	var wood := mat(Color(0.55, 0.38, 0.2), 0, 0.85)
	box(garage_table_node, Vector3(0, 0.95, 0), Vector3(2.6, 0.12, 1.0), wood, "StolWarsztatowy")
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			box(garage_table_node, Vector3(sx * 1.15, 0.45, sz * 0.38), Vector3(0.1, 0.9, 0.1), mat(Color(0.3, 0.3, 0.33), 0.6, 0.5), "NogaStolu")
	var tool_colors := [Color(0.9, 0.2, 0.2), Color(0.2, 0.5, 0.9), Color(0.95, 0.7, 0.1), Color(0.3, 0.8, 0.3)]
	var i := 0
	for key in tools_owned.keys():
		box(garage_table_node, Vector3(-1.0 + float(i % 6) * 0.4, 1.08, -0.2 + float(i / 6) * 0.4), Vector3(0.3, 0.09, 0.12), mat(tool_colors[i % 4], 0.4, 0.5), "Narzedzie_" + str(key))
		i += 1
	sign_label(garage_table_node, Vector3(0, 1.9, -0.4), "STÓŁ PRO" if table_pro else "STÓŁ WARSZTATOWY", 64, Color(1, 0.9, 0.4))

func refresh_garage_shelf() -> void:
	# Rzeczy na półce widać naprawdę — każda leży na swojej desce.
	if garage_shelf_contents == null:
		return
	for child in garage_shelf_contents.get_children():
		garage_shelf_contents.remove_child(child)
		child.free()
	for i in range(garage_shelf_items.size()):
		var it: Dictionary = garage_shelf_items[i]
		var holder := Node3D.new()
		var lvl := mini(2, i / 5)
		holder.position = Vector3(-1.2 + float(i % 5) * 0.6, 0.72 + float(lvl) * 0.82, 0)
		holder.rotation.y = PI + float(i % 3 - 1) * 0.18
		holder.scale = Vector3.ONE * 0.78
		garage_shelf_contents.add_child(holder)
		shop_item_visual(holder, it, str(it.get("dzial", "")), Color.from_hsv(fmod(float(i) * 0.19, 1.0), 0.55, 0.9))
		var lbl := sign_label(holder, Vector3(0, -0.52, -0.42), shop_tag_name(it), 40, Color(1, 0.95, 0.6), Vector3(0, PI, 0))
		lbl.name = "NazwaNaPolce"

func hands_free() -> bool:
	return held_item.is_empty() and carried_item.is_empty()

func refresh_held_visual() -> void:
	if held_node:
		held_node.queue_free()
		held_node = null
	if held_item.is_empty():
		return
	held_node = Node3D.new()
	add_child(held_node)
	held_node.scale = Vector3.ONE * 0.8
	shop_item_visual(held_node, held_item, str(held_item.get("dzial", "")), Color(0.85, 0.55, 0.2))

func take_into_hands(it: Dictionary, from_where: String) -> bool:
	if not hands_free():
		var busy := str(held_item.get("nazwa", carried_item.get("nazwa", "")))
		show_message("Masz zajęte ręce: %s. Połóż to najpierw na półce w garażu [E] albo w bagażniku [E/F]." % busy)
		play_sound("error")
		return false
	held_item = it.duplicate()
	refresh_held_visual()
	play_sound("click")
	show_message("Wziąłeś w ręce %s: %s ✓ Celuj na półkę/bagażnik [E/F], żeby odłożyć, albo użyj w garażu [E]." % [from_where, str(it.get("nazwa", ""))])
	update_hud()
	return true

func clear_held() -> void:
	held_item = {}
	refresh_held_visual()

func build_shop(world: Node3D) -> void:
	# Mega sklep: hala z półkami i działami, wejście od południa (+Z).
	var wall := mat(Color(0.82, 0.81, 0.78), 0.0, 0.85)
	building_shell(world, POS_SHOP, Vector3(36, 7.0, 24), wall, mat(Color(0.85, 0.2, 0.15), 0, 0.7), 1.0, 3.4)
	# Podłoga jak w sklepie: jasne płytki z ciemnymi fugami.
	box(world, POS_SHOP + Vector3(0, 0.09, 0), Vector3(35.4, 0.04, 23.4), mat(Color(0.72, 0.72, 0.7), 0.1, 0.55), "PodlogaSklepu")
	for tx in range(-16, 17, 4):
		box(world, POS_SHOP + Vector3(tx, 0.115, 0), Vector3(0.05, 0.01, 23.4), mat(Color(0.45, 0.45, 0.47), 0, 0.8), "Fuga")
	for tz in range(-10, 11, 4):
		box(world, POS_SHOP + Vector3(0, 0.115, tz), Vector3(35.4, 0.01, 0.05), mat(Color(0.45, 0.45, 0.47), 0, 0.8), "Fuga")
	# Szerokie kolorowe alejki prowadzą do działów.
	for ax in [-8.8, 0.0, 8.8]:
		box(world, POS_SHOP + Vector3(ax, 0.12, -2.8), Vector3(1.1, 0.012, 17.5), mat(Color(0.16, 0.42, 0.68), 0.1, 0.7), "AlejkaSklepu")
	# Sufit z lampami sklepowymi.
	box(world, POS_SHOP + Vector3(0, 6.85, 0), Vector3(35.6, 0.15, 23.6), mat(Color(0.8, 0.8, 0.78), 0, 0.9), "SufitSklepu")
	for lx in range(-15, 16, 5):
		for lz in [-8.0, 0.0, 8.0]:
			box(world, POS_SHOP + Vector3(lx, 6.7, lz), Vector3(2.6, 0.08, 0.5), mat(Color(1, 0.98, 0.9), 0, 0.4, 0.85), "LampaSklepowa")
	var shop_lamp := OmniLight3D.new()
	shop_lamp.position = POS_SHOP + Vector3(0, 6.0, 0)
	shop_lamp.light_energy = 0.72 # trochę mniej jasno niż wcześniej, ale produkty dobrze widać
	shop_lamp.omni_range = 32.0
	world.add_child(shop_lamp)
	# Plakaty na ścianach i witryna z automatycznymi drzwiami.
	for px in [-13.5, -6.75, 6.75, 13.5]:
		box(world, POS_SHOP + Vector3(px, 4.7, -11.75), Vector3(4.2, 2.4, 0.06), mat(Color.from_hsv(absf(px) / 30.0, 0.65, 0.82), 0, 0.7), "PlakatSklepu")
	sign_label(world, POS_SHOP + Vector3(0, 6.0, -11.6), "PROMOCJE • CZĘŚCI • NARZĘDZIA", 84, Color(0.8, 0.14, 0.1))
	var shop_glass := mat(Color(0.6, 0.85, 0.95, 0.35), 0.5, 0.12)
	for wx in [-13.0, -9.5, -6.0, 6.0, 9.5, 13.0]:
		box(world, POS_SHOP + Vector3(wx, 2.5, 12.05), Vector3(3.0, 3.8, 0.07), shop_glass, "WitrynaSklepu")
	for sx in [-1.0, 1.0]:
		var sd := box(world, POS_SHOP + Vector3(sx * 0.85, 1.6, 12.05), Vector3(1.15, 3.2, 0.07), shop_glass, "DrzwiAutomatyczneSklepu")
		auto_doors.append({"node": sd, "closed_x": POS_SHOP.x + sx * 0.85, "open_x": POS_SHOP.x + sx * 1.95, "center": POS_SHOP + Vector3(0, 0, 12.05)})
	# Koszyki i wózki przy drzwiach — celujesz celownikiem i bierzesz [E].
	shop_basket_stand_pos = POS_SHOP + Vector3(4.4, 0.75, 10.2)
	shop_cart_stand_pos = POS_SHOP + Vector3(-4.6, 0.75, 10.2)
	box(world, POS_SHOP + Vector3(4.4, 0.18, 10.2), Vector3(1.5, 0.36, 1.0), mat(Color(0.25, 0.28, 0.34), 0.6, 0.45), "StojakKoszykow", Vector3.ZERO, true)
	for i in range(3):
		var stack_basket := Node3D.new()
		stack_basket.position = POS_SHOP + Vector3(4.4, 0.38 + float(i) * 0.24, 10.2)
		world.add_child(stack_basket)
		make_basket_visual(stack_basket)
	sign_label(world, POS_SHOP + Vector3(4.4, 2.15, 10.2), "🧺 KOSZYKI\nceluj + [E]", 64, Color(1, 0.55, 0.35))
	box(world, POS_SHOP + Vector3(-4.6, 0.04, 10.2), Vector3(3.2, 0.08, 1.9), mat(Color(0.2, 0.45, 0.8), 0.3, 0.6), "MiejsceWozkow")
	for i in range(2):
		var parked_cart := Node3D.new()
		parked_cart.position = POS_SHOP + Vector3(-5.35 + float(i) * 1.5, 0, 10.2)
		world.add_child(parked_cart)
		make_cart_visual(parked_cart)
	sign_label(world, POS_SHOP + Vector3(-4.6, 2.35, 10.2), "🛒 WÓZKI\nceluj + [E]", 64, Color(0.45, 0.8, 1))
	sign_label(world, POS_SHOP + Vector3(0, 8.1, 12.4), "🛒 SKLEP AUTO-CZĘŚCI", 210, Color(1, 0.9, 0.25))
	box(world, POS_SHOP + Vector3(0, 0.03, 16.5), Vector3(32, 0.06, 8), mat(Color(0.45, 0.45, 0.48), 0, 0.95), "ParkingSklepu")
	var shelf_m := mat(Color(0.35, 0.38, 0.44), 0.7, 0.4)
	var items: Array = Logic.shop_items()
	var departments := ["SILNIKI", "KOŁA I OPONY", "HAMULCE", "WNĘTRZE", "NARZĘDZIA", "LAKIERY", "ELEKTRYKA", "KAROSERIE"]
	var by_dept: Dictionary = {}
	for it in items:
		var d := str(it.get("dzial", "NARZĘDZIA"))
		if not by_dept.has(d):
			by_dept[d] = []
		by_dept[d].append(it)
	var rng2 := RandomNumberGenerator.new()
	rng2.seed = 4242
	for di in range(departments.size()):
		var dept: String = departments[di]
		var col := di % 4
		var row := di / 4
		var base := POS_SHOP + Vector3(-13.2 + float(col) * 8.8, 0, -7.6 + float(row) * 9.4)
		# Regał: 3 półki.
		box(world, base + Vector3(0, 1.42, -0.5), Vector3(7.6, 2.84, 0.06), mat(Color(0.68, 0.7, 0.74), 0, 0.85), "PlecyRegalu")
		for lvl in range(3):
			box(world, base + Vector3(0, 0.45 + float(lvl) * 0.95, 0), Vector3(7.6, 0.08, 1.05), shelf_m, "Polka")
			# Szyna cenowa przyklejona do przedniej krawędzi półki.
			box(world, base + Vector3(0, 0.45 + float(lvl) * 0.95, 0.55), Vector3(7.6, 0.16, 0.04), mat(Color(0.92, 0.78, 0.35), 0, 0.6), "SzynaCenowa")
		for sx in [-1.0, 1.0]:
			box(world, base + Vector3(sx * 3.75, 1.42, 0), Vector3(0.12, 2.84, 1.05), shelf_m, "RegalBok")
		box(world, base + Vector3(0, 3.5, 0.3), Vector3(4.4, 0.5, 0.06), mat(Color(0.16, 0.3, 0.55), 0, 0.6), "TablicaDzialu")
		sign_label(world, base + Vector3(0, 3.5, 0.36), dept, 88, Color(1, 0.95, 0.6))
		for hx in [-1.8, 1.8]:
			cyl(world, base + Vector3(hx, 4.35, 0.3), 0.018, 1.25, shelf_m, "LinkaTablicy")
		for lvl2 in range(3):
			for slot2 in range(6):
				var fill_c := Color.from_hsv(fmod(float(di * 7 + lvl2 * 3 + slot2) * 0.137, 1.0), 0.2, 0.42)
				box(world, base + Vector3(-3.2 + float(slot2) * 1.28, 0.78 + float(lvl2) * 0.95, -0.38), Vector3(0.82, 0.48, 0.24), mat(fill_c, 0.15, 0.8), "ZapasNaPolce")
				box(world, base + Vector3(-3.2 + float(slot2) * 1.28, 0.78 + float(lvl2) * 0.95, -0.25), Vector3(0.5, 0.26, 0.015), mat(Color(0.82, 0.83, 0.85), 0, 0.7), "EtykietaZapasa")
		colliders.append(Rect2(base.x - 3.9, base.z - 0.6, 7.8, 1.2))
		var dept_items: Array = by_dept.get(dept, [])
		for ii in range(dept_items.size()):
			var it: Dictionary = dept_items[ii]
			var slot := ii % 6
			var lvl := 2 - mini(2, ii / 6)
			var p := base + Vector3(-3.2 + float(slot) * 1.28, 0.78 + float(lvl) * 0.95, 0.05)
			var node := Node3D.new()
			node.position = p
			world.add_child(node)
			var c := Color.from_hsv(rng2.randf(), 0.65, 0.9)
			node.scale = Vector3.ONE * 1.14
			shop_item_visual(node, it, dept, c)
			# Ładna cenówka na szynie: nazwa produktu + duża cena, np. Koła zimowe / 1000 zł.
			box(node, Vector3(0, -0.34, 0.46), Vector3(1.04, 0.42, 0.03), mat(Color(1, 0.82, 0.15), 0, 0.5), "CenowkaRamka")
			box(node, Vector3(0, -0.34, 0.485), Vector3(0.95, 0.35, 0.02), mat(Color.WHITE, 0, 0.5), "EtykietaCeny")
			var name_lbl := sign_label(node, Vector3(0, -0.24, 0.51), shop_tag_name(it), 44, Color(0.08, 0.1, 0.16))
			name_lbl.name = "NazwaProduktu"
			var price_lbl := sign_label(node, Vector3(0, -0.44, 0.51), "%d zł" % int(it.get("cena", 0)), 58, Color(0.82, 0.04, 0.04))
			price_lbl.name = "CenaProduktu"
			shop_shelf_items.append({"pos": p, "item": it, "node": node})
	# Kasa z taśmą, skanerem, terminalem i kasjerem.
	var till := POS_SHOP + Vector3(12.6, 0, 9.4)
	till_pos = till
	box(world, till + Vector3(0, 0.55, 0), Vector3(3.4, 1.1, 1.05), mat(Color(0.78, 0.79, 0.78), 0.2, 0.6), "Kasa", Vector3.ZERO, true)
	box(world, till + Vector3(0, 0.18, 0.54), Vector3(3.4, 0.28, 0.04), mat(Color(0.15, 0.6, 0.35), 0.3, 0.5), "PasekKasy")
	box(world, till + Vector3(-0.45, 1.13, 0), Vector3(2.5, 0.07, 0.82), mat(Color(0.08, 0.08, 0.1), 0, 0.95), "TasmaKasy")
	for i in range(9):
		box(world, till + Vector3(-1.55 + float(i) * 0.28, 1.175, 0), Vector3(0.07, 0.015, 0.78), mat(Color(0.32, 0.34, 0.38), 0.7, 0.4), "RolkaTasmy")
	for sz in [-1.0, 1.0]:
		box(world, till + Vector3(-0.45, 1.24, sz * 0.45), Vector3(2.55, 0.16, 0.05), mat(Color(0.75, 0.78, 0.82), 0.9, 0.25), "BokTasmy")
	# Łuk skanera z czerwoną wiązką (włącza się przy skanowaniu).
	for sx in [-1.0, 1.0]:
		box(world, till + Vector3(0.62, 1.45, sx * 0.46), Vector3(0.09, 0.65, 0.09), mat(Color(0.2, 0.22, 0.28), 0.7, 0.35), "SlupSkanera")
	box(world, till + Vector3(0.62, 1.8, 0), Vector3(0.14, 0.12, 1.0), mat(Color(0.2, 0.22, 0.28), 0.7, 0.35), "LukSkanera")
	scanner_beam = box(world, till + Vector3(0.62, 1.45, 0), Vector3(0.025, 0.62, 0.82), mat(Color(1, 0.08, 0.08, 0.55), 0, 0.2, 2.2), "WiazkaSkanera")
	scanner_beam.visible = false
	box(world, till + Vector3(1.32, 1.16, 0.18), Vector3(0.72, 0.08, 0.72), mat(Color(0.78, 0.8, 0.84), 0.85, 0.3), "StolPakowania")
	for i in range(3):
		box(world, till + Vector3(1.18 + float(i) * 0.16, 1.32, -0.28), Vector3(0.13, 0.26, 0.03), mat(Color(0.95, 0.85, 0.55), 0, 0.85), "TorbaPapierowa", Vector3(0, 0, -0.12 + float(i) * 0.12))
	box(world, till + Vector3(1.05, 1.48, -0.28), Vector3(0.58, 0.42, 0.06), mat(Color(0.08, 0.12, 0.18), 0.5, 0.3), "MonitorKasy")
	box(world, till + Vector3(1.05, 1.48, -0.24), Vector3(0.5, 0.34, 0.015), mat(Color(0.1, 0.55, 0.9), 0, 0.25, 1.1), "EkranKasy")
	till_total_label = sign_label(world, till + Vector3(1.05, 1.48, -0.2), "0 zł", 72, Color.WHITE)
	box(world, till + Vector3(0.95, 1.22, 0.42), Vector3(0.22, 0.3, 0.08), mat(Color(0.12, 0.14, 0.2), 0.5, 0.4), "TerminalKart", Vector3(-0.35, 0, 0))
	box(world, till + Vector3(0.95, 1.3, 0.47), Vector3(0.16, 0.12, 0.015), mat(Color(0.2, 0.9, 0.5), 0, 0.3, 1.0), "EkranTerminala", Vector3(-0.35, 0, 0))
	box(world, till + Vector3(-1.45, 1.28, 0.35), Vector3(0.42, 0.1, 0.08), mat(Color(0.95, 0.65, 0.1), 0, 0.6), "PrzekladkaNastepnyKlient")
	sign_label(world, till + Vector3(0, 2.65, 0), "💳 KASA — wyłóż produkty [U]", 86, Color(0.5, 1, 0.6))
	cashier_node = make_person(world, till + Vector3(0.55, 0, -1.05), Color(0.15, 0.6, 0.35))
	box(cashier_node, Vector3(0, 1.82, 0.12), Vector3(0.44, 0.07, 0.3), mat(Color(0.1, 0.45, 0.25), 0, 0.7), "DaszekKasjera")
	box(cashier_node, Vector3(0.14, 1.18, 0.15), Vector3(0.16, 0.1, 0.02), mat(Color.WHITE, 0, 0.6), "IdentyfikatorKasjera")
	sign_label(cashier_node, Vector3(0, 2.3, 0), "Dzień dobry! Wyłóż produkty na taśmę 🙂", 50, Color.WHITE)
	interactables.append({"pos": till + Vector3(0, 0, 1.2), "radius": 2.8, "label": "Kasa\n[U] wyłóż produkty na taśmę • [E] kasjer", "action": "till"})
	interactables.append({"pos": POS_SHOP + Vector3(0, 0, 14.5), "radius": 4.5, "label": "Sklep auto-części\n[E] menu sklepu • [F] wsiądź do auta", "action": "shop_menu"})

func shop_tag_name(it: Dictionary) -> String:
	# Krótka, czytelna nazwa na cenówkę półki (pełna nazwa jest w celowniku i panelu).
	match str(it.get("id", "")):
		"silnik_v4": return "Silnik V4"
		"silnik_mocniejszy": return "Mocniejszy silnik"
		"naprawa_silnika": return "Naprawa silnika"
		"turbo_kit": return "Zestaw turbo"
		"wydech_sportowy": return "Wydech sportowy"
		"chlodnica_sportowa": return "Chłodnica"
		"opony_nowe": return "Nowe opony x4"
		"opony_terenowe": return "Opony terenowe"
		"felgi_sportowe": return "Felgi sportowe x4"
		"kola_zimowe": return "Koła zimowe x4"
		"klocki_hamulcowe": return "Klocki hamulcowe"
		"tarcze_hamulcowe": return "Tarcze hamulcowe"
		"zaciski_sportowe": return "Zaciski sportowe"
		"fotele_skorzane": return "Fotele skórzane"
		"kierownica_sportowa": return "Kierownica sport"
		"dywaniki": return "Dywaniki gumowe"
		"ekran_dotykowy": return "Ekran z mapą"
		"stol_warsztatowy": return "Stół warsztatowy"
		"stol_pro": return "Stół PRO"
		"lakierowanie": return "Lakierowanie"
		"malowanie_specjalne": return "Malowanie wzory"
		"folia_kolorowa": return "Folia kolorowa"
		"wosk": return "Wosk do lakieru"
		"neony_led": return "Neony LED"
		"swiatla_led": return "Reflektory LED"
		"akumulator": return "Akumulator"
		"ladowarka_ev": return "Ładowarka EV"
		"glosniki": return "Głośniki + radio"
		"telefon": return "Telefon z mapą"
		"plug_sniezny": return "Pług śnieżny"
		"spoiler": return "Spoiler sportowy"
		"bagaznik_dachowy": return "Bagażnik dachowy"
		"blacharka_lakier": return "Blacharka i lakier"
		"zderzak_sportowy": return "Zderzak sportowy"
		"narzedzie_srubokret": return "Śrubokręt"
		"narzedzie_klucze": return "Klucze nasadowe"
		"narzedzie_lewarek": return "Lewarek"
		"narzedzie_klucz_kol": return "Klucz do kół"
		"narzedzie_wiertarka": return "Wiertarka"
		"narzedzie_mlotek": return "Młotek"
		"narzedzie_szczypce": return "Szczypce"
		"narzedzie_tasma": return "Taśma miernicza"
		"narzedzie_poziomica": return "Poziomica"
		"narzedzie_kable": return "Kable elektryczne"
		"narzedzie_tester": return "Tester elektryczny"
		"narzedzie_lopata_snieg": return "Łopata do śniegu"
		"narzedzie_szpadel": return "Szpadel"
		"narzedzie_zestaw_mycie": return "Zestaw do mycia"
		"narzedzie_spawarka": return "Spawarka"
		"zestaw_startowy": return "⭐ ZESTAW STARTOWY"
		"karoseria_hatchback": return "Karoseria hatchback"
		"karoseria_sedan": return "Karoseria sedan"
		"karoseria_pickup": return "Karoseria pickup"
		"karoseria_sportowa": return "Karoseria sportowa"
		"silnik_benzyna_slaby": return "Silnik benz. słaby"
		"silnik_benzyna_mocny": return "Silnik benz. mocny"
		"silnik_elektryczny": return "Silnik elektryczny"
		"skrzynia_automat": return "Skrzynia P R N D"
		"kola_zestaw": return "Koła x4 do budowy"
		"hamulce_zestaw": return "Hamulce komplet"
		"zawieszenie_zestaw": return "Zawieszenie komplet"
		"wnetrze_zestaw": return "Wnętrze komplet"
		"swiatla_zestaw": return "Światła komplet"
		"szyby_zestaw": return "Szyby z ramkami"
		"wydech_zestaw": return "Wydech kompletny"
		"chlodnica": return "Chłodnica komplet"
		_: return str(it.get("nazwa", "Produkt"))

func make_basket_visual(node: Node3D) -> void:
	# Ładny koszyk sklepowy: druciana kratka, czerwony rant i uchwyty.
	var wire := mat(Color(0.78, 0.8, 0.84), 0.9, 0.28)
	var red := mat(Color(0.88, 0.16, 0.12), 0.25, 0.45)
	var dark := mat(Color(0.16, 0.17, 0.2), 0.4, 0.6)
	box(node, Vector3(0, 0.04, 0), Vector3(0.52, 0.05, 0.38), red, "DnoKoszyka")
	for i in range(7):
		var x := -0.3 + float(i) * 0.1
		box(node, Vector3(x, 0.24, 0.24), Vector3(0.018, 0.42, 0.018), wire, "DratKoszyka", Vector3(-0.16, 0, 0))
		box(node, Vector3(x, 0.24, -0.24), Vector3(0.018, 0.42, 0.018), wire, "DratKoszyka", Vector3(0.16, 0, 0))
	for i in range(5):
		var z := -0.2 + float(i) * 0.1
		box(node, Vector3(0.34, 0.24, z), Vector3(0.018, 0.42, 0.018), wire, "DratKoszyka", Vector3(0, 0, -0.16))
		box(node, Vector3(-0.34, 0.24, z), Vector3(0.018, 0.42, 0.018), wire, "DratKoszyka", Vector3(0, 0, 0.16))
	for lvl in range(3):
		var y := 0.13 + float(lvl) * 0.15
		var w := 0.58 + float(lvl) * 0.07
		var d := 0.42 + float(lvl) * 0.06
		box(node, Vector3(0, y, d / 2.0), Vector3(w, 0.018, 0.018), wire, "PoziomKoszyka")
		box(node, Vector3(0, y, -d / 2.0), Vector3(w, 0.018, 0.018), wire, "PoziomKoszyka")
		box(node, Vector3(w / 2.0, y, 0), Vector3(0.018, 0.018, d), wire, "PoziomKoszyka")
		box(node, Vector3(-w / 2.0, y, 0), Vector3(0.018, 0.018, d), wire, "PoziomKoszyka")
	# Gruby czerwony rant i narożniki.
	box(node, Vector3(0, 0.47, 0.27), Vector3(0.74, 0.07, 0.06), red, "RantKoszyka")
	box(node, Vector3(0, 0.47, -0.27), Vector3(0.74, 0.07, 0.06), red, "RantKoszyka")
	box(node, Vector3(0.37, 0.47, 0), Vector3(0.06, 0.07, 0.58), red, "RantKoszyka")
	box(node, Vector3(-0.37, 0.47, 0), Vector3(0.06, 0.07, 0.58), red, "RantKoszyka")
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			box(node, Vector3(sx * 0.36, 0.42, sz * 0.26), Vector3(0.09, 0.16, 0.09), red, "NaroznikKoszyka")
			cyl(node, Vector3(sx * 0.22, -0.015, sz * 0.14), 0.035, 0.035, dark, "StopkaKoszyka")
	# Dwa uchwyty z miękką rączką pośrodku.
	for sx in [-1.0, 1.0]:
		cyl(node, Vector3(sx * 0.2, 0.62, 0), 0.018, 0.34, wire, "UchwytKoszyka", Vector3(0, 0, sx * 0.65))
	cyl(node, Vector3(0, 0.72, 0), 0.035, 0.34, red, "RaczkaKoszyka", Vector3(0, 0, PI / 2.0))
	box(node, Vector3(0, 0.3, 0.285), Vector3(0.34, 0.16, 0.015), mat(Color.WHITE, 0, 0.55), "TabliczkaKoszyka")
	sign_label(node, Vector3(0, 0.3, 0.3), "CarEdit 🍌", 48, Color(0.8, 0.1, 0.08))

func make_cart_visual(node: Node3D) -> Array:
	# Ładny wózek sklepowy: druciany kosz, rączka, dolna półka i 4 kółka.
	var wire := mat(Color(0.8, 0.82, 0.86), 0.92, 0.24)
	var blue := mat(Color(0.08, 0.42, 0.9), 0.3, 0.42)
	var red := mat(Color(0.88, 0.16, 0.12), 0.25, 0.45)
	var dark := mat(Color(0.08, 0.08, 0.1), 0.2, 0.9)
	# Kosz: przód węższy (-Z), tył przy graczu (+Z).
	for i in range(9):
		var x := -0.4 + float(i) * 0.1
		box(node, Vector3(x, 0.78, -0.52), Vector3(0.016, 0.62, 0.016), wire, "DratWozka", Vector3(0.22, 0, 0))
		box(node, Vector3(x, 0.82, 0.52), Vector3(0.016, 0.72, 0.016), wire, "DratWozka", Vector3(-0.08, 0, 0))
	for i in range(11):
		var z := -0.5 + float(i) * 0.1
		var w := lerpf(0.72, 0.9, float(i) / 10.0)
		box(node, Vector3(w / 2.0, 0.8, z), Vector3(0.016, 0.66, 0.016), wire, "DratWozka", Vector3(0, 0, -0.1))
		box(node, Vector3(-w / 2.0, 0.8, z), Vector3(0.016, 0.66, 0.016), wire, "DratWozka", Vector3(0, 0, 0.1))
	for lvl in range(4):
		var y := 0.52 + float(lvl) * 0.2
		var w2 := 0.78 + float(lvl) * 0.045
		var d2 := 0.92 + float(lvl) * 0.05
		box(node, Vector3(0, y, -d2 / 2.0), Vector3(w2, 0.016, 0.016), wire, "PoziomWozka")
		box(node, Vector3(0, y, d2 / 2.0), Vector3(w2, 0.016, 0.016), wire, "PoziomWozka")
		box(node, Vector3(w2 / 2.0, y, 0), Vector3(0.016, 0.016, d2), wire, "PoziomWozka")
		box(node, Vector3(-w2 / 2.0, y, 0), Vector3(0.016, 0.016, d2), wire, "PoziomWozka")
	for i in range(7):
		box(node, Vector3(-0.36 + float(i) * 0.12, 0.5, 0), Vector3(0.016, 0.016, 0.95), wire, "DnoWozka")
	# Niebieski rant, klapka siedzonka i tabliczka.
	box(node, Vector3(0, 1.14, -0.58), Vector3(0.86, 0.06, 0.06), blue, "RantWozka")
	box(node, Vector3(0, 1.18, 0.57), Vector3(0.96, 0.06, 0.06), blue, "RantWozka")
	box(node, Vector3(0.47, 1.16, 0), Vector3(0.06, 0.06, 1.18), blue, "RantWozka")
	box(node, Vector3(-0.47, 1.16, 0), Vector3(0.06, 0.06, 1.18), blue, "RantWozka")
	box(node, Vector3(0, 1.02, 0.5), Vector3(0.72, 0.34, 0.035), mat(Color(0.25, 0.65, 1), 0.2, 0.55), "KlapkaWozka", Vector3(0.25, 0, 0))
	box(node, Vector3(0, 0.86, -0.59), Vector3(0.5, 0.24, 0.02), mat(Color.WHITE, 0, 0.55), "TabliczkaWozka")
	sign_label(node, Vector3(0, 0.86, -0.61), "CarEdit 🛒", 54, Color(0.08, 0.35, 0.8), Vector3(0, PI, 0))
	# Rączka z czerwonymi końcówkami.
	for sx in [-1.0, 1.0]:
		cyl(node, Vector3(sx * 0.46, 1.08, 0.68), 0.022, 0.34, wire, "RamieRaczki", Vector3(PI / 2.6, 0, 0))
		Factory.sphere(node, Vector3(sx * 0.48, 1.2, 0.82), 0.045, red, "KoniecRaczki")
	cyl(node, Vector3(0, 1.2, 0.82), 0.04, 0.96, blue, "RaczkaWozka", Vector3(0, 0, PI / 2.0))
	# Rama, dolna półka i nóżki.
	for sx in [-1.0, 1.0]:
		cyl(node, Vector3(sx * 0.4, 0.32, -0.42), 0.025, 0.55, wire, "NogaWozka", Vector3(0.18, 0, sx * 0.08))
		cyl(node, Vector3(sx * 0.43, 0.32, 0.48), 0.025, 0.55, wire, "NogaWozka", Vector3(-0.12, 0, sx * 0.08))
	for i in range(6):
		box(node, Vector3(-0.35 + float(i) * 0.14, 0.24, 0.05), Vector3(0.018, 0.018, 1.05), wire, "DolnaPolkaWozka")
	box(node, Vector3(0, 0.24, -0.48), Vector3(0.82, 0.025, 0.025), wire, "DolnaPolkaWozka")
	box(node, Vector3(0, 0.24, 0.58), Vector3(0.82, 0.025, 0.025), wire, "DolnaPolkaWozka")
	# Kółka skrętne z widelcami — obracają się przy pchaniu.
	var wheels: Array = []
	for sx in [-1.0, 1.0]:
		for zz in [-0.46, 0.52]:
			var pivot := Node3D.new()
			pivot.position = Vector3(sx * 0.42, 0.11, zz)
			node.add_child(pivot)
			cyl(pivot, Vector3.ZERO, 0.11, 0.055, dark, "KoloWozka", Vector3(0, 0, PI / 2.0), 22)
			cyl(pivot, Vector3(sx * 0.035, 0, 0), 0.045, 0.02, mat(Color(0.85, 0.86, 0.9), 0.9, 0.25), "PiastaWozka", Vector3(0, 0, PI / 2.0), 16)
			box(node, Vector3(sx * 0.42, 0.24, zz), Vector3(0.05, 0.16, 0.16), wire, "WidelecWozka")
			wheels.append(pivot)
	return wheels

func shop_item_detail(node: Node3D, it: Dictionary, dept: String, c: Color) -> void:
	# Mocne detale produktów na półkach: silniki, koła i reszta wyglądają jak prawdziwe.
	var id := str(it.get("id", ""))
	var name_l := str(it.get("nazwa", "")).to_lower()
	var metal := mat(Color(0.62, 0.65, 0.7), 0.92, 0.26)
	var dark := mat(Color(0.08, 0.08, 0.1), 0.3, 0.85)
	var chrome := mat(Color(0.9, 0.92, 0.96), 0.95, 0.16)
	if id in ["silnik_v4", "silnik_mocniejszy", "naprawa_silnika", "silnik_benzyna_slaby", "silnik_benzyna_mocny"]:
		# Głowice V, kolektor dolotowy, przepustnica, alternator, rozrusznik, miarka oleju.
		for sx in [-1.0, 1.0]:
			box(node, Vector3(sx * 0.24, 0.3, 0), Vector3(0.24, 0.18, 0.46), mat(c.darkened(0.15), 0.65, 0.32), "GlowicaV", Vector3(0, 0, sx * 0.42))
			for i in range(3):
				cyl(node, Vector3(sx * 0.34, 0.12, -0.18 + float(i) * 0.18), 0.035, 0.22, mat(Color(0.45, 0.3, 0.18), 0.8, 0.4), "KolektorWydechowy", Vector3(0, 0, sx * 1.1))
		box(node, Vector3(0, 0.42, 0), Vector3(0.3, 0.12, 0.4), mat(Color(0.18, 0.2, 0.24), 0.7, 0.35), "KolektorDolotowy")
		cyl(node, Vector3(0, 0.55, -0.08), 0.09, 0.12, chrome, "Przepustnica")
		cyl(node, Vector3(-0.4, -0.12, 0.18), 0.11, 0.16, metal, "Alternator", Vector3(0, 0, PI / 2.0), 20)
		cyl(node, Vector3(0.4, -0.2, -0.15), 0.08, 0.26, dark, "Rozrusznik", Vector3(PI / 2.0, 0, 0), 18)
		cyl(node, Vector3(0.28, 0.48, 0.22), 0.018, 0.24, mat(Color(1, 0.8, 0.1), 0.4, 0.4), "MiarkaOleju", Vector3(0.3, 0, -0.25))
		box(node, Vector3(0, -0.3, 0), Vector3(0.5, 0.14, 0.42), dark, "MiskaOlejowa")
		sign_label(node, Vector3(0, 0.28, 0.29), "V4" if id.contains("v4") else "POWER", 58, Color.WHITE)
		if id.contains("turbo"):
			cyl(node, Vector3(0.42, 0.28, 0.2), 0.16, 0.14, chrome, "TurboSlimak", Vector3(PI / 2.0, 0, 0), 24)
			cyl(node, Vector3(0.42, 0.28, 0.28), 0.08, 0.04, dark, "TurboWlot", Vector3(PI / 2.0, 0, 0), 20)
	elif id in ["opony_nowe", "opony_terenowe", "kola_zimowe", "felgi_sportowe", "kola_zestaw"]:
		for i in range(14):
			var a := TAU * float(i) / 14.0
			box(node, Vector3(sin(a) * 0.33, cos(a) * 0.33, 0), Vector3(0.09, 0.055, 0.27), dark, "BieznikOpony", Vector3(0, 0, -a))
		for i in range(5):
			var a2 := TAU * float(i) / 5.0 + 0.3
			cyl(node, Vector3(sin(a2) * 0.075, cos(a2) * 0.075, 0.16), 0.022, 0.035, chrome, "SrubaKola", Vector3(PI / 2.0, 0, 0), 10)
		cyl(node, Vector3(0, 0, 0.16), 0.055, 0.04, mat(Color(0.9, 0.65, 0.1), 0.8, 0.25), "DekielekFelgi", Vector3(PI / 2.0, 0, 0), 18)
		cyl(node, Vector3(0.22, 0.22, 0.13), 0.016, 0.09, dark, "Wentyl", Vector3(PI / 2.0, 0, 0), 8)
	elif id in ["tarcze_hamulcowe", "zaciski_sportowe", "hamulce_zestaw"]:
		cyl(node, Vector3(0, 0, 0.055), 0.11, 0.03, dark, "PiastaTarczy", Vector3(PI / 2.0, 0, 0), 24)
		for i in range(5):
			var a := TAU * float(i) / 5.0
			cyl(node, Vector3(sin(a) * 0.065, cos(a) * 0.065, 0.075), 0.018, 0.025, chrome, "SrubaTarczy", Vector3(PI / 2.0, 0, 0), 10)
		box(node, Vector3(0.18, 0.16, 0.11), Vector3(0.1, 0.13, 0.025), mat(Color.WHITE, 0, 0.5), "NapisZacisku")
		sign_label(node, Vector3(0.18, 0.16, 0.13), "SPORT", 34, Color(0.85, 0.05, 0.05))
	elif id in ["fotele_skorzane", "wnetrze_zestaw"]:
		for sx in [-1.0, 1.0]:
			box(node, Vector3(sx * 0.27, -0.08, 0), Vector3(0.1, 0.24, 0.5), mat(c.darkened(0.2), 0, 0.9), "BoczekFotela")
			box(node, Vector3(sx * 0.16, 0.2, 0.16), Vector3(0.018, 0.5, 0.018), mat(Color.WHITE, 0, 0.7), "SzewFotela")
		box(node, Vector3(0, -0.32, 0), Vector3(0.44, 0.06, 0.4), metal, "SzynyFotela")
	elif id == "narzedzie_klucze":
		for sx in [-1.0, 1.0]:
			box(node, Vector3(sx * 0.18, -0.02, 0.19), Vector3(0.09, 0.14, 0.025), chrome, "ZamekSkrzynki")
		box(node, Vector3(0, -0.14, 0.185), Vector3(0.4, 0.16, 0.015), mat(Color.WHITE, 0, 0.55), "EtykietaNarzedzi")
		sign_label(node, Vector3(0, -0.14, 0.2), "PRO TOOLS", 40, Color(0.75, 0.08, 0.05))
	elif id in ["lakierowanie", "wosk"]:
		cyl(node, Vector3(0, 0.34, 0), 0.045, 0.07, chrome, "DyszaLakieru")
		box(node, Vector3(0, -0.02, 0.175), Vector3(0.2, 0.26, 0.012), mat(c.lightened(0.35), 0.4, 0.35), "KolorLakieru")
		sign_label(node, Vector3(0, 0.08, 0.19), "SPRAY", 42, Color.WHITE)
	elif id == "akumulator":
		box(node, Vector3(0, 0.02, 0.2), Vector3(0.4, 0.24, 0.015), mat(Color(1, 0.85, 0.15), 0, 0.55), "EtykietaElektryki")
		sign_label(node, Vector3(0, 0.02, 0.22), "12V ⚡", 52, Color(0.1, 0.1, 0.12))
		cyl(node, Vector3(-0.2, 0.28, 0.1), 0.025, 0.3, mat(Color(0.85, 0.08, 0.08), 0.3, 0.6), "KabelPlus", Vector3(0.7, 0, 0.5))
		cyl(node, Vector3(0.2, 0.28, 0.1), 0.025, 0.3, dark, "KabelMinus", Vector3(0.7, 0, -0.5))
	elif id == "blacharka_lakier":
		for sx in [-1.0, 1.0]:
			cyl(node, Vector3(sx * 0.26, -0.3, 0.2), 0.11, 0.08, dark, "KoloKaroserii", Vector3(PI / 2.0, 0, 0), 20)
			box(node, Vector3(sx * 0.2, 0.02, 0.22), Vector3(0.16, 0.025, 0.015), chrome, "KlamkaKaroserii")
		box(node, Vector3(0, -0.05, 0.225), Vector3(0.62, 0.018, 0.012), dark, "LiniaDrzwi")
	# Kod kreskowy na każdym produkcie — kasjer go skanuje.
	box(node, Vector3(0.24, -0.34, 0.24), Vector3(0.18, 0.1, 0.012), mat(Color.WHITE, 0, 0.55), "KodKreskowy")
	for i in range(6):
		box(node, Vector3(0.175 + float(i) * 0.026, -0.34, 0.25), Vector3(0.012, 0.075, 0.006), dark, "PasekKodu")

func shop_item_visual(node: Node3D, it: Dictionary, dept: String, c: Color) -> void:
	# Każda rzecz wygląda jak to, czym jest.
	var id := str(it.get("id", ""))
	var name_l := str(it.get("nazwa", "")).to_lower()
	var metal := mat(Color(0.55, 0.58, 0.63), 0.85, 0.35)
	var dark := mat(Color(0.1, 0.1, 0.12), 0.3, 0.8)
	var chrome := mat(Color(0.88, 0.9, 0.94), 0.95, 0.18)
	var red_m := mat(Color(0.85, 0.1, 0.08), 0.3, 0.45)
	var blue_m := mat(Color(0.1, 0.35, 0.9), 0.3, 0.45)
	var yellow_m := mat(Color(1, 0.78, 0.1), 0.25, 0.5)
	# --- Produkty rozpoznawalne na oko: każdy ma własny kształt, nie pudełko. ---
	if id == "zestaw_startowy":
		# Stół + skrzynka narzędzi + wielka gwiazdka: od razu widać zestaw.
		box(node, Vector3(-0.12, 0.12, -0.05), Vector3(0.72, 0.08, 0.44), mat(Color(0.62, 0.42, 0.22), 0, 0.8), "StolZestawuStartowego")
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				box(node, Vector3(-0.12 + sx * 0.31, -0.16, -0.05 + sz * 0.17), Vector3(0.06, 0.5, 0.06), metal, "NogaStoluZestawu")
		box(node, Vector3(0.28, -0.22, 0.12), Vector3(0.42, 0.26, 0.3), red_m, "SkrzynkaZestawuStartowego")
		box(node, Vector3(0.28, -0.06, 0.12), Vector3(0.26, 0.06, 0.08), dark, "UchwytSkrzynkiZestawu")
		for i in range(3):
			box(node, Vector3(-0.32 + float(i) * 0.18, 0.24, 0.02), Vector3(0.045, 0.22, 0.045), chrome, "NarzedzieZestawu", Vector3(0, 0, -0.35 + float(i) * 0.35))
		sign_label(node, Vector3(0, 0.52, 0.12), "⭐ START ⭐", 58, yellow_m.albedo_color)
	elif id.begins_with("karoseria_"):
		# Karoseria na kozłach: kształt zależy od typu, bez kół i silnika.
		var body_c := mat(c, 0.85, 0.28)
		var glass_c := mat(Color(0.55, 0.8, 0.95, 0.55), 0.5, 0.15)
		box(node, Vector3(0, -0.18, 0), Vector3(0.94, 0.3, 0.5), body_c, "KaroseriaBudowy")
		if id == "karoseria_pickup":
			box(node, Vector3(-0.28, 0.12, 0), Vector3(0.42, 0.34, 0.46), body_c, "KabinaPickupaBudowy")
			box(node, Vector3(-0.28, 0.16, 0.24), Vector3(0.34, 0.22, 0.02), glass_c, "SzybaPickupaBudowy")
			box(node, Vector3(0.3, 0.02, 0), Vector3(0.42, 0.16, 0.48), mat(c.darkened(0.25), 0.7, 0.4), "PakaPickupaBudowy")
		elif id == "karoseria_sportowa":
			box(node, Vector3(-0.04, 0.08, 0), Vector3(0.58, 0.2, 0.44), glass_c, "KabinaSportowejBudowy", Vector3(0, 0, -0.08))
			box(node, Vector3(0.42, 0.12, 0), Vector3(0.2, 0.06, 0.5), dark, "SkrzydloSportowejBudowy", Vector3(0, 0, 0.25))
		elif id == "karoseria_sedan":
			box(node, Vector3(-0.06, 0.12, 0), Vector3(0.52, 0.3, 0.44), glass_c, "KabinaSedanaBudowy")
			box(node, Vector3(0.38, -0.02, 0), Vector3(0.24, 0.12, 0.46), body_c, "BagaznikSedanaBudowy")
		else:
			box(node, Vector3(-0.02, 0.12, 0), Vector3(0.56, 0.32, 0.44), glass_c, "KabinaHatchbackaBudowy")
			box(node, Vector3(0.3, 0.08, 0), Vector3(0.08, 0.3, 0.44), body_c, "KlapaHatchbackaBudowy", Vector3(0, 0, -0.35))
		for sx in [-1.0, 1.0]:
			cyl(node, Vector3(sx * 0.3, -0.42, 0.2), 0.13, 0.04, dark, "NadkoleKaroserii", Vector3(PI / 2.0, 0, 0), 22)
			box(node, Vector3(sx * 0.32, -0.52, 0), Vector3(0.12, 0.2, 0.34), mat(Color(0.9, 0.55, 0.1), 0.4, 0.6), "KoziolekKaroserii")
		sign_label(node, Vector3(0, 0.42, 0.28), "KAROSERIA", 42, Color.WHITE)
	elif id == "silnik_elektryczny":
		cyl(node, Vector3(-0.18, 0, 0), 0.27, 0.42, mat(Color(0.2, 0.65, 0.35), 0.7, 0.3), "SilnikElektrycznyKorpus", Vector3(0, 0, PI / 2.0), 26)
		for i in range(6):
			var a := TAU * float(i) / 6.0
			box(node, Vector3(-0.18, sin(a) * 0.28, cos(a) * 0.28), Vector3(0.4, 0.045, 0.045), metal, "ZeberkoSilnikaEV")
		box(node, Vector3(0.32, -0.08, 0), Vector3(0.36, 0.42, 0.42), mat(Color(0.12, 0.16, 0.24), 0.5, 0.45), "BateriaSilnikaEV")
		sign_label(node, Vector3(0.32, -0.08, 0.23), "EV ⚡", 58, Color(0.45, 1, 0.6))
		cyl(node, Vector3(0.12, 0.3, 0.12), 0.03, 0.4, mat(Color(1, 0.55, 0.05), 0.3, 0.55), "KabelWysokiegoNapiecia", Vector3(0, 0, -0.8), 12)
	elif id == "skrzynia_automat":
		box(node, Vector3(-0.08, -0.08, 0), Vector3(0.58, 0.42, 0.44), metal, "ObudowaSkrzyniAutomat")
		cyl(node, Vector3(0.32, -0.08, 0), 0.17, 0.22, dark, "KonwerterSkrzyni", Vector3(0, 0, PI / 2.0), 24)
		for i in range(4):
			box(node, Vector3(-0.28 + float(i) * 0.13, 0.16, 0.23), Vector3(0.07, 0.16, 0.015), mat(Color(0.1, 0.14, 0.2), 0.5, 0.4), "ZeberkoSkrzyni")
		cyl(node, Vector3(-0.08, 0.3, 0.05), 0.025, 0.34, chrome, "DzwigniaSkrzyniSklep", Vector3(0, 0, -0.35), 12)
		Factory.sphere(node, Vector3(0.0, 0.46, 0.05), 0.065, dark, "GalkaSkrzyniSklep")
		sign_label(node, Vector3(-0.08, -0.08, 0.24), "P R N D", 54, Color(0.45, 1, 0.6))
	elif id == "zawieszenie_zestaw":
		for sx in [-1.0, 1.0]:
			cyl(node, Vector3(sx * 0.26, 0, 0), 0.07, 0.72, mat(Color(0.2, 0.45, 0.9), 0.6, 0.35), "AmortyzatorZawieszenia", Vector3(0, 0, sx * 0.12), 18)
			for i in range(5):
				Factory.torus(node, Vector3(sx * 0.26 + sx * float(i - 2) * 0.012, -0.28 + float(i) * 0.14, 0), 0.1, 0.15, red_m, "SprezynaZawieszenia", Vector3(PI / 2.0, 0, 0))
			box(node, Vector3(sx * 0.26, -0.44, 0), Vector3(0.3, 0.07, 0.24), dark, "WahaczZawieszenia", Vector3(0, 0, sx * 0.15))
	elif id == "szyby_zestaw":
		for i in range(3):
			var gx := -0.28 + float(i) * 0.28
			box(node, Vector3(gx, 0.02, -0.08 + float(i) * 0.08), Vector3(0.44, 0.56, 0.025), mat(Color(0.62, 0.85, 0.97, 0.5), 0.6, 0.12), "SzybaZestawu", Vector3(-0.12, -0.18 + float(i) * 0.18, 0))
			box(node, Vector3(gx, 0.32, -0.06 + float(i) * 0.08), Vector3(0.46, 0.045, 0.035), dark, "RamkaSzybyZestawu", Vector3(-0.12, -0.18 + float(i) * 0.18, 0))
			box(node, Vector3(gx, -0.28, -0.1 + float(i) * 0.08), Vector3(0.46, 0.045, 0.035), dark, "RamkaSzybyZestawuDol", Vector3(-0.12, -0.18 + float(i) * 0.18, 0))
		sign_label(node, Vector3(0, 0.48, 0.16), "SZYBY", 46, Color(0.65, 0.9, 1))
	elif id == "turbo_kit":
		cyl(node, Vector3(-0.08, 0.02, 0), 0.27, 0.2, chrome, "TurboSlimakDuzy", Vector3(PI / 2.0, 0, 0), 28)
		cyl(node, Vector3(-0.08, 0.02, 0.12), 0.15, 0.05, dark, "TurboWlotDuzy", Vector3(PI / 2.0, 0, 0), 24)
		for i in range(6):
			var a := TAU * float(i) / 6.0
			box(node, Vector3(-0.08 + sin(a) * 0.09, 0.02 + cos(a) * 0.09, 0.15), Vector3(0.035, 0.13, 0.02), metal, "LopatkaTurbo", Vector3(0, 0, -a))
		cyl(node, Vector3(0.3, 0.22, 0), 0.09, 0.34, metal, "RuraTurbo", Vector3(0, 0, -0.7), 18)
		cyl(node, Vector3(0.34, -0.2, 0), 0.07, 0.3, red_m, "WazTurbo", Vector3(0, 0, 0.5), 16)
		sign_label(node, Vector3(-0.08, 0.02, 0.19), "TURBO", 44, Color.WHITE)
	elif id in ["wydech_sportowy", "wydech_zestaw"]:
		cyl(node, Vector3(-0.08, -0.08, 0), 0.19, 0.58, chrome, "TlumikSportowy", Vector3(0, 0, PI / 2.0), 24)
		cyl(node, Vector3(0.32, -0.08, 0), 0.085, 0.2, dark, "KoncowkaWydechu", Vector3(0, 0, PI / 2.0), 20)
		cyl(node, Vector3(0.42, -0.08, 0), 0.065, 0.03, mat(Color(0.02, 0.02, 0.02), 0, 0.9), "OtworWydechu", Vector3(0, 0, PI / 2.0), 18)
		cyl(node, Vector3(-0.42, 0.08, 0), 0.06, 0.42, metal, "RuraWydechu", Vector3(0, 0, -0.55), 16)
		for i in range(3):
			box(node, Vector3(-0.24 + float(i) * 0.16, -0.08, 0.19), Vector3(0.05, 0.3, 0.02), red_m, "PasekTlumika")
		sign_label(node, Vector3(-0.08, 0.24, 0.1), "SPORT 🔊", 46, Color(0.85, 0.1, 0.08))
	elif id in ["chlodnica_sportowa", "chlodnica"]:
		box(node, Vector3(0, 0, -0.05), Vector3(0.72, 0.56, 0.09), mat(Color(0.16, 0.18, 0.22), 0.7, 0.4), "ChlodnicaRamka")
		for i in range(9):
			box(node, Vector3(-0.3 + float(i) * 0.075, 0, 0.01), Vector3(0.03, 0.48, 0.03), metal, "ZeberkoChlodnicy")
		cyl(node, Vector3(0, 0, 0.06), 0.2, 0.04, dark, "WentylatorChlodnicy", Vector3(PI / 2.0, 0, 0), 28)
		for i in range(5):
			var a := TAU * float(i) / 5.0
			box(node, Vector3(sin(a) * 0.11, cos(a) * 0.11, 0.09), Vector3(0.07, 0.17, 0.02), mat(Color(0.3, 0.65, 1), 0.4, 0.45), "LopatkaWentylatora", Vector3(0, 0, -a))
		cyl(node, Vector3(0.3, 0.34, 0), 0.05, 0.12, red_m, "KorekChlodnicy")
	elif id == "klocki_hamulcowe":
		for sx in [-1.0, 1.0]:
			box(node, Vector3(sx * 0.2, 0, -0.04), Vector3(0.34, 0.2, 0.05), metal, "BlaszkaKlocka", Vector3(0, sx * 0.18, sx * 0.08))
			box(node, Vector3(sx * 0.2, 0, 0.03), Vector3(0.3, 0.16, 0.09), mat(Color(0.32, 0.2, 0.12), 0.1, 0.9), "OkladzinaKlocka", Vector3(0, sx * 0.18, sx * 0.08))
			for i in range(3):
				box(node, Vector3(sx * 0.2 - 0.09 + float(i) * 0.09, 0, 0.085), Vector3(0.025, 0.14, 0.012), dark, "RowekKlocka")
		sign_label(node, Vector3(0, 0.26, 0.08), "STOP 🛑", 50, red_m.albedo_color)
	elif id == "zaciski_sportowe":
		for cfg in [[-0.22, red_m], [0.22, blue_m]]:
			var cx: float = cfg[0]
			box(node, Vector3(cx, 0.05, 0), Vector3(0.3, 0.42, 0.2), cfg[1], "ZaciskSportowyDuzy", Vector3(0, 0, 0.12 if cx < 0 else -0.12))
			box(node, Vector3(cx, -0.22, 0), Vector3(0.24, 0.14, 0.16), dark, "KlocekWZacisku")
			for i in range(3):
				cyl(node, Vector3(cx - 0.08 + float(i) * 0.08, 0.18, 0.11), 0.028, 0.03, chrome, "TloczekZacisku", Vector3(PI / 2.0, 0, 0), 12)
			sign_label(node, Vector3(cx, -0.02, 0.12), "SPORT", 40, Color.WHITE)
	elif id == "dywaniki":
		for i in range(3):
			box(node, Vector3(-0.04 + float(i) * 0.04, -0.22 + float(i) * 0.09, 0), Vector3(0.68, 0.045, 0.5), mat(Color(0.12, 0.12, 0.15).lightened(float(i) * 0.08), 0, 0.95), "DywanikGumowy", Vector3(0, -0.08 + float(i) * 0.08, 0))
		for i in range(6):
			box(node, Vector3(-0.27 + float(i) * 0.11, -0.015, 0), Vector3(0.035, 0.02, 0.42), mat(Color(0.35, 0.37, 0.42), 0, 0.9), "RowekDywanika")
		box(node, Vector3(0, 0.12, -0.18), Vector3(0.68, 0.3, 0.04), mat(Color(0.15, 0.15, 0.18), 0, 0.95), "DywanikOparty", Vector3(-0.25, 0, 0))
	elif id == "ekran_dotykowy":
		box(node, Vector3(0, 0.05, 0), Vector3(0.74, 0.48, 0.07), dark, "EkranDotykowyRamka")
		box(node, Vector3(0, 0.05, 0.045), Vector3(0.66, 0.4, 0.015), mat(Color(0.55, 0.82, 0.62), 0, 0.3, 0.55), "MapaNaEkranie")
		box(node, Vector3(-0.05, 0.02, 0.06), Vector3(0.6, 0.055, 0.01), mat(Color.WHITE, 0, 0.5), "DrogaNaMapie", Vector3(0, 0, 0.28))
		box(node, Vector3(0.08, 0.08, 0.06), Vector3(0.5, 0.045, 0.01), mat(Color(1, 0.85, 0.25), 0, 0.5), "TrasaNaMapie", Vector3(0, 0, -0.5))
		Factory.sphere(node, Vector3(0.18, 0.16, 0.07), 0.045, red_m, "PinezkaMapy")
		box(node, Vector3(0, -0.28, 0), Vector3(0.3, 0.08, 0.18), dark, "PodstawaEkranu")
	elif id in ["stol_warsztatowy", "stol_pro"]:
		var top_c := mat(Color(0.62, 0.42, 0.22), 0, 0.8) if id == "stol_warsztatowy" else mat(Color(0.2, 0.45, 0.85), 0.4, 0.5)
		box(node, Vector3(0, 0.16, 0), Vector3(0.82, 0.09, 0.48), top_c, "BlatStoluSklep")
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				box(node, Vector3(sx * 0.36, -0.14, sz * 0.19), Vector3(0.07, 0.52, 0.07), metal, "NogaStoluSklep")
		box(node, Vector3(-0.18, -0.02, 0.22), Vector3(0.42, 0.2, 0.03), mat(Color(0.3, 0.32, 0.38), 0.6, 0.45), "SzufladaStolu")
		cyl(node, Vector3(-0.18, -0.02, 0.26), 0.025, 0.2, chrome, "UchwytSzuflady", Vector3(0, 0, PI / 2.0))
		box(node, Vector3(0.24, 0.28, 0), Vector3(0.24, 0.14, 0.2), red_m, "SkrzynkaNaStole")
		if id == "stol_pro":
			cyl(node, Vector3(-0.34, 0.42, -0.12), 0.025, 0.45, dark, "LampaStoluPro", Vector3(0, 0, 0.45))
			Factory.sphere(node, Vector3(-0.24, 0.62, -0.12), 0.07, mat(Color(1, 0.9, 0.45), 0, 0.35, 1.2), "ZarowkaStoluPro")
			sign_label(node, Vector3(0.18, -0.02, 0.26), "PRO", 54, yellow_m.albedo_color)
	elif id in ["lakierowanie", "malowanie_specjalne", "blacharka_lakier"]:
		# Błyszczący panel karoserii; wzory / pistolet / młotek mówią, która to usługa.
		box(node, Vector3(-0.08, -0.02, 0), Vector3(0.66, 0.52, 0.07), mat(c, 0.9, 0.18), "PanelLakierowany")
		box(node, Vector3(-0.22, 0.1, 0.045), Vector3(0.34, 0.07, 0.012), mat(Color.WHITE, 0.6, 0.2), "PolyskLakieru", Vector3(0, 0, -0.35))
		if id == "malowanie_specjalne":
			for i in range(3):
				box(node, Vector3(-0.28 + float(i) * 0.2, -0.12 + float(i) * 0.05, 0.05), Vector3(0.1, 0.34, 0.012), mat(Color.from_hsv(float(i) / 3.0, 0.9, 0.95), 0.5, 0.35), "WzorMalowania", Vector3(0, 0, -0.5))
			sign_label(node, Vector3(-0.08, 0.34, 0.06), "WZORY 🎨", 46, Color.WHITE)
		elif id == "lakierowanie":
			box(node, Vector3(0.38, 0.14, 0.1), Vector3(0.24, 0.1, 0.1), metal, "PistoletLakierniczy")
			box(node, Vector3(0.34, -0.04, 0.1), Vector3(0.09, 0.28, 0.09), red_m, "RekojescPistoletu", Vector3(0, 0, 0.25))
			cyl(node, Vector3(0.38, 0.3, 0.1), 0.07, 0.14, mat(Color.WHITE, 0.3, 0.5), "KubekLakieru")
			for i in range(4):
				Factory.sphere(node, Vector3(0.18 - float(i) * 0.07, 0.14 + sin(float(i) * 1.7) * 0.06, 0.12), 0.028, mat(c.lightened(0.3), 0.4, 0.4), "MgiełkaLakieru")
		else:
			cyl(node, Vector3(0.36, -0.05, 0.1), 0.032, 0.5, mat(Color(0.6, 0.42, 0.22), 0, 0.85), "TrzonekMlotkaBlacharskiego", Vector3(0, 0, -0.55))
			box(node, Vector3(0.48, 0.16, 0.1), Vector3(0.24, 0.11, 0.11), metal, "GlowkaMlotkaBlacharskiego", Vector3(0, 0, -0.55))
			box(node, Vector3(-0.08, -0.2, 0.05), Vector3(0.4, 0.12, 0.014), mat(Color(0.75, 0.76, 0.8), 0.85, 0.3), "LatkaBlacharska")
	elif id == "folia_kolorowa":
		cyl(node, Vector3(-0.28, 0.02, 0), 0.17, 0.62, mat(c, 0.75, 0.25), "RolkaFolii", Vector3(0.25, 0, 0.18), 26)
		cyl(node, Vector3(-0.28, 0.34, 0.06), 0.07, 0.03, mat(Color.WHITE, 0, 0.6), "SrodekRolkiFolii", Vector3(0.25, 0, 0.18), 18)
		box(node, Vector3(0.16, -0.12, 0.08), Vector3(0.58, 0.46, 0.018), mat(Color(c, 0.82), 0.7, 0.22), "RozwinietaFolia", Vector3(0, -0.18, -0.12))
		box(node, Vector3(0.02, 0.12, 0.11), Vector3(0.4, 0.06, 0.01), mat(Color.WHITE, 0.5, 0.25), "PolyskFolii", Vector3(0, 0, -0.35))
	elif id == "wosk":
		cyl(node, Vector3(-0.12, -0.12, 0), 0.26, 0.24, mat(Color(0.12, 0.3, 0.75), 0.35, 0.45), "PuszkaWosku", Vector3.ZERO, 28)
		cyl(node, Vector3(-0.12, 0.03, 0), 0.27, 0.06, yellow_m, "WieczkoWosku", Vector3.ZERO, 28)
		sign_label(node, Vector3(-0.12, -0.12, 0.27), "WOSK ✨", 50, Color.WHITE)
		box(node, Vector3(0.3, -0.2, 0.08), Vector3(0.3, 0.14, 0.24), mat(Color(1, 0.85, 0.25), 0, 0.95), "GabkaDoWosku", Vector3(0, 0.35, 0))
	elif id == "neony_led":
		box(node, Vector3(0, 0.12, -0.08), Vector3(0.78, 0.24, 0.34), mat(Color(0.08, 0.09, 0.14), 0.6, 0.4), "AutoDoNeonow")
		box(node, Vector3(-0.04, 0.32, -0.08), Vector3(0.44, 0.18, 0.32), mat(Color(0.2, 0.45, 0.75, 0.65), 0.5, 0.25), "KabinaDoNeonow")
		for sx in [-1.0, 1.0]:
			cyl(node, Vector3(sx * 0.27, -0.04, 0.1), 0.11, 0.07, dark, "KoloDoNeonow", Vector3(PI / 2.0, 0, 0), 20)
		for i in range(3):
			var neon_c := Color.from_hsv(float(i) / 3.0, 0.95, 1.0)
			cyl(node, Vector3(0, -0.2 - float(i) * 0.07, 0.12), 0.028, 0.8, mat(neon_c, 0, 0.25, 2.2), "RurkaNeonowa", Vector3(0, 0, PI / 2.0), 14)
	elif id == "ladowarka_ev":
		box(node, Vector3(-0.2, 0.02, 0), Vector3(0.42, 0.58, 0.18), mat(Color(0.92, 0.93, 0.95), 0.3, 0.45), "LadowarkaEVSkrzynka")
		box(node, Vector3(-0.2, 0.14, 0.1), Vector3(0.3, 0.2, 0.015), mat(Color(0.1, 0.75, 0.35), 0, 0.3, 0.9), "EkranLadowarkiEV")
		sign_label(node, Vector3(-0.2, 0.14, 0.12), "EV ⚡", 56, Color.WHITE)
		Factory.torus(node, Vector3(0.24, -0.05, 0.05), 0.13, 0.2, dark, "KabelLadowarkiEV", Vector3(0, 0.3, 0))
		box(node, Vector3(0.38, 0.22, 0.08), Vector3(0.13, 0.3, 0.13), mat(Color(0.15, 0.65, 0.3), 0.3, 0.5), "WtyczkaEV", Vector3(0, 0, -0.35))
	elif id == "glosniki":
		for sx in [-1.0, 1.0]:
			box(node, Vector3(sx * 0.27, 0.08, -0.04), Vector3(0.34, 0.46, 0.24), mat(Color(0.1, 0.1, 0.13), 0.3, 0.7), "KolumnaGlosnikowa")
			cyl(node, Vector3(sx * 0.27, 0.0, 0.09), 0.13, 0.04, mat(Color(0.25, 0.28, 0.36), 0.4, 0.6), "MembranaGlosnika", Vector3(PI / 2.0, 0, 0), 24)
			cyl(node, Vector3(sx * 0.27, 0.0, 0.12), 0.055, 0.03, red_m, "SrodekGlosnika", Vector3(PI / 2.0, 0, 0), 18)
			cyl(node, Vector3(sx * 0.27, 0.24, 0.09), 0.05, 0.035, chrome, "GlosnikWysokotonowy", Vector3(PI / 2.0, 0, 0), 18)
		box(node, Vector3(0, -0.3, 0.05), Vector3(0.52, 0.16, 0.2), dark, "RadioSamochodowe")
		box(node, Vector3(-0.1, -0.3, 0.16), Vector3(0.28, 0.09, 0.012), mat(Color(0.15, 0.8, 0.9), 0, 0.3, 1.0), "WyswietlaczRadia")
		cyl(node, Vector3(0.18, -0.3, 0.16), 0.045, 0.04, chrome, "PokretloRadia", Vector3(PI / 2.0, 0, 0), 16)
	elif id == "plug_sniezny":
		box(node, Vector3(0, -0.02, 0.08), Vector3(0.92, 0.44, 0.07), yellow_m, "LemieszPluga", Vector3(-0.18, 0.28, 0))
		box(node, Vector3(0, -0.26, 0.14), Vector3(0.92, 0.07, 0.05), metal, "OstrzePluga", Vector3(-0.18, 0.28, 0))
		for i in range(4):
			box(node, Vector3(-0.33 + float(i) * 0.22, 0.02, 0.13), Vector3(0.07, 0.36, 0.02), mat(Color(0.15, 0.15, 0.18), 0.4, 0.6), "ZebroPluga", Vector3(-0.18, 0.28, 0))
		box(node, Vector3(0, 0.02, -0.22), Vector3(0.16, 0.14, 0.42), dark, "MocowaniePluga")
		Factory.sphere(node, Vector3(-0.3, -0.34, 0.24), 0.11, mat(Color.WHITE, 0, 0.9), "SniegPrzyPlugu")
		Factory.sphere(node, Vector3(0.28, -0.36, 0.22), 0.09, mat(Color.WHITE, 0, 0.9), "SniegPrzyPlugu")
	elif id == "spoiler":
		box(node, Vector3(0, 0.24, 0), Vector3(0.92, 0.07, 0.34), mat(c, 0.85, 0.28), "SkrzydloSpoilera", Vector3(-0.16, 0, 0))
		for sx in [-1.0, 1.0]:
			box(node, Vector3(sx * 0.44, 0.24, 0), Vector3(0.05, 0.24, 0.36), mat(c.darkened(0.15), 0.85, 0.3), "BokSpoilera")
			box(node, Vector3(sx * 0.28, -0.02, 0), Vector3(0.09, 0.48, 0.12), dark, "NozkaSpoilera", Vector3(0.12, 0, sx * -0.1))
		box(node, Vector3(0, -0.28, 0), Vector3(0.72, 0.06, 0.3), mat(c.darkened(0.25), 0.8, 0.35), "KlapaPodSpoiler")
	elif id == "bagaznik_dachowy":
		box(node, Vector3(0, 0.08, 0), Vector3(0.88, 0.3, 0.46), mat(Color(0.12, 0.13, 0.17), 0.55, 0.35), "BoxDachowy")
		box(node, Vector3(0, 0.26, 0), Vector3(0.78, 0.1, 0.4), mat(Color(0.22, 0.24, 0.3), 0.6, 0.3), "WiekoBoxaDachowego")
		box(node, Vector3(0, 0.1, 0.24), Vector3(0.7, 0.05, 0.015), yellow_m, "PasekBoxaDachowego")
		for sx in [-1.0, 1.0]:
			box(node, Vector3(sx * 0.3, -0.16, 0), Vector3(0.08, 0.2, 0.52), metal, "BelkaDachowa")
			cyl(node, Vector3(sx * 0.3, -0.28, 0.18), 0.045, 0.06, dark, "StopkaBelki", Vector3(PI / 2.0, 0, 0), 14)
			cyl(node, Vector3(sx * 0.3, -0.28, -0.18), 0.045, 0.06, dark, "StopkaBelki", Vector3(PI / 2.0, 0, 0), 14)
	elif id == "zderzak_sportowy":
		box(node, Vector3(0, -0.05, 0.05), Vector3(0.62, 0.34, 0.22), mat(c, 0.85, 0.3), "ZderzakSrodek")
		for sx in [-1.0, 1.0]:
			box(node, Vector3(sx * 0.42, -0.05, -0.05), Vector3(0.34, 0.32, 0.2), mat(c, 0.85, 0.3), "ZderzakBok", Vector3(0, sx * -0.55, 0))
			cyl(node, Vector3(sx * 0.3, -0.12, 0.18), 0.07, 0.04, mat(Color(1, 0.95, 0.65), 0.3, 0.25, 0.9), "HalogenZderzaka", Vector3(PI / 2.0, 0, 0), 18)
		box(node, Vector3(0, -0.08, 0.17), Vector3(0.44, 0.18, 0.02), dark, "GrillZderzaka")
		for i in range(5):
			box(node, Vector3(-0.16 + float(i) * 0.08, -0.08, 0.19), Vector3(0.025, 0.16, 0.012), metal, "KratkaZderzaka")
		box(node, Vector3(0, 0.16, 0.16), Vector3(0.34, 0.11, 0.015), mat(Color.WHITE, 0, 0.5), "TablicaZderzaka")
		sign_label(node, Vector3(0, 0.16, 0.18), "BANAN 1", 42, Color(0.08, 0.1, 0.16))
	elif id == "narzedzie_srubokret":
		cyl(node, Vector3(-0.22, -0.08, 0), 0.11, 0.42, red_m, "RekojescSrubokreta", Vector3(0, 0, -0.9), 18)
		for i in range(3):
			cyl(node, Vector3(-0.3 + float(i) * 0.09, -0.16 + float(i) * 0.09, 0.1), 0.115, 0.035, yellow_m, "PasekSrubokreta", Vector3(0, 0, -0.9), 18)
		cyl(node, Vector3(0.18, 0.16, 0), 0.032, 0.52, chrome, "GrotSrubokreta", Vector3(0, 0, -0.9), 14)
		box(node, Vector3(0.42, 0.34, 0), Vector3(0.16, 0.035, 0.07), metal, "KoniecSrubokreta", Vector3(0, 0, 0.65))
	elif id == "narzedzie_klucze":
		box(node, Vector3(0, -0.18, -0.05), Vector3(0.78, 0.3, 0.42), mat(Color(0.12, 0.14, 0.2), 0.5, 0.55), "WalizkaKluczy")
		box(node, Vector3(0, 0.22, -0.24), Vector3(0.78, 0.5, 0.06), mat(Color(0.16, 0.2, 0.3), 0.5, 0.55), "WiekoWalizkiKluczy", Vector3(-0.35, 0, 0))
		for i in range(6):
			cyl(node, Vector3(-0.3 + float(i) * 0.12, 0.0, 0.08), 0.045, 0.12, chrome, "NasadkaKlucza", Vector3(PI / 2.0, 0, 0), 6)
		box(node, Vector3(0, -0.2, 0.18), Vector3(0.56, 0.07, 0.04), chrome, "Grzechotka", Vector3(0, 0, 0.12))
		cyl(node, Vector3(-0.3, -0.24, 0.19), 0.07, 0.05, metal, "GlowkaGrzechotki", Vector3(PI / 2.0, 0, 0), 18)
	elif id == "narzedzie_lewarek":
		for sx in [-1.0, 1.0]:
			box(node, Vector3(sx * 0.17, 0.08, 0), Vector3(0.07, 0.55, 0.09), red_m, "RamieLewarka", Vector3(0, 0, sx * 0.62))
			box(node, Vector3(sx * 0.17, -0.24, 0), Vector3(0.07, 0.5, 0.09), red_m, "RamieLewarkaDol", Vector3(0, 0, sx * -0.62))
		box(node, Vector3(0, 0.34, 0), Vector3(0.34, 0.07, 0.24), dark, "PodporaLewarka")
		box(node, Vector3(0, -0.46, 0), Vector3(0.5, 0.06, 0.28), dark, "PodstawaLewarka")
		cyl(node, Vector3(0.34, -0.08, 0.08), 0.025, 0.55, chrome, "SrubaLewarka", Vector3(0, 0, PI / 2.0), 12)
		cyl(node, Vector3(0.58, -0.08, 0.08), 0.045, 0.12, yellow_m, "KorbaLewarka", Vector3(0, 0, PI / 2.0), 14)
	elif id == "narzedzie_klucz_kol":
		cyl(node, Vector3(0, 0, 0), 0.04, 0.86, chrome, "KluczKolPoziom", Vector3(0, 0, PI / 2.0), 14)
		cyl(node, Vector3(0, 0, 0), 0.04, 0.86, chrome, "KluczKolPion", Vector3.ZERO, 14)
		for cfg in [[0.46, 0.0], [-0.46, 0.0], [0.0, 0.46], [0.0, -0.46]]:
			cyl(node, Vector3(cfg[0], cfg[1], 0.04), 0.075, 0.12, dark, "NasadkaKluczaKol", Vector3(PI / 2.0, 0, 0), 6)
		cyl(node, Vector3(0, 0, 0.05), 0.09, 0.08, red_m, "SrodekKluczaKol", Vector3(PI / 2.0, 0, 0), 18)
	elif id == "narzedzie_szczypce":
		for sx in [-1.0, 1.0]:
			cyl(node, Vector3(sx * 0.14, -0.24, 0), 0.055, 0.48, red_m, "RekojescSzczypiec", Vector3(0, 0, sx * -0.32), 14)
			box(node, Vector3(sx * 0.07, 0.24, 0), Vector3(0.11, 0.42, 0.07), metal, "SzczenaSzczypiec", Vector3(0, 0, sx * 0.18))
		cyl(node, Vector3(0, 0.02, 0.05), 0.07, 0.06, dark, "OsSzczypiec", Vector3(PI / 2.0, 0, 0), 18)
	elif id == "narzedzie_tasma":
		box(node, Vector3(-0.24, -0.05, 0), Vector3(0.42, 0.44, 0.24), yellow_m, "ObudowaTasmy")
		cyl(node, Vector3(-0.24, -0.05, 0.13), 0.13, 0.03, dark, "SrodekTasmy", Vector3(PI / 2.0, 0, 0), 24)
		sign_label(node, Vector3(-0.24, -0.05, 0.16), "5 m", 54, Color.WHITE)
		box(node, Vector3(0.24, -0.2, 0.05), Vector3(0.58, 0.11, 0.025), mat(Color(1, 0.92, 0.45), 0.4, 0.45), "WysunietaTasma", Vector3(0, 0, -0.08))
		for i in range(6):
			box(node, Vector3(0.02 + float(i) * 0.09, -0.2, 0.07), Vector3(0.014, 0.07, 0.01), dark, "PodzialkaTasmy")
	elif id == "narzedzie_poziomica":
		box(node, Vector3(0, 0, 0), Vector3(0.92, 0.16, 0.09), yellow_m, "PoziomicaKorpus")
		for cfg in [[-0.3, 0.0], [0.0, 0.0], [0.3, 0.0]]:
			box(node, Vector3(cfg[0], cfg[1], 0.055), Vector3(0.18, 0.09, 0.015), mat(Color(0.65, 0.95, 0.55), 0.2, 0.3, 0.45), "LibellaPoziomicy")
			Factory.sphere(node, Vector3(cfg[0], cfg[1], 0.07), 0.028, mat(Color.WHITE, 0.2, 0.3), "BabelPoziomicy")
		for sx in [-1.0, 1.0]:
			box(node, Vector3(sx * 0.48, 0, 0), Vector3(0.06, 0.2, 0.11), dark, "KoniecPoziomicy")
	elif id == "narzedzie_kable":
		Factory.torus(node, Vector3(-0.18, 0.02, 0), 0.16, 0.27, red_m, "ZwojKablaCzerwonego", Vector3(0, 0.25, 0))
		Factory.torus(node, Vector3(0.22, -0.08, 0.06), 0.13, 0.23, dark, "ZwojKablaCzarnego", Vector3(0, -0.25, 0))
		for cfg in [[-0.42, 0.3, red_m], [0.44, 0.18, dark]]:
			box(node, Vector3(cfg[0], cfg[1], 0.08), Vector3(0.09, 0.24, 0.07), cfg[2], "ZaciskKabla", Vector3(0, 0, 0.5))
			box(node, Vector3(cfg[0] + 0.08, cfg[1] + 0.12, 0.08), Vector3(0.16, 0.045, 0.05), chrome, "ZabkiZacisku", Vector3(0, 0, 0.5))
		sign_label(node, Vector3(0, -0.42, 0.1), "+  −", 58, Color(0.1, 0.1, 0.12))
	elif id == "narzedzie_tester":
		box(node, Vector3(-0.12, 0, 0), Vector3(0.44, 0.66, 0.14), yellow_m, "MiernikElektryczny")
		box(node, Vector3(-0.12, 0.18, 0.08), Vector3(0.32, 0.16, 0.015), mat(Color(0.75, 0.92, 0.8), 0, 0.3, 0.6), "WyswietlaczMiernika")
		sign_label(node, Vector3(-0.12, 0.18, 0.1), "12.4 V", 48, Color(0.08, 0.15, 0.1))
		cyl(node, Vector3(-0.12, -0.14, 0.09), 0.13, 0.05, dark, "PokretloMiernika", Vector3(PI / 2.0, 0, 0), 24)
		box(node, Vector3(-0.12, -0.08, 0.12), Vector3(0.025, 0.11, 0.012), mat(Color.WHITE, 0, 0.5), "WskaznikMiernika")
		cyl(node, Vector3(0.3, -0.18, 0.05), 0.022, 0.5, red_m, "SondaCzerwona", Vector3(0, 0, -0.45), 10)
		cyl(node, Vector3(0.42, -0.2, 0.05), 0.022, 0.5, dark, "SondaCzarna", Vector3(0, 0, -0.3), 10)
	elif id in ["narzedzie_lopata_snieg", "narzedzie_szpadel"]:
		cyl(node, Vector3(0.08, 0.12, 0), 0.035, 0.72, mat(Color(0.62, 0.44, 0.24), 0, 0.85), "TrzonekLopaty", Vector3(0, 0, 0.28), 12)
		box(node, Vector3(-0.04, 0.5, 0), Vector3(0.24, 0.07, 0.07), dark, "UchwytLopaty", Vector3(0, 0, 0.28))
		if id == "narzedzie_lopata_snieg":
			box(node, Vector3(-0.18, -0.34, 0.04), Vector3(0.62, 0.42, 0.06), blue_m, "SzulaLopatySniegowej", Vector3(-0.2, 0, 0.12))
			box(node, Vector3(-0.18, -0.56, 0.08), Vector3(0.62, 0.06, 0.04), metal, "OstrzeLopatySniegowej")
			Factory.sphere(node, Vector3(-0.3, -0.2, 0.12), 0.12, mat(Color.WHITE, 0, 0.9), "SniegNaLopacie")
			Factory.sphere(node, Vector3(-0.05, -0.24, 0.12), 0.09, mat(Color.WHITE, 0, 0.9), "SniegNaLopacie")
		else:
			box(node, Vector3(-0.16, -0.32, 0.03), Vector3(0.34, 0.48, 0.05), metal, "SzulaSzpadla", Vector3(-0.15, 0, 0.15))
			box(node, Vector3(-0.2, -0.6, 0.05), Vector3(0.2, 0.16, 0.045), metal, "CzubekSzpadla", Vector3(0, 0, 0.78))
			Factory.sphere(node, Vector3(-0.3, -0.52, 0.12), 0.1, mat(Color(0.35, 0.22, 0.12), 0, 0.95), "ZiemiaNaSzpadlu")
	elif id == "narzedzie_zestaw_mycie":
		cyl(node, Vector3(-0.18, -0.18, 0), 0.27, 0.42, blue_m, "WiadroDoMycia", Vector3.ZERO, 26)
		cyl(node, Vector3(-0.18, 0.05, 0), 0.29, 0.05, mat(Color(0.75, 0.92, 1), 0.2, 0.35), "PianaWMycie", Vector3.ZERO, 26)
		for i in range(5):
			Factory.sphere(node, Vector3(-0.34 + float(i) * 0.09, 0.1 + sin(float(i) * 2.1) * 0.025, 0.08), 0.045, mat(Color.WHITE, 0.1, 0.5), "BabelPiany")
		box(node, Vector3(0.28, -0.28, 0.08), Vector3(0.3, 0.15, 0.24), yellow_m, "GabkaDoMycia", Vector3(0, 0.3, 0))
		cyl(node, Vector3(0.34, 0.12, -0.05), 0.09, 0.42, mat(Color(0.2, 0.8, 0.45), 0.3, 0.5), "ButelkaSzamponu", Vector3.ZERO, 18)
		box(node, Vector3(0.34, 0.42, -0.05), Vector3(0.2, 0.08, 0.09), dark, "SpryskiwaczSzamponu")
	elif id == "narzedzie_spawarka":
		box(node, Vector3(-0.12, -0.08, 0), Vector3(0.58, 0.52, 0.42), mat(Color(0.9, 0.55, 0.08), 0.35, 0.5), "SpawarkaKorpus")
		box(node, Vector3(-0.12, 0.24, 0), Vector3(0.4, 0.08, 0.1), dark, "UchwytSpawarki")
		cyl(node, Vector3(-0.28, 0.02, 0.23), 0.09, 0.05, dark, "PokretloSpawarki", Vector3(PI / 2.0, 0, 0), 20)
		box(node, Vector3(0.02, 0.08, 0.22), Vector3(0.2, 0.12, 0.015), mat(Color(0.1, 0.2, 0.35), 0, 0.3, 0.7), "WyswietlaczSpawarki")
		sign_label(node, Vector3(-0.12, -0.28, 0.23), "⚡ SPAWARKA", 42, Color.WHITE)
		cyl(node, Vector3(0.38, -0.18, 0.1), 0.025, 0.55, dark, "KabelSpawarki", Vector3(0, 0, -0.7), 10)
		box(node, Vector3(0.52, 0.08, 0.12), Vector3(0.08, 0.3, 0.08), red_m, "UchwytElektrody", Vector3(0, 0, -0.5))
		for i in range(5):
			Factory.sphere(node, Vector3(0.58 + sin(float(i) * 2.4) * 0.09, 0.26 + cos(float(i) * 1.9) * 0.07, 0.14), 0.022, mat(Color(1, 0.75, 0.15), 0, 0.3, 2.0), "IskraSpawarki")
	elif id == "felgi_sportowe":
		# Same felgi, bez opon — od razu widać różnicę.
		for cfg in [[-0.16, 0.02, 0.1, 0.3], [0.3, -0.18, -0.12, 0.22]]:
			cyl(node, Vector3(cfg[0], cfg[1], cfg[2]), cfg[3], 0.13, chrome, "FelgaBezOpony", Vector3(PI / 2.0, 0, 0), 28)
			cyl(node, Vector3(cfg[0], cfg[1], cfg[2] + 0.07), cfg[3] * 0.72, 0.03, dark, "WnetrzeFelgi", Vector3(PI / 2.0, 0, 0), 24)
			for i in range(5):
				var a := TAU * float(i) / 5.0
				box(node, Vector3(cfg[0] + sin(a) * cfg[3] * 0.42, cfg[1] + cos(a) * cfg[3] * 0.42, cfg[2] + 0.09), Vector3(0.055, cfg[3] * 0.85, 0.035), chrome, "RamieFelgiSportowej", Vector3(0, 0, -a))
	elif id in ["opony_nowe", "opony_terenowe", "kola_zimowe", "kola_zestaw"]:
		# Koło z przodu + drugie z tyłu; terenowe mają wielki bieżnik, zimowe płatki.
		for cfg in [[0.24, -0.14, -0.16, 0.26], [-0.12, 0.04, 0.08, 0.34]]:
			cyl(node, Vector3(cfg[0], cfg[1], cfg[2]), cfg[3], 0.24, mat(Color(0.05, 0.05, 0.06), 0, 0.95), "OponaNaPolce", Vector3(PI / 2.0, 0, 0), 30)
			cyl(node, Vector3(cfg[0], cfg[1], cfg[2] + 0.1), cfg[3] * 0.58, 0.05, chrome, "FelgaNaPolce", Vector3(PI / 2.0, 0, 0), 26)
			for i in range(5):
				var a := TAU * float(i) / 5.0
				box(node, Vector3(cfg[0] + sin(a) * cfg[3] * 0.3, cfg[1] + cos(a) * cfg[3] * 0.3, cfg[2] + 0.14), Vector3(0.055, cfg[3] * 0.62, 0.04), metal, "RamieFelgi", Vector3(0, 0, -a))
		if id == "opony_terenowe":
			for i in range(12):
				var a := TAU * float(i) / 12.0
				box(node, Vector3(-0.12 + sin(a) * 0.37, 0.04 + cos(a) * 0.37, 0.08), Vector3(0.13, 0.09, 0.28), dark, "WielkiBieznikTerenowy", Vector3(0, 0, -a))
			cyl(node, Vector3(0.42, -0.05, 0.12), 0.09, 0.5, red_m, "SprezynaLiftu", Vector3.ZERO, 14)
			sign_label(node, Vector3(-0.12, 0.04, 0.26), "4x4", 54, yellow_m.albedo_color)
		elif id == "kola_zimowe":
			sign_label(node, Vector3(-0.12, 0.42, 0.2), "❄ ZIMA ❄", 52, Color(0.35, 0.75, 1))
			for i in range(8):
				var a := TAU * float(i) / 8.0
				box(node, Vector3(-0.12 + sin(a) * 0.3, 0.04 + cos(a) * 0.3, 0.22), Vector3(0.035, 0.09, 0.015), mat(Color.WHITE, 0.3, 0.5), "KolecZimowy", Vector3(0, 0, -a))
		else:
			sign_label(node, Vector3(-0.12, 0.44, 0.18), "NOWE x4", 50, Color(0.2, 0.85, 0.35))
	elif id == "kierownica_sportowa":
		Factory.torus(node, Vector3.ZERO, 0.24, 0.32, dark, "WieniecKierownicy", Vector3(PI / 2.0, 0, 0))
		box(node, Vector3(0, 0.26, 0.03), Vector3(0.3, 0.07, 0.04), red_m, "PasekKierownicy")
		box(node, Vector3(0, -0.02, 0.02), Vector3(0.56, 0.08, 0.05), metal, "RamionaKierownicy")
		box(node, Vector3(0, -0.2, 0.02), Vector3(0.09, 0.34, 0.05), metal, "DolneRamieKierownicy")
		cyl(node, Vector3(0, 0, 0.06), 0.11, 0.07, mat(Color(0.15, 0.16, 0.2), 0.4, 0.55), "PoduszkaKierownicy", Vector3(PI / 2.0, 0, 0), 22)
		sign_label(node, Vector3(0, 0, 0.11), "🏁", 52, Color.WHITE)
	elif id.contains("telefon"):
		box(node, Vector3(0, 0, 0), Vector3(0.34, 0.5, 0.1), mat(Color(0.95, 0.95, 0.97), 0.2, 0.5), "PudelkoTelefonu")
		box(node, Vector3(0, 0.02, 0.06), Vector3(0.16, 0.34, 0.02), mat(Color(0.05, 0.05, 0.08), 0.5, 0.3), "TelefonNaPolce")
		box(node, Vector3(0, 0.02, 0.075), Vector3(0.14, 0.3, 0.008), mat(Color(0.15, 0.55, 0.9), 0, 0.3, 1.0), "EkranTelefonu")
	elif id in ["silnik_v4", "silnik_mocniejszy", "naprawa_silnika", "silnik_benzyna_slaby", "silnik_benzyna_mocny"]:
		box(node, Vector3(0, -0.05, 0), Vector3(0.66, 0.42, 0.52), mat(Color(0.3, 0.32, 0.36), 0.8, 0.35), "BlokSilnika")
		box(node, Vector3(0, 0.26, 0), Vector3(0.5, 0.16, 0.42), mat(c, 0.5, 0.4), "PokrywaSilnika")
		for i in range(4):
			cyl(node, Vector3(-0.24 + float(i) * 0.16, 0.38, 0), 0.045, 0.1, dark, "SwiecaSilnika")
		cyl(node, Vector3(0.38, 0, 0), 0.14, 0.08, metal, "KoloPasowe", Vector3(0, 0, PI / 2.0))
	elif id in ["opony_nowe", "opony_terenowe", "kola_zimowe", "felgi_sportowe"]:
		cyl(node, Vector3.ZERO, 0.32, 0.24, mat(Color(0.05, 0.05, 0.06), 0, 0.95), "OponaNaPolce", Vector3(PI / 2.0, 0, 0), 28)
		cyl(node, Vector3(0, 0, 0.1), 0.19, 0.05, mat(Color(0.82, 0.85, 0.9), 0.9, 0.22), "FelgaNaPolce", Vector3(PI / 2.0, 0, 0), 24)
		for i in range(5):
			var a := TAU * float(i) / 5.0
			box(node, Vector3(sin(a) * 0.1, cos(a) * 0.1, 0.13), Vector3(0.06, 0.2, 0.04), metal, "RamieFelgi", Vector3(0, 0, -a))
	elif id in ["tarcze_hamulcowe", "hamulce_zestaw"]:
		cyl(node, Vector3.ZERO, 0.27, 0.045, mat(Color(0.68, 0.7, 0.74), 0.95, 0.3), "TarczaHamulcowa", Vector3(PI / 2.0, 0, 0), 32)
		for i in range(8):
			var a := TAU * float(i) / 8.0
			cyl(node, Vector3(sin(a) * 0.19, cos(a) * 0.19, 0.03), 0.02, 0.02, dark, "OtworTarczy", Vector3(PI / 2.0, 0, 0), 10)
		box(node, Vector3(0.18, 0.16, 0.05), Vector3(0.14, 0.2, 0.1), mat(Color(0.85, 0.08, 0.08), 0.3, 0.4), "ZaciskHamulca")
	elif id in ["fotele_skorzane", "wnetrze_zestaw"]:
		box(node, Vector3(0, -0.18, 0), Vector3(0.52, 0.15, 0.52), mat(c, 0, 0.85), "SiedziskoFotela")
		box(node, Vector3(0, 0.18, 0.24), Vector3(0.52, 0.62, 0.13), mat(c, 0, 0.85), "OparcieFotela")
		box(node, Vector3(0, 0.58, 0.27), Vector3(0.3, 0.17, 0.1), mat(c, 0, 0.85), "ZaglowekFotela")
		if id == "wnetrze_zestaw":
			Factory.torus(node, Vector3(-0.42, 0.28, -0.18), 0.13, 0.18, dark, "KierownicaWnetrza", Vector3(PI / 2.0, 0, 0))
			box(node, Vector3(0.34, 0.3, -0.18), Vector3(0.42, 0.2, 0.08), dark, "ZegaryWnetrza")
			cyl(node, Vector3(0.26, 0.3, -0.13), 0.06, 0.03, mat(Color.WHITE, 0.3, 0.4), "ZegarWnetrza", Vector3(PI / 2.0, 0, 0), 18)
			cyl(node, Vector3(0.43, 0.3, -0.13), 0.06, 0.03, mat(Color.WHITE, 0.3, 0.4), "ZegarWnetrza2", Vector3(PI / 2.0, 0, 0), 18)
	elif name_l.contains("kierownic"):
		var rim := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.19
		torus.outer_radius = 0.24
		torus.material = dark
		rim.mesh = torus
		rim.rotation.x = PI / 2.0
		node.add_child(rim)
		box(node, Vector3.ZERO, Vector3(0.42, 0.07, 0.05), dark, "RamieKierownicy")
	elif id.contains("mlotek") or name_l.contains("młotek"):
		cyl(node, Vector3(0, -0.1, 0), 0.035, 0.55, mat(Color(0.6, 0.42, 0.22), 0, 0.85), "TrzonekMlotka", Vector3(0, 0, 0.5))
		box(node, Vector3(0.16, 0.18, 0), Vector3(0.3, 0.13, 0.13), metal, "GlowkaMlotka", Vector3(0, 0, 0.5))
	elif id.contains("wiertarka") or name_l.contains("wiertarka"):
		box(node, Vector3(0, 0.08, 0), Vector3(0.5, 0.2, 0.18), mat(Color(0.1, 0.55, 0.3), 0.3, 0.5), "Wiertarka")
		box(node, Vector3(-0.05, -0.18, 0), Vector3(0.14, 0.36, 0.15), dark, "RekojescWiertarki")
		cyl(node, Vector3(0.36, 0.08, 0), 0.018, 0.24, metal, "Wiertlo", Vector3(0, 0, PI / 2.0))
	elif id == "narzedzie_klucze":
		box(node, Vector3(0, -0.12, 0), Vector3(0.58, 0.3, 0.34), mat(Color(0.85, 0.2, 0.12), 0.3, 0.55), "SkrzynkaNarzedziowa")
		box(node, Vector3(0, 0.08, 0), Vector3(0.34, 0.07, 0.08), dark, "UchwytSkrzynki")
		for i in range(3):
			box(node, Vector3(-0.16 + float(i) * 0.16, 0.2, 0), Vector3(0.05, 0.26, 0.05), metal, "KluczNarzedzie", Vector3(0, 0, -0.3 + float(i) * 0.3))
	elif id == "lakierowanie":
		cyl(node, Vector3.ZERO, 0.17, 0.44, mat(c, 0.6, 0.3), "PuszkaLakieru")
		cyl(node, Vector3(0, 0.26, 0), 0.13, 0.09, mat(Color(0.9, 0.9, 0.92), 0.7, 0.3), "WieczkoLakieru")
		box(node, Vector3(0, 0, 0.165), Vector3(0.24, 0.2, 0.01), mat(Color.WHITE, 0, 0.6), "EtykietaLakieru")
	elif id.contains("akumulator"):
		box(node, Vector3(0, -0.05, 0), Vector3(0.56, 0.4, 0.36), mat(Color(0.12, 0.12, 0.14), 0.3, 0.7), "Akumulator")
		cyl(node, Vector3(-0.17, 0.2, 0), 0.05, 0.1, mat(Color(0.85, 0.1, 0.1), 0.4, 0.4), "KlemaPlus")
		cyl(node, Vector3(0.17, 0.2, 0), 0.05, 0.1, mat(Color(0.2, 0.3, 0.9), 0.4, 0.4), "KlemaMinus")
	elif name_l.contains("reflektor") or name_l.contains("światł") or id.contains("swiatla"):
		box(node, Vector3.ZERO, Vector3(0.58, 0.24, 0.16), mat(Color(0.75, 0.88, 1), 0.6, 0.15, 0.5), "ReflektorNaPolce")
		for k in range(2):
			cyl(node, Vector3((float(k) - 0.5) * 0.26, 0, 0.09), 0.075, 0.04, mat(Color(0.97, 0.99, 1), 0.2, 0.1, 1.2), "SoczewkaReflektora", Vector3(PI / 2.0, 0, 0), 18)
	elif id == "blacharka_lakier":
		box(node, Vector3(0, -0.12, 0), Vector3(0.72, 0.3, 0.42), mat(c, 0.85, 0.3), "KaroseriaNaPolce")
		box(node, Vector3(-0.05, 0.14, 0), Vector3(0.42, 0.24, 0.38), mat(Color(0.55, 0.8, 0.95, 0.5), 0.4, 0.15), "KabinaKaroserii")
	elif id == "fotele_skorzane":
		box(node, Vector3(0, -0.15, 0), Vector3(0.55, 0.18, 0.45), mat(c, 0, 0.85), "ElementWnetrza")
		box(node, Vector3(0, 0.14, 0.18), Vector3(0.55, 0.45, 0.12), mat(c, 0, 0.85), "OparcieWnetrza")
	else:
		box(node, Vector3.ZERO, Vector3(0.52, 0.38, 0.44), mat(c, 0.4, 0.55), "CzescNaPolce")
		box(node, Vector3(0, 0, 0.23), Vector3(0.36, 0.22, 0.01), mat(Color.WHITE, 0, 0.6), "EtykietaCzesci")

	shop_item_detail(node, it, dept, c)

func make_person(parent: Node3D, pos: Vector3, shirt: Color) -> Node3D:
	var p := Node3D.new()
	p.position = pos
	parent.add_child(p)
	var skin := mat(Color(0.96, 0.76, 0.6), 0, 0.7)
	box(p, Vector3(0, 1.05, 0), Vector3(0.46, 0.72, 0.26), mat(shirt, 0, 0.85), "Tors")
	Factory.sphere(p, Vector3(0, 1.62, 0), 0.21, skin, "Glowa")
	box(p, Vector3(0, 1.78, 0), Vector3(0.4, 0.12, 0.4), mat(Color(0.25, 0.16, 0.08), 0, 0.95), "Wlosy")
	for sx in [-1.0, 1.0]:
		var arm := box(p, Vector3(sx * 0.32, 1.12, 0), Vector3(0.13, 0.62, 0.13), mat(shirt, 0, 0.85), "Reka")
		arm.name = "RekaL" if sx < 0 else "RekaR"
		box(p, Vector3(sx * 0.14, 0.36, 0), Vector3(0.17, 0.72, 0.19), mat(Color(0.16, 0.2, 0.38), 0, 0.9), "Noga")
	return p

func build_bank(world: Node3D) -> void:
	# Bank-budynek z drzwiami, witrynami i wnętrzem.
	var wall := mat(Color(0.88, 0.84, 0.74), 0, 0.8)
	building_shell(world, POS_BANK, Vector3(16, 6, 13), wall, mat(Color(0.2, 0.45, 0.3), 0, 0.7), 1.0, 3.0)
	sign_label(world, POS_BANK + Vector3(0, 6.9, 6.9), "🏦 BANK", 210, Color(0.15, 0.65, 0.3))
	var glass := mat(Color(0.55, 0.8, 0.95, 0.4), 0.5, 0.12)
	for wx in [-5.5, -3.2, 3.2, 5.5]:
		box(world, POS_BANK + Vector3(wx, 2.6, 6.55), Vector3(1.9, 3.2, 0.08), glass, "WitrynaBanku")
	# Automatyczne drzwi rozsuwane (otwarte panele po bokach).
	for sx in [-1.0, 1.0]:
		var bd := box(world, POS_BANK + Vector3(sx * 0.8, 1.55, 6.55), Vector3(1.1, 3.1, 0.07), glass, "DrzwiBanku")
		auto_doors.append({"node": bd, "closed_x": POS_BANK.x + sx * 0.8, "open_x": POS_BANK.x + sx * 1.75, "center": POS_BANK + Vector3(0, 0, 6.55)})
	# Wnętrze: lada, okienko, pracownik, poczekalnia, plakat.
	var counter := POS_BANK + Vector3(0, 0, -3.4)
	box(world, counter + Vector3(0, 0.6, 0), Vector3(7, 1.2, 1.1), mat(Color(0.45, 0.3, 0.16), 0, 0.7), "LadaBanku", Vector3.ZERO, true)
	box(world, counter + Vector3(0, 2.1, 0), Vector3(7, 1.7, 0.06), glass, "SzybaOkienka")
	box(world, counter + Vector3(0, 3.35, 0.35), Vector3(4.6, 0.62, 0.07), mat(Color(0.14, 0.4, 0.26), 0, 0.6), "TablicaOkienka")
	sign_label(world, counter + Vector3(0, 3.35, 0.42), "OKIENKO — POŻYCZKI", 92, Color(1, 0.98, 0.85))
	var banker := make_person(world, counter + Vector3(0, 0, -1.2), Color(0.15, 0.25, 0.55))
	sign_label(banker, Vector3(0, 2.25, 0), "Witam w banku!\nPożyczka z umową i terminem.", 84, Color(0.08, 0.35, 0.2))
	for i in range(4):
		var chair := POS_BANK + Vector3(6.2, 0, -1.5 + float(i) * 1.4)
		box(world, chair + Vector3(0, 0.48, 0), Vector3(0.85, 0.1, 0.85), mat(Color(0.25, 0.45, 0.75), 0, 0.8), "KrzesloPoczekalni")
		box(world, chair + Vector3(0.4, 0.95, 0), Vector3(0.1, 0.9, 0.85), mat(Color(0.2, 0.38, 0.68), 0, 0.8), "OparcieKrzesla")
		for lx in [-0.35, 0.35]:
			for lz in [-0.35, 0.35]:
				cyl(world, chair + Vector3(lx, 0.22, lz), 0.035, 0.45, mat(Color(0.3, 0.3, 0.34), 0.7, 0.4), "NogaKrzesla")
	cyl(world, POS_BANK + Vector3(-6.6, 0.35, 1.5), 0.42, 0.7, mat(Color(0.7, 0.35, 0.2), 0, 0.85), "DonicaBanku")
	Factory.sphere(world, POS_BANK + Vector3(-6.6, 1.25, 1.5), 0.62, mat(Color(0.2, 0.55, 0.25), 0, 0.9), "RoslinaBanku")
	box(world, POS_BANK + Vector3(6.8, 2.6, 0), Vector3(0.08, 2.4, 1.8), mat(Color(0.95, 0.85, 0.3), 0, 0.7), "PlakatPozyczki")
	sign_label(world, POS_BANK + Vector3(6.7, 2.9, 0), "POŻYCZKA\n10%", 72, Color(0.6, 0.1, 0.1), Vector3(0, -PI / 2.0, 0))
	var lamp := OmniLight3D.new()
	lamp.position = POS_BANK + Vector3(0, 5.2, 0)
	lamp.light_energy = 0.9
	lamp.omni_range = 16.0
	world.add_child(lamp)
	interactables.append({"pos": counter + Vector3(0, 0, 1.6), "radius": 3.0, "label": "Lada banku\n[E] pożyczka / spłata raty", "action": "bank"})

func build_carwash(world: Node3D) -> void:
	var wall := mat(Color(0.35, 0.75, 0.95), 0.2, 0.6)
	building_shell(world, POS_WASH, Vector3(12, 5, 14), wall, mat(Color(0.15, 0.4, 0.7), 0, 0.7), 1.0, 4.4)
	sign_label(world, POS_WASH + Vector3(0, 6.0, 7.4), "🧽 MYJNIA", 190, Color(0.2, 0.7, 1))
	var brush_m := mat(Color(0.15, 0.45, 0.95), 0, 0.9)
	for i in range(3):
		for sx in [-1.0, 1.0]:
			cyl(world, POS_WASH + Vector3(sx * 2.1, 1.5, -3.5 + float(i) * 3.0), 0.55, 3.0, brush_m, "SzczotkaMyjni")
	# Automat płatniczy przy wjeździe.
	var machine := POS_WASH + Vector3(3.6, 0, 8.6)
	box(world, machine + Vector3(0, 0.8, 0), Vector3(0.8, 1.6, 0.55), mat(Color(0.25, 0.28, 0.34), 0.6, 0.4), "AutomatMyjni", Vector3.ZERO, true)
	box(world, machine + Vector3(0, 1.25, 0.3), Vector3(0.55, 0.45, 0.04), mat(Color(0.1, 0.5, 0.8), 0, 0.3, 0.9), "EkranAutomatu")
	sign_label(world, machine + Vector3(0, 2.15, 0), "AUTOMAT 💳", 72, Color(0.4, 0.85, 1))
	interactables.append({"pos": machine, "radius": 2.8, "label": "Automat myjni\n[E] program mycia i płatność kartą", "action": "carwash"})

func build_station(world: Node3D) -> void:
	# Stacja benzynowa i ładowarki EV OBOK siebie, wspólny plac i sklepik.
	box(world, POS_STATION + Vector3(0, 0.03, 0), Vector3(30, 0.06, 18), mat(Color(0.48, 0.48, 0.5), 0, 0.95), "PlacStacji")
	# Wiata benzynowa (czerwona) po lewej, EV (zielona) po prawej.
	for cfg in [[-7.5, Color(0.85, 0.15, 0.12), "⛽ STACJA BENZYNOWA"], [7.5, Color(0.15, 0.7, 0.3), "🔋 ŁADOWANIE EV"]]:
		var cx: float = cfg[0]
		var cm: Material = mat(cfg[1], 0.3, 0.5)
		box(world, POS_STATION + Vector3(cx, 5.0, 0), Vector3(13, 0.4, 11), cm, "Wiata")
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				cyl(world, POS_STATION + Vector3(cx + sx * 5.6, 2.5, sz * 4.6), 0.27, 5.0, mat(Color(0.8, 0.82, 0.85), 0.8, 0.3), "SlupWiaty")
		box(world, POS_STATION + Vector3(cx, 5.0, -5.62), Vector3(9.5, 0.85, 0.18), mat(Color(0.97, 0.97, 0.95), 0.2, 0.5), "FasadaWiaty")
		sign_label(world, POS_STATION + Vector3(cx, 5.0, -5.76), str(cfg[2]), 110, cfg[1], Vector3(0, PI, 0))
	# Dystrybutory z pistoletami i wężami.
	for i in range(2):
		var pump := POS_STATION + Vector3(-10.5 + float(i) * 6.0, 0, 0)
		box(world, pump + Vector3(0, 0.85, 0), Vector3(0.9, 1.7, 0.6), mat(Color(0.9, 0.9, 0.92), 0.4, 0.4), "Dystrybutor", Vector3.ZERO, true)
		box(world, pump + Vector3(0, 1.35, -0.32), Vector3(0.62, 0.42, 0.04), mat(Color(0.08, 0.2, 0.35), 0, 0.3, 0.9), "WyswietlaczDystrybutora")
		sign_label(world, pump + Vector3(0, 1.38, -0.38), "0,00 zł\n0,00 l", 52, Color(0.6, 1, 0.7), Vector3(0, PI, 0))
		box(world, pump + Vector3(0.55, 1.05, 0), Vector3(0.14, 0.42, 0.2), mat(Color(0.12, 0.12, 0.14), 0.4, 0.6), "Pistolet", Vector3(0, 0, 0.25))
		cyl(world, pump + Vector3(0.52, 0.55, 0), 0.035, 0.95, mat(Color(0.08, 0.08, 0.09), 0, 0.9), "WazDystrybutora", Vector3(0, 0, 0.18))
		interactables.append({"pos": pump, "radius": 3.2, "label": "Dystrybutor\n[E] chwyć pistolet i tankuj (6,50 zł/l)", "action": "fuel"})
	# Ładowarki EV z kablami i wtyczkami.
	for i in range(2):
		var chg := POS_STATION + Vector3(4.5 + float(i) * 6.0, 0, 0)
		box(world, chg + Vector3(0, 0.95, 0), Vector3(0.8, 1.9, 0.55), mat(Color(0.92, 0.94, 0.95), 0.4, 0.4), "LadowarkaEV", Vector3.ZERO, true)
		box(world, chg + Vector3(0, 1.45, -0.3), Vector3(0.55, 0.5, 0.04), mat(Color(0.05, 0.35, 0.2), 0, 0.3, 0.9), "EkranLadowarki")
		sign_label(world, chg + Vector3(0, 1.48, -0.36), "EV ⚡\n0 kWh", 52, Color(0.6, 1, 0.7), Vector3(0, PI, 0))
		box(world, chg + Vector3(-0.52, 1.1, 0), Vector3(0.16, 0.34, 0.22), mat(Color(0.15, 0.7, 0.3), 0.3, 0.5), "WtyczkaEV")
		cyl(world, chg + Vector3(-0.5, 0.55, 0), 0.035, 0.95, mat(Color(0.08, 0.08, 0.09), 0, 0.9), "KabelLadowarki", Vector3(0, 0, -0.15))
		interactables.append({"pos": chg, "radius": 3.2, "label": "Ładowarka EV\n[E] podepnij kabel (1,80 zł/kWh)", "action": "charge"})
	# Sklepik stacji.
	building_shell(world, POS_STATION + Vector3(0, 0, 13.5), Vector3(14, 4.2, 7), mat(Color(0.92, 0.88, 0.8), 0, 0.8), mat(Color(0.7, 0.2, 0.15), 0, 0.7), -1.0, 2.6)
	sign_label(world, POS_STATION + Vector3(0, 5.2, 9.7), "SKLEPIK", 120, Color(0.85, 0.2, 0.12), Vector3(0, PI, 0))

func build_houses(world: Node3D) -> void:
	var neighbors: Array = Logic.NEIGHBORS
	var house_colors := [Color(0.95, 0.85, 0.65), Color(0.85, 0.9, 0.95), Color(0.95, 0.75, 0.7), Color(0.8, 0.92, 0.78), Color(0.92, 0.85, 0.95), Color(0.98, 0.9, 0.75)]
	for i in range(neighbors.size()):
		var nb: Dictionary = neighbors[i]
		var pos: Vector3
		var door_side := -1.0
		if i < 6:
			pos = Vector3(-24.0 + float(i) * 11.0, 0, 36)
		else:
			pos = Vector3(24.0 + float(i - 6) * 11.0, 0, -36)
			door_side = 1.0
		var wall := mat(house_colors[i % house_colors.size()], 0, 0.85)
		building_shell(world, pos, Vector3(8.5, 4.2, 8), wall, mat(Color(0.55, 0.25, 0.18), 0, 0.85), door_side, 1.6)
		# Spadzisty dach z dwóch płyt.
		for sx in [-1.0, 1.0]:
			box(world, pos + Vector3(sx * 2.1, 5.15, 0), Vector3(4.9, 0.18, 9.0), mat(Color(0.6, 0.28, 0.2), 0, 0.85), "DachDomu", Vector3(0, 0, sx * 0.42))
		var door_pos := pos + Vector3(0, 0, door_side * 4.6)
		var door_pivot := Node3D.new()
		door_pivot.position = pos + Vector3(-0.75, 0, door_side * 4.05)
		world.add_child(door_pivot)
		box(door_pivot, Vector3(0.75, 1.35, 0), Vector3(1.5, 2.7, 0.12), mat(Color(0.4, 0.24, 0.12), 0, 0.8), "DrzwiDomu")
		Factory.sphere(door_pivot, Vector3(1.35, 1.35, door_side * 0.12), 0.055, mat(Color(0.85, 0.7, 0.25), 0.9, 0.3), "KlamkaDomu")
		# Skrzynka z nazwiskiem (bez szyldu praca).
		cyl(world, door_pos + Vector3(1.3, 0.4, door_side * 0.7), 0.05, 0.8, mat(Color(0.35, 0.25, 0.15), 0, 0.9), "SlupekSkrzynki")
		box(world, door_pos + Vector3(1.3, 0.95, door_side * 0.7), Vector3(0.55, 0.4, 0.35), mat(Color(0.2, 0.45, 0.8), 0.4, 0.5), "Skrzynka")
		sign_label(world, door_pos + Vector3(1.3, 1.5, door_side * 0.75), str(nb["imie"]), 64, Color.WHITE, Vector3(0, 0 if door_side > 0 else PI, 0))
		for wx in [-2.6, 2.6]:
			box(world, pos + Vector3(wx, 2.3, door_side * 4.03), Vector3(1.66, 1.56, 0.07), mat(Color(0.95, 0.94, 0.9), 0, 0.7), "RamaOknaDomu")
			box(world, pos + Vector3(wx, 2.3, door_side * 4.08), Vector3(1.5, 1.4, 0.08), mat(Color(0.65, 0.82, 0.95, 0.65), 0.5, 0.15), "OknoDomu")
			box(world, pos + Vector3(wx, 2.3, door_side * 4.13), Vector3(0.06, 1.4, 0.04), mat(Color(0.95, 0.94, 0.9), 0, 0.7), "SzczeblinaOkna")
		box(world, pos + Vector3(0, 0.03, door_side * 7.5), Vector3(4.5, 0.06, 6), mat(Color(0.52, 0.52, 0.54), 0, 0.95), "PodjazdDomu")
		var npc := make_person(world, pos + Vector3(0, 0, door_side * 2.5), Color.from_hsv(float(i) / 12.0, 0.6, 0.85))
		npc.visible = false
		var bubble := sign_label(npc, Vector3(0, 2.45, 0), "", 84, Color.WHITE)
		bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		bubble.pixel_size = 0.0032
		houses.append({"pos": pos, "door_pos": door_pos, "door_side": door_side, "neighbor": nb, "npc": npc, "bubble": bubble, "out": false, "door": door_pivot})
		interactables.append({"pos": door_pos, "radius": 2.4, "label": "Drzwi: " + str(nb["imie"]) + "\n[E] zapukaj (praca / sprzedaż / darowizna)", "action": "neighbor", "data": i})

func spawn_car() -> void:
	if car_root:
		car_root.queue_free()
	var paint: Color = COLORS.get(car_color_name, Color.GRAY)
	car = Factory.build(car_id, paint, car_dirty, car_rust and car_id == "golfik" and not body_fixed)
	car_root = car["root"]
	car_root.position = car_pos
	car_root.rotation.y = car_yaw
	add_child(car_root)
	apply_conversion_visual()

func apply_conversion_visual() -> void:
	if car_root == null:
		return
	var kind := ""
	if conversion_id != "":
		kind = conversion_id
	elif upgrades.get("plug", false):
		kind = "plug_sniezny"
	elif upgrades.get("neony", false):
		kind = "neony"
	Factory.add_conversion_visual(car_root, kind)

func build_player() -> void:
	player = make_person(self, player_pos, Color(0.95, 0.75, 0.1))
	player.visible = false

func build_police() -> void:
	var built := Factory.build("golfik", Color(0.94, 0.94, 0.96), false, false)
	police_root = built["root"]
	police_root.position = police_pos
	add_child(police_root)
	var blue := mat(Color(0.08, 0.25, 0.85), 0.5, 0.4)
	box(police_root, Vector3(0, 0.72, 0), Vector3(1.86, 0.3, 2.2), blue, "PasPolicyjny")
	sign_label(police_root, Vector3(-0.95, 0.78, 0), "POLICJA", 72, Color.WHITE, Vector3(0, -PI / 2.0, 0))
	sign_label(police_root, Vector3(0.95, 0.78, 0), "POLICJA", 72, Color.WHITE, Vector3(0, PI / 2.0, 0))
	box(police_root, Vector3(0, 1.9, 0.1), Vector3(1.0, 0.14, 0.34), mat(Color(0.1, 0.1, 0.12), 0.4, 0.6), "BelkaPolicyjna")
	box(police_root, Vector3(-0.26, 1.9, 0.1), Vector3(0.46, 0.16, 0.3), mat(Color(0.1, 0.3, 1), 0, 0.3, 2.5), "KogutPolicyjny")
	box(police_root, Vector3(0.26, 1.9, 0.1), Vector3(0.46, 0.16, 0.3), mat(Color(1, 0.1, 0.1), 0, 0.3, 2.5), "KogutPolicyjny")
	bailiff_root = make_person(self, Vector3(0, -10, 0), Color(0.12, 0.12, 0.14))
	bailiff_root.visible = false
	sign_label(bailiff_root, Vector3(0, 2.3, 0), "KOMORNIK", 64, Color(1, 0.4, 0.4))

func hud_label(parent: Node, pos: Vector2, size: int, color: Color = Color.WHITE) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	parent.add_child(l)
	return l

func build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var top_bar := Panel.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_bottom = 68
	var top_style := StyleBoxFlat.new()
	top_style.bg_color = Color(0.02, 0.04, 0.08, 0.78)
	top_style.border_color = Color(1, 0.85, 0.25, 0.55)
	top_style.border_width_bottom = 2
	top_bar.add_theme_stylebox_override("panel", top_style)
	layer.add_child(top_bar)
	hud_money = hud_label(layer, Vector2(16, 6), 21, Color(1, 0.9, 0.35))
	hud_money.size = Vector2(920, 28)
	hud_money.clip_text = true
	hud_goal = hud_label(layer, Vector2(16, 36), 17, Color(0.85, 0.95, 1))
	hud_goal.size = Vector2(920, 26)
	hud_goal.clip_text = true
	hud_message = hud_label(layer, Vector2(16, 438), 19, Color.WHITE)
	hud_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud_message.size = Vector2(372, 118)
	var msg_style := StyleBoxFlat.new()
	msg_style.bg_color = Color(0.02, 0.04, 0.08, 0.66)
	msg_style.set_corner_radius_all(12)
	msg_style.set_content_margin_all(10)
	hud_message.add_theme_stylebox_override("normal", msg_style)
	hud_message.visible = false
	# Duży panel samouczka po lewej — widoczny, dopóki samouczek trwa.
	tutorial_panel = PanelContainer.new()
	tutorial_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	tutorial_panel.offset_left = 16
	tutorial_panel.offset_right = 472
	tutorial_panel.offset_top = 78
	tutorial_panel.offset_bottom = 368
	tutorial_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tut_style := StyleBoxFlat.new()
	tut_style.bg_color = Color(0.02, 0.08, 0.05, 0.88)
	tut_style.border_color = Color(0.35, 1, 0.55)
	tut_style.set_border_width_all(3)
	tut_style.set_corner_radius_all(16)
	tut_style.set_content_margin_all(14)
	tutorial_panel.add_theme_stylebox_override("panel", tut_style)
	layer.add_child(tutorial_panel)
	tutorial_label = Label.new()
	tutorial_label.add_theme_font_size_override("font_size", 17)
	tutorial_label.add_theme_color_override("font_color", Color.WHITE)
	tutorial_label.custom_minimum_size = Vector2(420, 0)
	tutorial_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tutorial_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tutorial_panel.add_child(tutorial_label)
	hud_tooltip = hud_label(layer, Vector2(0, 0), 22, Color(1, 0.95, 0.55))
	hud_tooltip.set_anchors_preset(Control.PRESET_CENTER)
	hud_tooltip.offset_left = -300
	hud_tooltip.offset_right = 300
	hud_tooltip.offset_top = 84
	hud_tooltip.offset_bottom = 154
	var tip_style := StyleBoxFlat.new()
	tip_style.bg_color = Color(0.02, 0.04, 0.08, 0.72)
	tip_style.set_corner_radius_all(12)
	tip_style.set_content_margin_all(8)
	hud_tooltip.add_theme_stylebox_override("normal", tip_style)
	hud_tooltip.visible = false
	hud_tooltip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud_tooltip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_crosshair = hud_label(layer, Vector2.ZERO, 30, Color(1, 0.95, 0.55))
	hud_crosshair.text = "+"
	hud_crosshair.set_anchors_preset(Control.PRESET_CENTER)
	hud_crosshair.offset_left = -15
	hud_crosshair.offset_right = 15
	hud_crosshair.offset_top = -22
	hud_crosshair.offset_bottom = 12
	hud_crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_crosshair.visible = false
	shop_panel = PanelContainer.new()
	shop_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	shop_panel.offset_left = -332
	shop_panel.offset_right = -12
	shop_panel.offset_top = 326
	shop_panel.offset_bottom = 610
	shop_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shop_style := StyleBoxFlat.new()
	shop_style.bg_color = Color(0.03, 0.09, 0.05, 0.86)
	shop_style.border_color = Color(0.35, 1, 0.55, 0.9)
	shop_style.set_border_width_all(2)
	shop_style.set_corner_radius_all(14)
	shop_style.set_content_margin_all(12)
	shop_panel.add_theme_stylebox_override("panel", shop_style)
	layer.add_child(shop_panel)
	shop_panel_label = Label.new()
	shop_panel_label.add_theme_font_size_override("font_size", 17)
	shop_panel_label.add_theme_color_override("font_color", Color.WHITE)
	shop_panel_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	shop_panel_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shop_panel.add_child(shop_panel_label)
	shop_panel.visible = false
	# Lista zakupów budowy auta: TRWAŁA — nie znika po kilku sekundach.
	# Zamyka ją tylko gracz iksem (albo klawiszem X pieszo).
	shopping_list_panel = PanelContainer.new()
	shopping_list_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	shopping_list_panel.offset_left = -478
	shopping_list_panel.offset_right = -12
	shopping_list_panel.offset_top = 76
	shopping_list_panel.offset_bottom = 706
	var list_style := StyleBoxFlat.new()
	list_style.bg_color = Color(0.04, 0.07, 0.12, 0.94)
	list_style.border_color = Color(1, 0.85, 0.25)
	list_style.set_border_width_all(3)
	list_style.set_corner_radius_all(14)
	list_style.set_content_margin_all(12)
	shopping_list_panel.add_theme_stylebox_override("panel", list_style)
	layer.add_child(shopping_list_panel)
	var list_vbox := VBoxContainer.new()
	shopping_list_panel.add_child(list_vbox)
	var list_header := HBoxContainer.new()
	list_vbox.add_child(list_header)
	var list_title := Label.new()
	list_title.text = "🛒 LISTA ZAKUPÓW — budowa auta"
	list_title.add_theme_font_size_override("font_size", 20)
	list_title.add_theme_color_override("font_color", Color(1, 0.9, 0.4))
	list_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_header.add_child(list_title)
	shopping_list_close = Button.new()
	shopping_list_close.text = "✕"
	shopping_list_close.custom_minimum_size = Vector2(46, 40)
	shopping_list_close.add_theme_font_size_override("font_size", 24)
	shopping_list_close.tooltip_text = "Zamknij listę zakupów"
	shopping_list_close.pressed.connect(close_shopping_list)
	list_header.add_child(shopping_list_close)
	var list_scroll := ScrollContainer.new()
	list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_vbox.add_child(list_scroll)
	shopping_list_label = Label.new()
	shopping_list_label.add_theme_font_size_override("font_size", 14)
	shopping_list_label.add_theme_color_override("font_color", Color.WHITE)
	shopping_list_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	shopping_list_label.custom_minimum_size = Vector2(424, 0)
	shopping_list_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_scroll.add_child(shopping_list_label)
	shopping_list_panel.visible = false
	hud_speed = hud_label(layer, Vector2.ZERO, 22, Color.WHITE)
	hud_speed.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hud_speed.offset_left = -205
	hud_speed.offset_right = 205
	hud_speed.offset_top = -104
	hud_speed.offset_bottom = -38
	var speed_style := StyleBoxFlat.new()
	speed_style.bg_color = Color(0.03, 0.06, 0.1, 0.72)
	speed_style.border_color = Color(1, 0.85, 0.25, 0.75)
	speed_style.set_border_width_all(2)
	speed_style.set_corner_radius_all(12)
	speed_style.set_content_margin_all(6)
	hud_speed.add_theme_stylebox_override("normal", speed_style)
	hud_speed.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_controls = hud_label(layer, Vector2.ZERO, 14, Color(0.85, 0.9, 0.95))
	hud_controls.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hud_controls.offset_left = 10
	hud_controls.offset_right = 1250
	hud_controls.offset_top = -30
	hud_controls.offset_bottom = -2
	hud_controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var ctrl_style := StyleBoxFlat.new()
	ctrl_style.bg_color = Color(0.02, 0.04, 0.08, 0.78)
	ctrl_style.set_content_margin_all(5)
	hud_controls.add_theme_stylebox_override("normal", ctrl_style)
	hud_nav = hud_label(layer, Vector2.ZERO, 19, Color(0.65, 1, 0.75))
	hud_nav.set_anchors_preset(Control.PRESET_CENTER_TOP)
	hud_nav.offset_left = -190
	hud_nav.offset_right = 300
	hud_nav.offset_top = 76
	hud_nav.offset_bottom = 132
	var nav_style := StyleBoxFlat.new()
	nav_style.bg_color = Color(0.03, 0.1, 0.06, 0.68)
	nav_style.set_corner_radius_all(12)
	nav_style.set_content_margin_all(6)
	hud_nav.add_theme_stylebox_override("normal", nav_style)
	hud_nav.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_controls.text = ""
	minimap = Control.new()
	minimap.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	minimap.offset_left = 14
	minimap.offset_right = 150
	minimap.offset_top = -196
	minimap.offset_bottom = -44
	layer.add_child(minimap)
	minimap.draw.connect(draw_minimap)
	# Panel zadań z boku.
	var tasks_panel := PanelContainer.new()
	tasks_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tasks_panel.offset_left = -332
	tasks_panel.offset_right = -12
	tasks_panel.offset_top = 76
	tasks_panel.offset_bottom = 316
	var tasks_style := StyleBoxFlat.new()
	tasks_style.bg_color = Color(0.03, 0.06, 0.1, 0.78)
	tasks_style.border_color = Color(1, 0.85, 0.25, 0.85)
	tasks_style.set_border_width_all(2)
	tasks_style.set_corner_radius_all(14)
	tasks_style.set_content_margin_all(12)
	tasks_panel.add_theme_stylebox_override("panel", tasks_style)
	layer.add_child(tasks_panel)
	hud_tasks = Label.new()
	hud_tasks.add_theme_font_size_override("font_size", 18)
	hud_tasks.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tasks_panel.add_child(hud_tasks)
	tasks_panel.name = "PanelZadan"
	# Menu kontekstowe.
	menu_panel = PanelContainer.new()
	menu_panel.set_anchors_preset(Control.PRESET_CENTER)
	menu_panel.offset_left = -350
	menu_panel.offset_right = 350
	menu_panel.offset_top = -320
	menu_panel.offset_bottom = 320
	var menu_style := StyleBoxFlat.new()
	menu_style.bg_color = Color(0.05, 0.08, 0.13, 0.97)
	menu_style.border_color = Color(1, 0.85, 0.25)
	menu_style.set_border_width_all(3)
	menu_style.set_corner_radius_all(18)
	menu_style.set_content_margin_all(16)
	menu_panel.add_theme_stylebox_override("panel", menu_style)
	menu_panel.visible = false
	layer.add_child(menu_panel)
	var scroll := ScrollContainer.new()
	menu_panel.add_child(scroll)
	menu_box = VBoxContainer.new()
	menu_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(menu_box)
	menu_title = Label.new()
	menu_title.add_theme_font_size_override("font_size", 28)
	progress_bar = ProgressBar.new()
	progress_bar.set_anchors_preset(Control.PRESET_CENTER)
	progress_bar.offset_left = -220
	progress_bar.offset_right = 220
	progress_bar.offset_top = 195
	progress_bar.offset_bottom = 223
	progress_bar.visible = false
	layer.add_child(progress_bar)
	# Powiadomienie o aktualizacji (tylko stabilne wersje z GitHuba).
	update_banner = PanelContainer.new()
	update_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	update_banner.offset_left = -320
	update_banner.offset_right = 320
	update_banner.offset_top = 54
	update_banner.offset_bottom = 118
	update_banner.visible = false
	layer.add_child(update_banner)
	var row := HBoxContainer.new()
	update_banner.add_child(row)
	update_label = Label.new()
	update_label.add_theme_font_size_override("font_size", 20)
	row.add_child(update_label)
	var dl := Button.new()
	dl.text = "⬇ Pobierz aktualizację"
	dl.add_theme_font_size_override("font_size", 20)
	dl.pressed.connect(func() -> void:
		if update_url != "":
			OS.shell_open(update_url))
	row.add_child(dl)
	var later := Button.new()
	later.text = "Później"
	later.add_theme_font_size_override("font_size", 20)
	later.pressed.connect(func() -> void: update_banner.visible = false)
	row.add_child(later)
	build_touch_controls()
	if not OS.has_feature("android"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func build_audio() -> void:
	for i in range(4):
		var ap := AudioStreamPlayer.new()
		add_child(ap)
		audio_players.append(ap)

func play_sound(kind: String) -> void:
	# Dźwięki syntezowane w kodzie (bez plików): klik, sukces, silnik, klakson, kasa.
	var rate := 22050
	var dur := 0.18
	var notes: Array = [720.0]
	match kind:
		"success": notes = [660.0, 880.0, 1320.0]; dur = 0.42
		"cash": notes = [990.0, 1320.0]; dur = 0.3
		"error": notes = [180.0, 140.0]; dur = 0.3
		"engine": notes = [55.0, 82.0, 110.0]; dur = 0.8
		"horn": notes = [370.0, 466.0]; dur = 0.55
		"door": notes = [120.0, 90.0]; dur = 0.22
	var frames := int(rate * dur)
	var data := PackedByteArray()
	data.resize(frames * 2)
	for i in range(frames):
		var t := float(i) / rate
		var seg := mini(notes.size() - 1, int(t / dur * notes.size()))
		var freq: float = notes[seg]
		var v := sin(TAU * freq * t) * 0.32
		if kind == "horn":
			v = (sin(TAU * 370.0 * t) + sin(TAU * 466.0 * t)) * 0.2
		if kind == "engine":
			v = (sin(TAU * freq * t) + 0.5 * sin(TAU * freq * 2.0 * t)) * 0.3
		v *= 1.0 - float(i) / frames * 0.55
		data.encode_s16(i * 2, int(clampf(v, -1, 1) * 32767))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.data = data
	for ap in audio_players:
		if not (ap as AudioStreamPlayer).playing:
			(ap as AudioStreamPlayer).stream = stream
			(ap as AudioStreamPlayer).play()
			return

func check_for_updates(manual: bool) -> void:
	# Sprawdza GitHub Releases; brak internetu = cisza (ręcznie: komunikat).
	# Updater pokazuje TYLKO stabilne wersje (beta/rc pomijane).
	if has_meta("update_checking") and bool(get_meta("update_checking")):
		if manual:
			show_message("Sprawdzanie aktualizacji już trwa…")
		return
	set_meta("update_checking", true)
	var http := HTTPRequest.new()
	add_child(http)
	http.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
		set_meta("update_checking", false)
		http.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS or code != 200:
			if manual:
				show_message("Nie udało się sprawdzić aktualizacji (brak internetu?).")
			return
		var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
		if typeof(parsed) != TYPE_ARRAY:
			return
		var latest := Updater.pick_latest_stable(parsed, Updater.GAME_VERSION)
		if latest.is_empty():
			if manual:
				show_message("Masz najnowszą stabilną wersję CarEdit v%s. ✓" % Updater.GAME_VERSION)
			return
		update_url = Updater.download_url(latest)
		update_label.text = "🍌 Dostępna aktualizacja: CarEdit %s (masz v%s)  " % [str(latest.get("tag_name", "")), Updater.GAME_VERSION]
		update_banner.visible = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE)
	var headers := PackedStringArray(["Accept: application/vnd.github+json", "User-Agent: CarEdit"])
	if http.request(Updater.RELEASES_URL, headers) != OK:
		set_meta("update_checking", false)
		http.queue_free()
		if manual:
			show_message("Nie udało się sprawdzić aktualizacji (brak internetu?).")

func show_message(text: String) -> void:
	if hud_message:
		hud_message.text = text
		hud_message.visible = text != ""
	message_timer = 9.0

func has_pending_mount() -> bool:
	for p in parts_owned:
		if str(p).begins_with("przerobka:") or str(p).begins_with("zadanie:"):
			return true
	return false

func current_goal() -> String:
	if not has_table:
		return "Samouczek 1/5: jedź do sklepu (I silnik → D → GAZ), kup ZESTAW STARTOWY 650 zł"
	if not table_placed:
		return "Samouczek 2/5: wróć do garażu, wysiądź (F) i postaw stół (E akcja)"
	if has_pending_mount():
		return "Samouczek 3/5: w garażu E → Montuj część właściwymi narzędziami"
	if conversion_name == "" and task_reward_pending <= 0:
		return "Samouczek 4/5: w garażu E → Zadanie/przeróbka, albo praca u sąsiada (E przy drzwiach)"
	if task_reward_pending > 0:
		return "Samouczek 5/5: wsiądź (F), naciśnij J praca i odbierz nagrodę %d zł" % task_reward_pending
	return "Kontrakt: " + str(contract.get("nazwa", "—")) + " — w aucie naciśnij J praca"

func tutorial_index() -> int:
	# 1..5 = bieżący krok samouczka, 0 = samouczek ukończony.
	if not has_table:
		return 1
	if not table_placed:
		return 2
	if has_pending_mount():
		return 3
	if conversion_name == "" and task_reward_pending <= 0:
		return 4
	if task_reward_pending > 0:
		return 5
	return 0

func tutorial_text() -> String:
	var idx := tutorial_index()
	if idx == 0:
		return ""
	var steps: Array = [
		"Kup ZESTAW STARTOWY w sklepie:\n   I = silnik, 4 = bieg D, W = gaz,\n   A/D = skręt. Przy drzwiach celuj\n   na koszyk/wózek [E], produkty [F],\n   kasa: wyłóż [U].",
		"Wróć do garażu, wysiądź (F)\n   i postaw stół warsztatowy (E).",
		"W garażu naciśnij E i zamontuj\n   część właściwymi narzędziami.",
		"W garażu E → wybierz zadanie\n   albo przeróbkę auta.",
		"Wsiądź do auta (F), naciśnij\n   J = praca i odbierz nagrodę.",
	]
	var lines: Array = ["SAMOUCZEK — krok %d/5" % idx]
	for i in range(steps.size()):
		var mark := "▶" if i + 1 == idx else ("✓" if i + 1 < idx else "•")
		lines.append("%s %d. %s" % [mark, i + 1, str(steps[i])])
	lines.append("Rób krok przy ▶ — panel przejdzie dalej sam.")
	return "\n".join(lines)

func touch_button(parent: Node, text: String, anchor: int, pos: Vector2, size: Vector2, action: String, tap_key: int = 0, group: String = "common") -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = size
	b.size = size
	b.set_anchors_preset(anchor)
	b.position = pos
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.add_theme_font_size_override("font_size", 24)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.04, 0.07, 0.12, 0.72)
	normal.border_color = Color(1, 0.85, 0.25, 0.9)
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(14)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.95, 0.68, 0.08, 0.92)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", normal)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_color_override("font_color", Color.WHITE)
	parent.add_child(b)
	touch_buttons.append({"button": b, "group": group})
	if tap_key != 0:
		b.pressed.connect(func() -> void: handle_key(tap_key))
	else:
		b.button_down.connect(func() -> void: touch_held[action] = true)
		b.button_up.connect(func() -> void: touch_held[action] = false)
		b.mouse_exited.connect(func() -> void: touch_held[action] = false)
	return b

func refresh_touch_controls() -> void:
	if touch_layer:
		touch_layer.visible = show_touch and not menu_open
	# Kluczowa zasada: w aucie tylko kontrolki auta, pieszo tylko chodzenie.
	for entry in touch_buttons:
		var b := entry["button"] as Button
		var group := str(entry["group"])
		b.visible = group == "common" or (group == "car" and in_car) or (group == "foot" and not in_car)
	for i in range(gear_buttons.size()):
		var gb := gear_buttons[i] as Button
		gb.modulate = Color(1.25, 1.1, 0.55) if i == gear else Color.WHITE
		gb.text = ("▶ " if i == gear else "") + ["P", "R", "N", "D"][i]

func build_touch_controls() -> void:
	# Przyciski dotykowe tylko na Androidzie / ekranie dotykowym; Windows ich nie widzi.
	touch_layer = CanvasLayer.new()
	touch_layer.layer = 5
	add_child(touch_layer)
	show_touch = OS.has_feature("android") or DisplayServer.is_touchscreen_available()
	touch_layer.visible = show_touch
	var BL := Control.PRESET_BOTTOM_LEFT
	var BR := Control.PRESET_BOTTOM_RIGHT
	var TR := Control.PRESET_TOP_RIGHT
	var TL := Control.PRESET_TOP_LEFT
	# W AUCE: skręt lewo/prawo, duży GAZ i HAMULEC.
	touch_button(touch_layer, "◀\nskręt", BL, Vector2(16, -132), Vector2(104, 104), "left", 0, "car")
	touch_button(touch_layer, "▶\nskręt", BL, Vector2(132, -132), Vector2(104, 104), "right", 0, "car")
	touch_button(touch_layer, "▲\nGAZ", BR, Vector2(-132, -268), Vector2(116, 124), "gas", 0, "car")
	touch_button(touch_layer, "▼\nHAMULEC", BR, Vector2(-132, -132), Vector2(116, 116), "brake", 0, "car")
	touch_button(touch_layer, "🛑 ręczny", BR, Vector2(-248, -132), Vector2(104, 116), "handbrake", 0, "car")
	touch_button(touch_layer, "E\nakcja", BR, Vector2(-248, -268), Vector2(104, 124), "", KEY_E, "car")
	touch_button(touch_layer, "F\nwysiądź", BL, Vector2(16, -252), Vector2(104, 104), "", KEY_F, "car")
	touch_button(touch_layer, "I\nsilnik", BL, Vector2(132, -252), Vector2(104, 104), "", KEY_I, "car")
	touch_button(touch_layer, "J\npraca", BL, Vector2(248, -252), Vector2(104, 104), "", KEY_J, "car")
	touch_button(touch_layer, "L\nświatła", BL, Vector2(248, -132), Vector2(104, 104), "", KEY_L, "car")
	touch_button(touch_layer, "H\npomoc", BL, Vector2(364, -252), Vector2(104, 104), "", KEY_H, "car")
	# Biegi automatu P R N D — tylko w aucie, aktywny bieg podświetlony.
	gear_buttons.clear()
	var gears := [["P", KEY_1], ["R", KEY_2], ["N", KEY_3], ["D", KEY_4]]
	for i in range(gears.size()):
		gear_buttons.append(touch_button(touch_layer, str(gears[i][0]), TR, Vector2(-368 + i * 76, 318), Vector2(68, 64), "", int(gears[i][1]), "car"))
	# PIESZO: strzałki chodzenia (przód/tył/boki), akcja i wsiadanie. Żadnych kontrolek auta.
	touch_button(touch_layer, "▲", BL, Vector2(116, -252), Vector2(92, 92), "walk_forward", 0, "foot")
	touch_button(touch_layer, "▼", BL, Vector2(116, -148), Vector2(92, 92), "walk_back", 0, "foot")
	touch_button(touch_layer, "◀", BL, Vector2(12, -148), Vector2(92, 92), "walk_left", 0, "foot")
	touch_button(touch_layer, "▶", BL, Vector2(220, -148), Vector2(92, 92), "walk_right", 0, "foot")
	touch_button(touch_layer, "E\nakcja", BR, Vector2(-132, -252), Vector2(116, 116), "", KEY_E, "foot")
	touch_button(touch_layer, "F\nwsiądź", BR, Vector2(-132, -124), Vector2(116, 108), "", KEY_F, "foot")
	touch_button(touch_layer, "J\npraca", BR, Vector2(-248, -252), Vector2(104, 116), "", KEY_J, "foot")
	touch_button(touch_layer, "C\nauto", BR, Vector2(-248, -124), Vector2(104, 108), "", KEY_C, "foot")
	touch_button(touch_layer, "U\nwyłóż", BR, Vector2(-364, -252), Vector2(104, 116), "", KEY_U, "foot")
	touch_button(touch_layer, "G\nwyrzuć", BR, Vector2(-364, -124), Vector2(104, 108), "", KEY_G, "foot")
	# Wspólne: widok, zadania, telefon/nawigacja.
	var CB := Control.PRESET_CENTER_BOTTOM
	touch_button(touch_layer, "V widok", CB, Vector2(-176, -76), Vector2(104, 62), "", KEY_V, "common")
	touch_button(touch_layer, "☰ zadania", CB, Vector2(-60, -76), Vector2(116, 62), "", KEY_TAB, "common")
	touch_button(touch_layer, "📱 navi", CB, Vector2(68, -76), Vector2(104, 62), "", KEY_N, "common")
	refresh_touch_controls()

func update_hud() -> void:
	if hud_money == null:
		return
	var car_name := str(Logic.CARS[car_id]["nazwa"])
	var loan_text := ""
	if not loan.is_empty():
		loan_text = "  •  Pożyczka do spłaty: %d zł (%d dni gry)" % [int(loan.get("left", 0)), int(loan.get("days_left", 0))]
	hud_money.text = "Kasa: %d zł%s  •  Poziom %d (XP %d)  •  Auto: %s %s%s%s" % [
		money, ("  •  Dług: %d zł" % debt) if debt > 0 else "", level, xp, car_name, car_color_name,
		", BRUDNE (myjnia!)" if car_dirty else ", czyste", loan_text]
	hud_goal.text = "🕐 %02d:%02d %s  •  Cel: %s" % [int(time_of_day), int(fmod(time_of_day, 1.0) * 60.0), "🌙 noc" if is_night() else "☀️ dzień", current_goal()]
	if tutorial_panel:
		tutorial_panel.visible = tutorial_index() > 0 and not menu_open and session_time < 180.0 # panel powitalny/samouczek znika po 3 min gry
		if tutorial_panel.visible:
			tutorial_label.text = tutorial_text()
	var kmh := absf(speed) * 3.6
	var gear_names := ["P", "R", "N", "D"]
	var electric: bool = Logic.CARS[car_id]["elektryk"]
	var tank: float = maxf(1.0, float(Logic.CARS[car_id]["bak"]))
	var energy := ("Bateria: %.0f%% (%.0f kWh) • zasięg ok. %.1f km" % [fuel / tank * 100.0, fuel, fuel * 0.62]) if electric else ("Paliwo: %.1f l • zasięg ok. %.1f km" % [fuel, fuel * 0.5])
	hud_speed.visible = in_car
	hud_speed.text = "%.0f km/h  bieg %s • silnik %s\nlimit 50 • %s" % [
		kmh, gear_names[gear], "ON" if engine_on else "OFF (przycisk I)", energy]
	hud_controls.visible = session_time < 180.0 and not (touch_layer and touch_layer.visible) # pasek kontrolek tylko pierwsze 3 min gry
	if minimap:
		minimap.offset_top = -196.0 if hud_controls.visible else -166.0
		minimap.offset_bottom = -44.0 if hud_controls.visible else -14.0
	if shop_panel:
		shop_panel.visible = (not in_car and (inside_shop(player_pos) or player_pos.distance_to(POS_SHOP) < 23.0 or shop_container_kind != "")) and not menu_open and not shopping_list_open
		if shop_panel.visible:
			shop_panel_label.text = shop_panel_text()
	if hud_crosshair:
		hud_crosshair.visible = not in_car and not menu_open
	hud_controls.text = "AUTO: I silnik • 1-4 biegi P R N D • W gaz • S hamulec (cofa tylko R) • A/D skręt • Spacja ręczny • F wysiądź • E akcja • L światła • G klakson • V widok • H pomoc" if in_car else "PIESZO: WASD • celuj = kontrolki • E akcja/półka • F produkt/wsiądź/wyciągnij • U kasa • G wyrzuć • X zamknij listę • C auto • J praca"
	refresh_touch_controls()
	hud_speed.add_theme_color_override("font_color", Color(1, 0.35, 0.3) if kmh > 55 else Color.WHITE)
	var lines: Array = ["📋 ZADANIA"]
	lines.append("▶ TERAZ: " + current_goal())
	if not contract.is_empty():
		lines.append("• Kontrakt: %s — %d zł (J)" % [str(contract.get("nazwa", "")), int(contract.get("nagroda", 0))])
	if not neighbor_job.is_empty():
		lines.append("• Praca u sąsiada: %s — %d zł" % [str(neighbor_job.get("nazwa", "")), int(neighbor_job.get("zapłata", neighbor_job.get("zaplata", 0)))])
	if conversion_name != "":
		lines.append("• Przeróbka: " + conversion_name + " (J = praca)")
	if build_stage >= 0 and build_stage < 12:
		lines.append("• Budowa auta od zera: etap %d/12 (E w garażu)" % (build_stage + 1))
	if table_placed and conversion_name != "" and task_reward_pending <= 0:
		lines.append("✓ Samouczek ukończony")
	lines.append("• Zarabiaj: zadania, sąsiedzi, kontrakty, sprzedaż auta")
	hud_tasks.text = "\n".join(lines)
	var panel := hud_tasks.get_parent() as Control
	if panel:
		panel.visible = tasks_visible and not shopping_list_open

func add_money(amount: int) -> void:
	money += amount
	if amount >= 100:
		play_sound("cash")
	if money < 0:
		debt += -money
		money = 0
	update_hud()

func add_xp(amount: int) -> void:
	xp += amount
	while xp >= level * 300:
		xp -= level * 300
		level += 1
		play_sound("success")
		show_message("🎉 Awans! Poziom %d. Limit pożyczki i przeróbek rośnie." % level)
	update_hud()

func held(action: String, key: int) -> bool:
	return Input.is_key_pressed(key) or bool(touch_held.get(action, false))

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not menu_open:
		var mm := event as InputEventMouseMotion
		if in_car and fpp:
			player_yaw = clampf(player_yaw - mm.relative.x * 0.0028, -2.4, 2.4)
		else:
			player_yaw -= mm.relative.x * 0.0028
		pitch = clampf(pitch - mm.relative.y * 0.0028, -1.1, 1.1)
	if event is InputEventScreenDrag and not menu_open:
		var drag := event as InputEventScreenDrag
		if in_car and fpp:
			player_yaw = clampf(player_yaw - drag.relative.x * 0.006, -2.4, 2.4)
		else:
			player_yaw -= drag.relative.x * 0.006
		pitch = clampf(pitch - drag.relative.y * 0.006, -1.1, 1.1)
	if event is InputEventMouseButton and event.pressed and not menu_open and not OS.has_feature("android"):
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if event is InputEventKey and event.pressed and not event.echo:
		handle_key(event.keycode)

func handle_key(key: int) -> void:
	if key == KEY_ESCAPE:
		if menu_open:
			close_menu()
		elif shopping_list_open:
			close_shopping_list()
		elif Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			save_game()
			get_tree().quit()
		return
	if menu_open:
		return
	if str(sequence.get("kind", "")) not in ["", "gauge_test", "crank", "phone"] and key in [KEY_I, KEY_1, KEY_2, KEY_3, KEY_4, KEY_F, KEY_E, KEY_J, KEY_H, KEY_C, KEY_L, KEY_K, KEY_T, KEY_N, KEY_G, KEY_U]:
		show_message("Poczekaj chwilę — trwa czynność (pasek postępu u góry).")
		return
	match key:
		KEY_V, KEY_F5:
			fpp = not fpp
			if in_car:
				player_yaw = 0.0
				pitch = -0.08
			show_message("Widok: " + ("FPP (pierwsza osoba)" if fpp else "zza auta/postaci"))
		KEY_TAB, KEY_M:
			tasks_visible = not tasks_visible
		KEY_I:
			if in_car:
				toggle_engine()
			else:
				show_message("Silnik odpalisz tylko w aucie. Wsiądź przyciskiem/klawiszem F.")
		KEY_1: set_gear(0)
		KEY_2: set_gear(1)
		KEY_3: set_gear(2)
		KEY_4: set_gear(3)
		KEY_F:
			if not in_car and str(aim_target.get("kind", "")) in ["shelf", "floor"]:
				add_aimed_to_container()
			elif not in_car and str(aim_target.get("kind", "")) == "garage_shelf":
				take_from_garage_shelf()
			elif not in_car and str(aim_target.get("kind", "")) == "trunk":
				take_from_trunk()
			else:
				toggle_enter_car()
		KEY_E:
			interact()
		KEY_J:
			do_work()
		KEY_H:
			roadside_help()
		KEY_C:
			if in_car:
				show_message("Żeby zmienić auto: wysiądź (F) w garażu i naciśnij przycisk/klawisz C.")
			else:
				change_car()
		KEY_L:
			if not in_car:
				show_message("Światła włączysz tylko w aucie (przycisk L).")
				return
			lights_on = not lights_on
			for s in car.get("headlights", []):
				(s as SpotLight3D).light_energy = 6.5 if lights_on else 0.0
			show_message("Światła: " + ("włączone" if lights_on else "wyłączone"))
		KEY_K:
			if in_car or player_pos.distance_to(car_pos) <= 4.2:
				animate_part("hood")
			else:
				show_message("Maskę otworzysz przy aucie (klawisz K).")
		KEY_T:
			if in_car or player_pos.distance_to(car_pos) <= 4.2:
				animate_part("trunk")
			else:
				show_message("Bagażnik otworzysz przy aucie (klawisz T).")
		KEY_G:
			if not in_car and shop_container_kind != "" and inside_shop(player_pos):
				drop_from_container()
			elif in_car:
				play_sound("horn")
				show_message("📯 BIIIIP!")
			else:
				show_message("Klakson działa tylko w aucie. W sklepie G wyrzuca produkt z koszyka/wózka.")
		KEY_U:
			if not in_car and str(aim_target.get("kind", "")) == "till":
				start_checkout()
			elif not in_car and inside_shop(player_pos):
				show_message("Podejdź do kasy i celuj celownikiem na kasę: Wyłóż produkty [U].")
			else:
				check_for_updates(true)
		KEY_N:
			toggle_phone()
		KEY_Q, KEY_Z:
			show_message("⬅ Kierunkowskaz lewy" if in_car else "Kierunkowskazy działają tylko w aucie.")
		KEY_X:
			if shopping_list_open and not in_car:
				close_shopping_list()
				show_message("Lista zakupów zamknięta ✕ Otworzysz ją w garażu/sklepie [E].")
			else:
				show_message("➡ Kierunkowskaz prawy" if in_car else "Kierunkowskazy działają tylko w aucie. Lista zakupów: garaż/sklep [E].")
		KEY_B:
			show_message("Pasy bezpieczeństwa zapięte ✓" if in_car else "Pasy zapniesz w aucie.")
		KEY_Y:
			show_message("Wycieraczki pracują." if in_car else "Wycieraczki działają tylko w aucie.")
		KEY_R:
			# R nie jest już teleportem ani cofaniem — cofanie tylko bieg R + HAMULEC.
			show_message("Cofanie: w aucie wybierz bieg R (przycisk R / klawisz 2), potem przytrzymaj HAMULEC (S).")
	update_hud()

func set_gear(g: int) -> void:
	if not in_car:
		show_message("Biegi P R N D działają tylko w aucie. Wsiądź przyciskiem/klawiszem F.")
		return
	if g < 0 or g > 3 or g == gear:
		return
	if absf(speed) > 2.2 and (g == 0 or (g == 1 and speed > 0.0) or (g == 3 and speed < 0.0)):
		show_message("Najpierw zatrzymaj auto HAMULCEM (S), potem zmień bieg na %s." % ["P", "R", "N", "D"][g])
		return
	gear = g
	show_message("Bieg automatu: " + ["P (parkowanie)", "R (wsteczny)", "N (luz)", "D (jazda)"][g])
	if car.has("lever"):
		(car["lever"] as Node3D).rotation.x = -0.3 + float(g) * 0.2
	refresh_touch_controls()

func toggle_engine() -> void:
	if engine_on:
		if absf(speed) > 0.6:
			show_message("Nie wyłączaj silnika w czasie jazdy! Najpierw zatrzymaj auto HAMULCEM (S).")
			return
		engine_on = false
		play_sound("door")
		show_message("Silnik wyłączony.")
		return
	if fuel <= 0.05:
		show_message("Brak paliwa/baterii! Stacja jest na południowym wschodzie, albo H = pomoc drogowa.")
		return
	engine_start_attempts += 1
	if car_id == "golfik" and not engine_fixed and engine_start_attempts > 1 and rng.randf() < 0.25:
		show_message("Rozrusznik kręci… grat nie odpalił. Naciśnij jeszcze raz przycisk I silnik.")
		start_sequence("crank", 1.1, {})
		return
	engine_on = true
	play_sound("engine")
	if gear == 3:
		show_message("Silnik odpalony, bieg D już wybrany — przytrzymaj GAZ (W)!")
	elif gear == 1:
		show_message("Silnik odpalony, bieg R — przytrzymaj HAMULEC (S), żeby cofać, albo wybierz D do przodu.")
	else:
		show_message("Silnik odpalony! Teraz przycisk D (klawisz 4), potem przytrzymaj GAZ (W).")
	start_sequence("gauge_test", 0.9, {})

func animate_part(part: String) -> void:
	if car.has(part):
		var node := car[part] as Node3D
		var target := -0.85 if absf(node.rotation.x) < 0.1 else 0.0
		var tw := create_tween()
		tw.tween_property(node, "rotation:x", target, 0.6)

func toggle_enter_car() -> void:
	if not sequence.is_empty():
		return
	if not in_car and not carried_item.is_empty():
		show_message("Nie wsiądziesz z niezapłaconą częścią! Zapłać przy kasie sklepu (E) albo odłóż ją przy kasie.")
		return
	if not in_car and not held_item.is_empty():
		show_message("Masz w rękach: %s. Połóż to na półce w garażu [E] albo w bagażniku [E/F], potem wsiadaj [F]." % str(held_item.get("nazwa", "")))
		return
	if not in_car and shop_container_kind != "":
		if not shop_paid_items.is_empty():
			show_message("Najpierw odłóż zakupy: bagażnik auta [E] albo półka w garażu [E]. Potem oddaj koszyk/wózek i wsiadaj [F].")
		elif not shop_container_items.is_empty():
			show_message("Nie wsiądziesz z niezapłaconymi produktami w %s! Zapłać przy kasie [U]." % ("wózku" if shop_container_kind == "wozek" else "koszyku"))
		else:
			show_message("Oddaj %s przy drzwiach sklepu [E], potem wsiadaj [F]." % container_name())
		return
	touch_held.clear()
	if in_car:
		if absf(speed) > 0.6:
			show_message("Najpierw zatrzymaj auto, potem wysiądź (F).")
			return
		start_sequence("enter", 1.25, {"exit": true, "from_pos": camera.global_position if camera else car_pos + Vector3(0, 1.6, 0), "from_yaw": car_yaw + player_yaw, "from_pitch": pitch, "fpp": fpp})
	else:
		if player_pos.distance_to(car_pos) > 4.2:
			show_message("Podejdź bliżej auta, żeby wsiąść (F).")
			return
		start_sequence("enter", 1.25, {"exit": false, "from_pos": player_pos + Vector3(0, 1.62, 0), "from_yaw": player_yaw, "from_pitch": pitch, "fpp": fpp})

func start_sequence(kind: String, dur: float, data: Dictionary) -> void:
	sequence = {"kind": kind, "t": 0.0, "dur": dur, "data": data}
	progress_bar.visible = true
	progress_bar.value = 0

func _process(delta: float) -> void:
	play_time += delta
	session_time += delta
	if message_timer > 0:
		message_timer -= delta
		if message_timer <= 0 and hud_message:
			hud_message.text = ""
			hud_message.visible = false
	update_sequence(delta)
	drive_hint_timer = maxf(0.0, drive_hint_timer - delta)
	if not menu_open and str(sequence.get("kind", "")) != "enter":
		if in_car:
			drive(delta)
		else:
			walk(delta)
	update_police(delta)
	for house in houses:
		if house.get("out", false):
			var arm := (house["npc"] as Node3D).get_node_or_null("RekaR") as Node3D
			if arm:
				arm.rotation.z = -2.4 + sin(play_time * 7.0) * 0.45
	update_auto_doors(delta)
	update_shop_container(delta)
	update_day_night(delta)
	update_phone()
	if car.get("nav_label") != null:
		(car["nav_label"] as Label3D).pixel_size = 0.0012
		(car["nav_label"] as Label3D).text = nav_text().split("•")[0].strip_edges().split(" ")[0] + "  " + nav_text().split("•")[-1].strip_edges()
	if hud_nav:
		if car.get("has_screen", false) and in_car:
			hud_nav.text = "🧭 Nawigacja (ekran auta):\n" + nav_text()
		elif has_phone and phone_out:
			hud_nav.text = "📱 Nawigacja (telefon):\n" + nav_text()
		elif in_car:
			hud_nav.text = "🧭 Cel: " + nav_text() + "\n(grat bez ekranu — kup telefon N)"
		else:
			hud_nav.text = ""
		hud_nav.visible = hud_nav.text != ""
	if minimap:
		minimap.queue_redraw()
	if shopping_list_open:
		refresh_shopping_list()
	update_camera(delta)
	update_hover()
	save_timer += delta
	if save_timer > 12.0:
		save_timer = 0
		save_game()
	update_hud()

func drive(delta: float) -> void:
	delta = minf(delta, 0.05) # duża klatka (lag) nie teleportuje auta przez ściany
	var locked: bool = str(sequence.get("kind", "")) in ["wash", "fuel", "charge", "pay", "inspect", "bailiff", "job", "contract", "conversion_work", "dig", "mount", "build", "knock", "checkout_unload"]
	var throttle := 0.0
	if not locked and (held("gas", KEY_W) or Input.is_key_pressed(KEY_UP)):
		throttle = 1.0
	if not locked and (held("brake", KEY_S) or Input.is_key_pressed(KEY_DOWN)):
		throttle = -1.0
	var steer_input := 0.0
	if not locked and (held("left", KEY_A) or Input.is_key_pressed(KEY_LEFT)):
		steer_input = 1.0
	if not locked and (held("right", KEY_D) or Input.is_key_pressed(KEY_RIGHT)):
		steer_input = -1.0
	# Mocny skręt: duży kół przy małej prędkości, mniejszy przy dużej
	# (inaczej przy 100 km/h auto obracałoby się jak bączek). Szybka reakcja
	# na A/D i szybki powrót kół do prosto po puszczeniu klawisza.
	var max_steer := clampf(0.80 - absf(speed) * 0.016, 0.30, 0.80)
	var steer_rate := 12.0 if steer_input != 0.0 else 15.0
	steer = lerpf(steer, steer_input * max_steer, clampf(delta * steer_rate, 0.0, 1.0))
	var spec: Dictionary = Logic.CARS[car_id]
	var vmax: float = float(spec["vmax"]) / 3.6
	# Przyspieszenie MUSI być wyraźnie większe od oporu (wcześniej grat nie ruszał).
	var accel: float = clampf(62.0 / maxf(3.0, float(spec["przyspieszenie"])), 3.4, 7.5)
	if upgrades.get("silnik", false):
		accel *= 1.4
		vmax *= 1.15
	if fuel < 4.0:
		accel *= 0.65
	var in_zone := zone_at(car_pos)
	# Podpowiedzi zamiast cichego niedziałania.
	if throttle != 0.0 and drive_hint_timer <= 0.0:
		if stuck:
			show_message("Auto jest zakopane! Odkop je łopatą (E x4) albo H pomoc drogowa 250 zł.")
			drive_hint_timer = 3.0
		elif fuel <= 0.05:
			show_message("Brak paliwa/baterii! H = pomoc drogowa albo dojdź pieszo na stację.")
			drive_hint_timer = 3.0
		elif not engine_on:
			show_message("Auto nie jedzie, bo silnik jest wyłączony. Naciśnij przycisk I silnik.")
			drive_hint_timer = 3.0
		elif gear == 0 or gear == 2:
			show_message("Auto nie jedzie na biegu %s. Wybierz przycisk D do przodu albo R do tyłu." % ["P", "R", "N", "D"][gear])
			drive_hint_timer = 3.0
		elif gear == 3 and throttle < 0 and speed <= 0.05:
			show_message("HAMULEC zatrzymuje auto. Żeby cofać, wybierz bieg R i przytrzymaj HAMULEC.")
			drive_hint_timer = 3.0
		elif gear == 1 and throttle > 0 and speed >= -0.05:
			show_message("Jesteś na biegu R. Do przodu wybierz bieg D i przytrzymaj GAZ.")
			drive_hint_timer = 3.0
	var can_drive: bool = engine_on and not stuck and fuel > 0.0 and not locked
	# Hamulec działa ZAWSZE (też bez silnika/paliwa) i jest silniejszy od napędu.
	if throttle < 0.0 and speed > 0.05:
		speed = move_toward(speed, 0.0, 11.0 * delta)
	elif throttle > 0.0 and speed < -0.05:
		speed = move_toward(speed, 0.0, 11.0 * delta)
	elif can_drive and gear == 3 and throttle > 0.0:
		speed += accel * delta * (1.0 - clampf(speed / vmax, 0.0, 1.0))
	elif can_drive and gear == 1 and throttle < 0.0:
		# Cofanie TYLKO na R + hamulec/gaz wsteczny, z miękkim limitem prędkości.
		speed -= accel * 0.62 * delta * (1.0 - clampf(absf(speed) / 8.0, 0.0, 1.0))
	if held("handbrake", KEY_SPACE) and not locked:
		speed = move_toward(speed, 0, 16.0 * delta)
	# Opór toczenia/powietrza: mały i proporcjonalny, nie blokuje ruszania.
	var drag := (0.55 if in_zone != "" else 0.12) + absf(speed) * 0.018
	if throttle == 0.0 or gear == 0 or gear == 2 or not can_drive:
		speed = move_toward(speed, 0, drag * delta * 3.0)
	speed = clampf(speed, -8.0, vmax)
	if gear == 0:
		speed = move_toward(speed, 0, 24.0 * delta)
	if absf(speed) > 0.03:
		# Skręt słabnie z prędkością — przy 100 km/h auto nie obraca się jak bączek.
		car_yaw += steer * speed * delta * 0.24 / (1.0 + absf(speed) * 0.075)
		var forward := Vector3(-sin(car_yaw), 0, -cos(car_yaw))
		var step_vec := forward * speed * delta
		var was_colliding := collides_car(car_pos)
		var steps := maxi(1, int(ceil(step_vec.length() / 0.3)))
		var moved := Vector3.ZERO
		var hit := false
		for i in range(steps):
			var cand := car_pos + step_vec / float(steps)
			if was_colliding or not collides_car(cand):
				car_pos = cand
				moved += step_vec / float(steps)
			elif not collides_car(Vector3(cand.x, 0, car_pos.z)):
				moved += Vector3(cand.x - car_pos.x, 0, 0) # ślizg wzdłuż ściany
				car_pos.x = cand.x
				hit = true
			elif not collides_car(Vector3(car_pos.x, 0, cand.z)):
				moved += Vector3(0, 0, cand.z - car_pos.z)
				car_pos.z = cand.z
				hit = true
			else:
				hit = true
				break
		odometer += moved.length()
		car_pos.x = clampf(car_pos.x, -128, 128)
		car_pos.z = clampf(car_pos.z, -92, 92)
		if hit and moved.length() < absf(speed) * delta * 0.35:
			if absf(speed) > 1.0 and drive_hint_timer <= 0.0:
				show_message("💥 Uderzyłeś w przeszkodę! Cofnij biegiem R albo skręć.")
				drive_hint_timer = 2.5
			speed = 0.0
		if engine_on and moved.length() > 0.0:
			# Zużycie: benzyna ~2 l/km w skali gry, elektryk ~1,6 kWh/km.
			fuel = maxf(0.0, fuel - moved.length() * (0.0016 if spec["elektryk"] else 0.002))
			if fuel <= 0.0 and engine_on:
				engine_on = false
				show_message("Skończyło się paliwo/bateria — silnik zgasł! H = pomoc drogowa albo stacja.")
			elif fuel < 3.0 and drive_hint_timer <= 0.0:
				show_message("⚠ Mało paliwa/baterii! Jedź na stację (południowy wschód) albo H pomoc.")
				drive_hint_timer = 6.0
		if rng.randf() < delta * 0.004:
			car_dirty = true
	# Zaklinowanie w śniegu/błocie: tylko gdy naprawdę próbujesz jechać.
	if in_zone != "" and not stuck:
		if can_drive and throttle != 0.0 and absf(speed) < 1.2:
			stuck_timer += delta
			var resist := 1.6
			if upgrades.get("opony", false) or upgrades.get("opony_terenowe", false):
				resist = 3.6
			if car_id == "pickup":
				resist = 5.5
			if stuck_timer > resist:
				stuck = true
				dig_count = 0
				speed = 0
				show_message("Zakopałeś się w %s! Odkop się łopatą (przycisk E x4) albo H pomoc drogowa 250 zł." % ("śniegu" if in_zone == "snieg" else "błocie"))
		elif absf(speed) >= 1.2:
			stuck_timer = 0
			if drive_hint_timer <= 0.0:
				show_message("Głęboki %s — jedź dalej, nie zatrzymuj się!" % ("śnieg" if in_zone == "snieg" else "błoto"))
				drive_hint_timer = 3.0
	else:
		stuck_timer = minf(stuck_timer, 0.0)
	car_root.position = car_pos + Vector3(0, sin(play_time * 18.0) * 0.008 * clampf(absf(speed) / 8.0, 0, 1), 0)
	car_root.rotation.y = car_yaw
	if car.has("body"):
		var body_node := car["body"] as Node3D
		body_node.rotation.z = clampf(-steer * speed * 0.006, -0.045, 0.045)
		body_node.rotation.x = clampf(-throttle * 0.012 if engine_on else 0.0, -0.02, 0.02)
	# Koła: skręt + obrót, kierownica razem z nimi.
	var wheels: Array = car.get("wheels", [])
	for i in range(wheels.size()):
		if i < 2:
			(wheels[i] as Node3D).rotation.y = steer
	for sp in car.get("spins", []):
		(sp as Node3D).rotation.x -= speed * delta / 0.34
	if car.has("steering"):
		# Kierownica w tę samą stronę co skręt: A (steer>0) = góra kierownicy w lewo.
		(car["steering"] as Node3D).rotation.z = steer * 2.6
	# Wskazówki zegarów.
	var needles: Array = car.get("needles", [])
	if needles.size() >= 2:
		var kmh := absf(speed) * 3.6
		(needles[0] as Node3D).rotation.z = deg_to_rad(225.0 - clampf(kmh / 220.0, 0, 1) * 270.0)
		var rev := 0.12 + (absf(throttle) * 0.55 if engine_on else 0.0) + clampf(kmh / 160.0, 0, 0.3)
		(needles[1] as Node3D).rotation.z = deg_to_rad(225.0 - clampf(rev, 0, 1) * 270.0)
	player_pos = car_pos

func collides_car(pos: Vector3) -> bool:
	# Przód i tył auta też muszą się zmieścić (nie tylko środek).
	var forward := Vector3(-sin(car_yaw), 0, -cos(car_yaw))
	return collides(pos, 0.85) or collides(pos + forward * 1.65, 0.8) or collides(pos - forward * 1.65, 0.8)

func zone_at(pos: Vector3) -> String:
	for p in snow_zones:
		if pos.distance_to(p) < 3.4:
			return "snieg"
	for p in mud_zones:
		if pos.distance_to(p) < 3.4:
			return "bloto"
	return ""

func collides(pos: Vector3, radius: float) -> bool:
	for r in colliders:
		var rect: Rect2 = r
		if pos.x > rect.position.x - radius and pos.x < rect.position.x + rect.size.x + radius \
		and pos.z > rect.position.y - radius and pos.z < rect.position.y + rect.size.y + radius:
			return true
	return false

func walk(delta: float) -> void:
	delta = minf(delta, 0.05)
	var locked: bool = str(sequence.get("kind", "")) in ["wash", "fuel", "charge", "pay", "inspect", "bailiff", "job", "dig", "mount", "build", "knock", "checkout_unload"]
	var move := Vector3.ZERO
	var forward := Vector3(-sin(player_yaw), 0, -cos(player_yaw))
	var right := Vector3(cos(player_yaw), 0, -sin(player_yaw))
	if not locked and (held("walk_forward", KEY_W) or Input.is_key_pressed(KEY_UP)):
		move += forward
	if not locked and (held("walk_back", KEY_S) or Input.is_key_pressed(KEY_DOWN)):
		move -= forward
	if not locked and (held("walk_left", KEY_A) or Input.is_key_pressed(KEY_LEFT)):
		move -= right
	if not locked and (held("walk_right", KEY_D) or Input.is_key_pressed(KEY_RIGHT)):
		move += right
	if move.length() > 0.01:
		move = move.normalized() * (7.5 if Input.is_key_pressed(KEY_SHIFT) else 4.6) * delta
		var was_colliding := collides(player_pos, 0.42)
		var next := player_pos + move
		# Ślizg wzdłuż ścian i ucieczka, gdyby postać utknęła w kolizji.
		if next.distance_to(car_pos) < 1.15 and player_pos.distance_to(car_pos) >= 1.15:
			var away := next - car_pos
			next = car_pos + away.normalized() * 1.15 if away.length() > 0.01 else player_pos
			next.y = 0
		if was_colliding or not collides(next, 0.42):
			player_pos = next
		elif not collides(Vector3(next.x, 0, player_pos.z), 0.42):
			player_pos.x = next.x
		elif not collides(Vector3(player_pos.x, 0, next.z), 0.42):
			player_pos.z = next.z
		player_pos.x = clampf(player_pos.x, -128, 128)
		player_pos.z = clampf(player_pos.z, -92, 92)
	if move.length() > 0.01:
		walk_anim_t += delta * 9.0
	for arm_name in ["RekaL", "RekaR"]:
		var arm := player.get_node_or_null(arm_name) as Node3D
		if arm and shop_container_kind == "wozek":
			arm.rotation.x = -1.05
		elif arm and shop_container_kind == "koszyk" and arm_name == "RekaR":
			arm.rotation.x = -0.85 + sin(walk_anim_t) * 0.12
		elif arm and (not held_item.is_empty() or not carried_item.is_empty()):
			arm.rotation.x = -1.15 # obie ręce trzymają rzecz przed sobą
		elif arm:
			arm.rotation.x = sin(walk_anim_t) * (0.65 if arm_name == "RekaL" else -0.65)
	player.position = player_pos + Vector3(0, absf(sin(walk_anim_t)) * 0.05 if move.length() > 0.01 else 0.0, 0)
	player.rotation.y = player_yaw + PI
	player.visible = not fpp
	if carried_node:
		carried_node.global_position = player_pos + forward * 0.62 + Vector3(0, 1.02, 0)
		carried_node.rotation.y = player_yaw
	if held_node:
		held_node.global_position = player_pos + forward * 0.62 + Vector3(0, 1.02 + absf(sin(walk_anim_t)) * 0.03, 0)
		held_node.rotation.y = player_yaw

func smooth01(x: float) -> float:
	var t := clampf(x, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

func enter_camera_transform(k: float, data: Dictionary) -> Dictionary:
	# Kamera = TWOJE OCZY przez całą animację wsiadania/wysiadania:
	# podejście do drzwi -> schylenie i wsunięcie na fotel -> kierownica.
	var seat: Vector3 = car.get("seat_pos", Vector3(-0.39, 1.25, 0.4))
	var seat_head := car_pos + (seat + Vector3(0, 0.5, 0.28)).rotated(Vector3.UP, car_yaw)
	var door_eye := car_pos + Vector3(-1.85, 1.62, seat.z + 0.28).rotated(Vector3.UP, car_yaw)
	var from_pos: Vector3 = data.get("from_pos", player_pos + Vector3(0, 1.62, 0))
	var from_yaw := float(data.get("from_yaw", player_yaw))
	var from_pitch := float(data.get("from_pitch", pitch))
	var pos: Vector3
	var yaw: float
	var cam_pitch: float
	if bool(data.get("exit", false)):
		var outside_eye := car_pos + Vector3(-2.4, 1.62, seat.z + 0.28).rotated(Vector3.UP, car_yaw)
		if k < 0.55:
			var t := smooth01(k / 0.55)
			pos = from_pos.lerp(door_eye, t) + Vector3(0, -sin(t * PI) * 0.16, 0) # schylasz głowę w drzwiach
			yaw = lerp_angle(from_yaw, car_yaw + 1.05, t) # patrzysz na zewnątrz, dokąd wysiadasz
			cam_pitch = lerpf(from_pitch, -0.18, t)
		else:
			var t2 := smooth01((k - 0.55) / 0.45)
			pos = door_eye.lerp(outside_eye, t2)
			yaw = lerp_angle(car_yaw + 1.05, car_yaw, t2)
			cam_pitch = lerpf(-0.18, -0.08, t2)
	else:
		if k < 0.3:
			var t := smooth01(k / 0.3)
			pos = from_pos.lerp(door_eye, t)
			yaw = lerp_angle(from_yaw, car_yaw - 1.05, t) # patrzysz w głąb auta na fotel
			cam_pitch = lerpf(from_pitch, -0.22, t)
		else:
			var t2 := smooth01((k - 0.3) / 0.7)
			pos = door_eye.lerp(seat_head, t2) + Vector3(0, -sin(t2 * PI) * 0.18, 0) # schylenie pod dach
			yaw = lerp_angle(car_yaw - 1.05, car_yaw, t2) # prostujesz się na kierownicę
			cam_pitch = lerpf(-0.22, -0.08, t2)
	return {"pos": pos, "yaw": yaw, "pitch": cam_pitch}

func update_camera(_delta: float) -> void:
	if shot_mode:
		return
	if str(sequence.get("kind", "")) == "enter":
		var data: Dictionary = sequence.get("data", {})
		var k := clampf(float(sequence.get("t", 0.0)) / maxf(0.01, float(sequence.get("dur", 1.25))), 0.0, 1.0)
		if bool(data.get("fpp", fpp)):
			# Pierwsza osoba: nie widzisz własnej postaci z boku — kamera
			# wchodzi drzwiami razem z Tobą i siada za kierownicą.
			player.visible = false
			var tr := enter_camera_transform(k, data)
			camera.global_position = tr["pos"]
			camera.rotation = Vector3(float(tr["pitch"]), float(tr["yaw"]), sin(k * PI) * 0.045)
		else:
			player.visible = true
			var back2 := Vector3(sin(player_yaw), 0, cos(player_yaw))
			camera.global_position = player.position + back2 * 6.0 + Vector3(0, 3.0, 0)
			camera.look_at(player.position + Vector3(0, 1.2, 0), Vector3.UP)
		return
	if in_car:
		player.visible = false
		if fpp:
			var seat: Vector3 = car.get("seat_pos", Vector3(-0.39, 1.25, 0.4))
			var head_local := seat + Vector3(0, 0.5, 0.28)
			var head := car_root.to_global(head_local)
			camera.global_position = head
			camera.rotation = Vector3(pitch, car_yaw + player_yaw, 0)
		else:
			var back := Vector3(sin(car_yaw + player_yaw), 0, cos(car_yaw + player_yaw))
			camera.global_position = car_pos + back * 9.5 + Vector3(0, clampf(4.2 - pitch * 4.0, 1.6, 8.0), 0)
			camera.look_at(car_pos + Vector3(0, 1.0, 0), Vector3.UP)
	else:
		if fpp:
			camera.global_position = player_pos + Vector3(0, 1.62, 0)
			camera.rotation = Vector3(pitch, player_yaw, 0)
		else:
			var back := Vector3(sin(player_yaw), 0, cos(player_yaw))
			camera.global_position = player_pos + back * 6.0 + Vector3(0, 3.0, 0)
			camera.look_at(player_pos + Vector3(0, 1.2, 0), Vector3.UP)

func aim_score(target_pos: Vector3) -> float:
	var eye := player_pos + Vector3(0, 1.62, 0)
	var to := target_pos - eye
	var dist := to.length()
	if dist > 5.0 or dist < 0.05:
		return -999.0
	var forward := Vector3(-sin(player_yaw) * cos(pitch), sin(pitch), -cos(player_yaw) * cos(pitch)).normalized()
	var dot := forward.dot(to.normalized())
	if dot < 0.78 and not (dist < 1.7 and dot > 0.25):
		return -999.0
	return dot * 3.0 - dist * 0.12

func trunk_world_pos() -> Vector3:
	return car_pos + Vector3(0, 0.95, 2.05).rotated(Vector3.UP, car_yaw)

func update_hover() -> void:
	# Na co najedziesz celownikiem, to pokazuje SWOJE kontrolki w panelu
	# pod celownikiem — każdy wie, co nacisnąć.
	hover_item = {}
	aim_target = {}
	var text := ""
	if str(sequence.get("kind", "")) == "enter":
		aim_target = {}
	elif not in_car and not menu_open:
		var candidates: Array = []
		candidates.append({"kind": "basket", "pos": shop_basket_stand_pos, "score": aim_score(shop_basket_stand_pos)})
		candidates.append({"kind": "cart", "pos": shop_cart_stand_pos, "score": aim_score(shop_cart_stand_pos)})
		candidates.append({"kind": "till", "pos": till_pos + Vector3(0, 1.25, 0), "score": aim_score(till_pos + Vector3(0, 1.25, 0))})
		for entry in shop_shelf_items:
			candidates.append({"kind": "shelf", "pos": entry["pos"], "entry": entry, "score": aim_score(entry["pos"])})
		for entry in dropped_shop_items:
			candidates.append({"kind": "floor", "pos": entry["pos"], "entry": entry, "score": aim_score(entry["pos"])})
		# Bagażnik i półka w garażu zawsze celowalne (też puste — widać kontrolki).
		candidates.append({"kind": "trunk", "pos": trunk_world_pos(), "score": aim_score(trunk_world_pos())})
		candidates.append({"kind": "garage_shelf", "pos": garage_shelf_pos, "score": aim_score(garage_shelf_pos)})
		candidates.append({"kind": "car", "pos": car_pos + Vector3(0, 1.0, 0), "score": aim_score(car_pos + Vector3(0, 1.0, 0)) - 0.35})
		for entry in interactables:
			var aim_pos: Vector3 = (entry["pos"] as Vector3) + Vector3(0, 1.25, 0)
			candidates.append({"kind": "place", "pos": aim_pos, "entry": entry, "score": aim_score(aim_pos) - 0.15})
		var best_score := -998.0
		for cand in candidates:
			if float(cand["score"]) > best_score:
				best_score = float(cand["score"])
				aim_target = cand
		if best_score <= -998.0:
			aim_target = {}
		match str(aim_target.get("kind", "")):
			"basket":
				text = "Koszyk\n[E] oddaj koszyk" if shop_container_kind == "koszyk" else "Koszyk [E]\nweź koszyk (mały — kilka produktów)"
			"cart":
				text = "Wózek\n[E] oddaj wózek" if shop_container_kind == "wozek" else "Wózek [E]\nweź wózek (duży — dużo produktów)"
			"till":
				if shop_container_items.is_empty():
					text = "Kasa\n[U] wyłóż produkty — koszyk/wózek pusty, włóż produkty [F]"
				else:
					text = "Kasa — Wyłóż produkty [U]\nrazem %d zł • [G] wyrzuć produkt w sklepie" % container_total()
			"shelf":
				hover_item = aim_target["entry"]
				var it: Dictionary = hover_item["item"]
				if shop_container_kind == "":
					text = "%s\n%d zł • dział %s\n[E] weź najpierw koszyk/wózek przy drzwiach" % [str(it.get("nazwa", "")), int(it.get("cena", 0)), str(it.get("dzial", ""))]
				else:
					text = "%s [F]\n%d zł • dział %s • miejsce %d/%d\n[F] włóż do %s • [G] wyrzuć • [U] kasa" % [str(it.get("nazwa", "")), int(it.get("cena", 0)), str(it.get("dzial", "")), container_used(), container_capacity(), "wózka" if shop_container_kind == "wozek" else "koszyka"]
			"floor":
				var entry: Dictionary = aim_target["entry"]
				var it2: Dictionary = entry["item"]
				if bool(entry.get("paid", false)):
					text = "%s (zapłacone)\n[E] zbierz w ręce / do koszyka" % str(it2.get("nazwa", ""))
				else:
					text = "%s\n[F] włóż z powrotem do koszyka/wózka" % str(it2.get("nazwa", ""))
			"trunk":
				if not shop_paid_items.is_empty():
					text = "Bagażnik [E]\n[E] włóż zapłacone zakupy (%d) • [T] otwórz/zamknij" % shop_paid_items.size()
				elif not held_item.is_empty():
					text = "Bagażnik [E/F]\n[E/F] włóż trzymane: %s • [T] otwórz/zamknij" % str(held_item.get("nazwa", ""))
				elif not trunk_items.is_empty():
					text = "Bagażnik [F]\n[F] wyciągnij w ręce: %s (%d w środku)\n[E] lista bagażnika • [T] otwórz/zamknij" % [str(trunk_items[trunk_items.size() - 1].get("nazwa", "")), trunk_items.size()]
				else:
					text = "Bagażnik (pusty)\n[E] włóż zakupy z koszyka/wózka • [F] wyciągnij w ręce • [T] otwórz/zamknij"
			"garage_shelf":
				if not shop_paid_items.is_empty():
					text = "Półka w garażu [E]\n[E] połóż zakupy z %s (%d) • [F] weź z półki w ręce" % [container_name(), shop_paid_items.size()]
				elif not held_item.is_empty():
					text = "Półka w garażu [E/F]\n[E/F] połóż trzymane: %s" % str(held_item.get("nazwa", ""))
				elif not garage_shelf_items.is_empty():
					text = "Półka w garażu [F]\n[F] weź w ręce: %s (%d na półce)\n[E] lista półki" % [str(garage_shelf_items[garage_shelf_items.size() - 1].get("nazwa", "")), garage_shelf_items.size()]
				else:
					text = "Półka w garażu (pusta)\n[E] połóż zakupy z koszyka/wózka • [F] weź w ręce"
			"car":
				if not held_item.is_empty():
					text = "Auto\nNiesiesz: %s — odłóż na półce/bagażniku [E/F]\n[F] wsiądź (wolne ręce) • [K] maska • [T] bagażnik" % str(held_item.get("nazwa", ""))
				else:
					text = "Auto\n[F] wsiądź • [K] maska • [T] bagażnik\nceluj na tył auta: zakupy [E/F]"
			"place":
				text = str((aim_target["entry"] as Dictionary).get("label", ""))
		if text == "":
			var near := nearest_interactable()
			if not near.is_empty():
				text = str(near.get("label", ""))
			elif not held_item.is_empty():
				text = "Niesiesz: %s\n[E] użyj w garażu / odłóż na półce lub w bagażniku" % str(held_item.get("nazwa", ""))
	elif in_car and not menu_open:
		if stuck:
			text = "Zakopany! [E] odkop łopatą (%d/4) • [H] pomoc drogowa" % dig_count
		elif fpp and absf(player_yaw) > 0.95:
			text = "Drzwi kierowcy\n[F] wysiądź • [V] widok • mysz — rozglądanie"
		elif fpp and pitch < -0.5:
			text = "Kontrolki auta\n[I] silnik • [1-4] biegi P R N D • [W] gaz • [S] hamulec\n[A/D] skręt • [L] światła • [G] klakson • [F] wysiądź"
	hud_tooltip.text = text
	hud_tooltip.visible = text != ""

func add_aimed_to_container() -> void:
	if str(aim_target.get("kind", "")) == "shelf":
		var entry: Dictionary = aim_target["entry"]
		add_to_container(entry["item"], true, entry["pos"])
	elif str(aim_target.get("kind", "")) == "floor":
		var entry2: Dictionary = aim_target["entry"]
		if bool(entry2.get("paid", false)):
			show_message("To zapłacone zakupy — zbierz je klawiszem E.")
			return
		if add_to_container(entry2["item"], true, entry2["pos"]):
			if is_instance_valid(entry2.get("node")):
				(entry2["node"] as Node3D).queue_free()
			dropped_shop_items.erase(entry2)
			aim_target = {}

func nearest_interactable() -> Dictionary:
	var from := player_pos if not in_car else car_pos
	var best: Dictionary = {}
	var best_d := 999.0
	for entry in interactables:
		var d: float = from.distance_to(entry["pos"])
		if d < float(entry.get("radius", 3.0)) and d < best_d:
			best_d = d
			best = entry
	return best

func open_menu(title: String) -> void:
	menu_open = true
	menu_panel.visible = true
	touch_held.clear()
	refresh_touch_controls()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for c in menu_box.get_children():
		c.queue_free()
	menu_title = Label.new()
	menu_title.text = title
	menu_title.add_theme_font_size_override("font_size", 30)
	menu_box.add_child(menu_title)

func close_menu() -> void:
	if has_meta("paint_prepaid") and bool(get_meta("paint_prepaid")):
		set_meta("paint_prepaid", false)
		add_money(1800)
		show_message("Nie wybrano koloru — zwrócono 1800 zł za lakierowanie.")
	menu_open = false
	menu_panel.visible = false
	touch_held.clear()
	if not OS.has_feature("android"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	refresh_touch_controls()

func menu_button(text: String, callable: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(620, 52)
	b.add_theme_font_size_override("font_size", 21)
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color(0.1, 0.16, 0.24, 0.95)
	bs.border_color = Color(1, 0.85, 0.25, 0.7)
	bs.set_border_width_all(2)
	bs.set_corner_radius_all(12)
	b.add_theme_stylebox_override("normal", bs)
	var bsp := bs.duplicate() as StyleBoxFlat
	bsp.bg_color = Color(0.95, 0.68, 0.08, 0.95)
	b.add_theme_stylebox_override("pressed", bsp)
	b.pressed.connect(func() -> void: play_sound("click"))
	b.pressed.connect(callable)
	menu_box.add_child(b)

func menu_text(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 20)
	menu_box.add_child(l)

func interact() -> void:
	if not sequence.is_empty():
		show_message("Poczekaj chwilę — trwa czynność (pasek postępu u góry).")
		return
	if stuck and in_car:
		dig_out()
		return
	if not in_car:
		match str(aim_target.get("kind", "")):
			"basket":
				take_container("koszyk")
				return
			"cart":
				take_container("wozek")
				return
			"till":
				if shop_container_items.is_empty() and carried_item.is_empty():
					show_message("Kasjer: „Koszyk/wózek jest pusty. Włóż produkty z półek [F], potem wyłóż je tutaj [U].”")
				elif not shop_container_items.is_empty():
					show_message("Celuj na kasę i naciśnij U — Wyłóż produkty na taśmę.")
				else:
					till_menu()
				return
			"shelf":
				var it: Dictionary = hover_item["item"]
				if shop_container_kind == "":
					show_message("Weź najpierw koszyk albo wózek przy drzwiach: celuj na niego i naciśnij E.")
				else:
					show_message("Celujesz na: %s. Naciśnij F, żeby włożyć do %s." % [str(it.get("nazwa", "")), "wózka" if shop_container_kind == "wozek" else "koszyka"])
				return
			"trunk":
				deposit_paid_to_trunk()
				return
			"garage_shelf":
				deposit_to_garage_shelf()
				return
			"car":
				if not held_item.is_empty():
					use_held_item()
				else:
					show_message("Auto: [F] wsiądź • [K] maska • [T] bagażnik. Celuj na tył auta, żeby wkładać/wyciągać zakupy [E/F].")
				return
			"place":
				var place: Dictionary = aim_target["entry"]
				match str(place.get("action", "")):
					"garage":
						if not held_item.is_empty() and player_pos.distance_to(POS_GARAGE) <= 8.0:
							use_held_item()
						else:
							garage_menu()
					"shop_menu": shop_menu()
					"till": till_menu()
					"bank": bank_menu()
					"carwash": carwash_menu()
					"fuel": start_fuel(false)
					"charge": start_fuel(true)
					"neighbor": neighbor_knock(int(place.get("data", 0)))
				return
			"floor":
				var entry: Dictionary = aim_target["entry"]
				if bool(entry.get("paid", false)):
					var collected := false
					if shop_container_kind != "" and container_used() + shop_item_size(entry["item"]) <= container_capacity():
						shop_paid_items.append((entry["item"] as Dictionary).duplicate())
						rebuild_container_contents()
						show_message("Zakupy z powrotem w %s. Połóż je na półce w garażu [E] albo włóż do bagażnika [E]." % ("wózku" if shop_container_kind == "wozek" else "koszyku"))
						collected = true
					elif take_into_hands(entry["item"], "z podłogi"):
						collected = true
					if collected:
						if is_instance_valid(entry.get("node")):
							(entry["node"] as Node3D).queue_free()
						dropped_shop_items.erase(entry)
						aim_target = {}
						refresh_shopping_list()
				else:
					show_message("Celujesz na produkt na podłodze. Naciśnij F, żeby włożyć go do koszyka/wózka.")
				return
	if in_car:
		if absf(speed) > 0.6:
			show_message("Najpierw zatrzymaj auto HAMULCEM (S), potem E akcja.")
			return
		# Z auta działa tylko menu sklepu; garaż/montaż pieszo (samouczek).
		for entry in interactables:
			if str(entry.get("action", "")) == "shop_menu" and car_pos.distance_to(entry["pos"]) < float(entry.get("radius", 3.0)) + 2.5:
				shop_menu()
				return
		var near_car := nearest_interactable()
		if not near_car.is_empty():
			show_message("Tu działasz pieszo: zatrzymaj auto, wysiądź przyciskiem/klawiszem F, potem E akcja.")
		else:
			show_message("Tu nic nie ma. Jedź do sklepu, garażu, banku, myjni, stacji albo sąsiada (cel w HUD).")
		return
	if not held_item.is_empty() and player_pos.distance_to(POS_GARAGE) <= 8.0:
		use_held_item()
		return
	var near := nearest_interactable()
	if near.is_empty():
		if not held_item.is_empty():
			use_held_item()
		elif not carried_item.is_empty():
			show_message("Niesiesz niezapłaconą część: %s. Idź do KASY sklepu i zapłać (E)." % str(carried_item.get("nazwa", "")))
		else:
			show_message("Tu nic nie ma. Podejdź do sklepu, banku, myjni, stacji, garażu albo drzwi sąsiada.")
		return
	match str(near.get("action", "")):
		"garage": garage_menu()
		"shop_menu": shop_menu()
		"till": till_menu()
		"bank": bank_menu()
		"carwash": carwash_menu()
		"fuel": start_fuel(false)
		"charge": start_fuel(true)
		"neighbor": neighbor_knock(int(near.get("data", 0)))

func dig_out() -> void:
	if not sequence.is_empty():
		return
	var zone := zone_at(car_pos)
	var tool := "lopata_snieg" if zone == "snieg" else "szpadel"
	if not tools_owned.has(tool):
		show_message("Potrzebujesz: %s (kup w sklepie) albo H = pomoc drogowa 250 zł." % str(Logic.TOOLS[tool]["nazwa"]))
		return
	dig_count += 1
	start_sequence("dig", 0.9, {})
	if dig_count >= 4:
		stuck = false
		dig_count = 0
		stuck_timer = -2.5 # chwila spokoju, żeby od razu nie zakopać się znowu
		show_message("Odkopany! Jedź dalej (D + GAZ) i omijaj głęboki śnieg/błoto.")
	else:
		show_message("Kopiesz… %d/4" % dig_count)

func roadside_help() -> void:
	# H = TYLKO pomoc drogowa. Nigdy nie cofa auta i nie pobiera kasy bez potrzeby.
	if not in_car:
		show_message("Pomoc drogowa (H) działa tylko, gdy siedzisz w aucie.")
		return
	if not stuck and fuel > 0.5:
		show_message("Pomoc drogowa nie jest potrzebna: auto nie jest zakopane i ma paliwo/baterię. Nic nie zapłaciłeś.")
		return
	var had_cash: bool = money >= 250
	add_money(-250)
	stuck = false
	dig_count = 0
	speed = 0.0
	gear = 0
	engine_on = false
	if fuel < 12.0:
		fuel = 12.0
	# Laweta stawia auto na najbliższej drodze (nie przesuwa go do tyłu).
	if absf(car_pos.z) < 45.0:
		car_pos = Vector3(clampf(car_pos.x, -110.0, 110.0), 0, 2.6)
		car_yaw = -PI / 2.0
	else:
		car_pos = POS_GARAGE + Vector3(0, 0, -10)
		car_yaw = 0.0
	car_root.position = car_pos
	car_root.rotation.y = car_yaw
	player_pos = car_pos
	show_message("Pomoc drogowa: auto stoi na drodze, dolano paliwa/doładowano. Koszt 250 zł%s. Silnik I, potem bieg D." % ("" if had_cash else " (brakło kasy — reszta to dług, spłacisz w sklepie)"))
	refresh_touch_controls()

func change_car() -> void:
	if in_car:
		show_message("Żeby zmienić auto: wysiądź (F) w garażu i naciśnij przycisk/klawisz C.")
		return
	if car_pos.distance_to(POS_GARAGE) > 16.0 or player_pos.distance_to(POS_GARAGE) > 16.0:
		show_message("Auto zmienisz tylko w garażu: przyprowadź auto i podejdź pieszo do garażu, potem przycisk C zmień auto.")
		return
	if owned_cars.size() < 2:
		show_message("Masz tylko jedno auto, więc C nic nie zmieni. Kup lepsze w sklepie albo zbuduj od zera, potem C w garażu.")
		return
	var idx := owned_cars.find(car_id)
	car_id = str(owned_cars[(idx + 1) % owned_cars.size()])
	fuel = minf(fuel, float(Logic.CARS[car_id]["bak"]))
	speed = 0.0
	gear = 0
	engine_on = false
	lights_on = false
	spawn_car()
	refresh_touch_controls()
	show_message("Zmieniono auto na: %s. Wsiądź (F), silnik I, bieg D." % str(Logic.CARS[car_id]["nazwa"]))

# --- Koszyk i wózek sklepowy ---
func container_capacity() -> int:
	return 14 if shop_container_kind == "wozek" else 4

func container_name() -> String:
	return "wózek" if shop_container_kind == "wozek" else "koszyk"

func shop_item_size(it: Dictionary) -> int:
	var id := str(it.get("id", ""))
	var dept := str(it.get("dzial", ""))
	if dept in ["SILNIKI", "KAROSERIE"] or id.contains("silnik") or id.contains("stol"):
		return 3
	if dept == "KOŁA I OPONY" or id.contains("fotel") or id.contains("akumulator") or id.contains("spoiler") or id.contains("zderzak"):
		return 2
	return 1

func container_used() -> int:
	var used := 0
	for it in shop_container_items:
		used += shop_item_size(it)
	for it in shop_paid_items:
		used += shop_item_size(it)
	return used

func container_total() -> int:
	var total := 0
	for it in shop_container_items:
		total += int(it.get("cena", 0))
	return total

func inside_shop(pos: Vector3) -> bool:
	return absf(pos.x - POS_SHOP.x) < 18.0 and absf(pos.z - POS_SHOP.z) < 12.2

func rebuild_container_contents() -> void:
	if shop_container_contents == null:
		return
	for child in shop_container_contents.get_children():
		shop_container_contents.remove_child(child)
		child.free()
	var all_items: Array = []
	all_items.append_array(shop_container_items)
	all_items.append_array(shop_paid_items)
	var is_cart := shop_container_kind == "wozek"
	for i in range(all_items.size()):
		var it: Dictionary = all_items[i]
		var holder := Node3D.new()
		if is_cart:
			holder.position = Vector3(-0.3 + float(i % 3) * 0.3, 0.62 + float(i / 6) * 0.3, -0.32 + float((i / 3) % 2) * 0.55)
			holder.scale = Vector3.ONE * 0.48
		else:
			holder.position = Vector3(-0.17 + float(i % 2) * 0.34, 0.22 + float(i / 2) * 0.2, -0.1 + float(i % 2) * 0.18)
			holder.scale = Vector3.ONE * 0.36
		holder.rotation.y = float(i) * 0.35
		shop_container_contents.add_child(holder)
		if i >= shop_container_items.size():
			box(holder, Vector3(0, -0.28, 0), Vector3(0.72, 0.55, 0.55), mat(Color(0.95, 0.85, 0.55), 0, 0.85), "TorbaZakupow")
		shop_item_visual(holder, it, str(it.get("dzial", "")), Color.from_hsv(fmod(float(i) * 0.23, 1.0), 0.6, 0.9))

func take_container(kind: String) -> void:
	if shop_container_kind != "":
		if shop_container_kind == kind and shop_container_items.is_empty() and shop_paid_items.is_empty():
			return_container()
		else:
			show_message("Masz już %s. Oddaj go przy drzwiach [E], potem weź inny." % container_name())
		return
	shop_container_kind = kind
	shop_container_items = []
	shop_paid_items = []
	cart_return_timer = 300.0
	cart_outside_shop = false
	shop_container_node = Node3D.new()
	add_child(shop_container_node)
	shop_container_from = shop_basket_stand_pos + Vector3(0, -0.35, 0) if kind == "koszyk" else shop_cart_stand_pos + Vector3(0, -0.75, 0)
	shop_container_node.global_position = shop_container_from
	shop_container_wheels = make_cart_visual(shop_container_node) if kind == "wozek" else []
	if kind == "koszyk":
		make_basket_visual(shop_container_node)
	shop_container_contents = Node3D.new()
	shop_container_contents.name = "Zawartosc"
	shop_container_node.add_child(shop_container_contents)
	shop_container_pickup_t = 0.0
	shop_container_prev_pos = shop_container_node.global_position
	play_sound("click")
	show_message("Wziąłeś %s 🛒 Celuj na produkt i naciskaj F, żeby włożyć. Przy kasie wyłóż produkty [U]." % container_name())
	update_hud()

func return_container() -> void:
	if shop_container_kind == "":
		return
	if not shop_container_items.is_empty():
		show_message("W %s są niezapłacone produkty. Zapłać przy kasie [U] albo wyrzuć je [G]." % container_name())
		return
	if not shop_paid_items.is_empty():
		show_message("W %s są zapłacone zakupy. Połóż je na półce w garażu [E] albo włóż do bagażnika [E przy aucie]." % container_name())
		return
	var kind := shop_container_kind
	shop_container_kind = ""
	if shop_container_node:
		shop_container_node.queue_free()
		shop_container_node = null
	shop_container_contents = null
	shop_container_wheels = []
	cart_outside_shop = false
	cart_return_timer = 300.0
	play_sound("click")
	show_message("Oddałeś %s przy drzwiach. Dziękujemy! 🙂" % ("wózek" if kind == "wozek" else "koszyk"))
	update_hud()

func add_to_container(it: Dictionary, animate: bool = true, from_pos: Vector3 = Vector3.ZERO) -> bool:
	if shop_container_kind == "":
		show_message("Najpierw weź koszyk albo wózek przy drzwiach sklepu: celuj na niego i naciśnij E.")
		return false
	if already_owned(it):
		show_message("Już to masz: %s. Nie wkładaj drugi raz." % str(it.get("nazwa", "")))
		return false
	for existing in shop_container_items:
		if str(existing.get("id", "")) == str(it.get("id", "")):
			show_message("%s już jest w %s." % [str(it.get("nazwa", "")), container_name() == "wózek" and "wózku" or "koszyku"])
			return false
	if container_used() + shop_item_size(it) > container_capacity():
		if shop_container_kind == "koszyk":
			show_message("Nie ma miejsca w koszyku, weź wózek 🛒")
		else:
			show_message("Nie ma miejsca w wózku. Zapłać za te produkty przy kasie [U].")
		play_sound("error")
		return false
	shop_container_items.append(it.duplicate())
	if animate and shop_container_node:
		if not flying_shop_item.is_empty() and flying_shop_item.get("node"):
			(flying_shop_item["node"] as Node3D).queue_free()
		var fly := Node3D.new()
		add_child(fly)
		fly.global_position = from_pos if from_pos != Vector3.ZERO else player_pos + Vector3(0, 1.3, 0)
		fly.scale = Vector3.ONE * 0.75
		shop_item_visual(fly, it, str(it.get("dzial", "")), Color(0.85, 0.55, 0.2))
		flying_shop_item = {"node": fly, "t": 0.0, "from": fly.global_position}
	else:
		rebuild_container_contents()
	play_sound("click")
	show_message("Włożono do %s: %s (%d zł). Razem: %d zł • miejsce %d/%d" % [
		"wózka" if shop_container_kind == "wozek" else "koszyka", str(it.get("nazwa", "")), int(it.get("cena", 0)),
		container_total(), container_used(), container_capacity()])
	update_hud()
	return true

func drop_from_container() -> void:
	if shop_container_kind == "" or shop_container_items.is_empty():
		show_message("W koszyku/wózku nie ma niezapłaconego produktu do wyrzucenia [G].")
		return
	if not inside_shop(player_pos):
		show_message("Produkt możesz wyrzucić z koszyka/wózka tylko w sklepie [G].")
		return
	var it: Dictionary = shop_container_items.pop_back()
	rebuild_container_contents()
	var right := Vector3(cos(player_yaw), 0, -sin(player_yaw))
	spawn_floor_shop_item(it, player_pos + right * 0.85 + Vector3(0, 0.35, 0), false)
	play_sound("click")
	show_message("Wyrzuciłeś z %s: %s. Leży obok — celuj i [F], żeby włożyć z powrotem." % [container_name(), str(it.get("nazwa", ""))])
	update_hud()

func spawn_floor_shop_item(it: Dictionary, pos: Vector3, paid: bool) -> void:
	var node := Node3D.new()
	node.position = pos
	node.scale = Vector3.ONE * 0.8
	add_child(node)
	if paid:
		box(node, Vector3(0, -0.25, 0), Vector3(0.75, 0.55, 0.58), mat(Color(0.95, 0.85, 0.55), 0, 0.85), "TorbaNaPodlodze")
	shop_item_visual(node, it, str(it.get("dzial", "")), Color(0.7, 0.45, 0.25))
	dropped_shop_items.append({"item": it.duplicate(), "node": node, "pos": pos, "paid": paid})

func start_checkout() -> void:
	if not sequence.is_empty():
		show_message("Poczekaj chwilę — trwa czynność.")
		return
	if shop_container_kind == "":
		show_message("Kasjer: „Weź koszyk albo wózek przy drzwiach [E], włóż produkty [F] i wyłóż je tutaj [U].”")
		return
	if shop_container_items.is_empty():
		show_message("Kasjer: „%s jest pusty. Włóż produkty z półek [F].”" % ("Wózek" if shop_container_kind == "wozek" else "Koszyk"))
		return
	if player_pos.distance_to(till_pos) > 4.2:
		show_message("Podejdź z %s do kasy i celuj na kasę: Wyłóż produkty [U]." % ("wózkiem" if shop_container_kind == "wozek" else "koszykiem"))
		return
	var items: Array = []
	for it in shop_container_items:
		items.append(it.duplicate())
	checkout_scanned = 0
	for node in checkout_nodes:
		if is_instance_valid(node):
			(node as Node3D).queue_free()
	checkout_nodes = []
	for it in items:
		var node := Node3D.new()
		node.scale = Vector3.ONE * 0.68
		node.visible = false
		add_child(node)
		shop_item_visual(node, it, str(it.get("dzial", "")), Color(0.8, 0.5, 0.25))
		checkout_nodes.append(node)
	if shop_container_contents:
		shop_container_contents.visible = false
	show_message("Wykładasz produkty na taśmę… kasjer skanuje każdy kod kreskowy 📦")
	start_sequence("checkout_unload", 1.0 + float(items.size()) * 1.15, {"items": items, "total": container_total()})

func checkout_payment_menu(items: Array, total: int) -> void:
	open_menu("💳 Kasa — do zapłaty %d zł" % total)
	var lines: Array = []
	for it in items:
		lines.append("• %s — %d zł" % [str(it.get("nazwa", "")), int(it.get("cena", 0))])
	menu_text("Kasjer: „Razem do zapłaty: %d zł. Karta czy gotówka?”\n%s\nTwoja kasa: %d zł" % [total, "\n".join(lines), money])
	if money >= total:
		menu_button("💳 Płacę kartą — %d zł" % total, func() -> void: pay_checkout(items, total, "kartą"))
		menu_button("💵 Płacę gotówką — %d zł" % total, func() -> void: pay_checkout(items, total, "gotówką"))
	else:
		menu_text("⚠️ Za mało kasy. Zamknij, wyrzuć coś z koszyka/wózka [G] albo zarób więcej.")
	menu_button("↩ Nie płacę — produkty wracają do koszyka/wózka", func() -> void:
		close_menu()
		show_message("Produkty wróciły do %s. Nic nie zapłaciłeś." % ("wózka" if shop_container_kind == "wozek" else "koszyka")))

func pay_checkout(items: Array, total: int, how: String) -> bool:
	if items.is_empty() or shop_container_items.size() != items.size():
		show_message("Kasjer: „Najpierw wyłóż produkty na taśmę [U].”")
		return false
	if money < total:
		show_message("Za mało kasy przy kasie (%d zł, masz %d zł)." % [total, money])
		return false
	for it in items:
		if already_owned(it):
			show_message("Już to masz: %s. Wyrzuć to z koszyka/wózka [G]." % str(it.get("nazwa", "")))
			return false
	add_money(-total)
	shop_paid_items.append_array(items)
	shop_container_items = []
	close_menu()
	rebuild_container_contents()
	if till_total_label:
		till_total_label.text = "%d zł ✓" % total
	play_sound("cash")
	# Lakierowanie na końcu, bo otwiera menu kolorów.
	var paint_item: Dictionary = {}
	for it in items:
		if str(it.get("id", "")) == "lakierowanie":
			paint_item = it
		else:
			grant_item(it)
	if not paint_item.is_empty():
		grant_item(paint_item)
	show_message("Zapłacono %s: %d zł ✓ Zakupy są w %s. Nie musisz do bagażnika: połóż je na półce w garażu [E] albo włóż do bagażnika [E przy aucie].%s" % [
		how, total, "wózku" if shop_container_kind == "wozek" else "koszyku",
		" Wózek oddaj do sklepu w 5 minut!" if shop_container_kind == "wozek" else ""])
	update_hud()
	return true

func remove_stored_item(id: String) -> void:
	# Usuwa fizyczną kopię rzeczy z rąk / półki / bagażnika / koszyka.
	if str(held_item.get("id", "")) == id:
		clear_held()
	for stored_list in [garage_shelf_items, trunk_items, shop_paid_items]:
		for i in range(stored_list.size()):
			if str(stored_list[i].get("id", "")) == id:
				stored_list.remove_at(i)
				break
	refresh_garage_shelf()
	rebuild_container_contents()

func deposit_paid_to_trunk() -> void:
	if not held_item.is_empty() and shop_paid_items.is_empty():
		trunk_items.append(held_item.duplicate())
		var held_name := str(held_item.get("nazwa", ""))
		clear_held()
		animate_part("trunk")
		play_sound("door")
		show_message("Włożyłeś do bagażnika: %s 🚗 Wyciągniesz celownikiem na bagażnik [F]." % held_name)
		refresh_shopping_list()
		update_hud()
		return
	if shop_paid_items.is_empty():
		if trunk_items.is_empty():
			show_message("Bagażnik jest pusty. Zakupy z koszyka/wózka włóż tu [E], a z półki w garażu weź w ręce [F].")
		else:
			trunk_menu()
		return
	if player_pos.distance_to(car_pos) > 5.0:
		show_message("Podejdź z zakupami do bagażnika auta i celuj na niego [E].")
		return
	var count := shop_paid_items.size()
	trunk_items.append_array(shop_paid_items)
	shop_paid_items = []
	rebuild_container_contents()
	animate_part("trunk")
	play_sound("door")
	show_message("Zakupy (%d) włożone do bagażnika 🚗 Oddaj %s przy drzwiach sklepu [E], potem wsiadaj [F]. W garażu wyciągniesz je z bagażnika [F]." % [count, container_name()])
	refresh_shopping_list()
	update_hud()

func take_from_trunk() -> void:
	# Łatwe wyciąganie: celujesz na bagażnik i [F] — rzecz ląduje w rękach.
	if not held_item.is_empty():
		deposit_paid_to_trunk()
		return
	if trunk_items.is_empty():
		show_message("Bagażnik jest pusty — nie ma czego wyciągnąć. Zakupy włóż tu z koszyka/wózka [E].")
		return
	if not hands_free():
		take_into_hands(trunk_items[0], "z bagażnika") # pokaże komunikat o zajętych rękach
		return
	var it: Dictionary = trunk_items.pop_back()
	animate_part("trunk")
	if take_into_hands(it, "z bagażnika"):
		refresh_shopping_list()
	else:
		trunk_items.append(it)

func trunk_menu() -> void:
	open_menu("🚗 Bagażnik — wyciągnij zakupy")
	if trunk_items.is_empty():
		menu_text("Bagażnik jest pusty.")
	for i in range(trunk_items.size()):
		var idx := i
		var it: Dictionary = trunk_items[i]
		menu_button("🙌 Wyciągnij w ręce: %s" % str(it.get("nazwa", "")), func() -> void:
			if idx < trunk_items.size():
				var chosen: Dictionary = trunk_items[idx]
				if take_into_hands(chosen, "z bagażnika"):
					trunk_items.remove_at(idx)
					refresh_shopping_list()
					close_menu())
	menu_button("✕ Zamknij", close_menu)

func deposit_to_garage_shelf() -> void:
	# Zakupów NIE trzeba dawać do bagażnika: z koszykiem/wózkiem idziesz
	# do garażu i odkładasz wszystko na półkę, która stoi tam od startu.
	if not shop_paid_items.is_empty():
		var count := shop_paid_items.size()
		garage_shelf_items.append_array(shop_paid_items)
		shop_paid_items = []
		rebuild_container_contents()
		refresh_garage_shelf()
		play_sound("success")
		show_message("Położyłeś zakupy (%d) na półce w garażu 📦 Weźmiesz je w ręce celownikiem na półkę [F] albo [E] listą." % count)
		refresh_shopping_list()
		update_hud()
		return
	if not held_item.is_empty():
		garage_shelf_items.append(held_item.duplicate())
		var held_name := str(held_item.get("nazwa", ""))
		clear_held()
		refresh_garage_shelf()
		play_sound("click")
		show_message("Położyłeś na półce w garażu: %s 📦" % held_name)
		refresh_shopping_list()
		update_hud()
		return
	if garage_shelf_items.is_empty():
		show_message("Półka w garażu jest pusta. Przynieś zakupy w koszyku/wózku i połóż je tu [E], albo wyciągnij z bagażnika [F] i odłóż [E].")
	else:
		garage_shelf_menu()

func take_from_garage_shelf() -> void:
	if not held_item.is_empty():
		deposit_to_garage_shelf()
		return
	if garage_shelf_items.is_empty():
		show_message("Półka w garażu jest pusta — nie ma czego wziąć. Zakupy połóż tu z koszyka/wózka [E].")
		return
	if not hands_free():
		take_into_hands(garage_shelf_items[0], "z półki") # komunikat o zajętych rękach
		return
	var it: Dictionary = garage_shelf_items.pop_back()
	if take_into_hands(it, "z półki w garażu"):
		refresh_garage_shelf()
		refresh_shopping_list()
	else:
		garage_shelf_items.append(it)

func garage_shelf_menu() -> void:
	open_menu("📦 Półka w garażu — weź w ręce")
	if garage_shelf_items.is_empty():
		menu_text("Półka jest pusta. Zakupy z koszyka/wózka połóż tu celownikiem na półkę [E].")
	for i in range(garage_shelf_items.size()):
		var idx := i
		var it: Dictionary = garage_shelf_items[i]
		menu_button("🙌 Weź w ręce: %s" % str(it.get("nazwa", "")), func() -> void:
			if idx < garage_shelf_items.size():
				var chosen: Dictionary = garage_shelf_items[idx]
				if take_into_hands(chosen, "z półki w garażu"):
					garage_shelf_items.remove_at(idx)
					refresh_garage_shelf()
					refresh_shopping_list()
					close_menu())
	menu_button("✕ Zamknij", close_menu)

func use_held_item() -> bool:
	# Z rzeczą w rękach robisz rzeczy w garażu: część budowy montuje etap,
	# reszta przypomina, gdzie ją odłożyć / że jest już zamontowana.
	if held_item.is_empty():
		return false
	var id := str(held_item.get("id", ""))
	for part in Logic.build_parts():
		if str(part["id"]) == id:
			if player_pos.distance_to(POS_GARAGE) > 8.0:
				show_message("Niesiesz część budowy: %s. Zanieś ją do garażu i naciśnij [E], żeby zamontować etap, albo połóż na półce [E]." % str(held_item.get("nazwa", "")))
				return true
			var stage := maxi(0, build_stage)
			if stage < build_slots().size() and id not in build_slots()[stage]:
				open_shopping_list()
				show_message("To nie ten etap: niesiesz %s, a teraz etap %d/12. Lista zakupów pokazuje ▶ następną część. Tę połóż na półce [E]." % [str(held_item.get("nazwa", "")), stage + 1])
				return true
			build_step()
			return true
	show_message("Niesiesz: %s. Połóż na półce w garażu [E przy półce] albo w bagażniku [E/F przy aucie]. Montaż przeróbek: garaż [E] → montaż." % str(held_item.get("nazwa", "")))
	return true

func expire_cart() -> void:
	if shop_container_kind != "wozek":
		return
	var pos := shop_container_node.global_position if shop_container_node else player_pos
	var items := shop_paid_items.duplicate()
	shop_paid_items = []
	shop_container_items = []
	shop_container_kind = ""
	if shop_container_node:
		shop_container_node.queue_free()
		shop_container_node = null
	shop_container_contents = null
	shop_container_wheels = []
	cart_outside_shop = false
	cart_return_timer = 300.0
	for i in range(items.size()):
		spawn_floor_shop_item(items[i], pos + Vector3(float(i % 3 - 1) * 0.75, 0.35, float(i / 3) * 0.75), true)
	show_message("⏰ Minęło 5 minut — wózek zniknął, a zakupy zostały na podłodze tam, gdzie stał. Celuj na nie i zbierz [E].")
	play_sound("error")
	update_hud()

func update_shop_container(delta: float) -> void:
	# Animacja produktu lecacego z półki do koszyka/wózka.
	if not flying_shop_item.is_empty():
		var fly := flying_shop_item.get("node") as Node3D
		if fly and shop_container_node:
			flying_shop_item["t"] = float(flying_shop_item.get("t", 0.0)) + delta / 0.5
			var ft := clampf(float(flying_shop_item["t"]), 0.0, 1.0)
			var target := shop_container_node.global_position + Vector3(0, 0.85 if shop_container_kind == "wozek" else 0.55, 0)
			fly.global_position = (flying_shop_item["from"] as Vector3).lerp(target, ft) + Vector3(0, sin(ft * PI) * 0.55, 0)
			fly.rotation.y += delta * 7.0
			if ft >= 1.0:
				fly.queue_free()
				flying_shop_item = {}
				rebuild_container_contents()
	if shop_container_node == null or in_car:
		return
	var forward := Vector3(-sin(player_yaw), 0, -cos(player_yaw))
	var right := Vector3(cos(player_yaw), 0, -sin(player_yaw))
	var target_pos: Vector3
	if shop_container_kind == "koszyk":
		target_pos = player_pos + forward * 0.58 + right * 0.2 + Vector3(0, 0.68 + absf(sin(walk_anim_t)) * 0.035, 0)
	else:
		target_pos = player_pos + forward * 1.12
	if shop_container_pickup_t < 1.0:
		shop_container_pickup_t = minf(1.0, shop_container_pickup_t + delta / 0.65)
		var k := shop_container_pickup_t
		var ease := k * k * (3.0 - 2.0 * k)
		shop_container_node.global_position = shop_container_from.lerp(target_pos, ease) + Vector3(0, sin(k * PI) * 0.35, 0)
	else:
		var follow := clampf(delta * (10.0 if shop_container_kind == "koszyk" else 7.0), 0.0, 1.0)
		shop_container_node.global_position = shop_container_node.global_position.lerp(target_pos, follow)
	var moved := shop_container_node.global_position.distance_to(shop_container_prev_pos)
	shop_container_prev_pos = shop_container_node.global_position
	shop_container_node.rotation.y = lerp_angle(shop_container_node.rotation.y, player_yaw, clampf(delta * 9.0, 0.0, 1.0))
	shop_container_node.rotation.z = sin(walk_anim_t) * 0.07 if shop_container_kind == "koszyk" else 0.0
	for wheel in shop_container_wheels:
		(wheel as Node3D).rotation.x -= moved / 0.11
	# Wózek poza sklepem: 5 minut na oddanie.
	if shop_container_kind == "wozek" and not shop_paid_items.is_empty():
		if inside_shop(player_pos):
			if cart_outside_shop:
				cart_outside_shop = false
				cart_return_timer = 300.0
				show_message("Wózek znowu w sklepie — odliczanie zatrzymane. Oddaj go przy drzwiach [E].")
		else:
			if not cart_outside_shop:
				cart_outside_shop = true
				cart_return_timer = 300.0
				show_message("🛒 Wziąłeś wózek poza sklep. Oddaj go do sklepu w 5:00 minut!")
			cart_return_timer -= delta
			if cart_return_timer <= 0.0:
				expire_cart()

func shop_panel_text() -> String:
	var lines: Array = ["🛒 SKLEP — KONTROLKI"]
	lines.append("Celuj celownikiem +")
	lines.append("E — weź/oddaj koszyk lub wózek")
	lines.append("F — włóż produkt do koszyka/wózka")
	lines.append("U — przy kasie wyłóż produkty")
	lines.append("G — wyrzuć produkt w sklepie")
	lines.append("E przy bagażniku — włóż zakupy")
	lines.append("F przy bagażniku — wyciągnij w ręce")
	lines.append("E przy półce w garażu — połóż zakupy")
	lines.append("F przy półce w garażu — weź w ręce")
	if shop_container_kind != "":
		lines.append("")
		lines.append("%s: miejsce %d/%d" % ["🛒 Wózek" if shop_container_kind == "wozek" else "🧺 Koszyk", container_used(), container_capacity()])
		for it in shop_container_items:
			lines.append("• %s — %d zł" % [str(it.get("nazwa", "")), int(it.get("cena", 0))])
		for it in shop_paid_items:
			lines.append("✓ %s (zapłacone)" % str(it.get("nazwa", "")))
		if not shop_container_items.is_empty():
			lines.append("Razem do zapłaty: %d zł" % container_total())
		if shop_container_kind == "wozek" and cart_outside_shop:
			lines.append("⏰ Oddaj wózek za %d:%02d" % [int(cart_return_timer) / 60, int(cart_return_timer) % 60])
	return "\n".join(lines)

func take_from_shelf(entry: Dictionary) -> void:
	if not carried_item.is_empty():
		show_message("Już coś niesiesz: %s. Zapłać przy kasie (E) albo odłóż przy kasie." % str(carried_item.get("nazwa", "")))
		return
	if player_pos.distance_to(entry.get("pos", player_pos)) > 3.6:
		show_message("Podejdź bliżej półki, żeby wziąć część (E).")
		return
	var it: Dictionary = entry["item"]
	carried_item = it.duplicate()
	if carried_node:
		carried_node.queue_free()
	carried_node = Node3D.new()
	add_child(carried_node)
	carried_node.scale = Vector3.ONE * 0.85
	shop_item_visual(carried_node, it, str(it.get("dzial", "")), Color(0.8, 0.5, 0.25))
	for arm_name in ["RekaL", "RekaR"]:
		var arm := player.get_node_or_null(arm_name) as Node3D
		if arm:
			arm.rotation.x = -1.15
	show_message("Wziąłeś z półki: %s (%d zł). Idź do KASY i zapłać — albo wyjdź bez płacenia (kradzież = policja i komornik!)." % [str(it["nazwa"]), int(it["cena"])])

func already_owned(it: Dictionary) -> bool:
	var id := str(it.get("id", ""))
	match id:
		"zestaw_startowy":
			return has_table and tools_owned.size() >= 10
		"stol_warsztatowy":
			return has_table
		"stol_pro":
			return table_pro
		"naprawa_silnika":
			return engine_fixed
		"blacharka", "blacharka_lakier":
			return body_fixed
		"mocniejszy_silnik", "silnik_mocniejszy", "silnik_v4", "turbo_kit":
			return bool(upgrades.get("silnik", false))
		"nowe_opony", "opony_nowe", "kola_zimowe":
			return bool(upgrades.get("opony", false))
		"opony_terenowe":
			return bool(upgrades.get("opony_terenowe", false))
		"neony_led", "swiatla_led":
			return bool(upgrades.get("neony", false))
		"plug_sniezny":
			return bool(upgrades.get("plug", false))
		"telefon":
			return has_phone
	if id.begins_with("narzedzie_"):
		return tools_owned.has(id.trim_prefix("narzedzie_"))
	if id.begins_with("auto_"):
		return owned_cars.has(id.trim_prefix("auto_"))
	if id == "ekran_dotykowy":
		return has_phone
	return parts_owned.has(id)

func grant_item(it: Dictionary) -> void:
	var id := str(it.get("id", ""))
	if id == "zestaw_startowy":
		has_table = true
		for key in ["srubokret", "klucze", "lewarek", "klucz_kol", "mlotek", "poziomica", "tester", "lopata_snieg", "szpadel", "zestaw_mycie"]:
			tools_owned[key] = true
		tutorial_step = maxi(tutorial_step, 2)
		refresh_garage_table()
		play_sound("success")
		show_message("ZESTAW STARTOWY kupiony: stół + 10 narzędzi! Wróć do garażu, wysiądź (F), postaw stół (E akcja).")
	elif id == "stol_warsztatowy":
		has_table = true
		if tutorial_step < 2:
			tutorial_step = 2
		show_message("Kupiono stół. Wróć do garażu, wysiądź przyciskiem F i postaw go przyciskiem E akcja.")
	elif id == "stol_pro":
		table_pro = true
		has_table = true
		table_placed = true
		refresh_garage_table()
		show_message("Stół PRO aktywny: +10% nagród.")
	elif id.begins_with("narzedzie_"):
		var key := id.trim_prefix("narzedzie_")
		tools_owned[key] = true
		refresh_garage_table()
		show_message("Kupiono narzędzie: " + str(it["nazwa"]))
		if tutorial_step == 0:
			tutorial_step = 1
		if has_table and tools_owned.has("srubokret") and tools_owned.has("klucze") and tools_owned.has("lewarek") and tools_owned.has("klucz_kol") and tutorial_step < 2:
			tutorial_step = 2
	elif id.begins_with("auto_"):
		var new_car := id.trim_prefix("auto_")
		if not owned_cars.has(new_car):
			owned_cars.append(new_car)
		car_id = new_car
		car_dirty = false
		car_rust = false
		conversion_id = ""
		conversion_name = ""
		speed = 0.0
		gear = 0
		engine_on = false
		lights_on = false
		fuel = float(Logic.CARS[new_car]["bak"]) * 0.8
		car_pos = POS_SHOP + Vector3(0, 0, 14)
		car_yaw = PI
		spawn_car()
		if in_car:
			player_pos = car_pos
			show_message("Kupiono auto: %s! Siedzisz już w nim na parkingu sklepu: silnik I, bieg D, GAZ." % str(Logic.CARS[new_car]["nazwa"]))
		else:
			show_message("Kupiono auto: %s! Stoi na parkingu sklepu, wsiadaj (F), silnik I, bieg D." % str(Logic.CARS[new_car]["nazwa"]))
	elif id == "naprawa_silnika":
		engine_fixed = true
		show_message("Silnik grata naprawiony: odpala od razu i nie gaśnie.")
	elif id == "blacharka" or id == "blacharka_lakier":
		body_fixed = true
		car_rust = false
		spawn_car()
		for sl in car.get("headlights", []):
			(sl as SpotLight3D).light_energy = 6.5 if lights_on else 0.0
		show_message("Blacharka i lakier: rdza i wgniecenia zniknęły!")
	elif id in ["mocniejszy_silnik", "silnik_mocniejszy", "silnik_v4", "turbo_kit"]:
		upgrades["silnik"] = true
		show_message("Mocniejszy silnik zamontowany! Auto przyspiesza szybciej.")
	elif id in ["nowe_opony", "opony_nowe", "kola_zimowe"]:
		upgrades["opony"] = true
		show_message("Nowe opony: trudniej się zakopać w śniegu i błocie.")
	elif id == "opony_terenowe":
		upgrades["opony_terenowe"] = true
		apply_conversion_visual()
		show_message("Opony terenowe + lift zamontowane!")
	elif id in ["neony_led", "swiatla_led"]:
		upgrades["neony"] = true
		apply_conversion_visual()
		show_message("Neony LED zamontowane! Sąsiad Zosia lubi takie auto.")
	elif id == "plug_sniezny":
		upgrades["plug"] = true
		apply_conversion_visual()
		show_message("Pług śnieżny zamontowany! Pracuj nim przyciskiem J praca w aucie.")
	elif id == "telefon":
		has_phone = true
		show_message("Kupiono telefon! Naciśnij przycisk 📱 navi (klawisz N): położysz telefon na uchwycie albo weźmiesz w rękę.")
		start_sequence("phone", 1.6, {})
	elif id == "lakierowanie":
		# Z półki/kasy już zapłacone — menu kolorów nie pobiera drugi raz.
		paint_menu(true)
		return
	elif id == "wosk":
		car_dirty = false
		spawn_car()
		for sl in car.get("headlights", []):
			(sl as SpotLight3D).light_energy = 6.5 if lights_on else 0.0
		show_message("Wosk nałożony — auto czyste i błyszczy!")
	elif id == "ekran_dotykowy":
		has_phone = true
		show_message("Ekran dotykowy zamontowany! Nawigacja: przycisk 📱 navi (klawisz N).")
	else:
		# Wyposażenie dodatkowe (spoiler, felgi, fotele…): zamontowane od razu,
		# podnosi cenę auta przy sprzedaży sąsiadowi.
		if not parts_owned.has(id):
			parts_owned.append(id)
		add_xp(20)
		show_message("Zamontowano: %s. Auto jest warte więcej przy sprzedaży sąsiadowi." % str(it["nazwa"]))
	update_hud()

func paint_menu(prepaid: bool = false) -> void:
	set_meta("paint_prepaid", prepaid)
	open_menu("🎨 Lakierowanie auta — 1800 zł (z myciem)%s" % (" — już zapłacone, wybierz kolor" if prepaid else ""))
	for color_name in COLORS.keys():
		var cn: String = color_name
		menu_button("Pomaluj na kolor: " + cn, func() -> void:
			if not prepaid and money < 1800:
				show_message("Za mało kasy na lakierowanie (1800 zł).")
				return
			set_meta("paint_prepaid", false)
			if not prepaid:
				add_money(-1800)
			car_color_name = cn
			car_dirty = false
			spawn_car()
			for sl in car.get("headlights", []):
				(sl as SpotLight3D).light_energy = 6.5 if lights_on else 0.0
			close_menu()
			show_message("Auto pomalowane na kolor %s i umyte!" % cn))
	menu_button("Zamknij" + (" (zwrot 1800 zł)" if prepaid else ""), close_menu)

func buy_item(it: Dictionary) -> bool:
	if already_owned(it):
		show_message("Już to masz: %s. Nie płacisz drugi raz." % str(it.get("nazwa", "")))
		return false
	var price := int(it.get("cena", 0))
	if money < price:
		show_message("Za mało kasy: %s kosztuje %d zł, masz %d zł. Zarób u sąsiadów albo weź pożyczkę w banku." % [str(it["nazwa"]), price, money])
		return false
	add_money(-price)
	grant_item(it)
	return true

func shop_menu() -> void:
	open_menu("🛒 Sklep auto-części")
	menu_text("Kasa: %d zł. W hali: koszyk/wózek przy drzwiach [E], produkt celownikiem [F], przy kasie wyłóż [U], wyrzuć [G]." % money)
	menu_button("🧰 Stół, narzędzia i ulepszenia", func() -> void: shop_list_menu("narzedzia"))
	menu_button("🚗 Auta do kupienia", func() -> void: shop_list_menu("auta"))
	menu_button("🛠️ Przeróbki 100+ (katalog)", func() -> void: conversions_menu(""))
	menu_button("🏗️ Budowa auta od zera (części)", func() -> void: build_parts_menu())
	menu_button("📌 Lista zakupów budowy (nie znika, ✕ zamyka)", func() -> void:
		close_menu()
		open_shopping_list())
	menu_button("🎨 Lakierowanie 1800 zł", paint_menu)
	if debt > 0:
		menu_button("💸 Spłać dług %d zł" % debt, func() -> void:
			var pay := mini(money, debt)
			money -= pay
			debt -= pay
			show_message("Spłacono dług: %d zł. Zostało: %d zł." % [pay, debt])
			shop_menu())
	menu_button("Zamknij", close_menu)

func shop_list_menu(kind: String) -> void:
	open_menu("🛒 Sklep — " + ("auta" if kind == "auta" else "narzędzia i ulepszenia"))
	if kind == "auta":
		for cid in ["teslo", "pickup", "porsze"]:
			var spec: Dictionary = Logic.CARS[cid]
			var item := {"id": "auto_" + cid, "nazwa": str(spec["nazwa"]), "cena": int(spec["cena"])}
			menu_button("%s — %d zł (%s)" % [str(spec["nazwa"]), int(spec["cena"]), str(spec["opis"])], func() -> void:
				if buy_item(item):
					close_menu())
	else:
		var basics: Array = [
			{"id": "zestaw_startowy", "nazwa": "⭐ ZESTAW STARTOWY: stół + 10 narzędzi (samouczek)", "cena": 650},
			{"id": "stol_warsztatowy", "nazwa": "Stół warsztatowy", "cena": 250},
			{"id": "stol_pro", "nazwa": "Stół PRO (+10% nagród)", "cena": 900},
			{"id": "naprawa_silnika", "nazwa": "Naprawa silnika grata", "cena": 700},
			{"id": "blacharka", "nazwa": "Blacharka i lakier grata", "cena": 600},
			{"id": "mocniejszy_silnik", "nazwa": "Mocniejszy silnik", "cena": 1800},
			{"id": "nowe_opony", "nazwa": "Nowe opony", "cena": 1200},
		]
		for it in basics:
			var item: Dictionary = it
			menu_button("%s%s — %d zł" % ["✓ " if already_owned(item) else "", str(item["nazwa"]), int(item["cena"])], func() -> void:
				if buy_item(item):
					shop_list_menu("narzedzia"))
		for key in Logic.TOOLS.keys():
			if tools_owned.has(key):
				continue
			var tool: Dictionary = Logic.TOOLS[key]
			var item := {"id": "narzedzie_" + str(key), "nazwa": str(tool["nazwa"]), "cena": int(tool["cena"])}
			menu_button("🧰 %s — %d zł" % [str(tool["nazwa"]), int(tool["cena"])], func() -> void:
				if buy_item(item):
					shop_list_menu("narzedzia"))
	menu_button("⬅ Wróć", shop_menu)
	menu_button("Zamknij", close_menu)

func conversions_menu(filter: String) -> void:
	open_menu("🛠️ Katalog przeróbek (144 opcje)")
	menu_text("Wybierz przeróbkę DO SWOJEGO AUTA (%s), kup część i zamontuj ją w garażu narzędziami. Potem pracuj nią (J) albo sprzedaj auto drożej." % str(Logic.CARS[car_id]["nazwa"]))
	for cat in ["Wszystkie", "Praca", "Sport", "Styl", "Teren", "Służby", "Wypoczynek"]:
		var c: String = cat
		menu_button("Kategoria: " + c, func() -> void: conversions_menu("" if c == "Wszystkie" else c))
	var shown := 0
	for conv in Logic.conversions():
		if filter != "" and str(conv.get("kategoria", "")) != filter:
			continue
		if shown >= 60:
			menu_text("…i więcej — wybierz kategorię, żeby zobaczyć resztę.")
			break
		shown += 1
		var item: Dictionary = conv
		menu_button("%s — %d zł, poziom %d, zarobek %d zł" % [str(item["nazwa"]), int(item["cena"]), int(item["poziom"]), int(item["zarobek"])],
			func() -> void: buy_conversion(item))
	menu_button("⬅ Wróć", shop_menu)
	menu_button("Zamknij", close_menu)

func buy_conversion(conv: Dictionary) -> bool:
	var cid := str(conv.get("id", ""))
	if not cid.ends_with("_" + car_id):
		show_message("Ta przeróbka jest na inne auto. Twoje auto to %s — wybierz wariant z jego nazwą." % str(Logic.CARS[car_id]["nazwa"]))
		return false
	if parts_owned.has("przerobka:" + cid) or conversion_id == cid:
		show_message("Już masz tę przeróbkę: %s. Nie płacisz drugi raz." % str(conv["nazwa"]))
		return false
	if level < int(conv.get("poziom", 1)):
		show_message("Za niski poziom: przeróbka wymaga poziomu %d, masz poziom %d." % [int(conv["poziom"]), level])
		return false
	if money < int(conv["cena"]):
		show_message("Za mało kasy na przeróbkę %s (%d zł), masz %d zł." % [str(conv["nazwa"]), int(conv["cena"]), money])
		return false
	add_money(-int(conv["cena"]))
	parts_owned.append("przerobka:" + cid)
	show_message("Kupiono część: %s. Jedź do garażu, wysiądź (F) i zamontuj ją (E → montaż)." % str(conv["nazwa"]))
	close_menu()
	return true

func build_slots() -> Array:
	# 12 etapów: jedna karoseria (wybór), jeden silnik (wybór), potem reszta.
	return [
		["karoseria_hatchback", "karoseria_sedan", "karoseria_pickup", "karoseria_sportowa"],
		["silnik_benzyna_slaby", "silnik_benzyna_mocny", "silnik_elektryczny"],
		["skrzynia_automat"], ["kola_zestaw"], ["hamulce_zestaw"], ["zawieszenie_zestaw"],
		["wnetrze_zestaw"], ["swiatla_zestaw"], ["szyby_zestaw"], ["wydech_zestaw"],
		["akumulator"], ["chlodnica"],
	]

func item_where_text(it: Dictionary) -> String:
	var id := str(it.get("id", ""))
	if str(held_item.get("id", "")) == id and id != "":
		return "🙌 w rękach"
	for stored in garage_shelf_items:
		if str(stored.get("id", "")) == id:
			return "📦 na półce w garażu"
	for stored in trunk_items:
		if str(stored.get("id", "")) == id:
			return "🚗 w bagażniku"
	for stored in shop_paid_items:
		if str(stored.get("id", "")) == id:
			return "✓ zapłacone w %s" % ("wózku" if shop_container_kind == "wozek" else "koszyku")
	for stored in shop_container_items:
		if str(stored.get("id", "")) == id:
			return "🛒 w %s (zapłać [U])" % ("wózku" if shop_container_kind == "wozek" else "koszyku")
	if already_owned(it):
		return "✓ masz"
	return ""

func shopping_list_text() -> String:
	var by_id: Dictionary = {}
	for part in Logic.build_parts():
		by_id[str(part["id"])] = part
	var lines: Array = []
	lines.append("Kup na półkach sklepu: produkt [F], kasa [U]. Lista nie znika — ✕ / X zamyka.")
	if not has_table or tools_owned.size() < 10:
		var zestaw := {"id": "zestaw_startowy", "nazwa": "⭐ ZESTAW STARTOWY: stół + 10 narzędzi", "cena": 650, "dzial": "NARZĘDZIA"}
		var where := item_where_text(zestaw)
		lines.append("▶ NAJPIERW: %s — 650 zł • dział NARZĘDZIA%s" % [str(zestaw["nazwa"]), (" • " + where) if where != "" else ""])
	var slots := build_slots()
	var remaining_min := 0
	for stage in range(slots.size()):
		var done := build_stage > stage
		var is_next := not done and (build_stage == stage or (build_stage < 0 and stage == 0))
		var option_texts: Array = []
		var cheapest := -1
		var have_option := false
		for pid in slots[stage]:
			var part: Dictionary = by_id[str(pid)]
			var where := item_where_text(part)
			if where != "":
				have_option = true
			elif cheapest < 0 or int(part["cena"]) < cheapest:
				cheapest = int(part["cena"])
			option_texts.append("%s %d zł [%s]%s" % [shop_tag_name(part), int(part["cena"]), str(part["dzial"]), (" " + where) if where != "" else ""])
		if not done and not have_option and cheapest > 0:
			remaining_min += cheapest
		var mark := "✓" if done else ("▶" if is_next else "•")
		var joiner := " / " if option_texts.size() > 1 else ""
		lines.append("%s %d/12 %s" % [mark, stage + 1, joiner.join(option_texts)])
	var missing_tools: Array = []
	for tool_id in ["spawarka", "kable"]:
		if not tools_owned.has(tool_id):
			missing_tools.append("%s %d zł [NARZĘDZIA]" % [str(Logic.TOOLS[tool_id]["nazwa"]), int(Logic.TOOLS[tool_id]["cena"])])
	if not missing_tools.is_empty():
		lines.append("🧰 Narzędzia do budowy (dokup w sklepie): " + ", ".join(missing_tools))
	if build_stage >= slots.size():
		lines.append("🎉 Auto zbudowane! W garażu [C] zmień auto.")
	else:
		lines.append("💰 Najtaniej do dokupienia: ok. %d zł • masz: %d zł" % [remaining_min, money])
	return "\n".join(lines)

func open_shopping_list() -> void:
	shopping_list_open = true
	refresh_shopping_list()
	if shopping_list_panel:
		shopping_list_panel.visible = true
	update_hud()

func close_shopping_list() -> void:
	shopping_list_open = false
	if shopping_list_panel:
		shopping_list_panel.visible = false
	update_hud()

func refresh_shopping_list() -> void:
	if shopping_list_label:
		shopping_list_label.text = shopping_list_text()

func build_parts_menu() -> void:
	open_menu("🏗️ Budowa auta od zera — części")
	menu_text("Wybierz JEDNĄ karoserię i JEDEN silnik, do tego resztę części (razem 12 etapów). WSZYSTKIE te części stoją też na półkach sklepu w swoich działach — celuj [F], kasa [U]. Etap: %s" % ("nie zaczęto" if build_stage < 0 else "%d/12" % mini(build_stage + 1, 12)))
	menu_button("📌 Pokaż listę zakupów (zostaje na ekranie, ✕ zamyka)", func() -> void:
		close_menu()
		open_shopping_list())
	for part in Logic.build_parts():
		var item: Dictionary = part
		var owned := parts_owned.has(str(item["id"]))
		menu_button("%s%s — %d zł (dział %s)" % ["✓ " if owned else "", str(item["nazwa"]), int(item["cena"]), str(item["dzial"])],
			func() -> void:
				if parts_owned.has(str(item["id"])):
					show_message("Już masz tę część: %s." % str(item["nazwa"]))
				elif buy_item({"id": str(item["id"]), "nazwa": str(item["nazwa"]), "cena": int(item["cena"])}):
					build_parts_menu())
	menu_button("⬅ Wróć", shop_menu)
	menu_button("Zamknij", close_menu)

func till_menu() -> void:
	if carried_item.is_empty():
		show_message("Kasjer: „Dzień dobry! Weź koszyk/wózek [E], włóż produkty [F] i wyłóż je tutaj [U].”")
		return
	var it := carried_item
	open_menu("💳 Kasa")
	menu_text("Kasjer: „%s — %d zł. Karta czy gotówka?”" % [str(it["nazwa"]), int(it["cena"])])
	menu_button("💳 Płacę kartą", func() -> void: pay_at_till(it, "kartą"))
	menu_button("💵 Płacę gotówką", func() -> void: pay_at_till(it, "gotówką"))
	menu_button("↩ Odłóż część (nie kupuję)", func() -> void:
		carried_item = {}
		if carried_node:
			carried_node.queue_free()
			carried_node = null
		close_menu()
		show_message("Część odłożona przy kasie. Nic nie zapłaciłeś."))
	menu_button("Zamknij (nie płacę)", close_menu)

func pay_at_till(it: Dictionary, how: String) -> void:
	if carried_item.is_empty() or str(carried_item.get("id", "")) != str(it.get("id", "")):
		show_message("Kasjer: „Najpierw weź część z półki.”")
		close_menu()
		return
	if already_owned(it):
		show_message("Już to masz: %s. Odłóż część przy kasie, nie płacisz drugi raz." % str(it["nazwa"]))
		return
	if money < int(it["cena"]):
		show_message("Za mało kasy przy kasie (%d zł, masz %d zł). Odłóż część albo zarób więcej." % [int(it["cena"]), money])
		return
	add_money(-int(it["cena"]))
	carried_item = {}
	if carried_node:
		carried_node.queue_free()
		carried_node = null
	close_menu()
	start_sequence("pay", 1.3, {"how": how})
	show_message("Płatność %s zaakceptowana! %s jest twoje." % [how, str(it["nazwa"])])
	grant_item(it)

func garage_menu() -> void:
	if in_car:
		show_message("Garaż i montaż działają pieszo: wysiądź przyciskiem/klawiszem F, potem E akcja.")
		return
	if has_table and not table_placed:
		table_placed = true
		tutorial_step = 3
		refresh_garage_table()
		show_message("Stół warsztatowy postawiony w garażu! Wybierz zadanie z listy po prawej.")
		add_xp(50)
	open_menu("🔧 Garaż CarEdit")
	menu_text("Auto: %s • narzędzia: %d • przeróbka: %s" % [str(Logic.CARS[car_id]["nazwa"]), tools_owned.size(), conversion_name if conversion_name != "" else "brak"])
	menu_button("🛠️ Montuj kupioną przeróbkę / część", mount_menu)
	menu_button("🏗️ Buduj auto od zera (etap %s)" % ("—" if build_stage < 0 else "%d/12" % mini(build_stage + 1, 12)), build_step)
	menu_button("📌 Lista zakupów budowy (nie znika, ✕ zamyka)", func() -> void:
		close_menu()
		open_shopping_list())
	menu_button("🚗 Zmień auto (C)", func() -> void: change_car(); close_menu())
	menu_button("📋 Zadania: pług / neony / opony terenowe", tasks_menu)
	menu_button("Zamknij", close_menu)

func tasks_menu() -> void:
	open_menu("📋 Zadania warsztatowe")
	var tasks: Array = [
		{"id": "plug", "nazwa": "Pług śnieżny", "cena": 600, "nagroda": 1600},
		{"id": "neony", "nazwa": "Neony i światła LED", "cena": 300, "nagroda": 1050},
		{"id": "opony_terenowe", "nazwa": "Opony terenowe + lift", "cena": 800, "nagroda": 1900},
	]
	for t in tasks:
		var task: Dictionary = t
		menu_button("%s — część %d zł, nagroda %d zł" % [str(task["nazwa"]), int(task["cena"]), int(task["nagroda"])], func() -> void:
			if not table_placed:
				show_message("Najpierw kup ZESTAW STARTOWY w sklepie i postaw stół w garażu (E).")
				return
			if parts_owned.has("zadanie:" + str(task["id"])):
				show_message("Część już czeka na montaż w garażu (E → montaż).")
				return
			if bool(upgrades.get(str(task["id"]), false)):
				show_message("To już jest zamontowane w twoim aucie.")
				return
			if money < int(task["cena"]):
				show_message("Za mało kasy na część (%d zł)." % int(task["cena"]))
				return
			add_money(-int(task["cena"]))
			parts_owned.append("zadanie:" + str(task["id"]))
			close_menu()
			show_message("Kupiono część: %s. Zamontuj ją tutaj w garażu (E → montaż), potem praca J." % str(task["nazwa"])))
	menu_button("Zamknij", close_menu)

func mount_menu() -> void:
	var pending: Array = []
	for p in parts_owned:
		if str(p).begins_with("przerobka:") or str(p).begins_with("zadanie:"):
			pending.append(p)
	if pending.is_empty():
		show_message("Nie masz części do montażu. Kup przeróbkę w sklepie (katalog 100+) albo zadanie.")
		close_menu()
		return
	if not table_placed:
		show_message("Montaż zablokowany: najpierw kup i postaw stół warsztatowy.")
		close_menu()
		return
	open_menu("🛠️ Montaż narzędziami")
	menu_text("Klikaj właściwe narzędzie na kolejnych etapach. Złe narzędzie = podpowiedź.")
	for p in pending:
		var pid: String = p
		var label := pid
		if pid.begins_with("zadanie:"):
			label = {"plug": "Pług śnieżny", "neony": "Neony i światła LED", "opony_terenowe": "Opony terenowe + lift"}.get(pid.trim_prefix("zadanie:"), pid)
		else:
			for conv in Logic.conversions():
				if str(conv["id"]) == pid.trim_prefix("przerobka:"):
					label = str(conv["nazwa"])
		menu_button("Montuj: " + label, func() -> void: mount_stage(pid, 0))
	menu_button("Zamknij", close_menu)

func mount_stage(part_id: String, stage: int) -> void:
	if stage == 0 and not table_placed:
		show_message("Montaż zablokowany: najpierw kup i postaw stół warsztatowy w garażu.")
		close_menu()
		return
	if not parts_owned.has(part_id):
		show_message("Nie masz tej części. Kup ją w sklepie albo jako zadanie w garażu.")
		close_menu()
		return
	var stages: Array = [
		["lewarek", "Podnieś auto lewarkiem"],
		["klucz_kol", "Odkręć koła kluczem do kół"],
		["klucze", "Przykręć część kluczami nasadowymi"],
		["mlotek", "Dobij sworznie młotkiem"],
		["srubokret", "Dokręć śruby śrubokrętem"],
		["poziomica", "Sprawdź poziomicą"],
		["tester", "Test końcowy testerem"],
	]
	if stage >= stages.size():
		parts_owned.erase(part_id)
		if part_id.begins_with("zadanie:"):
			var kind := part_id.trim_prefix("zadanie:")
			upgrades[kind] = true
			conversion_id = ""
			conversion_name = {"plug": "Pług śnieżny", "neony": "Neony i światła LED", "opony_terenowe": "Opony terenowe + lift"}.get(kind, kind)
			task_reward_pending += int({"plug": 1600, "neony": 1050, "opony_terenowe": 1900}.get(kind, 800))
		else:
			conversion_id = part_id.trim_prefix("przerobka:")
			conversion_name = conversion_id
			for conv in Logic.conversions():
				if str(conv["id"]) == conversion_id:
					conversion_name = str(conv["nazwa"])
		apply_conversion_visual()
		close_menu()
		add_xp(120)
		show_message("Zamontowano: %s! Wsiądź (F) i naciśnij J praca, żeby odebrać nagrodę, albo sprzedaj auto sąsiadowi drożej." % conversion_name)
		play_sound("success")
		return
	var need: String = stages[stage][0]
	open_menu("🛠️ Montaż — etap %d/%d" % [stage + 1, stages.size()])
	menu_text(str(stages[stage][1]) + ". Wybierz narzędzie:")
	for key in Logic.TOOLS.keys():
		var k: String = key
		var tool: Dictionary = Logic.TOOLS[k]
		menu_button(("✓ " if tools_owned.has(k) else "✗ ") + str(tool["nazwa"]), func() -> void:
			if not tools_owned.has(k):
				show_message("Nie masz narzędzia: %s. Kup je w sklepie." % str(tool["nazwa"]))
				return
			if k != need:
				show_message("Złe narzędzie! Tu trzeba: %s." % str(Logic.TOOLS[need]["nazwa"]))
				return
			start_sequence("mount", 1.0, {})
			mount_stage(part_id, stage + 1))
	menu_button("Przerwij montaż", close_menu)

func build_step() -> void:
	close_menu()
	if not table_placed:
		open_shopping_list()
		show_message("Budowa zablokowana: najpierw kup ⭐ ZESTAW STARTOWY na półce NARZĘDZIA w sklepie i postaw stół w garażu. Lista zakupów zostaje na ekranie (✕ zamyka).")
		return
	var slots := build_slots()
	if build_stage < 0:
		build_stage = 0
	if build_stage >= slots.size():
		show_message("Auto od zera jest zbudowane! W garażu naciśnij przycisk C zmień auto.")
		return
	var by_id: Dictionary = {}
	for part in Logic.build_parts():
		by_id[str(part["id"])] = part
	var chosen: Dictionary = {}
	for pid in slots[build_stage]:
		if parts_owned.has(str(pid)):
			chosen = by_id[str(pid)]
			break
	if chosen.is_empty():
		var options: Array = []
		for pid in slots[build_stage]:
			var opt: Dictionary = by_id[str(pid)]
			options.append("%s (%d zł)" % [str(opt["nazwa"]), int(opt["cena"])])
		open_shopping_list()
		show_message("Etap %d/12: kup na półce w sklepie jedną część: %s. Lista zakupów zostaje na ekranie (✕ zamyka)." % [build_stage + 1, " albo ".join(options)])
		return
	var tool := str(chosen.get("narzedzie", "klucze"))
	if not tools_owned.has(tool) and Logic.TOOLS.has(tool):
		open_shopping_list()
		show_message("Do tego etapu trzeba narzędzia: %s — kup je na półce NARZĘDZIA w sklepie. Lista zakupów zostaje na ekranie (✕ zamyka)." % str(Logic.TOOLS[tool]["nazwa"]))
		return
	parts_owned.erase(str(chosen["id"]))
	remove_stored_item(str(chosen["id"])) # część znika z rąk/półki/bagażnika — jest w aucie
	refresh_shopping_list()
	build_stage += 1
	start_sequence("build", 1.4, {})
	refresh_build_car()
	if build_stage >= slots.size():
		if not owned_cars.has("zbudowane"):
			owned_cars.append("zbudowane")
		add_xp(400)
		show_message("🎉 Auto od zera odpala! W garażu naciśnij przycisk C zmień auto.")
	else:
		show_message("Zamontowano: %s. Etap %d/12 — naciskaj E w garażu dalej." % [str(chosen["nazwa"]), build_stage])

func refresh_build_car() -> void:
	if build_car_node:
		build_car_node.queue_free()
		build_car_node = null
	if build_stage < 0:
		return
	var built := Factory.build("zbudowane", Color(0.15, 0.55, 0.9), false, false)
	build_car_node = built["root"]
	build_car_node.position = POS_GARAGE + Vector3(3.4, 0.25 if build_stage < 6 else 0.0, 1.5)
	build_car_node.rotation.y = 0.4
	add_child(build_car_node)
	# Wczesne etapy: sama karoseria na kozłach (koła ukryte do etapu kół).
	if build_stage < 4:
		for w in built["wheels"]:
			(w as Node3D).visible = false

func bank_menu() -> void:
	open_menu("🏦 Bank — pożyczka jak w IRL")
	if not loan.is_empty():
		menu_text("Masz pożyczkę: do spłaty %d zł, rata %d zł co dzień gry, termin za %d dni gry." % [int(loan["left"]), int(loan["rata"]), int(loan["days_left"])])
		menu_button("Spłać ratę %d zł" % int(loan["rata"]), func() -> void: repay_loan(int(loan["rata"])))
		menu_button("Spłać całość %d zł" % int(loan["left"]), func() -> void: repay_loan(int(loan["left"])))
	else:
		menu_text("Zdolność kredytowa na poziomie %d: do %d zł. Oprocentowanie 10%% łącznie, termin 7 dni gry (dzień gry = 4 minuty), rata pobierana automatycznie co dzień gry o 7:00." % [level, Logic.loan_limit(level)])
		for amount in [1000, 3000, 5000]:
			var a: int = amount
			menu_button("Pożyczka %d zł (oddajesz %d zł)" % [a, Logic.loan_total(a)], func() -> void: loan_contract(a))
	menu_button("Zamknij", close_menu)

func loan_contract(amount: int) -> void:
	if not loan.is_empty():
		show_message("Bank: masz już pożyczkę do spłaty %d zł. Najpierw ją spłać." % int(loan.get("left", 0)))
		return
	if amount <= 0 or amount > Logic.loan_limit(level):
		show_message("Bank: za mała zdolność kredytowa. Na poziomie %d możesz pożyczyć do %d zł." % [level, Logic.loan_limit(level)])
		return
	var rata := int(ceil(float(Logic.loan_total(amount)) / 7.0))
	open_menu("📄 Umowa pożyczki")
	menu_text("Kwota: %d zł\nKoszt z oprocentowaniem 10%%: %d zł\nRata automatyczna co dzień gry o 7:00: %d zł (możesz też spłacać wcześniej w banku)\nTermin spłaty: 7 dni gry\nPo terminie: odsetki karne +2%% dziennie i bank zabiera ratę z konta." % [amount, Logic.loan_total(amount), rata])
	menu_button("✍️ Podpisz umowę", func() -> void: sign_loan(amount))
	menu_button("Nie, rezygnuję", bank_menu)

func sign_loan(amount: int) -> void:
	if not loan.is_empty() or amount <= 0 or amount > Logic.loan_limit(level):
		show_message("Bank: nie można podpisać tej umowy.")
		return
	loan = {"left": Logic.loan_total(amount), "rata": int(ceil(float(Logic.loan_total(amount)) / 7.0)), "days_left": 7}
	add_money(amount)
	close_menu()
	show_message("Pożyczka %d zł na koncie! Rata %d zł będzie pobierana co dzień gry o 7:00." % [amount, int(loan["rata"])])

func repay_loan(amount: int) -> void:
	if loan.is_empty():
		show_message("Nie masz żadnej pożyczki do spłaty.")
		close_menu()
		return
	var pay := mini(mini(amount, money), int(loan.get("left", 0)))
	if pay <= 0:
		show_message("Nie masz kasy na spłatę. Zarób u sąsiadów albo na kontraktach (J).")
		return
	money -= pay
	loan["left"] = int(loan["left"]) - pay
	if int(loan["left"]) <= 0:
		loan = {}
		show_message("Pożyczka spłacona w całości! Bank jest zadowolony.")
	else:
		show_message("Spłacono %d zł. Zostało %d zł." % [pay, int(loan["left"])])
	close_menu()
	update_hud()

func update_loan() -> void:
	# Wywoływane o 7:00 każdego dnia gry (cykl dnia i nocy).
	if loan.is_empty():
		return
	loan["days_left"] = int(loan.get("days_left", 0)) - 1
	if int(loan["days_left"]) < 0:
		var penalty := int(float(int(loan["left"])) * 0.02) + 10
		loan["left"] = int(loan["left"]) + penalty
		var seized := mini(money, int(loan["rata"]))
		money -= seized
		loan["left"] = maxi(0, int(loan["left"]) - seized)
		show_message("⏰ Po terminie pożyczki! Odsetki karne +%d zł, bank zabrał z konta %d zł. Zostało %d zł." % [penalty, seized, int(loan["left"])])
		if int(loan["left"]) <= 0:
			loan = {}
			show_message("Pożyczka w końcu spłacona. Bank jest zadowolony.")
	else:
		var rata_pay := mini(mini(money, int(loan["rata"])), int(loan["left"]))
		money -= rata_pay
		loan["left"] = int(loan["left"]) - rata_pay
		if int(loan["left"]) <= 0:
			loan = {}
			show_message("🏦 Ostatnia rata pożyczki pobrana (%d zł) — pożyczka spłacona!" % rata_pay)
		elif rata_pay < int(loan["rata"]):
			show_message("🏦 Nowy dzień gry: rata pożyczki pobrana tylko częściowo (%d z %d zł, brak kasy). Zostało %d zł, termin za %d dni." % [rata_pay, int(loan["rata"]), int(loan["left"]), int(loan["days_left"])])
		else:
			show_message("🏦 Nowy dzień gry: rata pożyczki %d zł pobrana. Zostało %d zł, termin za %d dni." % [rata_pay, int(loan["left"]), int(loan["days_left"])])
	update_hud()

func carwash_menu() -> void:
	if car_pos.distance_to(POS_WASH) > 22.0:
		show_message("Automat: najpierw podjedź autem do myjni.")
		return
	open_menu("🧽 Myjnia — automat płatniczy")
	menu_text("Auto: %s. Wybierz program, potem zapłać kartą albo gotówką." % ("BRUDNE" if car_dirty else "czyste"))
	menu_button("Program podstawowy — 40 zł", func() -> void: wash_pay(40, "kartą"))
	menu_button("Program PREMIUM z woskiem — 60 zł", func() -> void: wash_pay(60, "kartą"))
	menu_button("Program podstawowy gotówką — 40 zł", func() -> void: wash_pay(40, "gotówką"))
	menu_button("Zamknij", close_menu)

func wash_pay(price: int, how: String) -> void:
	if not car_dirty:
		show_message("Auto jest już czyste — myjnia nie pobierze kasy.")
		close_menu()
		return
	if car_pos.distance_to(POS_WASH) > 22.0 or car_pos.distance_to(player_pos) > 14.0:
		show_message("Automat: najpierw podjedź autem do myjni i podejdź pieszo do automatu.")
		close_menu()
		return
	if money < price:
		show_message("Za mało kasy na myjnię (%d zł)." % price)
		return
	add_money(-price)
	close_menu()
	start_sequence("wash", 4.0, {"how": how})
	show_message("Przyłóż kartę… płatność %s zaakceptowana! Szczotki i piana myją auto…" % how)

func start_fuel(electric_charger: bool) -> void:
	if not sequence.is_empty():
		return
	if in_car:
		show_message("Wysiądź z auta (F) przy dystrybutorze/ładowarce i naciśnij E akcja.")
		return
	var is_electric: bool = Logic.CARS[car_id]["elektryk"]
	if electric_charger and not is_electric:
		show_message("To ładowarka EV — twój grat tankuje benzynę przy dystrybutorze obok.")
		return
	if not electric_charger and is_electric:
		show_message("Elektryk nie tankuje benzyny — podepnij kabel ładowarki EV obok.")
		return
	if car_pos.distance_to(POS_STATION) > 24.0 or car_pos.distance_to(player_pos) > 10.0:
		show_message("Najpierw podjedź autem pod dystrybutor/ładowarkę, wysiądź (F) i naciśnij E.")
		return
	var capacity: float = float(Logic.CARS[car_id]["bak"])
	var missing := capacity - fuel
	if missing < 1.0:
		show_message("Bak/bateria pełne!")
		return
	var price_per := 1.8 if electric_charger else 6.5
	var amount := minf(missing, money / price_per)
	if amount < 1.0:
		show_message("Za mało kasy na paliwo/ładowanie.")
		return
	start_sequence("charge" if electric_charger else "fuel", 5.0, {"amount": amount, "price": int(round(amount * price_per)), "electric": electric_charger})
	show_message("Chwytasz %s, %s… licznik rośnie: %.1f %s za %d zł." % [
		"wtyczkę kabla" if electric_charger else "pistolet z wężem",
		"wpinasz do gniazda auta, dioda ładowania świeci" if electric_charger else "klapka wlewu się otwiera, pistolet wchodzi do wlewu",
		amount, "kWh" if electric_charger else "l", int(round(amount * price_per))])

func neighbor_knock(idx: int) -> void:
	if idx < 0 or idx >= houses.size():
		return
	if in_car:
		show_message("Wysiądź z auta (F), podejdź do drzwi i zapukaj (E).")
		return
	var house: Dictionary = houses[idx]
	var nb: Dictionary = house["neighbor"]
	var npc: Node3D = house["npc"]
	npc.visible = true
	house["out"] = true
	var door_side: float = house["door_side"]
	npc.position = house["pos"] + Vector3(0, 0, door_side * 4.3)
	npc.look_at(player_pos + Vector3(0, 1, 0), Vector3.UP)
	var bubble: Label3D = house["bubble"]
	bubble.text = "Puk, puk! … Cześć! Jestem %s. W czym mogę pomóc?" % str(nb["imie"])
	start_sequence("knock", 1.6, {"idx": idx})
	neighbor_menu(idx)

func neighbor_say(idx: int, text: String) -> void:
	var house: Dictionary = houses[idx]
	(house["bubble"] as Label3D).text = text
	show_message(str(house["neighbor"]["imie"]) + ": „" + text + "”")

func neighbor_menu(idx: int) -> void:
	var nb: Dictionary = houses[idx]["neighbor"]
	open_menu("🏠 Rozmowa: " + str(nb["imie"]))
	menu_text("Sąsiad wyszedł przed drzwi i macha. O co zapytasz?")
	menu_button("„Czy chcesz kupić ode mnie auto?”", func() -> void: neighbor_buy(idx))
	menu_button("„Czy masz dla mnie pracę?”", func() -> void: neighbor_work(idx))
	menu_button("„Czy dasz darowiznę?”", func() -> void: neighbor_donation(idx))
	menu_button("Do zobaczenia!", func() -> void:
		neighbor_say(idx, "Do zobaczenia!")
		houses[idx]["npc"].visible = false
		houses[idx]["out"] = false
		close_menu())

func neighbor_buy(idx: int) -> void:
	close_menu()
	var nb: Dictionary = houses[idx]["neighbor"]
	if sold_to.has(str(nb["imie"])):
		neighbor_say(idx, "Już kupiłem od ciebie auto, dziękuję!")
		return
	if car_pos.distance_to(houses[idx]["door_pos"]) > 18.0:
		neighbor_say(idx, "Przyprowadź auto pod mój dom, to je obejrzę i może kupię.")
		return
	neighbor_say(idx, "Pokaż auto… chodzę wokół i oglądam: kolor, czystość, wyposażenie, cena.")
	start_sequence("inspect", 3.0, {"idx": idx})

func finish_neighbor_buy(idx: int) -> void:
	var nb: Dictionary = houses[idx]["neighbor"]
	var equipment_value := 0
	for pid in parts_owned:
		if not str(pid).begins_with("przerobka:") and not str(pid).begins_with("zadanie:"):
			equipment_value += 150
	var price := Logic.sale_price(car_id, not car_dirty, car_color_name == str(nb["kolor"]),
		(1400 if upgrades.get("silnik", false) else 0) + (900 if upgrades.get("opony_terenowe", false) else 0) + (500 if upgrades.get("neony", false) else 0) + (500 if upgrades.get("plug", false) else 0) + (600 if conversion_id != "" else 0) + equipment_value)
	var car_info := {
		"kolor": car_color_name, "czyste": not car_dirty,
		"ma": {"opony_terenowe": upgrades.get("opony_terenowe", false), "neony": upgrades.get("neony", false),
			"silnik": upgrades.get("silnik", false), "plug": upgrades.get("plug", false)},
		"poziom": level, "dlug": debt, "cena": price,
	}
	var refusal := Logic.neighbor_refusal(nb, car_info)
	if refusal != "":
		neighbor_say(idx, refusal + " Zmień to i pokaż auto jeszcze raz.")
		return
	sold_to.append(str(nb["imie"]))
	add_money(price)
	add_xp(250)
	neighbor_say(idx, "Kupuję! Płacę %d zł. Auto jest świetne!" % price)
	owned_cars.erase(car_id)
	conversion_id = ""
	conversion_name = ""
	upgrades = {"silnik": false, "opony_terenowe": false, "neony": false, "plug": false, "opony": false}
	if owned_cars.is_empty():
		car_id = "golfik"
		owned_cars = ["golfik"]
		car_color_name = "szary"
		car_dirty = true
		car_rust = true
		engine_fixed = false
		body_fixed = false
		show_message("Sprzedałeś auto za %d zł! Kupiłeś taniego grata zastępczego, żeby nie zostać bez auta." % price)
	else:
		car_id = str(owned_cars[0])
		show_message("Sprzedałeś auto za %d zł! Jeździsz teraz: %s." % [price, str(Logic.CARS[car_id]["nazwa"])])
	fuel = minf(40.0, float(Logic.CARS[car_id]["bak"]))
	speed = 0.0
	gear = 0
	engine_on = false
	lights_on = false
	spawn_car()
	save_game()

func neighbor_work(idx: int) -> void:
	close_menu()
	var nb: Dictionary = houses[idx]["neighbor"]
	var state: Dictionary = neighbor_state.get(str(nb["imie"]), {})
	if float(state.get("rest_until", 0)) > play_time:
		neighbor_say(idx, "Dziś nie mam pracy, przyjdź później.")
		return
	if rng.randf() < 0.65:
		var jobs: Array = [
			{"nazwa": "Odśnież podjazd", "zaplata": 200, "tool": "lopata_snieg"},
			{"nazwa": "Przewieź zakupy ze sklepu", "zaplata": 180, "tool": ""},
			{"nazwa": "Umyj auto sąsiada", "zaplata": 120, "tool": "zestaw_mycie"},
			{"nazwa": "Wymień koło", "zaplata": 300, "tool": "lewarek"},
		]
		neighbor_job = jobs[rng.randi() % jobs.size()]
		neighbor_job["idx"] = idx
		state["rest_until"] = play_time + 45.0
		neighbor_state[str(nb["imie"])] = state
		neighbor_say(idx, "Tak! Praca dla ciebie: %s za %d zł. Naciśnij przycisk J praca przy moim domu." % [str(neighbor_job["nazwa"]), int(neighbor_job["zaplata"])])
	else:
		# Odmowa też jest pamiętana — nie da się klikać aż wypadnie praca.
		state["rest_until"] = play_time + 30.0
		neighbor_state[str(nb["imie"])] = state
		neighbor_say(idx, "Dziś nie mam pracy, przyjdź później.")
	update_hud()

func neighbor_donation(idx: int) -> void:
	close_menu()
	var nb: Dictionary = houses[idx]["neighbor"]
	var state: Dictionary = neighbor_state.get(str(nb["imie"]), {})
	if float(state.get("donation_refused_until", 0)) > play_time:
		neighbor_say(idx, "Przecież ci %s, że nie!" % ("mówiłem" if str(nb["plec"]) == "m" else "mówiłam"))
		return
	if float(state.get("donation_until", 0)) > play_time:
		neighbor_say(idx, "Już ci dziś pomogłem. Przyjdź innym razem.")
		return
	if rng.randf() < 0.05:
		var amount := rng.randi_range(20, 100)
		state["donation_until"] = play_time + 420.0
		neighbor_state[str(nb["imie"])] = state
		add_money(amount)
		neighbor_say(idx, "No dobrze, masz %d zł. Tylko nikomu nie mów!" % amount)
	else:
		state["donation_refused_until"] = play_time + 420.0 # 7 minut pamięci odmowy
		neighbor_state[str(nb["imie"])] = state
		neighbor_say(idx, "Nie dam, sam ledwo wiążę koniec z końcem.")

func do_work() -> void:
	if not sequence.is_empty():
		return
	if not neighbor_job.is_empty():
		var idx := int(neighbor_job.get("idx", -1))
		var near_house: bool = idx >= 0 and idx < houses.size() and (player_pos if not in_car else car_pos).distance_to(houses[idx]["door_pos"]) <= 7.0
		if near_house:
			if in_car:
				show_message("Praca u sąsiada jest pieszo: wysiądź (F) przy jego domu i naciśnij J praca.")
				return
			var tool := str(neighbor_job.get("tool", ""))
			if tool != "" and not tools_owned.has(tool):
				show_message("Do tej pracy trzeba: %s (kup w sklepie). Praca u sąsiada czeka." % str(Logic.TOOLS[tool]["nazwa"]))
				return
			start_sequence("job", 2.5, {})
			return
		if not in_car:
			show_message("Praca jest przy domu sąsiada — jedź tam według nawigacji, wysiądź (F) i naciśnij J praca.")
			return
		# W aucie daleko od sąsiada: J robi kontrakt/przeróbkę, praca sąsiada czeka.
	if conversion_name != "" or upgrades.get("plug", false) or not contract.is_empty():
		if not in_car:
			show_message("Praca autem: wsiądź do auta (F), potem naciśnij J praca.")
			return
		if absf(speed) > 0.6:
			show_message("Zatrzymaj auto HAMULCEM (S), potem J praca.")
			return
		# Kolejna praca autem dopiero po przejechaniu 120 m (nie farmi się J w miejscu).
		var last_odo := float(contract.get("last_work_odo", -1000.0))
		if task_reward_pending <= 0 and odometer - last_odo < 120.0:
			show_message("Przejedź jeszcze %.0f m autem do następnego klienta, potem J praca." % (120.0 - (odometer - last_odo)))
			return
		contract["last_work_odo"] = odometer
		if conversion_name != "" or upgrades.get("plug", false):
			start_sequence("conversion_work", 3.0, {})
		else:
			start_sequence("contract", 3.0, {})
		return
	show_message("Brak pracy. Zapytaj sąsiada o pracę (E przy drzwiach) albo zamontuj przeróbkę w garażu.")

func update_police(delta: float) -> void:
	delta = minf(delta, 0.05)
	police_cooldown = maxf(0.0, police_cooldown - delta)
	if chase:
		# Pościg po kradzieży: radiowóz jedzie za graczem.
		var target := car_pos if in_car else player_pos
		var dir := (target - police_pos)
		dir.y = 0
		var dist := dir.length()
		if dist > 0.1:
			police_pos += dir.normalized() * minf(dist, (6.4 + float(wanted) * 0.5) * delta)
			police_root.rotation.y = atan2(-dir.x, -dir.z)
		chase_timer -= delta
		if dist < 3.2:
			chase = false
			bailiff_seize()
		elif chase_timer <= 0:
			chase = false
			show_message("Zgubiłeś policję! Część zostaje, ale poziom poszukiwania rośnie.")
			carried_item = {}
			if carried_node:
				carried_node.queue_free()
				carried_node = null
	else:
		police_pos.x += police_dir * 9.0 * delta
		if police_pos.x > 95:
			police_dir = -1
		if police_pos.x < -95:
			police_dir = 1
		police_root.rotation.y = -PI / 2.0 if police_dir > 0 else PI / 2.0
	police_root.position = police_pos
	# Mandat za prędkość w zasięgu policji.
	var kmh := absf(speed) * 3.6
	if in_car and police_cooldown <= 0 and car_pos.distance_to(police_pos) < 32.0:
		var fine := Logic.fine_for_speed(kmh)
		if fine > 0:
			police_cooldown = 25.0
			add_money(-fine)
			show_message("🚓 Policja! Jechałeś %.0f km/h przy limicie 50. Mandat %d zł (jak w Polsce). Dług spłacisz w sklepie." % [kmh, fine])
	# Kradzież: wyszedłeś ze sklepu z niezapłaconą częścią.
	if (not carried_item.is_empty() or not shop_container_items.is_empty()) and not chase and (car_pos if in_car else player_pos).distance_to(POS_SHOP) > 24.0:
		chase = true
		chase_timer = 26.0
		wanted += 1
		show_message("🚨 ALARM! Wyszedłeś z niezapłaconymi produktami ze sklepu — policja cię ściga! Uciekaj albo złapie cię komornik!")

func bailiff_seize() -> void:
	var stolen_value := int(carried_item.get("cena", 0)) + container_total()
	if stolen_value <= 0:
		stolen_value = 300
	var total := stolen_value + 300
	carried_item = {}
	shop_container_items = []
	rebuild_container_contents()
	if carried_node:
		carried_node.queue_free()
		carried_node = null
	bailiff_root.visible = true
	bailiff_root.position = (car_pos if in_car else player_pos) + Vector3(2.2, 0, 0)
	var taken: Array = []
	var cash_taken := mini(money, total)
	money -= cash_taken
	total -= cash_taken
	if cash_taken > 0:
		taken.append("%d zł z konta" % cash_taken)
	while total > 0 and not parts_owned.is_empty():
		taken.append(str(parts_owned[0]))
		total -= 200
		parts_owned.remove_at(0)
	while total > 0 and not tools_owned.is_empty():
		var keys: Array = tools_owned.keys()
		keys.sort_custom(func(a: String, b: String) -> bool: return int(Logic.TOOLS[a]["cena"]) < int(Logic.TOOLS[b]["cena"]))
		var key: String = keys[0]
		taken.append(str(Logic.TOOLS[key]["nazwa"]))
		total -= int(Logic.TOOLS[key]["cena"])
		tools_owned.erase(key)
	if total > 0:
		debt += total
		taken.append("dług %d zł" % total)
	refresh_garage_table()
	show_message("⚖️ Policja cię złapała — bez więzienia, ale KOMORNIK zabrał cenne rzeczy: %s (wartość kradzieży + kara)." % ", ".join(taken))
	start_sequence("bailiff", 4.0, {})
	update_hud()


func clear_action_prop() -> void:
	if action_prop:
		action_prop.queue_free()
		action_prop = null
	action_prop_kind = ""

func make_action_prop(kind: String) -> void:
	clear_action_prop()
	action_prop_kind = kind
	action_prop = Node3D.new()
	add_child(action_prop)
	var skin := mat(Color(0.96, 0.76, 0.6), 0, 0.7)
	var dark := mat(Color(0.1, 0.1, 0.12), 0.3, 0.8)
	var metal := mat(Color(0.6, 0.63, 0.68), 0.85, 0.35)
	# Ręka trzymająca przedmiot — nic nie lewituje samo.
	Factory.sphere(action_prop, Vector3(0, -0.05, 0.08), 0.075, skin, "Reka")
	match kind:
		"enter":
			# Dwie ręce pierwszej osoby: chwytają drzwi / kierownicę.
			for sx in [-1.0, 1.0]:
				Factory.sphere(action_prop, Vector3(sx * 0.24, -0.08, -0.05), 0.07, skin, "RekaPierwszejOsoby")
				cyl(action_prop, Vector3(sx * 0.3, -0.22, 0.18), 0.045, 0.42, mat(Color(0.95, 0.75, 0.1), 0, 0.85), "PrzedramiePierwszejOsoby", Vector3(1.05, 0, sx * 0.35), 14)
		"fuel":
			box(action_prop, Vector3(0, 0.05, 0), Vector3(0.09, 0.3, 0.16), dark, "PistoletWTrece", Vector3(0.5, 0, 0))
			cyl(action_prop, Vector3(0, 0.16, -0.16), 0.025, 0.3, metal, "DyszaPistoletu", Vector3(PI / 2.0, 0, 0))
			cyl(action_prop, Vector3(0, -0.45, 0.18), 0.032, 0.85, dark, "WazWTrece", Vector3(0.35, 0, 0))
		"charge":
			box(action_prop, Vector3(0, 0.04, 0), Vector3(0.11, 0.24, 0.16), mat(Color(0.15, 0.7, 0.3), 0.3, 0.5), "WtyczkaWTrece", Vector3(0.5, 0, 0))
			cyl(action_prop, Vector3(0, -0.45, 0.18), 0.032, 0.85, dark, "KabelWTrece", Vector3(0.35, 0, 0))
		"pay":
			box(action_prop, Vector3(0, 0.06, 0), Vector3(0.24, 0.15, 0.012), mat(Color(0.15, 0.45, 0.9), 0.4, 0.35), "KartaPlatnicza", Vector3(-0.4, 0, 0))
		"wash":
			box(action_prop, Vector3(0, 0.05, 0), Vector3(0.26, 0.1, 0.18), mat(Color(1, 0.85, 0.2), 0, 0.95), "Gabka")
			for i in range(6):
				Factory.sphere(action_prop, Vector3(sin(float(i) * 1.7) * 0.35, 0.16 + float(i % 3) * 0.09, cos(float(i) * 1.7) * 0.3), 0.09, mat(Color(0.97, 0.99, 1, 0.85), 0, 0.9), "Piana")
		"knock":
			Factory.sphere(action_prop, Vector3(0, 0.08, -0.05), 0.085, skin, "PiescPukajaca")
		_:
			# Narzędzie: młotek/klucz do montażu, budowy, kopania i prac.
			cyl(action_prop, Vector3(0, 0.02, 0), 0.03, 0.42, mat(Color(0.6, 0.42, 0.22), 0, 0.85), "TrzonekNarzedzia", Vector3(0, 0, 0.45))
			box(action_prop, Vector3(0.13, 0.2, 0), Vector3(0.26, 0.11, 0.11), metal, "GlowkaNarzedzia", Vector3(0, 0, 0.45))

func animate_sequence_visual(kind: String, t: float, dur: float, data: Dictionary) -> void:
	var k := clampf(t / dur, 0, 1)
	var phase := sin(k * PI)
	if kind in ["fuel", "charge", "pay", "wash", "knock", "mount", "build", "dig", "job", "contract", "conversion_work"]:
		if action_prop_kind != kind:
			make_action_prop(kind)
		var base := car_pos if kind in ["fuel", "charge", "wash", "mount", "build", "conversion_work"] else player_pos
		var fwd := Vector3(-sin(player_yaw), 0, -cos(player_yaw))
		if kind in ["fuel", "charge"]:
			# Pistolet/wtyczka przy boku auta, wąż opada w stronę dystrybutora.
			var side := Vector3(cos(car_yaw), 0, -sin(car_yaw))
			action_prop.global_position = car_pos + side * 1.05 + Vector3(0, 0.95 + sin(t * 3.0) * 0.02, 0)
			action_prop.rotation.y = car_yaw - PI / 2.0
		elif kind == "wash":
			var ang := t * 1.4
			action_prop.global_position = car_pos + Vector3(sin(ang) * 1.6, 0.9 + sin(t * 5.0) * 0.12, cos(ang) * 2.2)
			action_prop.rotation.y = ang
		else:
			action_prop.global_position = base + fwd * 0.72 + Vector3(0, 1.18 + sin(t * 7.0) * 0.07, 0)
			action_prop.rotation = Vector3(sin(t * 7.0) * 0.55, player_yaw, 0)
	elif kind == "checkout_unload":
		var items: Array = data.get("items", [])
		var scanned_now := 0
		for i in range(checkout_nodes.size()):
			var node := checkout_nodes[i] as Node3D
			var local_t := clampf((t - 0.35 - float(i) * 1.15) / 1.05, 0.0, 1.0)
			node.visible = local_t > 0.0
			if local_t <= 0.0:
				continue
			var start_pos := till_pos + Vector3(-1.45, 1.42, 0.05)
			var scan_pos := till_pos + Vector3(0.62, 1.42, 0.0)
			var bag_pos := till_pos + Vector3(1.32, 1.38, 0.18)
			if local_t < 0.72:
				node.global_position = start_pos.lerp(scan_pos, local_t / 0.72)
			else:
				node.global_position = scan_pos.lerp(bag_pos, (local_t - 0.72) / 0.28) + Vector3(0, sin((local_t - 0.72) / 0.28 * PI) * 0.18, 0)
			node.rotation.y = sin(t * 2.0 + float(i)) * 0.12
			if local_t >= 0.72:
				scanned_now += 1
		if scanner_beam:
			scanner_beam.visible = scanned_now > checkout_scanned or (scanned_now < items.size() and t > 0.35)
		if scanned_now > checkout_scanned:
			checkout_scanned = scanned_now
			play_sound("click")
			if till_total_label:
				var running := 0
				for j in range(mini(scanned_now, items.size())):
					running += int(items[j].get("cena", 0))
				till_total_label.text = "%d zł" % running
			show_message("Kasjer skanuje: %s — razem %d zł" % [str(items[scanned_now - 1].get("nazwa", "")), int(data.get("total", 0))])
		if cashier_node:
			var arm := cashier_node.get_node_or_null("RekaR") as Node3D
			if arm:
				arm.rotation.x = -1.15 + sin(t * 5.5) * 0.38
			var arm_l := cashier_node.get_node_or_null("RekaL") as Node3D
			if arm_l:
				arm_l.rotation.x = -0.75 + cos(t * 5.5) * 0.25
	elif kind == "enter":
		var seat: Vector3 = car.get("seat_pos", Vector3(-0.39, 1.25, 0.4))
		var door_world := car_pos + Vector3(-1.85, 0, seat.z + 0.28).rotated(Vector3.UP, car_yaw)
		var seat_world := car_pos + Vector3(seat.x, 0, seat.z + 0.28).rotated(Vector3.UP, car_yaw)
		var from := seat_world if data.get("exit", false) else door_world
		var to := door_world if data.get("exit", false) else seat_world
		player.position = from.lerp(to, k) + Vector3(0, sin(k * PI) * 0.1, 0)
		player.rotation.y = car_yaw + PI
		if bool(data.get("fpp", fpp)):
			# Ty wchodzisz z pierwszej osoby: własna postać NIEWIDOCZNA,
			# widać tylko Twoje ręce przed kamerą (drzwi -> kierownica).
			player.visible = false
			if action_prop_kind != "enter":
				make_action_prop("enter")
			var tr := enter_camera_transform(k, data)
			var cam_yaw := float(tr["yaw"])
			var fwd := Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))
			action_prop.global_position = (tr["pos"] as Vector3) + fwd * 0.85 + Vector3(0, -0.34 + sin(k * PI) * 0.08, 0)
			action_prop.scale = Vector3.ONE * 0.45
			action_prop.rotation = Vector3(-0.25, cam_yaw, sin(k * PI) * 0.12)
		else:
			player.visible = true
			clear_action_prop()
	elif kind == "knock" and data.has("idx"):
		var house: Dictionary = houses[int(data["idx"])]
		var npc: Node3D = house["npc"]
		var ds: float = house["door_side"]
		npc.position = (house["pos"] as Vector3) + Vector3(0, 0, ds * lerpf(4.3, 5.4, k))
		var door := house.get("door") as Node3D
		if door:
			door.rotation.y = -phase * 0.9 * ds
		var arm := npc.get_node_or_null("RekaR") as Node3D
		if arm:
			arm.rotation.z = -2.4 + sin(t * 9.0) * 0.45 # machanie
	elif kind == "inspect" and data.has("idx"):
		var house2: Dictionary = houses[int(data["idx"])]
		var npc2: Node3D = house2["npc"]
		var ang2 := k * TAU
		npc2.position = car_pos + Vector3(sin(ang2) * 3.0, 0, cos(ang2) * 3.4)
		npc2.look_at(car_pos + Vector3(0, 0.8, 0), Vector3.UP)
	elif kind in ["gauge_test", "crank"]:
		var needles: Array = car.get("needles", [])
		for nd in needles:
			(nd as Node3D).rotation.z = deg_to_rad(225.0 - phase * 270.0)
		if kind == "crank" and car_root:
			car_root.position = car_pos + Vector3(sin(t * 40.0) * 0.012, 0, 0)
	elif kind == "phone" and phone_node:
		phone_node.scale = Vector3.ONE * (0.6 + 0.4 * phase)

func update_auto_doors(delta: float) -> void:
	for d in auto_doors:
		var node := d["node"] as Node3D
		var near := player_pos.distance_to(d["center"]) < 3.4 or car_pos.distance_to(d["center"]) < 4.5
		var target: float = d["open_x"] if near else d["closed_x"]
		node.position.x = move_toward(node.position.x, target, delta * 2.2)

func update_sequence(delta: float) -> void:
	if sequence.is_empty():
		progress_bar.visible = false
		return
	sequence["t"] = float(sequence["t"]) + delta
	var t: float = sequence["t"]
	var dur: float = sequence["dur"]
	progress_bar.visible = true
	progress_bar.value = clampf(t / dur * 100.0, 0, 100)
	var kind := str(sequence["kind"])
	var data: Dictionary = sequence.get("data", {})
	if kind == "enter" and car.has("door_l"):
		var phase := sin(clampf(t / dur, 0, 1) * PI)
		(car["door_l"] as Node3D).rotation.y = -phase * 1.05
	animate_sequence_visual(kind, t, dur, data)
	if t < dur:
		return
	clear_action_prop()
	sequence = {}
	progress_bar.visible = false
	match kind:
		"checkout_unload":
			for node in checkout_nodes:
				if is_instance_valid(node):
					(node as Node3D).queue_free()
			checkout_nodes = []
			if scanner_beam:
				scanner_beam.visible = false
			if shop_container_contents:
				shop_container_contents.visible = true
			rebuild_container_contents()
			checkout_payment_menu(data.get("items", []), int(data.get("total", 0)))
		"enter":
			if data.get("exit", false):
				in_car = false
				speed = 0.0
				var seat_end: Vector3 = car.get("seat_pos", Vector3(-0.39, 1.25, 0.4))
				player_pos = car_pos + Vector3(-2.4, 0, seat_end.z + 0.28).rotated(Vector3.UP, car_yaw)
				for offset in [Vector3(2.4, 0, 0), Vector3(0, 0, -3.2), Vector3(0, 0, 3.2)]:
					if collides(player_pos, 0.42):
						player_pos = car_pos + offset.rotated(Vector3.UP, car_yaw)
				player_yaw = car_yaw
				pitch = -0.08
				player.visible = not fpp
				show_message("Wysiadłeś. Teraz masz strzałki chodzenia, E akcja i F wsiądź. Kontrolki auta zniknęły.")
			else:
				in_car = true
				player.visible = false
				player_yaw = 0
				pitch = -0.08
				show_message("Siedzisz za kierownicą. I silnik, przycisk D, potem przytrzymaj GAZ.")
			touch_held.clear()
			refresh_touch_controls()
		"wash":
			car_dirty = false
			spawn_car()
			for sl in car.get("headlights", []):
				(sl as SpotLight3D).light_energy = 6.5 if lights_on else 0.0
			show_message("Auto umyte i błyszczy! Sąsiad chętniej je kupi.")
		"fuel", "charge":
			var amount: float = data.get("amount", 0)
			add_money(-int(data.get("price", 0)))
			fuel += amount
			show_message(("Klik pistoletu — zatankowano %.1f l. Klapka zamknięta, zapłacono kartą." if kind == "fuel" else "Ładowanie skończone: +%.1f kWh. Kabel odłożony, zapłacono kartą.") % amount)
		"inspect":
			finish_neighbor_buy(int(data.get("idx", 0)))
		"job":
			var pay := int(neighbor_job.get("zaplata", 0))
			if table_pro:
				pay = int(pay * 1.1)
			add_money(pay)
			add_xp(60)
			show_message("Praca wykonana: %s. Zarobiłeś %d zł!" % [str(neighbor_job.get("nazwa", "")), pay])
			neighbor_job = {}
		"conversion_work":
			var pay2 := 350 + level * 60
			if task_reward_pending > 0:
				pay2 += task_reward_pending
				task_reward_pending = 0
			if table_pro:
				pay2 = int(pay2 * 1.1)
			add_money(pay2)
			add_xp(80)
			show_message("Praca przeróbką (%s) wykonana: +%d zł!" % [conversion_name, pay2])
		"contract":
			var pay3 := int(contract.get("nagroda", 200))
			if table_pro:
				pay3 = int(pay3 * 1.1)
			add_money(pay3)
			add_xp(90)
			show_message("Kontrakt wykonany: %s. +%d zł! Nowy kontrakt już czeka." % [str(contract.get("nazwa", "")), pay3])
			var last_odo := float(contract.get("last_work_odo", odometer))
			contract = Logic.make_contract(rng, level)
			contract["last_work_odo"] = last_odo
		"bailiff":
			bailiff_root.visible = false
	update_hud()

func is_night() -> bool:
	return time_of_day < 6.5 or time_of_day > 19.5

func update_day_night(delta: float) -> void:
	delta = minf(delta, 0.1)
	var prev := time_of_day
	var advance := delta * 24.0 / 240.0
	time_of_day = fmod(time_of_day + advance, 24.0)
	if (prev < 7.0 and prev + advance >= 7.0) or prev + advance >= 31.0:
		update_loan()
	var sun_angle := (time_of_day - 6.0) / 12.0 * PI # wschód 6:00, zachód 18:00
	var elevation := sin(sun_angle)
	var daylight := clampf(elevation * 1.6, 0.0, 1.0)
	if sun_light:
		sun_light.rotation_degrees = Vector3(-rad_to_deg(sun_angle) + 8.0, -35.0, 0)
		sun_light.light_energy = 0.06 + daylight * 1.1
		sun_light.light_color = Color(1, 0.96, 0.88).lerp(Color(1, 0.55, 0.3), clampf(1.0 - absf(elevation) * 2.2, 0, 1) * daylight)
		sun_light.shadow_enabled = daylight > 0.08
	if sky_material:
		sky_material.sky_top_color = Color(0.03, 0.05, 0.14).lerp(Color(0.25, 0.5, 0.9), daylight)
		sky_material.sky_horizon_color = Color(0.08, 0.1, 0.2).lerp(Color(0.75, 0.85, 0.95), daylight)
		sky_material.ground_bottom_color = Color(0.02, 0.03, 0.05).lerp(Color(0.3, 0.35, 0.3), daylight)
		sky_material.ground_horizon_color = sky_material.sky_horizon_color
	if game_env:
		game_env.ambient_light_energy = 0.1 + daylight * 0.3
		game_env.fog_light_color = Color(0.05, 0.07, 0.14).lerp(Color(0.78, 0.86, 0.94), daylight)
	if lamp_material:
		lamp_material.emission_energy_multiplier = 0.2 + (1.0 - daylight) * 3.2
	if window_material:
		window_material.emission = Color(1, 0.8, 0.45)
		window_material.emission_energy_multiplier = 0.15 + (1.0 - daylight) * 1.8

func draw_minimap() -> void:
	if minimap == null:
		return
	var size := minimap.size
	minimap.draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.08, 0.12, 0.82))
	minimap.draw_rect(Rect2(0, size.y / 2.0 - 3, size.x, 6), Color(0.35, 0.37, 0.42))
	var center := car_pos if in_car else player_pos
	var points: Array = [
		[POS_GARAGE, Color(1, 0.85, 0.2)], [POS_SHOP, Color(0.3, 1, 0.4)],
		[POS_BANK, Color(0.4, 0.9, 0.5)], [POS_WASH, Color(0.5, 0.85, 1)],
		[POS_STATION, Color(1, 0.5, 0.3)], [police_pos, Color(0.3, 0.5, 1)],
	]
	for h in houses:
		points.append([h["pos"], Color(0.8, 0.5, 1)])
	for p in points:
		var rel: Vector3 = p[0] - center
		var xy := Vector2(size.x / 2.0 + rel.x * 0.55, size.y / 2.0 + rel.z * 0.55)
		if xy.x > 3 and xy.x < size.x - 3 and xy.y > 3 and xy.y < size.y - 3:
			minimap.draw_circle(xy, 3.5, p[1])
	var tgt: Vector3 = nav_target()["pos"] - center
	var txy := Vector2(size.x / 2.0 + tgt.x * 0.55, size.y / 2.0 + tgt.z * 0.55)
	minimap.draw_line(size / 2.0, Vector2(clampf(txy.x, 4, size.x - 4), clampf(txy.y, 4, size.y - 4)), Color(0.3, 1, 0.45), 3.0)
	minimap.draw_circle(Vector2(clampf(txy.x, 4, size.x - 4), clampf(txy.y, 4, size.y - 4)), 5.0, Color(0.3, 1, 0.45))
	minimap.draw_circle(size / 2.0, 5.0, Color(1, 0.25, 0.2))
	minimap.draw_string(ThemeDB.fallback_font, Vector2(6, 16), "MAPA", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)

func nav_target() -> Dictionary:
	if not has_table or (table_placed and conversion_name == "" and not has_pending_mount() and task_reward_pending <= 0):
		return {"pos": POS_SHOP + Vector3(0, 0, 15), "nazwa": "Sklep auto-części"}
	if not table_placed or has_pending_mount():
		return {"pos": POS_GARAGE, "nazwa": "Garaż"}
	if not neighbor_job.is_empty():
		var idx := int(neighbor_job.get("idx", 0))
		if idx >= 0 and idx < houses.size():
			return {"pos": houses[idx]["door_pos"], "nazwa": "Praca u sąsiada"}
	return {"pos": POS_GARAGE, "nazwa": "Garaż / kontrakt"}

func nav_text() -> String:
	var target := nav_target()
	var from := car_pos if in_car else player_pos
	var dist := from.distance_to(target["pos"])
	var to: Vector3 = target["pos"] - from
	var heading := car_yaw if in_car else player_yaw
	var ang := wrapf(atan2(-to.x, -to.z) - heading, -PI, PI)
	var arrow := "⬆ prosto"
	if ang > 2.6 or ang < -2.6:
		arrow = "⬇ zawróć"
	elif ang > 0.45:
		arrow = "⬅ w lewo"
	elif ang < -0.45:
		arrow = "➡ w prawo"
	return "%s  •  %s  •  %.0f m" % [arrow, str(target["nazwa"]), dist]

func toggle_phone() -> void:
	if car.get("has_screen", false) and in_car:
		show_message("Nawigacja na ekranie auta: " + nav_text())
		return
	if not has_phone:
		show_message("Grat nie ma ekranu nawigacji. Kup telefon z nawigacją w sklepie (dział ELEKTRYKA, 499 zł) albo szukaj znaków i celu w HUD.")
		return
	phone_out = not phone_out
	start_sequence("phone", 1.4, {})
	show_message("Wyjmujesz telefon, dotykasz ekranu i kładziesz go na uchwycie. Nawigacja: " + nav_text() if phone_out else "Chowasz telefon do kieszeni.")

func update_phone() -> void:
	if phone_node == null:
		phone_node = Node3D.new()
		add_child(phone_node)
		box(phone_node, Vector3.ZERO, Vector3(0.09, 0.19, 0.015), mat(Color(0.05, 0.05, 0.07), 0.5, 0.4), "Telefon")
		box(phone_node, Vector3(0, 0, 0.01), Vector3(0.078, 0.17, 0.004), mat(Color(0.1, 0.45, 0.75), 0, 0.3, 1.2), "EkranTelefonu")
		phone_label = sign_label(phone_node, Vector3(0, 0.02, 0.016), "NAVI", 30, Color.WHITE)
	phone_node.visible = has_phone and phone_out
	if not phone_node.visible:
		return
	if phone_label:
		phone_label.pixel_size = 0.0009
		phone_label.text = nav_text().split("•")[0].strip_edges().split(" ")[0] + "\n" + nav_text().split("•")[-1].strip_edges()
	if in_car and car.has("phone_mount"):
		var mount := car["phone_mount"] as Node3D
		phone_node.global_transform = mount.global_transform
	else:
		var forward := Vector3(-sin(player_yaw), 0, -cos(player_yaw))
		phone_node.global_position = player_pos + forward * 0.45 + Vector3(0.18, 1.25, 0)
		phone_node.rotation = Vector3(-0.5, player_yaw, 0)

func save_game() -> void:
	var data := {
		"money": money, "debt": debt, "level": level, "xp": xp,
		"tools": tools_owned.keys(), "has_table": has_table, "table_placed": table_placed,
		"table_pro": table_pro, "tutorial_step": tutorial_step, "car_id": car_id,
		"owned_cars": owned_cars, "car_color_name": car_color_name, "car_dirty": car_dirty,
		"engine_fixed": engine_fixed, "body_fixed": body_fixed, "upgrades": upgrades,
		"conversion_id": conversion_id, "conversion_name": conversion_name,
		"fuel": fuel, "loan": loan, "build_stage": build_stage, "parts_owned": parts_owned,
		"sold_to": sold_to, "wanted": wanted, "has_phone": has_phone, "task_reward_pending": task_reward_pending,
		"contract": contract, "neighbor_job": neighbor_job, "neighbor_state": neighbor_state,
		"play_time": play_time, "time_of_day": time_of_day, "odometer": odometer,
		"car_pos": [car_pos.x, car_pos.y, car_pos.z], "car_yaw": car_yaw,
		"player_pos": [player_pos.x, player_pos.y, player_pos.z], "player_yaw": player_yaw,
		"in_car": in_car, "gear": gear, "lights_on": lights_on, "fpp": fpp,
		"engine_start_attempts": engine_start_attempts,
		"carried_item": carried_item,
		"shop_container_kind": shop_container_kind, "shop_container_items": shop_container_items,
		"shop_paid_items": shop_paid_items, "cart_return_timer": cart_return_timer,
		"garage_shelf_items": garage_shelf_items, "trunk_items": trunk_items,
		"held_item": held_item, "shopping_list_open": shopping_list_open,
	}
	# Zapis przez plik tymczasowy — przerwany zapis nie psuje poprzedniego.
	var tmp := FileAccess.open("user://caredit_save.tmp", FileAccess.WRITE)
	if tmp:
		tmp.store_string(JSON.stringify(data))
		tmp.close()
		DirAccess.rename_absolute("user://caredit_save.tmp", "user://caredit_save.json")

func load_game() -> void:
	if not FileAccess.file_exists("user://caredit_save.json"):
		return
	var f := FileAccess.open("user://caredit_save.json", FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var d: Dictionary = parsed
	money = maxi(0, int(d.get("money", money)))
	debt = maxi(0, int(d.get("debt", 0)))
	level = clampi(int(d.get("level", 1)), 1, 99)
	xp = maxi(0, int(d.get("xp", 0)))
	tools_owned.clear()
	for t in d.get("tools", []):
		if Logic.TOOLS.has(str(t)):
			tools_owned[str(t)] = true
	has_table = bool(d.get("has_table", false))
	table_placed = bool(d.get("table_placed", false)) and has_table
	table_pro = bool(d.get("table_pro", false))
	tutorial_step = clampi(int(d.get("tutorial_step", 0)), 0, 9)
	car_id = str(d.get("car_id", "golfik"))
	if not Logic.CARS.has(car_id):
		car_id = "golfik"
	owned_cars = []
	for c in d.get("owned_cars", ["golfik"]):
		if Logic.CARS.has(str(c)) and not owned_cars.has(str(c)):
			owned_cars.append(str(c))
	if owned_cars.is_empty():
		owned_cars = ["golfik"]
	if not owned_cars.has(car_id):
		owned_cars.append(car_id)
	car_color_name = str(d.get("car_color_name", "szary"))
	if not COLORS.has(car_color_name):
		car_color_name = "szary"
	car_dirty = bool(d.get("car_dirty", true))
	engine_fixed = bool(d.get("engine_fixed", false))
	body_fixed = bool(d.get("body_fixed", false))
	var saved_upgrades: Dictionary = d.get("upgrades", {})
	for key in upgrades.keys():
		upgrades[key] = bool(saved_upgrades.get(key, false))
	conversion_id = str(d.get("conversion_id", ""))
	conversion_name = str(d.get("conversion_name", ""))
	fuel = clampf(float(d.get("fuel", 18.0)), 0.0, float(Logic.CARS[car_id]["bak"]))
	loan = d.get("loan", {}) if typeof(d.get("loan", {})) == TYPE_DICTIONARY else {}
	if not loan.is_empty() and int(loan.get("left", 0)) <= 0:
		loan = {}
	build_stage = clampi(int(d.get("build_stage", -1)), -1, 12)
	if build_stage >= 12 and not owned_cars.has("zbudowane"):
		owned_cars.append("zbudowane")
	parts_owned = d.get("parts_owned", []) if typeof(d.get("parts_owned", [])) == TYPE_ARRAY else []
	sold_to = d.get("sold_to", []) if typeof(d.get("sold_to", [])) == TYPE_ARRAY else []
	wanted = clampi(int(d.get("wanted", 0)), 0, 5)
	has_phone = bool(d.get("has_phone", false))
	task_reward_pending = maxi(0, int(d.get("task_reward_pending", 0)))
	contract = d.get("contract", {}) if typeof(d.get("contract", {})) == TYPE_DICTIONARY else {}
	neighbor_job = d.get("neighbor_job", {}) if typeof(d.get("neighbor_job", {})) == TYPE_DICTIONARY else {}
	neighbor_state = d.get("neighbor_state", {}) if typeof(d.get("neighbor_state", {})) == TYPE_DICTIONARY else {}
	play_time = maxf(0.0, float(d.get("play_time", 0.0)))
	time_of_day = fmod(maxf(0.0, float(d.get("time_of_day", 10.0))), 24.0)
	odometer = maxf(0.0, float(d.get("odometer", 0.0)))
	var cp: Array = d.get("car_pos", [])
	if cp.size() == 3:
		car_pos = Vector3(clampf(float(cp[0]), -128, 128), 0, clampf(float(cp[2]), -92, 92))
	car_yaw = float(d.get("car_yaw", 0.0))
	var pp: Array = d.get("player_pos", [])
	if pp.size() == 3:
		player_pos = Vector3(clampf(float(pp[0]), -128, 128), 0, clampf(float(pp[2]), -92, 92))
	player_yaw = float(d.get("player_yaw", 0.0))
	in_car = bool(d.get("in_car", true))
	gear = clampi(int(d.get("gear", 0)), 0, 3)
	lights_on = bool(d.get("lights_on", false))
	fpp = bool(d.get("fpp", true))
	engine_start_attempts = maxi(0, int(d.get("engine_start_attempts", 0)))
	engine_on = false
	speed = 0.0
	car_rust = not body_fixed
	carried_item = d.get("carried_item", {}) if typeof(d.get("carried_item", {})) == TYPE_DICTIONARY else {}
	if not carried_item.is_empty():
		call_deferred("restore_carried")
	shop_container_kind = str(d.get("shop_container_kind", ""))
	if shop_container_kind not in ["koszyk", "wozek"]:
		shop_container_kind = ""
	shop_container_items = d.get("shop_container_items", []) if typeof(d.get("shop_container_items", [])) == TYPE_ARRAY else []
	shop_paid_items = d.get("shop_paid_items", []) if typeof(d.get("shop_paid_items", [])) == TYPE_ARRAY else []
	cart_return_timer = clampf(float(d.get("cart_return_timer", 300.0)), 1.0, 300.0)
	if shop_container_kind != "":
		call_deferred("restore_container")
	garage_shelf_items = []
	for stored in d.get("garage_shelf_items", []) if typeof(d.get("garage_shelf_items", [])) == TYPE_ARRAY else []:
		if typeof(stored) == TYPE_DICTIONARY and str(stored.get("id", "")) != "":
			garage_shelf_items.append(stored)
	trunk_items = []
	for stored in d.get("trunk_items", []) if typeof(d.get("trunk_items", [])) == TYPE_ARRAY else []:
		if typeof(stored) == TYPE_DICTIONARY and str(stored.get("id", "")) != "":
			trunk_items.append(stored)
	held_item = d.get("held_item", {}) if typeof(d.get("held_item", {})) == TYPE_DICTIONARY else {}
	if not held_item.is_empty():
		call_deferred("refresh_held_visual")
	shopping_list_open = bool(d.get("shopping_list_open", false))
	if shopping_list_open:
		call_deferred("open_shopping_list")

func restore_carried() -> void:
	if carried_item.is_empty() or player == null:
		return
	if carried_node:
		carried_node.queue_free()
	carried_node = Node3D.new()
	add_child(carried_node)
	carried_node.scale = Vector3.ONE * 0.85
	shop_item_visual(carried_node, carried_item, str(carried_item.get("dzial", "")), Color(0.8, 0.5, 0.25))
	carried_node.global_position = player_pos + Vector3(0, 1.02, 0)

func restore_container() -> void:
	if shop_container_kind == "" or player == null:
		return
	var kind := shop_container_kind
	var items := shop_container_items.duplicate()
	var paid := shop_paid_items.duplicate()
	shop_container_kind = ""
	take_container(kind)
	shop_container_items = items
	shop_paid_items = paid
	shop_container_pickup_t = 1.0
	rebuild_container_contents()

func run_self_test() -> void:
	# Asercje ścieżki gracza: każda porażka ma nazwę, żeby regresja była widoczna.
	var fails: Array = []
	var chk := func(cond: bool, label: String) -> void:
		if not cond:
			fails.append(label)
	rng.seed = 12345
	var save_backup := ""
	var had_save := FileAccess.file_exists("user://caredit_save.json")
	if had_save:
		var bf := FileAccess.open("user://caredit_save.json", FileAccess.READ)
		if bf:
			save_backup = bf.get_as_text()
	# --- Dane i aktualizacje tylko stabilne ---
	chk.call(Logic.conversions().size() >= 100, "przerobki>=100")
	chk.call(Logic.build_parts().size() == 17, "czesci-budowy=17")
	chk.call(Logic.NEIGHBORS.size() == 12, "sasiedzi=12")
	chk.call(Logic.fine_for_speed(80.0) == 400, "mandat-80")
	chk.call(Logic.loan_total(1000) == 1100, "pozyczka-koszt")
	chk.call(shop_shelf_items.size() >= 32, "polki>=32")
	var tag_ok := true
	var distinct_ok := true
	for entry in shop_shelf_items:
		var enode: Node3D = entry["node"]
		var price_lbl := enode.get_node_or_null("CenaProduktu") as Label3D
		var name_lbl := enode.get_node_or_null("NazwaProduktu") as Label3D
		if price_lbl == null or name_lbl == null or not price_lbl.text.ends_with("zł") or name_lbl.text == "":
			tag_ok = false
		if enode.get_node_or_null("CzescNaPolce") != null:
			distinct_ok = false
	chk.call(tag_ok, "cenowki-nazwa-cena")
	chk.call(distinct_ok, "produkty-rozpoznawalne-nie-pudelka")
	var shelf_ids: Array = []
	var dept_counts: Dictionary = {}
	for entry in shop_shelf_items:
		var shelf_it: Dictionary = entry["item"]
		shelf_ids.append(str(shelf_it.get("id", "")))
		dept_counts[str(shelf_it.get("dzial", ""))] = int(dept_counts.get(str(shelf_it.get("dzial", "")), 0)) + 1
	chk.call(shelf_ids.has("zestaw_startowy"), "zestaw-startowy-na-polce")
	var all_build_on_shelf := true
	for part in Logic.build_parts():
		if not shelf_ids.has(str(part["id"])):
			all_build_on_shelf = false
	chk.call(all_build_on_shelf, "wszystkie-czesci-budowy-na-polkach")
	var dept_fits := true
	for dept in dept_counts.keys():
		if int(dept_counts[dept]) > 18:
			dept_fits = false
	chk.call(dept_fits, "dzialy-mieszcza-sie-na-regalach")
	chk.call(inside_shop(POS_SHOP + Vector3(17.0, 0, 11.0)) and not inside_shop(POS_SHOP + Vector3(19.0, 0, 0)), "sklep-wiekszy")
	session_time = 10.0
	update_hud()
	chk.call(hud_controls.visible and tutorial_panel.visible, "pasek-i-panel-pierwsze-3min")
	session_time = 181.0
	update_hud()
	chk.call(not hud_controls.visible and not tutorial_panel.visible, "pasek-i-panel-znikaja-po-3min")
	session_time = 0.0
	update_hud()
	chk.call(houses.size() == 12, "domy=12")
	chk.call(Updater.self_test(), "updater-tylko-stabilne")
	var cats: Array = []
	for conv in Logic.conversions():
		if not cats.has(str(conv["kategoria"])):
			cats.append(str(conv["kategoria"]))
	for cat in cats:
		chk.call(cat in ["Praca", "Sport", "Styl", "Teren", "Służby", "Wypoczynek"], "kategoria-menu:" + cat)
	# --- Samouczek: cel na starcie prowadzi do sklepu ---
	has_table = false
	table_placed = false
	chk.call(current_goal().contains("Samouczek 1/5"), "samouczek-cel-1")
	# --- Jazda: D+GAZ rusza, HAMULEC zatrzymuje, R cofa, P/N nie jadą ---
	in_car = true
	engine_on = true
	gear = 3
	speed = 0.0
	stuck = false
	fuel = 18.0
	car_id = "golfik"
	car_pos = Vector3(0, 0, 0)
	car_yaw = 0.0
	sequence = {}
	touch_held = {"gas": true}
	for i in range(30):
		drive(1.0 / 30.0)
	chk.call(speed > 2.0 and car_pos.z < -0.5, "jazda-przod")
	touch_held = {"brake": true}
	for i in range(60):
		drive(1.0 / 30.0)
	chk.call(absf(speed) < 0.2, "hamulec-zatrzymuje")
	gear = 1
	for i in range(30):
		drive(1.0 / 30.0)
	chk.call(speed < -1.0, "cofanie-R")
	touch_held = {"gas": true}
	speed = 0.0
	gear = 0
	var pos_p := car_pos
	for i in range(30):
		drive(1.0 / 30.0)
	chk.call(car_pos.distance_to(pos_p) < 0.05, "P-nie-jedzie")
	gear = 2
	for i in range(30):
		drive(1.0 / 30.0)
	chk.call(car_pos.distance_to(pos_p) < 0.05, "N-nie-jedzie")
	# Hamulec bez silnika też zatrzymuje.
	engine_on = false
	gear = 3
	speed = 6.0
	touch_held = {"brake": true}
	for i in range(40):
		drive(1.0 / 30.0)
	chk.call(absf(speed) < 0.2, "hamulec-bez-silnika")
	# Biegu P/R nie wrzucisz przy prędkości.
	engine_on = true
	speed = 10.0
	gear = 3
	set_gear(1)
	chk.call(gear == 3, "R-przy-predkosci-blokada")
	set_gear(0)
	chk.call(gear == 3, "P-przy-predkosci-blokada")
	speed = 0.0
	set_gear(1)
	chk.call(gear == 1, "R-po-zatrzymaniu")
	# Skręt przy dużej prędkości nie obraca auta jak bączka.
	gear = 3
	speed = 30.0
	steer = 0.55
	car_yaw = 0.0
	car_pos = Vector3(0, 0, 0)
	touch_held = {"gas": true, "left": true}
	drive(1.0 / 30.0)
	chk.call(absf(car_yaw) > 0.001 and absf(car_yaw) < 0.04, "skret-przy-predkosci")
	# Kierownica obraca się w tę samą stronę co skręt (A = w lewo = +rotation.z).
	chk.call(car.has("steering") and (car["steering"] as Node3D).rotation.z > 0.0, "kierownica-w-lewo-przy-A")
	# Mocny skręt przy małej prędkości: sekunda A przy ok. 5 m/s to wyraźny zakręt.
	gear = 3
	engine_on = true
	fuel = 18.0
	speed = 5.0
	steer = 0.0
	car_yaw = 0.0
	car_pos = Vector3(0, 0, 0)
	touch_held = {"left": true}
	for i in range(30):
		speed = 5.0
		drive(1.0 / 30.0)
	chk.call(car_yaw > 0.45, "mocny-skret-mala-predkosc")
	chk.call(steer > 0.6, "duzy-kat-kol")
	# Samouczek: panel i tekst kroków widoczne na starcie.
	has_table = false
	table_placed = false
	update_hud()
	chk.call(tutorial_index() == 1 and tutorial_panel.visible and tutorial_text().contains("SAMOUCZEK"), "samouczek-panel-start")
	chk.call(tutorial_text().contains("ZESTAW STARTOWY"), "samouczek-krok1-tresc")
	# Kolizja: przód auta zatrzymuje się przed ścianą.
	colliders.append(Rect2(10, -1, 2, 2))
	car_pos = Vector3(5, 0, 0)
	car_yaw = -PI / 2.0
	speed = 8.0
	steer = 0.0
	touch_held = {"gas": true}
	for i in range(60):
		drive(1.0 / 30.0)
	chk.call(car_pos.x < 8.3 and absf(speed) < 0.2, "kolizja-przod")
	colliders.pop_back()
	# Puste paliwo gasi silnik.
	car_pos = Vector3(0, 0, 0)
	car_yaw = 0.0
	fuel = 0.001
	engine_on = true
	speed = 5.0
	for i in range(30):
		drive(1.0 / 30.0)
	chk.call(not engine_on and fuel <= 0.0, "paliwo-koniec-gasi")
	fuel = 18.0
	touch_held.clear()
	# --- H: bez potrzeby za darmo, przy zakopaniu pomaga ---
	speed = 0.0
	gear = 0
	stuck = false
	money = 1000
	var pos_before := car_pos
	roadside_help()
	chk.call(money == 1000 and car_pos == pos_before, "H-bez-potrzeby")
	stuck = true
	roadside_help()
	chk.call(money == 750 and not stuck and gear == 0, "H-pomoc-platna")
	# --- Odkopywanie E x4 i brak natychmiastowego ponownego zakopania ---
	tools_owned["lopata_snieg"] = true
	car_pos = snow_zones[0]
	stuck = true
	dig_count = 0
	for i in range(4):
		sequence = {}
		dig_out()
	chk.call(not stuck, "odkopanie-x4")
	sequence = {}
	engine_on = true
	gear = 3
	speed = 0.0
	touch_held = {"gas": true}
	for i in range(15):
		drive(1.0 / 30.0)
	chk.call(not stuck, "odkopanie-bez-recydywy")
	touch_held.clear()
	# --- Wysiadanie zmienia kontrolki, wsiadanie przywraca ---
	in_car = true
	speed = 0.0
	sequence = {}
	show_touch = true
	toggle_enter_car()
	update_sequence(1.3)
	chk.call(not in_car, "wysiadanie")
	refresh_touch_controls()
	var foot_ok := true
	var car_hidden := true
	for entry in touch_buttons:
		var b := entry["button"] as Button
		if str(entry["group"]) == "car" and b.visible:
			car_hidden = false
		if str(entry["group"]) == "foot" and not b.visible:
			foot_ok = false
	chk.call(foot_ok and car_hidden, "kontrolki-pieszo")
	toggle_enter_car()
	update_sequence(1.3)
	chk.call(in_car, "wsiadanie")
	refresh_touch_controls()
	for entry in touch_buttons:
		var b2 := entry["button"] as Button
		if str(entry["group"]) == "foot" and b2.visible:
			chk.call(false, "kontrolki-auto-bez-pieszych")
	# Kamera TPP obraca się myszką wokół auta.
	fpp = false
	player_yaw = 0.0
	pitch = -0.08
	update_camera(0.016)
	var cam_a := camera.global_position
	player_yaw = 1.2
	update_camera(0.016)
	chk.call(camera.global_position.distance_to(cam_a) > 2.0, "kamera-tpp-orbita")
	fpp = true
	player_yaw = 0.0
	# Chodzenie: ślizg wzdłuż ściany.
	in_car = false
	colliders.append(Rect2(20, -5, 1, 10))
	player_pos = Vector3(19, 0, 0)
	player_yaw = 0.0
	car_pos = Vector3(-60, 0, 40)
	touch_held = {"walk_forward": true, "walk_right": true}
	for i in range(30):
		walk(1.0 / 30.0)
	chk.call(player_pos.z < -0.5 and player_pos.x < 19.7, "chodzenie-slizg")
	colliders.pop_back()
	touch_held.clear()
	# Podpowiedzi klawiszy zgodne z działaniem.
	in_car = false
	handle_key(KEY_I)
	chk.call(hud_message.text.contains("F"), "hint-silnik-pieszo")
	handle_key(KEY_R)
	chk.call(hud_message.text.contains("bieg R"), "hint-cofanie-R")
	# --- Sklep: zestaw startowy, brak podwójnej opłaty, stół ---
	money = 1000
	has_table = false
	table_placed = false
	tools_owned.clear()
	parts_owned.clear()
	conversion_name = ""
	conversion_id = ""
	task_reward_pending = 0
	upgrades = {"silnik": false, "opony_terenowe": false, "neony": false, "plug": false, "opony": false}
	chk.call(buy_item({"id": "zestaw_startowy", "nazwa": "Zestaw", "cena": 650}), "zestaw-kupno")
	chk.call(money == 350 and has_table and tools_owned.size() >= 10, "zestaw-zawartosc")
	chk.call(not buy_item({"id": "zestaw_startowy", "nazwa": "Zestaw", "cena": 650}) and money == 350, "zestaw-bez-dubla")
	garage_menu()
	close_menu()
	chk.call(table_placed, "stol-postawiony")
	# Część z półki o innym id niż menu też działa (silnik_mocniejszy).
	money = 5000
	chk.call(buy_item({"id": "silnik_mocniejszy", "nazwa": "Mocniejszy silnik", "cena": 1800}), "polka-silnik-kupno")
	chk.call(bool(upgrades["silnik"]) and money == 3200, "polka-silnik-dziala")
	chk.call(not buy_item({"id": "silnik_mocniejszy", "nazwa": "Mocniejszy silnik", "cena": 1800}) and money == 3200, "polka-silnik-bez-dubla")
	# Kasa: telefon z półki, płatność raz.
	has_phone = false
	carried_item = {"id": "telefon", "nazwa": "Telefon", "cena": 499}
	pay_at_till(carried_item, "kartą")
	chk.call(has_phone and carried_item.is_empty() and money == 2701, "kasa-telefon")
	sequence = {}
	# Lakierowanie z półki: płacisz raz, zamknięcie menu zwraca kasę.
	carried_item = {"id": "lakierowanie", "nazwa": "Lakierowanie", "cena": 1800}
	pay_at_till(carried_item, "gotówką")
	chk.call(money == 901 and menu_open, "lakier-zaplacone-raz")
	sequence = {}
	close_menu()
	chk.call(money == 2701, "lakier-zwrot-bez-koloru")
	# Kradzież: nie wsiądziesz z częścią, alarm i komornik.
	in_car = false
	player_pos = car_pos + Vector3(2, 0, 0)
	carried_item = {"id": "spoiler", "nazwa": "Spoiler", "cena": 300}
	toggle_enter_car()
	chk.call(not in_car, "kradziez-bez-wsiadania")
	player_pos = POS_SHOP + Vector3(0, 0, 25)
	chase = false
	update_police(0.016)
	chk.call(chase, "kradziez-alarm")
	money = 1000
	bailiff_seize()
	chk.call(carried_item.is_empty() and money == 400, "komornik-zabiera")
	sequence = {}
	chase = false
	# --- Montaż zadania i wypłata J, bez farmienia w miejscu ---
	money = 1350
	parts_owned.append("zadanie:neony")
	for stage in range(8):
		mount_stage("zadanie:neony", stage)
	close_menu()
	chk.call(conversion_name.contains("Neony") and task_reward_pending == 1050 and bool(upgrades["neony"]), "montaz-neony")
	in_car = true
	speed = 0.0
	sequence = {}
	var money_before_work := money
	do_work()
	chk.call(str(sequence.get("kind", "")) == "conversion_work", "praca-start")
	update_sequence(3.1)
	chk.call(money > money_before_work + 1050 and task_reward_pending == 0, "praca-wyplata-nagrody")
	do_work()
	chk.call(sequence.is_empty(), "praca-bez-farmienia")
	odometer += 130.0
	do_work()
	chk.call(str(sequence.get("kind", "")) == "conversion_work", "praca-po-przejechaniu")
	update_sequence(3.1)
	# Kontrakt płaci i odnawia się.
	conversion_name = ""
	upgrades["plug"] = false
	contract = {"nazwa": "Test", "nagroda": 500, "cel": "x", "last_work_odo": odometer - 200.0}
	money_before_work = money
	do_work()
	chk.call(str(sequence.get("kind", "")) == "contract", "kontrakt-start")
	update_sequence(3.1)
	chk.call(money >= money_before_work + 500 and str(contract.get("nazwa", "")) != "", "kontrakt-wyplata")
	# Praca u sąsiada płaci przy jego domu.
	in_car = false
	neighbor_job = {"nazwa": "Test", "zaplata": 200, "tool": "", "idx": 0}
	player_pos = houses[0]["door_pos"]
	money_before_work = money
	do_work()
	chk.call(str(sequence.get("kind", "")) == "job", "praca-sasiad-start")
	update_sequence(2.6)
	chk.call(money > money_before_work and neighbor_job.is_empty(), "praca-sasiad-wyplata")
	# --- Przeróbka tylko do swojego auta ---
	car_id = "golfik"
	level = 5
	money = 10000
	var conv_wrong: Dictionary = {}
	var conv_right: Dictionary = {}
	for conv in Logic.conversions():
		if str(conv["id"]) == "plug_sniezny_teslo":
			conv_wrong = conv
		if str(conv["id"]) == "plug_sniezny_golfik":
			conv_right = conv
	chk.call(not buy_conversion(conv_wrong) and money == 10000, "przerobka-zle-auto")
	chk.call(buy_conversion(conv_right) and parts_owned.has("przerobka:plug_sniezny_golfik"), "przerobka-dobre-auto")
	chk.call(not buy_conversion(conv_right), "przerobka-bez-dubla")
	parts_owned.erase("przerobka:plug_sniezny_golfik")
	# --- Budowa od zera: 12 etapów, wybór karoserii i silnika ---
	for key in Logic.TOOLS.keys():
		tools_owned[key] = true
	parts_owned = ["karoseria_sedan", "silnik_elektryczny", "skrzynia_automat", "kola_zestaw", "hamulce_zestaw", "zawieszenie_zestaw", "wnetrze_zestaw", "swiatla_zestaw", "szyby_zestaw", "wydech_zestaw", "akumulator", "chlodnica"]
	build_stage = 0
	table_placed = true
	for i in range(12):
		build_step()
		sequence = {}
	chk.call(build_stage == 12 and owned_cars.has("zbudowane"), "budowa-od-zera")
	# --- Bank: umowa, rata automatyczna, spłata, kara po terminie ---
	level = 1
	loan = {}
	money = 1000
	sign_loan(1000)
	close_menu()
	chk.call(money == 2000 and int(loan["left"]) == 1100 and int(loan["rata"]) == 158, "pozyczka-umowa")
	update_loan()
	chk.call(money == 1842 and int(loan["left"]) == 942 and int(loan["days_left"]) == 6, "pozyczka-rata")
	repay_loan(942)
	chk.call(loan.is_empty() and money == 900, "pozyczka-splata")
	sign_loan(3000)
	chk.call(loan.is_empty(), "pozyczka-limit-poziomu")
	loan = {"left": 100, "rata": 50, "days_left": 0}
	money = 200
	update_loan()
	chk.call(money == 150 and int(loan["left"]) == 62, "pozyczka-kara-po-terminie")
	loan = {}
	# --- Myjnia i tankowanie/ładowanie ---
	car_dirty = true
	money = 1000
	car_pos = POS_WASH + Vector3(0, 0, 10)
	player_pos = car_pos + Vector3(3, 0, 0)
	wash_pay(40, "kartą")
	update_sequence(4.1)
	chk.call(not car_dirty and money == 960, "myjnia")
	wash_pay(40, "kartą")
	chk.call(money == 960, "myjnia-czyste-bez-oplaty")
	close_menu()
	car_id = "golfik"
	spawn_car()
	fuel = 10.0
	money = 1000
	car_pos = POS_STATION
	player_pos = POS_STATION + Vector3(2, 0, 0)
	in_car = false
	sequence = {}
	start_fuel(true)
	chk.call(sequence.is_empty(), "ladowarka-nie-dla-grata")
	start_fuel(false)
	chk.call(str(sequence.get("kind", "")) == "fuel", "tankowanie-start")
	update_sequence(5.1)
	chk.call(fuel > 40.0 and money < 1000, "tankowanie-efekt")
	car_id = "teslo"
	spawn_car()
	fuel = 10.0
	money = 1000
	start_fuel(false)
	chk.call(sequence.is_empty(), "benzyna-nie-dla-elektryka")
	start_fuel(true)
	update_sequence(5.1)
	chk.call(fuel >= 59.0 and money == 910, "ladowanie-efekt")
	car_id = "golfik"
	spawn_car()
	# --- Sąsiad: odmowa darowizny pamiętana 7 minut ---
	neighbor_state.erase("Marek")
	var refused := false
	for i in range(80):
		neighbor_state.erase("Marek")
		money = 500
		neighbor_donation(0)
		var st: Dictionary = neighbor_state.get("Marek", {})
		if float(st.get("donation_refused_until", 0)) > play_time:
			refused = true
			break
	chk.call(refused, "darowizna-odmowa")
	money = 500
	var refused_until := float(neighbor_state["Marek"]["donation_refused_until"])
	neighbor_donation(0)
	chk.call(money == 500 and float(neighbor_state["Marek"]["donation_refused_until"]) == refused_until, "darowizna-pamiec-7min")
	play_time += 421.0
	neighbor_donation(0)
	var st2: Dictionary = neighbor_state.get("Marek", {})
	chk.call(float(st2.get("donation_refused_until", 0)) > play_time or float(st2.get("donation_until", 0)) > play_time, "darowizna-po-7min-znowu")
	# Praca sąsiada: odmowa też ma cooldown.
	neighbor_state["Marek"] = {"rest_until": play_time + 30.0}
	neighbor_job = {}
	neighbor_work(0)
	chk.call(neighbor_job.is_empty(), "praca-sasiad-cooldown")
	# Sprzedaż: brudne auto odrzucone, czyste z wyposażeniem kupione.
	sold_to.erase("Marek")
	car_id = "golfik"
	car_color_name = "niebieski"
	car_dirty = true
	upgrades = {"silnik": false, "opony_terenowe": true, "neony": false, "plug": false, "opony": false}
	debt = 0
	level = 1
	car_pos = houses[0]["door_pos"] + Vector3(3, 0, 0)
	money = 1000
	finish_neighbor_buy(0)
	chk.call(money == 1000 and not sold_to.has("Marek"), "sprzedaz-brudne-odmowa")
	car_dirty = false
	finish_neighbor_buy(0)
	chk.call(money == 3600 and sold_to.has("Marek"), "sprzedaz-sukces")
	money = 5000
	chk.call(buy_item({"id": "spoiler", "nazwa": "Spoiler", "cena": 650}), "wyposazenie-kupno")
	chk.call(not buy_item({"id": "spoiler", "nazwa": "Spoiler", "cena": 650}) and money == 4350, "wyposazenie-bez-dubla")
	parts_owned.erase("spoiler")
	# --- Policja: mandat i ucieczka ---
	in_car = true
	speed = 22.0
	car_pos = Vector3(0, 0, 0)
	police_pos = car_pos
	police_cooldown = 0.0
	chase = false
	carried_item = {}
	money = 1000
	update_police(0.001)
	chk.call(money == 600, "mandat-policja")
	chase = true
	chase_timer = 0.01
	police_pos = Vector3(80, 0, 0)
	update_police(0.02)
	chk.call(not chase, "poscig-ucieczka")
	# Klawisz biegu działa od razu po odpaleniu silnika (sekwencja zegarów).
	in_car = true
	gear = 0
	sequence = {"kind": "gauge_test", "t": 0.0, "dur": 0.9, "data": {}}
	handle_key(KEY_4)
	chk.call(gear == 3, "bieg-od-razu-po-silniku")
	sequence = {}
	# --- Koszyk i wózek: celownik, pojemność, G, kasa U, bagażnik, timer wózka ---
	in_car = false
	sequence = {}
	menu_open = false
	money = 5000
	has_phone = false
	upgrades["silnik"] = false
	parts_owned.erase("spoiler")
	car_pos = POS_SHOP + Vector3(0, 0, 14)
	car_yaw = PI
	player_pos = shop_basket_stand_pos + Vector3(0, -0.75, 2.2)
	player_yaw = 0.0
	pitch = -0.18
	update_hover()
	chk.call(str(aim_target.get("kind", "")) == "basket" and hud_tooltip.text.contains("Koszyk [E]"), "celownik-koszyk-E")
	take_container("koszyk")
	chk.call(shop_container_kind == "koszyk" and container_capacity() == 4 and shop_container_node.get_child_count() > 20, "koszyk-grafika-pojemnosc")
	var silnik_v4 := {"id": "silnik_v4", "nazwa": "Silnik V4", "cena": 1600, "dzial": "SILNIKI"}
	chk.call(add_to_container(silnik_v4, false), "koszyk-silnik-v4")
	chk.call(not add_to_container({"id": "spoiler", "nazwa": "Spoiler sportowy", "cena": 650, "dzial": "KAROSERIE"}, false) and hud_message.text.contains("Nie ma miejsca w koszyku, weź wózek"), "koszyk-brak-miejsca")
	player_pos = POS_SHOP + Vector3(0, 0, 0)
	drop_from_container()
	chk.call(shop_container_items.is_empty() and dropped_shop_items.size() == 1, "G-wyrzuca-produkt")
	aim_target = {"kind": "floor", "entry": dropped_shop_items[0]}
	add_aimed_to_container()
	chk.call(shop_container_items.size() == 1 and dropped_shop_items.is_empty(), "F-wklada-z-podlogi")
	drop_from_container()
	if not dropped_shop_items.is_empty():
		(dropped_shop_items[0]["node"] as Node3D).queue_free()
		dropped_shop_items.clear()
	return_container()
	chk.call(shop_container_kind == "", "koszyk-oddany")
	player_pos = shop_cart_stand_pos + Vector3(0, -0.75, 2.4)
	player_yaw = 0.0
	pitch = -0.15
	update_hover()
	chk.call(str(aim_target.get("kind", "")) == "cart" and hud_tooltip.text.contains("Wózek [E]"), "celownik-wozek-E")
	take_container("wozek")
	chk.call(container_capacity() == 14 and shop_container_node.get_child_count() > 30 and shop_container_wheels.size() == 4, "wozek-grafika-kolka")
	chk.call(add_to_container(silnik_v4, false), "wozek-silnik-v4")
	chk.call(add_to_container({"id": "telefon", "nazwa": "Telefon z nawigacją", "cena": 499, "dzial": "ELEKTRYKA"}, false), "wozek-telefon")
	chk.call(container_total() == 2099 and shop_panel_text().contains("U — przy kasie"), "wozek-suma-kontrolki")
	player_pos = till_pos + Vector3(0, 0, 2.0)
	player_yaw = 0.0
	pitch = -0.12
	update_hover()
	chk.call(str(aim_target.get("kind", "")) == "till" and hud_tooltip.text.contains("Wyłóż produkty [U]"), "celownik-kasa-U")
	start_checkout()
	chk.call(str(sequence.get("kind", "")) == "checkout_unload" and checkout_nodes.size() == 2, "kasa-tasma-start")
	update_sequence(1.25)
	chk.call(checkout_scanned >= 1, "kasa-skanowanie")
	update_sequence(3.0)
	chk.call(menu_open and checkout_nodes.is_empty(), "kasa-menu-platnosci")
	chk.call(pay_checkout(shop_container_items.duplicate(), 2099, "kartą"), "kasa-platnosc-karta")
	chk.call(money == 2901 and has_phone and bool(upgrades["silnik"]) and shop_container_items.is_empty() and shop_paid_items.size() == 2, "kasa-zaplacone-raz")
	player_pos = car_pos + Vector3(0, 0, -3.0)
	deposit_paid_to_trunk()
	chk.call(shop_paid_items.is_empty(), "zakupy-do-bagaznika")
	# Timer wózka poza sklepem: po czasie znika, rzeczy na podłodze.
	shop_paid_items = [{"id": "wosk", "nazwa": "Wosk do lakieru", "cena": 90, "dzial": "LAKIERY"}]
	rebuild_container_contents()
	player_pos = POS_SHOP + Vector3(0, 0, 16)
	cart_outside_shop = false
	cart_return_timer = 300.0
	update_shop_container(0.016)
	chk.call(cart_outside_shop and cart_return_timer < 300.0, "wozek-timer-start")
	cart_return_timer = 0.01
	update_shop_container(0.02)
	chk.call(shop_container_kind == "" and dropped_shop_items.size() == 1 and bool(dropped_shop_items[0].get("paid", false)), "wozek-znika-rzeczy-podloga")
	for entry in dropped_shop_items:
		(entry["node"] as Node3D).queue_free()
	dropped_shop_items.clear()
	sequence = {}
	close_menu()
	# --- Lista zakupów: trwała, z iksem, dokładne ceny i działy ---
	has_table = false
	tools_owned.clear()
	build_stage = 0
	parts_owned.clear()
	open_shopping_list()
	chk.call(shopping_list_open and shopping_list_panel.visible and shopping_list_close.text == "✕", "lista-zakupow-iks")
	chk.call(shopping_list_label.text.contains("ZESTAW STARTOWY") and shopping_list_label.text.contains("650 zł") and shopping_list_label.text.contains("NARZĘDZIA"), "lista-zestaw-startowy")
	chk.call(shopping_list_label.text.contains("1/12") and shopping_list_label.text.contains("Karoseria hatchback") and shopping_list_label.text.contains("2500 zł"), "lista-etap1-cena")
	chk.call(shopping_list_label.text.contains("12/12") and shopping_list_label.text.contains("Chłodnica"), "lista-wszystkie-etapy")
	message_timer = 0.01
	update_hud()
	chk.call(shopping_list_panel.visible, "lista-nie-znika-sama")
	in_car = false
	handle_key(KEY_X)
	chk.call(not shopping_list_open and not shopping_list_panel.visible, "lista-zamyka-X")
	table_placed = true
	build_step()
	chk.call(shopping_list_open and shopping_list_panel.visible, "brak-czesci-otwiera-liste")
	close_shopping_list()
	# --- Półka w garażu / bagażnik / ręce ---
	garage_shelf_items = []
	trunk_items = []
	clear_held()
	carried_item = {}
	shop_container_kind = ""
	take_container("wozek")
	shop_paid_items = [
		{"id": "kola_zestaw", "nazwa": "Koła z felgami i oponami (4 szt.)", "cena": 1600, "dzial": "KOŁA I OPONY"},
		{"id": "skrzynia_automat", "nazwa": "Skrzynia automatyczna P R N D", "cena": 1800, "dzial": "SILNIKI"},
	]
	rebuild_container_contents()
	deposit_to_garage_shelf()
	chk.call(shop_paid_items.is_empty() and garage_shelf_items.size() == 2 and garage_shelf_contents.get_child_count() == 2, "zakupy-na-polke-garazu")
	player_pos = garage_shelf_pos + Vector3(0, -1.25, -2.3)
	player_yaw = PI
	pitch = -0.1
	update_hover()
	chk.call(str(aim_target.get("kind", "")) == "garage_shelf" and hud_tooltip.text.contains("[F] weź w ręce"), "celownik-polka-kontrolki")
	take_from_garage_shelf()
	chk.call(str(held_item.get("id", "")) == "skrzynia_automat" and garage_shelf_items.size() == 1 and held_node != null, "z-polki-w-rece")
	chk.call(not take_into_hands({"id": "wosk", "nazwa": "Wosk", "cena": 90}, "z półki"), "zajete-rece-blokuja")
	take_from_garage_shelf() # F z rzeczą w rękach odkłada ją z powrotem
	chk.call(held_item.is_empty() and garage_shelf_items.size() == 2, "odloz-na-polke-F")
	take_from_garage_shelf()
	car_pos = POS_GARAGE + Vector3(0, 0, -10)
	car_yaw = 0.0
	player_pos = car_pos + Vector3(0, 0, 3.2)
	player_yaw = 0.0
	pitch = -0.15
	update_hover()
	chk.call(str(aim_target.get("kind", "")) == "trunk" and hud_tooltip.text.contains("Bagażnik"), "celownik-bagaznik-kontrolki")
	deposit_paid_to_trunk()
	chk.call(held_item.is_empty() and trunk_items.size() == 1, "z-rak-do-bagaznika")
	update_hover()
	chk.call(hud_tooltip.text.contains("[F] wyciągnij w ręce"), "bagaznik-wyciaganie-kontrolka")
	take_from_trunk()
	chk.call(str(held_item.get("id", "")) == "skrzynia_automat" and trunk_items.is_empty(), "z-bagaznika-w-rece")
	deposit_paid_to_trunk()
	trunk_menu()
	chk.call(menu_open, "bagaznik-lista-menu")
	close_menu()
	take_from_trunk()
	deposit_to_garage_shelf()
	chk.call(garage_shelf_items.size() == 2 and trunk_items.is_empty(), "bagaznik-polka-przeplyw")
	# Część w rękach montuje etap budowy w garażu.
	take_from_garage_shelf()
	take_from_garage_shelf() # odłóż skrzynię, weź koła poniżej
	garage_shelf_items.reverse()
	take_from_garage_shelf()
	chk.call(str(held_item.get("id", "")) == "kola_zestaw", "kola-w-rekach")
	build_stage = 3
	parts_owned = ["kola_zestaw"]
	tools_owned["klucz_kol"] = true
	table_placed = true
	player_pos = POS_GARAGE + Vector3(0, 0, -2)
	use_held_item()
	sequence = {}
	chk.call(build_stage == 4 and held_item.is_empty() and not parts_owned.has("kola_zestaw"), "czesc-z-rak-montuje-etap")
	garage_shelf_items = []
	trunk_items = []
	refresh_garage_shelf()
	return_container()
	# --- Kontrolki przy celowaniu: auto i wnętrze ---
	in_car = false
	player_pos = car_pos + Vector3(-3.0, 0, 0)
	player_yaw = -PI / 2.0
	pitch = -0.1
	update_hover()
	chk.call(hud_tooltip.text.contains("[F] wsiądź") and hud_tooltip.text.contains("[K] maska"), "celownik-auto-kontrolki")
	in_car = true
	fpp = true
	player_yaw = 0.0
	pitch = -0.7
	update_hover()
	chk.call(hud_tooltip.text.contains("Kontrolki auta") and hud_tooltip.text.contains("[I] silnik"), "celownik-kontrolki-w-aucie")
	player_yaw = 1.2
	pitch = -0.08
	update_hover()
	chk.call(hud_tooltip.text.contains("Drzwi kierowcy") and hud_tooltip.text.contains("[F] wysiądź"), "celownik-drzwi-w-aucie")
	# --- Wsiadanie/wysiadanie z pierwszej osoby: kamera = oczy, postać ukryta ---
	in_car = false
	fpp = true
	sequence = {}
	player_pos = car_pos + Vector3(-2.6, 0, 0.6)
	player_yaw = -PI / 2.0
	pitch = -0.08
	toggle_enter_car()
	chk.call(str(sequence.get("kind", "")) == "enter", "wsiadanie-fpp-start")
	update_sequence(0.62)
	update_camera(0.016)
	chk.call(not player.visible and action_prop_kind == "enter", "wsiadanie-fpp-bez-postaci-z-boku")
	var seat_head_test: Vector3 = car_pos + ((car.get("seat_pos", Vector3(-0.39, 1.25, 0.4)) as Vector3) + Vector3(0, 0.5, 0.28)).rotated(Vector3.UP, car_yaw)
	chk.call(camera.global_position.distance_to(seat_head_test) < 1.6, "wsiadanie-fpp-kamera-do-fotela")
	update_sequence(0.7)
	chk.call(in_car and not player.visible, "wsiadanie-fpp-koniec")
	speed = 0.0
	update_camera(0.016)
	toggle_enter_car()
	update_sequence(0.62)
	update_camera(0.016)
	chk.call(not player.visible and action_prop_kind == "enter", "wysiadanie-fpp-bez-postaci-z-boku")
	update_sequence(0.7)
	chk.call(not in_car and player_pos.distance_to(car_pos) > 1.8, "wysiadanie-fpp-koniec")
	sequence = {}
	# --- Zapis/wczytanie kompletne + sanityzacja ---
	money = 4321
	debt = 111
	level = 3
	xp = 77
	car_id = "teslo"
	owned_cars = ["golfik", "teslo"]
	car_color_name = "czerwony"
	fuel = 33.0
	contract = {"nazwa": "Zapisany", "nagroda": 999, "cel": "x", "last_work_odo": 12.0}
	neighbor_state = {"Marek": {"donation_refused_until": play_time + 100.0}}
	neighbor_job = {"nazwa": "Zapisana", "zaplata": 200, "tool": "", "idx": 1}
	car_pos = Vector3(11, 0, -7)
	car_yaw = 0.5
	player_pos = Vector3(12, 0, -6)
	in_car = false
	gear = 2
	time_of_day = 21.5
	odometer = 1234.0
	carried_item = {"id": "spoiler", "nazwa": "Spoiler", "cena": 650, "dzial": "KAROSERIE"}
	garage_shelf_items = [{"id": "kola_zestaw", "nazwa": "Koła", "cena": 1600, "dzial": "KOŁA I OPONY"}]
	trunk_items = [{"id": "skrzynia_automat", "nazwa": "Skrzynia", "cena": 1800, "dzial": "SILNIKI"}]
	held_item = {"id": "hamulce_zestaw", "nazwa": "Hamulce", "cena": 900, "dzial": "HAMULCE"}
	shopping_list_open = true
	save_game()
	money = 0
	debt = 0
	level = 1
	car_id = "golfik"
	contract = {}
	neighbor_state = {}
	neighbor_job = {}
	car_pos = Vector3.ZERO
	in_car = true
	load_game()
	chk.call(money == 4321 and debt == 111 and level == 3 and car_id == "teslo", "zapis-podstawy")
	chk.call(str(contract.get("nazwa", "")) == "Zapisany" and str(neighbor_job.get("nazwa", "")) == "Zapisana", "zapis-kontrakt-praca")
	chk.call(neighbor_state.has("Marek") and car_pos.distance_to(Vector3(11, 0, -7)) < 0.01 and not in_car and gear == 2, "zapis-stan-swiata")
	chk.call(absf(odometer - 1234.0) < 0.01 and absf(time_of_day - 21.5) < 0.01, "zapis-czas-droga")
	chk.call(str(carried_item.get("id", "")) == "spoiler", "zapis-niesiona-czesc")
	chk.call(garage_shelf_items.size() == 1 and trunk_items.size() == 1 and str(held_item.get("id", "")) == "hamulce_zestaw" and shopping_list_open, "zapis-polka-bagaznik-rece-lista")
	carried_item = {}
	garage_shelf_items = []
	trunk_items = []
	clear_held()
	close_shopping_list()
	var bad := FileAccess.open("user://caredit_save.json", FileAccess.WRITE)
	bad.store_string(JSON.stringify({"car_id": "nie_ma", "level": -5, "fuel": 9999, "money": -50, "car_color_name": "tęcza"}))
	bad.close()
	load_game()
	chk.call(car_id == "golfik" and level == 1 and money == 0 and fuel <= float(Logic.CARS["golfik"]["bak"]) and car_color_name == "szary", "zapis-sanityzacja")
	# Przywróć prawdziwy zapis gracza.
	if had_save:
		var rf := FileAccess.open("user://caredit_save.json", FileAccess.WRITE)
		rf.store_string(save_backup)
		rf.close()
	else:
		DirAccess.remove_absolute("user://caredit_save.json")
	DirAccess.remove_absolute("user://caredit_save.tmp")
	var ok := fails.is_empty()
	print("CarEdit self-test: ", "OK" if ok else "FAIL " + ", ".join(fails),
		" przeróbek=", Logic.conversions().size(),
		" części=", Logic.build_parts().size(),
		" półek=", shop_shelf_items.size(),
		" sąsiadów=", houses.size())
	get_tree().quit(0 if ok else 1)

func setup_screenshot(which: String) -> void:
	# Zrzuty podglądu: --shot=auto|fpp|ulica|sklep|stacja (plik w user://).
	shot_mode = true
	match which:
		"auto":
			in_car = false
			fpp = false
			car_pos = Vector3(0, 0, 0)
			car_yaw = 0.7
			car_root.position = car_pos
			car_root.rotation.y = car_yaw
			player_pos = Vector3(30, 0, 30)
			camera.global_position = Vector3(4.6, 2.0, 4.8)
			camera.look_at(Vector3(0, 0.65, 0), Vector3.UP)
		"fpp":
			in_car = true
			fpp = true
			car_pos = Vector3(0, 0, 0)
			car_yaw = -PI / 2.0
			car_root.position = car_pos
			car_root.rotation.y = car_yaw
			engine_on = true
			gear = 3
			shot_mode = false
		"ulica":
			in_car = true
			fpp = true
			car_pos = Vector3(-58, 0, 2.6)
			car_yaw = -PI / 2.0
			car_root.position = car_pos
			car_root.rotation.y = car_yaw
			shot_mode = false
		"sklep":
			in_car = false
			fpp = true
			player_pos = POS_SHOP + Vector3(0, 0, 6.2)
			player_yaw = 0.0
			shot_mode = false
		"noc":
			in_car = true
			fpp = true
			time_of_day = 22.0
			lights_on = true
			for sl in car.get("headlights", []):
				(sl as SpotLight3D).light_energy = 6.5
			car_pos = Vector3(-58, 0, 2.6)
			car_yaw = -PI / 2.0
			car_root.position = car_pos
			car_root.rotation.y = car_yaw
			shot_mode = false
		"telefon":
			has_phone = true
			phone_out = true
			in_car = true
			fpp = true
			car_pos = Vector3(-58, 0, 2.6)
			car_yaw = -PI / 2.0
			car_root.position = car_pos
			car_root.rotation.y = car_yaw
			shot_mode = false
		"ekran":
			car_id = "teslo"
			car_dirty = false
			car_rust = false
			spawn_car()
			in_car = true
			fpp = true
			car_pos = Vector3(-58, 0, 2.6)
			car_yaw = -PI / 2.0
			car_root.position = car_pos
			car_root.rotation.y = car_yaw
			shot_mode = false
		"bank":
			in_car = false
			fpp = true
			player_pos = POS_BANK + Vector3(0, 0, 3.5)
			player_yaw = 0.0
			shot_mode = false
		"sasiad":
			in_car = false
			fpp = false
			neighbor_knock(0)
			close_menu()
			player_pos = houses[0]["door_pos"] + Vector3(2.5, 0, -4.5)
			camera.global_position = player_pos + Vector3(0, 2.2, 0)
			camera.look_at(houses[0]["door_pos"] + Vector3(0, 1.2, 0), Vector3.UP)
		"touch":
			in_car = true
			fpp = true
			car_pos = Vector3(-58, 0, 2.6)
			car_yaw = -PI / 2.0
			car_root.position = car_pos
			car_root.rotation.y = car_yaw
			show_touch = true
			refresh_touch_controls()
			shot_mode = false
		"touchfoot":
			in_car = false
			fpp = true
			player_pos = POS_SHOP + Vector3(0, 0, 15)
			player_yaw = 0.0
			show_touch = true
			refresh_touch_controls()
			refresh_touch_controls()
			shot_mode = false
		"menu":
			in_car = false
			fpp = true
			player_pos = POS_SHOP + Vector3(0, 0, 15)
			player_yaw = 0.0
			show_touch = true
			refresh_touch_controls()
			shop_menu()
			shot_mode = false
		"garaz":
			in_car = false
			fpp = false
			car_pos = POS_GARAGE + Vector3(0, 0, -2)
			car_root.position = car_pos
			player_pos = POS_GARAGE + Vector3(5, 0, -8)
			camera.global_position = POS_GARAGE + Vector3(7.5, 4.2, -11)
			camera.look_at(POS_GARAGE + Vector3(0, 1, 0), Vector3.UP)
		"stacja":
			in_car = false
			fpp = false
			player_pos = POS_STATION + Vector3(0, 0, -17)
			player_yaw = PI
			car_pos = POS_STATION + Vector3(-7.5, 0, -3.4)
			car_root.position = car_pos
			camera.global_position = POS_STATION + Vector3(0, 5.5, -24)
			camera.look_at(POS_STATION + Vector3(0, 1.2, 0), Vector3.UP)
		"start":
			# Jak zaczyna się grę: grat, samouczek krok 1, widok kierowcy.
			has_table = false
			table_placed = false
			money = 1000
			in_car = true
			fpp = true
			engine_on = false
			gear = 0
			speed = 0.0
			car_pos = Vector3(-45, 0, 12)
			car_yaw = 0.0
			car_root.position = car_pos
			car_root.rotation.y = car_yaw
			player_yaw = 0.0
			pitch = -0.08
			update_hud()
			shot_mode = false
		"kolo":
			# Praca w garażu: zmiana koła przy aucie, narzędzie w ręku.
			in_car = false
			fpp = false
			car_pos = POS_GARAGE + Vector3(0, 0, -11)
			car_yaw = 0.0
			car_root.position = car_pos
			car_root.rotation.y = car_yaw
			has_table = true
			table_placed = true
			conversion_name = "praca"
			player_pos = car_pos + Vector3(1.7, 0, -1.35)
			player_yaw = PI / 2.0
			player.position = player_pos
			player.rotation.y = player_yaw + PI
			player.visible = true
			# Zapasowe koło oparte obok i lewarek pod autem.
			var spare := Node3D.new()
			add_child(spare)
			spare.position = car_pos + Vector3(1.55, 0.36, -2.3)
			spare.rotation.y = 0.35
			Factory.torus(spare, Vector3.ZERO, 0.20, 0.36, mat(Color(0.05, 0.05, 0.06), 0, 0.95), "KoloZapasowe", Vector3(PI / 2.0, 0, 0))
			cyl(spare, Vector3.ZERO, 0.20, 0.16, mat(Color(0.75, 0.76, 0.8), 0.85, 0.3), "FelgaZapasowa", Vector3(PI / 2.0, 0, 0), 24)
			box(self, car_pos + Vector3(0.95, 0.16, -1.35), Vector3(0.34, 0.32, 0.5), mat(Color(0.85, 0.15, 0.1), 0.4, 0.5), "Lewarek")
			make_action_prop("mount")
			action_prop.global_position = player_pos + Vector3(-0.55, 1.05, -0.2)
			action_prop.rotation = Vector3(0.4, player_yaw, 0)
			show_message("🔧 Zmiana koła: odkręć śruby kluczem do kół, zdejmij stare koło i załóż nowe.")
			camera.global_position = car_pos + Vector3(6.2, 3.0, -7.2)
			camera.look_at(car_pos + Vector3(0.2, 0.7, -0.4), Vector3.UP)
		"koszyk":
			# Wózek z produktami przy kasie, panel kontrolek z boku.
			in_car = false
			fpp = false
			player_pos = till_pos + Vector3(-2.6, 0, 2.4)
			player_yaw = -0.65
			pitch = -0.18
			upgrades["silnik"] = false
			take_container("wozek")
			shop_container_pickup_t = 1.0
			add_to_container({"id": "silnik_v4", "nazwa": "Silnik V4", "cena": 1600, "dzial": "SILNIKI"}, false)
			add_to_container({"id": "opony_nowe", "nazwa": "Nowe opony (4 szt.)", "cena": 1200, "dzial": "KOŁA I OPONY"}, false)
			update_shop_container(0.016)
			update_hover()
			update_hud()
			camera.global_position = till_pos + Vector3(-5.2, 2.7, 0.6)
			camera.look_at(player_pos + Vector3(0.4, 0.75, -0.4), Vector3.UP)
		"produkty":
			# Półka z kołami: produkty i cenówki z nazwą + ceną, bez paska po 3 min.
			in_car = false
			fpp = true
			session_time = 181.0
			player_pos = POS_SHOP + Vector3(-4.4, 0, -3.2)
			player_yaw = 0.0
			pitch = -0.02
			message_timer = 0.0
			if hud_message:
				hud_message.visible = false
			update_hud()
			shot_mode = false
		"sklep-kupno":
			# Zakupy w sklepie: menu sklepu otwarte przy półkach.
			in_car = false
			fpp = true
			player_pos = POS_SHOP + Vector3(0, 0, 6.2)
			player_yaw = 0.0
			pitch = -0.05
			shop_menu()
			shot_mode = false
		"polka":
			# Półka w garażu z zakupami + trwała lista zakupów z iksem.
			in_car = false
			fpp = true
			has_table = false
			build_stage = 0
			garage_shelf_items = [
				{"id": "kola_zestaw", "nazwa": "Koła z felgami i oponami (4 szt.)", "cena": 1600, "dzial": "KOŁA I OPONY"},
				{"id": "skrzynia_automat", "nazwa": "Skrzynia automatyczna P R N D", "cena": 1800, "dzial": "SILNIKI"},
				{"id": "hamulce_zestaw", "nazwa": "Hamulce (tarcze i zaciski)", "cena": 900, "dzial": "HAMULCE"},
			]
			refresh_garage_shelf()
			player_pos = garage_shelf_pos + Vector3(0, -1.25, -4.3)
			player_yaw = PI
			pitch = -0.06
			open_shopping_list()
			update_hover()
			update_hud()
			shot_mode = false
		"wsiadanie":
			# Środek animacji wsiadania z pierwszej osoby: ręce, drzwi, fotel.
			in_car = false
			fpp = true
			car_pos = Vector3(-45, 0, 12)
			car_yaw = 0.0
			car_root.position = car_pos
			car_root.rotation.y = car_yaw
			player_pos = car_pos + Vector3(-2.6, 0, 0.6)
			player_yaw = -PI / 2.0
			pitch = -0.08
			toggle_enter_car()
			update_sequence(0.78)
			sequence["dur"] = 999.0 # zamroź środek animacji do zrzutu
			shot_mode = false
			update_camera(0.016)
			shot_mode = true
	await get_tree().create_timer(1.2).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := "user://podglad-" + which + ".png"
	img.save_png(path)
	print("Zrzut zapisany: ", ProjectSettings.globalize_path(path))
	get_tree().quit(0)
