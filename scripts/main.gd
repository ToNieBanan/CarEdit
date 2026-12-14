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

# --- HUD ---
var hud_money: Label
var hud_goal: Label
var hud_speed: Label
var hud_message: Label
var hud_tooltip: Label
var hud_tasks: Label
var hud_controls: Label
var hud_nav: Label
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
	show_message("Witaj w CarEdit! Siedzisz w gracie. 1) Przycisk/klawisz I = silnik. 2) Przycisk D (klawisz 4) = bieg. 3) Przytrzymaj GAZ (W) i jedź do sklepu.")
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
	env.ambient_light_energy = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.fog_enabled = true
	env.fog_light_color = Color(0.78, 0.86, 0.94)
	env.fog_density = 0.0009
	env.glow_enabled = true
	env.glow_intensity = 0.25
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.18
	env.adjustment_contrast = 1.06
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun_light = sun
	sun.rotation_degrees = Vector3(-52, -35, 0)
	sun.light_energy = 1.15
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
	var grass := mat(Color(0.2, 0.48, 0.22), 0, 1)
	var asphalt := mat(Color(0.16, 0.16, 0.18), 0, 0.95)
	var sidewalk := mat(Color(0.62, 0.62, 0.64), 0, 0.9)
	box(world, Vector3(0, -0.06, 0), Vector3(280, 0.1, 200), grass, "Trawa")
	# Drogi: główna wzdłuż X i poprzeczna wzdłuż Z.
	box(world, Vector3(0, 0.0, 0), Vector3(260, 0.06, 11), asphalt, "DrogaGlowna")
	box(world, Vector3(58, 0.0, 0), Vector3(11, 0.06, 170), asphalt, "DrogaPoprzeczna")
	box(world, Vector3(0, 0.01, 6.2), Vector3(260, 0.07, 1.6), sidewalk, "Chodnik")
	box(world, Vector3(0, 0.01, -6.2), Vector3(260, 0.07, 1.6), sidewalk, "Chodnik")
	var line_m := mat(Color(0.95, 0.95, 0.9), 0, 0.6)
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
		var h := tree_rng.randf_range(2.2, 3.4)
		cyl(world, Vector3(tx, h / 2.0, tz), 0.16, h, trunk_m, "PienDrzewa")
		Factory.sphere(world, Vector3(tx, h + 1.0, tz), tree_rng.randf_range(1.2, 1.7), leaf_m if i % 2 == 0 else leaf2_m, "KoronaDrzewa")
		Factory.sphere(world, Vector3(tx + 0.7, h + 0.55, tz + 0.3), 0.85, leaf2_m, "KoronaDrzewa")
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
		if window_material == null:
			window_material = mat(Color(0.65, 0.8, 0.95), 0.6, 0.2, 0.15)
		var win_m := window_material
		for wy in range(2, int(bh) - 1, 3):
			for wx in range(-6, 7, 3):
				box(world, Vector3(bx + wx, wy, bz + (6.56 if bz < 0 else -6.56)), Vector3(1.5, 1.7, 0.08), win_m, "OknoBloku")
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
	interactables.append({"pos": POS_GARAGE, "radius": 6.5, "label": "E akcja — garaż: montaż/budowa • C zmień auto", "action": "garage"})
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

func build_shop(world: Node3D) -> void:
	# Mega sklep: hala z półkami i działami, wejście od południa (+Z).
	var wall := mat(Color(0.94, 0.93, 0.9), 0.0, 0.85)
	building_shell(world, POS_SHOP, Vector3(26, 6.5, 18), wall, mat(Color(0.85, 0.2, 0.15), 0, 0.7), 1.0, 3.4)
	# Podłoga jak w sklepie: jasne płytki z ciemnymi fugami.
	box(world, POS_SHOP + Vector3(0, 0.09, 0), Vector3(25.4, 0.04, 17.4), mat(Color(0.88, 0.88, 0.86), 0.1, 0.5), "PodlogaSklepu")
	for tx in range(-12, 13, 3):
		box(world, POS_SHOP + Vector3(tx, 0.115, 0), Vector3(0.05, 0.01, 17.4), mat(Color(0.55, 0.55, 0.57), 0, 0.8), "Fuga")
	for tz in range(-8, 9, 3):
		box(world, POS_SHOP + Vector3(0, 0.115, tz), Vector3(25.4, 0.01, 0.05), mat(Color(0.55, 0.55, 0.57), 0, 0.8), "Fuga")
	# Sufit z lampami sklepowymi.
	box(world, POS_SHOP + Vector3(0, 6.35, 0), Vector3(25.6, 0.15, 17.6), mat(Color(0.96, 0.96, 0.94), 0, 0.9), "SufitSklepu")
	for lx in range(-10, 11, 5):
		for lz in [-5.0, 0.0, 5.0]:
			box(world, POS_SHOP + Vector3(lx, 6.2, lz), Vector3(2.6, 0.08, 0.5), mat(Color(1, 0.98, 0.9), 0, 0.4, 1.6), "LampaSklepowa")
	var shop_lamp := OmniLight3D.new()
	shop_lamp.position = POS_SHOP + Vector3(0, 5.6, 0)
	shop_lamp.light_energy = 1.1
	shop_lamp.omni_range = 24.0
	world.add_child(shop_lamp)
	# Plakaty na ścianach i witryna z automatycznymi drzwiami.
	for px in [-9.0, -4.5, 4.5, 9.0]:
		box(world, POS_SHOP + Vector3(px, 4.4, -8.75), Vector3(3.2, 2.0, 0.06), mat(Color.from_hsv(absf(px) / 22.0, 0.75, 0.95), 0, 0.7), "PlakatSklepu")
	sign_label(world, POS_SHOP + Vector3(0, 5.6, -8.6), "PROMOCJE • CZĘŚCI • NARZĘDZIA", 72, Color(0.85, 0.15, 0.1))
	var shop_glass := mat(Color(0.6, 0.85, 0.95, 0.35), 0.5, 0.12)
	for wx in [-8.5, -5.5, 5.5, 8.5]:
		box(world, POS_SHOP + Vector3(wx, 2.4, 9.05), Vector3(2.7, 3.6, 0.07), shop_glass, "WitrynaSklepu")
	for sx in [-1.0, 1.0]:
		var sd := box(world, POS_SHOP + Vector3(sx * 0.85, 1.6, 9.05), Vector3(1.15, 3.2, 0.07), shop_glass, "DrzwiAutomatyczneSklepu")
		auto_doors.append({"node": sd, "closed_x": POS_SHOP.x + sx * 0.85, "open_x": POS_SHOP.x + sx * 1.95, "center": POS_SHOP + Vector3(0, 0, 9.05)})
	# Koszyki przy wejściu.
	for i in range(3):
		box(world, POS_SHOP + Vector3(3.2, 0.35 + float(i) * 0.32, 7.6), Vector3(0.62, 0.3, 0.45), mat(Color(0.9, 0.25, 0.15), 0.3, 0.6), "KoszykSklepowy")
	sign_label(world, POS_SHOP + Vector3(0, 7.6, 9.4), "🛒 SKLEP AUTO-CZĘŚCI", 190, Color(1, 0.9, 0.25))
	box(world, POS_SHOP + Vector3(0, 0.03, 13), Vector3(22, 0.06, 8), mat(Color(0.45, 0.45, 0.48), 0, 0.95), "ParkingSklepu")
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
		var base := POS_SHOP + Vector3(-9.6 + float(col) * 6.4, 0, -5.2 + float(row) * 7.6)
		# Regał: 3 półki.
		box(world, base + Vector3(0, 1.32, -0.44), Vector3(5.6, 2.64, 0.06), mat(Color(0.9, 0.9, 0.88), 0, 0.85), "PlecyRegalu")
		for lvl in range(3):
			box(world, base + Vector3(0, 0.45 + float(lvl) * 0.85, 0), Vector3(5.6, 0.08, 0.9), shelf_m, "Polka")
			# Szyna cenowa przyklejona do przedniej krawędzi półki.
			box(world, base + Vector3(0, 0.45 + float(lvl) * 0.85, 0.47), Vector3(5.6, 0.2, 0.04), mat(Color(1, 0.92, 0.55), 0, 0.6), "SzynaCenowa")
		for sx in [-1.0, 1.0]:
			box(world, base + Vector3(sx * 2.75, 1.3, 0), Vector3(0.1, 2.6, 0.9), shelf_m, "RegalBok")
		box(world, base + Vector3(0, 2.82, 0.3), Vector3(3.4, 0.44, 0.06), mat(Color(0.16, 0.3, 0.55), 0, 0.6), "TablicaDzialu")
		sign_label(world, base + Vector3(0, 2.82, 0.36), dept, 76, Color(1, 0.95, 0.6))
		colliders.append(Rect2(base.x - 2.9, base.z - 0.55, 5.8, 1.1))
		var dept_items: Array = by_dept.get(dept, [])
		for ii in range(dept_items.size()):
			var it: Dictionary = dept_items[ii]
			var lvl := ii % 3
			var slot := ii / 3
			var p := base + Vector3(-2.3 + float(slot) * 1.15, 0.72 + float(lvl) * 0.85, 0)
			var node := Node3D.new()
			node.position = p
			world.add_child(node)
			var c := Color.from_hsv(rng2.randf(), 0.65, 0.9)
			node.scale = Vector3.ONE * 1.18
			shop_item_visual(node, it, dept, c)
			# Etykieta ceny przyklejona do szyny cenowej półki (nie lewituje).
			box(node, Vector3(0, -0.27, 0.5), Vector3(0.78, 0.24, 0.03), mat(Color.WHITE, 0, 0.55), "EtykietaCeny")
			sign_label(node, Vector3(0, -0.27, 0.53), "%d zł" % int(it.get("cena", 0)), 64, Color(0.75, 0.05, 0.05))
			shop_shelf_items.append({"pos": p, "item": it, "node": node})
	# Kasa z kasjerem.
	var till := POS_SHOP + Vector3(8.6, 0, 6.6)
	box(world, till + Vector3(0, 0.55, 0), Vector3(2.6, 1.1, 1.0), mat(Color(0.92, 0.92, 0.9), 0.2, 0.6), "Kasa", Vector3.ZERO, true)
	box(world, till + Vector3(-0.4, 1.13, 0), Vector3(1.9, 0.06, 0.8), mat(Color(0.12, 0.12, 0.14), 0, 0.9), "TasmaKasy")
	box(world, till + Vector3(1.05, 1.45, -0.2), Vector3(0.5, 0.4, 0.06), mat(Color(0.1, 0.4, 0.7), 0, 0.3, 0.9), "MonitorKasy")
	sign_label(world, till + Vector3(0, 2.5, 0), "💳 KASA", 110, Color(0.5, 1, 0.6))
	var cashier := make_person(world, till + Vector3(0, 0, -1.1), Color(0.15, 0.6, 0.35))
	sign_label(cashier, Vector3(0, 2.25, 0), "Dzień dobry! Zapraszam do kasy 🙂", 52, Color.WHITE)
	interactables.append({"pos": till + Vector3(0, 0, 1.2), "radius": 2.6, "label": "E — kasa: zapłać za część", "action": "till"})
	interactables.append({"pos": POS_SHOP + Vector3(0, 0, 11.5), "radius": 4.5, "label": "E akcja — menu sklepu • F wsiądź/wysiądź", "action": "shop_menu"})

func shop_item_visual(node: Node3D, it: Dictionary, dept: String, c: Color) -> void:
	# Każda rzecz wygląda jak to, czym jest.
	var id := str(it.get("id", ""))
	var name_l := str(it.get("nazwa", "")).to_lower()
	var metal := mat(Color(0.55, 0.58, 0.63), 0.85, 0.35)
	var dark := mat(Color(0.1, 0.1, 0.12), 0.3, 0.8)
	if id.contains("telefon"):
		box(node, Vector3(0, 0, 0), Vector3(0.34, 0.5, 0.1), mat(Color(0.95, 0.95, 0.97), 0.2, 0.5), "PudelkoTelefonu")
		box(node, Vector3(0, 0.02, 0.06), Vector3(0.16, 0.34, 0.02), mat(Color(0.05, 0.05, 0.08), 0.5, 0.3), "TelefonNaPolce")
		box(node, Vector3(0, 0.02, 0.075), Vector3(0.14, 0.3, 0.008), mat(Color(0.15, 0.55, 0.9), 0, 0.3, 1.0), "EkranTelefonu")
	elif dept == "SILNIKI" or id.contains("silnik"):
		box(node, Vector3(0, -0.05, 0), Vector3(0.66, 0.42, 0.52), mat(Color(0.3, 0.32, 0.36), 0.8, 0.35), "BlokSilnika")
		box(node, Vector3(0, 0.26, 0), Vector3(0.5, 0.16, 0.42), mat(c, 0.5, 0.4), "PokrywaSilnika")
		for i in range(4):
			cyl(node, Vector3(-0.24 + float(i) * 0.16, 0.38, 0), 0.045, 0.1, dark, "SwiecaSilnika")
		cyl(node, Vector3(0.38, 0, 0), 0.14, 0.08, metal, "KoloPasowe", Vector3(0, 0, PI / 2.0))
	elif dept == "KOŁA I OPONY" or id.contains("opon") or id.contains("felg") or id.contains("kolo"):
		cyl(node, Vector3.ZERO, 0.32, 0.24, mat(Color(0.05, 0.05, 0.06), 0, 0.95), "OponaNaPolce", Vector3(PI / 2.0, 0, 0), 28)
		cyl(node, Vector3(0, 0, 0.1), 0.19, 0.05, mat(Color(0.82, 0.85, 0.9), 0.9, 0.22), "FelgaNaPolce", Vector3(PI / 2.0, 0, 0), 24)
		for i in range(5):
			var a := TAU * float(i) / 5.0
			box(node, Vector3(sin(a) * 0.1, cos(a) * 0.1, 0.13), Vector3(0.06, 0.2, 0.04), metal, "RamieFelgi", Vector3(0, 0, -a))
	elif dept == "HAMULCE" or id.contains("hamul") or id.contains("tarcz"):
		cyl(node, Vector3.ZERO, 0.27, 0.045, mat(Color(0.68, 0.7, 0.74), 0.95, 0.3), "TarczaHamulcowa", Vector3(PI / 2.0, 0, 0), 32)
		for i in range(8):
			var a := TAU * float(i) / 8.0
			cyl(node, Vector3(sin(a) * 0.19, cos(a) * 0.19, 0.03), 0.02, 0.02, dark, "OtworTarczy", Vector3(PI / 2.0, 0, 0), 10)
		box(node, Vector3(0.18, 0.16, 0.05), Vector3(0.14, 0.2, 0.1), mat(Color(0.85, 0.08, 0.08), 0.3, 0.4), "ZaciskHamulca")
	elif name_l.contains("fotel") or dept == "WNĘTRZE" and name_l.contains("siedz"):
		box(node, Vector3(0, -0.18, 0), Vector3(0.52, 0.15, 0.52), mat(c, 0, 0.85), "SiedziskoFotela")
		box(node, Vector3(0, 0.18, 0.24), Vector3(0.52, 0.62, 0.13), mat(c, 0, 0.85), "OparcieFotela")
		box(node, Vector3(0, 0.58, 0.27), Vector3(0.3, 0.17, 0.1), mat(c, 0, 0.85), "ZaglowekFotela")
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
	elif dept == "NARZĘDZIA":
		box(node, Vector3(0, -0.12, 0), Vector3(0.58, 0.3, 0.34), mat(Color(0.85, 0.2, 0.12), 0.3, 0.55), "SkrzynkaNarzedziowa")
		box(node, Vector3(0, 0.08, 0), Vector3(0.34, 0.07, 0.08), dark, "UchwytSkrzynki")
		for i in range(3):
			box(node, Vector3(-0.16 + float(i) * 0.16, 0.2, 0), Vector3(0.05, 0.26, 0.05), metal, "KluczNarzedzie", Vector3(0, 0, -0.3 + float(i) * 0.3))
	elif dept == "LAKIERY":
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
	elif dept == "KAROSERIE":
		box(node, Vector3(0, -0.12, 0), Vector3(0.72, 0.3, 0.42), mat(c, 0.85, 0.3), "KaroseriaNaPolce")
		box(node, Vector3(-0.05, 0.14, 0), Vector3(0.42, 0.24, 0.38), mat(Color(0.55, 0.8, 0.95, 0.5), 0.4, 0.15), "KabinaKaroserii")
	elif dept == "WNĘTRZE":
		box(node, Vector3(0, -0.15, 0), Vector3(0.55, 0.18, 0.45), mat(c, 0, 0.85), "ElementWnetrza")
		box(node, Vector3(0, 0.14, 0.18), Vector3(0.55, 0.45, 0.12), mat(c, 0, 0.85), "OparcieWnetrza")
	else:
		box(node, Vector3.ZERO, Vector3(0.52, 0.38, 0.44), mat(c, 0.4, 0.55), "CzescNaPolce")
		box(node, Vector3(0, 0, 0.23), Vector3(0.36, 0.22, 0.01), mat(Color.WHITE, 0, 0.6), "EtykietaCzesci")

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
	sign_label(world, counter + Vector3(0, 3.35, 0.42), "OKIENKO — POŻYCZKI", 76, Color(1, 0.98, 0.85))
	var banker := make_person(world, counter + Vector3(0, 0, -1.2), Color(0.15, 0.25, 0.55))
	sign_label(banker, Vector3(0, 2.25, 0), "Witam w banku! Pożyczka z umową i terminem.", 50, Color.WHITE)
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
	interactables.append({"pos": counter + Vector3(0, 0, 1.6), "radius": 3.0, "label": "E — lada banku: pożyczka / spłata", "action": "bank"})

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
	interactables.append({"pos": machine, "radius": 2.8, "label": "E — automat myjni: program i płatność kartą", "action": "carwash"})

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
		interactables.append({"pos": pump, "radius": 3.2, "label": "E — dystrybutor: chwyć pistolet i tankuj (6,50 zł/l)", "action": "fuel"})
	# Ładowarki EV z kablami i wtyczkami.
	for i in range(2):
		var chg := POS_STATION + Vector3(4.5 + float(i) * 6.0, 0, 0)
		box(world, chg + Vector3(0, 0.95, 0), Vector3(0.8, 1.9, 0.55), mat(Color(0.92, 0.94, 0.95), 0.4, 0.4), "LadowarkaEV", Vector3.ZERO, true)
		box(world, chg + Vector3(0, 1.45, -0.3), Vector3(0.55, 0.5, 0.04), mat(Color(0.05, 0.35, 0.2), 0, 0.3, 0.9), "EkranLadowarki")
		sign_label(world, chg + Vector3(0, 1.48, -0.36), "EV ⚡\n0 kWh", 52, Color(0.6, 1, 0.7), Vector3(0, PI, 0))
		box(world, chg + Vector3(-0.52, 1.1, 0), Vector3(0.16, 0.34, 0.22), mat(Color(0.15, 0.7, 0.3), 0.3, 0.5), "WtyczkaEV")
		cyl(world, chg + Vector3(-0.5, 0.55, 0), 0.035, 0.95, mat(Color(0.08, 0.08, 0.09), 0, 0.9), "KabelLadowarki", Vector3(0, 0, -0.15))
		interactables.append({"pos": chg, "radius": 3.2, "label": "E — ładowarka EV: podepnij kabel (1,80 zł/kWh)", "action": "charge"})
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
		var bubble := sign_label(npc, Vector3(0, 2.45, 0), "", 58, Color.WHITE)
		bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		bubble.pixel_size = 0.0032
		houses.append({"pos": pos, "door_pos": door_pos, "door_side": door_side, "neighbor": nb, "npc": npc, "bubble": bubble, "out": false, "door": door_pivot})
		interactables.append({"pos": door_pos, "radius": 2.4, "label": "E — zapukaj do drzwi: " + str(nb["imie"]), "action": "neighbor", "data": i})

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
	hud_money = hud_label(layer, Vector2(16, 8), 22, Color(1, 0.9, 0.35))
	hud_money.size = Vector2(900, 30)
	hud_goal = hud_label(layer, Vector2(16, 40), 18, Color(0.85, 0.95, 1))
	hud_goal.size = Vector2(900, 26)
	hud_message = hud_label(layer, Vector2(16, 74), 20, Color.WHITE)
	hud_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud_message.size = Vector2(580, 90)
	hud_tooltip = hud_label(layer, Vector2(0, 0), 22, Color(1, 0.95, 0.55))
	hud_tooltip.set_anchors_preset(Control.PRESET_CENTER)
	hud_tooltip.offset_left = -300
	hud_tooltip.offset_right = 300
	hud_tooltip.offset_top = 120
	hud_tooltip.offset_bottom = 190
	hud_tooltip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud_tooltip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_speed = hud_label(layer, Vector2.ZERO, 22, Color.WHITE)
	hud_speed.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hud_speed.offset_left = -190
	hud_speed.offset_right = 190
	hud_speed.offset_top = -158
	hud_speed.offset_bottom = -82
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
	hud_controls.offset_top = -28
	hud_controls.offset_bottom = -4
	hud_nav = hud_label(layer, Vector2.ZERO, 19, Color(0.65, 1, 0.75))
	hud_nav.set_anchors_preset(Control.PRESET_CENTER_TOP)
	hud_nav.offset_left = -260
	hud_nav.offset_right = 260
	hud_nav.offset_top = 168
	hud_nav.offset_bottom = 226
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
	minimap.offset_right = 146
	minimap.offset_top = -410
	minimap.offset_bottom = -278
	layer.add_child(minimap)
	minimap.draw.connect(draw_minimap)
	# Panel zadań z boku.
	var tasks_panel := PanelContainer.new()
	tasks_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tasks_panel.offset_left = -332
	tasks_panel.offset_right = -12
	tasks_panel.offset_top = 74
	tasks_panel.offset_bottom = 304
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
	var http := HTTPRequest.new()
	add_child(http)
	http.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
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
	if http.request(Updater.RELEASES_URL, headers) != OK and manual:
		show_message("Nie udało się sprawdzić aktualizacji (brak internetu?).")

func show_message(text: String) -> void:
	if hud_message:
		hud_message.text = text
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
		return "Samouczek 4/5: kup zadanie/przeróbkę w sklepie albo pracę u sąsiada (E przy drzwiach)"
	if task_reward_pending > 0:
		return "Samouczek 5/5: wsiądź (F), naciśnij J praca i odbierz nagrodę %d zł" % task_reward_pending
	return "Kontrakt: " + str(contract.get("nazwa", "—")) + " — w aucie naciśnij J praca"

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
	var kmh := absf(speed) * 3.6
	var gear_names := ["P", "R", "N", "D"]
	var electric: bool = Logic.CARS[car_id]["elektryk"]
	var energy := ("Bateria: %.0f%% • zasięg %.0f km" % [fuel, fuel * 3.2]) if electric else ("Paliwo: %.1f l • zasięg %.0f km" % [fuel, fuel * 12.0])
	hud_speed.visible = in_car
	hud_speed.text = "%.0f km/h  bieg %s • silnik %s\nlimit 50 • %s" % [
		kmh, gear_names[gear], "ON" if engine_on else "OFF (przycisk I)", energy]
	hud_controls.visible = not (touch_layer and touch_layer.visible)
	hud_controls.text = "W AUCE: I silnik • 1-4 / przyciski P R N D • W/GAZ jedź • S/HAMULEC hamuj (cofa tylko R) • A/D skręt • F wysiądź • E akcja • H pomoc tylko gdy zakopany/bez paliwa" if in_car else "PIESZO: WASD/strzałki chodzenie • E akcja • F wsiądź do auta • C zmień auto w garażu • J praca • N telefon • V widok"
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
	if build_stage >= 0 and build_stage < 17:
		lines.append("• Budowa auta od zera: etap %d/17 (E w garażu)" % (build_stage + 1))
	if tutorial_step > 2:
		lines.append("✓ Samouczek ukończony")
	lines.append("• Zarabiaj: zadania, sąsiedzi, kontrakty, sprzedaż auta")
	hud_tasks.text = "\n".join(lines)
	var panel := hud_tasks.get_parent() as Control
	if panel:
		panel.visible = tasks_visible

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
		elif Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			save_game()
			get_tree().quit()
		return
	if menu_open:
		return
	match key:
		KEY_V, KEY_F5:
			fpp = not fpp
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
			animate_part("hood")
		KEY_T:
			animate_part("trunk")
		KEY_G:
			
			if in_car:
				play_sound("horn")
			show_message("📯 BIIIIP!" if in_car else "Klakson działa tylko w aucie.")
		KEY_U:
			check_for_updates(true)
		KEY_N:
			toggle_phone()
		KEY_Q, KEY_Z:
			show_message("⬅ Kierunkowskaz lewy")
		KEY_X:
			show_message("➡ Kierunkowskaz prawy")
		KEY_B:
			show_message("Pasy bezpieczeństwa zapięte ✓")
		KEY_Y:
			show_message("Wycieraczki pracują.")
		KEY_R:
			# R nie jest już teleportem ani cofaniem — cofanie tylko bieg R + HAMULEC.
			show_message("Cofanie: w aucie wybierz bieg R (przycisk R / klawisz 2), potem przytrzymaj HAMULEC (S).")
	update_hud()

func set_gear(g: int) -> void:
	if not in_car:
		show_message("Biegi P R N D działają tylko w aucie. Wsiądź przyciskiem/klawiszem F.")
		return
	gear = g
	show_message("Bieg automatu: " + ["P (parkowanie)", "R (wsteczny)", "N (luz)", "D (jazda)"][g])
	if car.has("lever"):
		(car["lever"] as Node3D).rotation.x = -0.3 + float(g) * 0.2

func toggle_engine() -> void:
	if engine_on:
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
	show_message("Silnik odpalony! Teraz przycisk D (klawisz 4), potem przytrzymaj GAZ (W).")
	start_sequence("gauge_test", 0.9, {})

func animate_part(part: String) -> void:
	if car.has(part):
		var node := car[part] as Node3D
		var target := -0.85 if absf(node.rotation.x) < 0.1 else 0.0
		var tw := create_tween()
		tw.tween_property(node, "rotation:x", target, 0.6)

func toggle_enter_car() -> void:
	if sequence.get("kind", "") == "enter":
		return
	touch_held.clear()
	if in_car:
		if absf(speed) > 0.6:
			show_message("Najpierw zatrzymaj auto, potem wysiądź (F).")
			return
		start_sequence("enter", 1.2, {"exit": true})
	else:
		if player_pos.distance_to(car_pos) > 4.2:
			show_message("Podejdź bliżej auta, żeby wsiąść (F).")
			return
		start_sequence("enter", 1.2, {"exit": false})

func start_sequence(kind: String, dur: float, data: Dictionary) -> void:
	sequence = {"kind": kind, "t": 0.0, "dur": dur, "data": data}
	progress_bar.visible = true
	progress_bar.value = 0

func _process(delta: float) -> void:
	play_time += delta
	if message_timer > 0:
		message_timer -= delta
		if message_timer <= 0 and hud_message:
			hud_message.text = ""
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
	update_camera(delta)
	update_hover()
	save_timer += delta
	if save_timer > 12.0:
		save_timer = 0
		save_game()
	update_hud()

func drive(delta: float) -> void:
	var throttle := 0.0
	if held("gas", KEY_W) or Input.is_key_pressed(KEY_UP):
		throttle = 1.0
	if held("brake", KEY_S) or Input.is_key_pressed(KEY_DOWN):
		throttle = -1.0
	var steer_input := 0.0
	if held("left", KEY_A) or Input.is_key_pressed(KEY_LEFT):
		steer_input = 1.0
	if held("right", KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		steer_input = -1.0
	steer = lerpf(steer, steer_input * 0.55, delta * 7.0)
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
		if not engine_on:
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
	if engine_on and not stuck and fuel > 0:
		if gear == 3 and throttle > 0:
			speed += accel * delta * (1.0 - clampf(speed / vmax, 0.0, 1.0))
		elif gear == 1 and throttle < 0:
			# Cofanie TYLKO na R + hamulec/gaz wsteczny.
			speed -= accel * 0.62 * delta
		elif throttle < 0 and speed > 0:
			speed = move_toward(speed, 0.0, 10.0 * delta) # hamulec do przodu
		elif throttle > 0 and speed < 0:
			speed = move_toward(speed, 0.0, 10.0 * delta) # hamulec przy cofaniu
	if held("handbrake", KEY_SPACE):
		speed = move_toward(speed, 0, 16.0 * delta)
	# Opór toczenia/powietrza: mały i proporcjonalny, nie blokuje ruszania.
	var drag := (0.55 if in_zone != "" else 0.12) + absf(speed) * 0.018
	if throttle == 0.0 or not engine_on:
		speed = move_toward(speed, 0, drag * delta * 3.0)
	speed = clampf(speed, -9.0, vmax)
	if gear == 0:
		speed = move_toward(speed, 0, 24.0 * delta)
	if absf(speed) > 0.03:
		car_yaw += steer * speed * delta * 0.17
		var forward := Vector3(-sin(car_yaw), 0, -cos(car_yaw))
		var next := car_pos + forward * speed * delta
		if collides(next, 1.05):
			speed = 0.0
			show_message("💥 Uderzyłeś w przeszkodę! Cofnij biegiem R albo skręć.")
		else:
			odometer += absf(speed) * delta
			car_pos = next
			car_pos.x = clampf(car_pos.x, -128, 128)
			car_pos.z = clampf(car_pos.z, -92, 92)
		if engine_on:
			fuel = maxf(0.0, fuel - absf(speed) * delta * (0.004 if spec["elektryk"] else 0.006))
		if rng.randf() < delta * 0.004:
			car_dirty = true
	# Zaklinowanie w śniegu/błocie.
	if in_zone != "" and not stuck:
		if absf(speed) < 1.2:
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
		else:
			stuck_timer = 0
			if drive_hint_timer <= 0.0:
				show_message("Głęboki %s — jedź dalej, nie zatrzymuj się!" % ("śnieg" if in_zone == "snieg" else "błoto"))
				drive_hint_timer = 3.0
	else:
		stuck_timer = 0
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
		(car["steering"] as Node3D).rotation.z = -steer * 2.2
	# Wskazówki zegarów.
	var needles: Array = car.get("needles", [])
	if needles.size() >= 2:
		var kmh := absf(speed) * 3.6
		(needles[0] as Node3D).rotation.z = deg_to_rad(225.0 - clampf(kmh / 220.0, 0, 1) * 270.0)
		var rev := 0.12 + (absf(throttle) * 0.55 if engine_on else 0.0) + clampf(kmh / 160.0, 0, 0.3)
		(needles[1] as Node3D).rotation.z = deg_to_rad(225.0 - clampf(rev, 0, 1) * 270.0)
	player_pos = car_pos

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
	var move := Vector3.ZERO
	var forward := Vector3(-sin(player_yaw), 0, -cos(player_yaw))
	var right := Vector3(cos(player_yaw), 0, -sin(player_yaw))
	if held("walk_forward", KEY_W) or Input.is_key_pressed(KEY_UP):
		move += forward
	if held("walk_back", KEY_S) or Input.is_key_pressed(KEY_DOWN):
		move -= forward
	if held("walk_left", KEY_A) or Input.is_key_pressed(KEY_LEFT):
		move -= right
	if held("walk_right", KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		move += right
	if move.length() > 0.01:
		move = move.normalized() * (7.5 if Input.is_key_pressed(KEY_SHIFT) else 4.6) * delta
		var next := player_pos + move
		if not collides(next, 0.42):
			player_pos = next
			player_pos.x = clampf(player_pos.x, -128, 128)
			player_pos.z = clampf(player_pos.z, -92, 92)
	if move.length() > 0.01:
		walk_anim_t += delta * 9.0
	for arm_name in ["RekaL", "RekaR"]:
		var arm := player.get_node_or_null(arm_name) as Node3D
		if arm and carried_item.is_empty():
			arm.rotation.x = sin(walk_anim_t) * (0.65 if arm_name == "RekaL" else -0.65)
	player.position = player_pos + Vector3(0, absf(sin(walk_anim_t)) * 0.05 if move.length() > 0.01 else 0.0, 0)
	player.rotation.y = player_yaw + PI
	player.visible = not fpp
	if carried_node:
		carried_node.global_position = player_pos + forward * 0.62 + Vector3(0, 1.02, 0)
		carried_node.rotation.y = player_yaw

func update_camera(_delta: float) -> void:
	if shot_mode:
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
			var back := Vector3(sin(car_yaw), 0, cos(car_yaw))
			camera.global_position = car_pos + back * 9.5 + Vector3(0, 4.2, 0)
			camera.look_at(car_pos + Vector3(0, 1.0, 0), Vector3.UP)
	else:
		if fpp:
			camera.global_position = player_pos + Vector3(0, 1.62, 0)
			camera.rotation = Vector3(pitch, player_yaw, 0)
		else:
			var back := Vector3(sin(player_yaw), 0, cos(player_yaw))
			camera.global_position = player_pos + back * 6.0 + Vector3(0, 3.0, 0)
			camera.look_at(player_pos + Vector3(0, 1.2, 0), Vector3.UP)

func update_hover() -> void:
	hover_item = {}
	var text := ""
	if not in_car and not menu_open:
		var best := 3.2
		for entry in shop_shelf_items:
			var d: float = player_pos.distance_to(entry["pos"])
			if d < best:
				best = d
				hover_item = entry
		if not hover_item.is_empty():
			var it: Dictionary = hover_item["item"]
			text = "%s\n%d zł • dział %s • %s\nE — weź z półki" % [str(it.get("nazwa", "")), int(it.get("cena", 0)), str(it.get("dzial", "")), str(it.get("pasuje", ""))]
		else:
			var near := nearest_interactable()
			if not near.is_empty():
				text = str(near.get("label", ""))
	elif in_car and stuck:
		text = "Zakopany! E — odkop łopatą (%d/4), H — pomoc drogowa" % dig_count
	hud_tooltip.text = text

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
	if stuck and in_car:
		dig_out()
		return
	if not in_car and not hover_item.is_empty() and carried_item.is_empty():
		take_from_shelf(hover_item)
		return
	var near := nearest_interactable()
	if in_car and not near.is_empty() and not ["garage", "shop_menu"].has(str(near.get("action", ""))):
		show_message("Tu działasz pieszo: zatrzymaj auto, wysiądź przyciskiem/klawiszem F, potem E akcja.")
		return
	if near.is_empty():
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
		show_message("Odkopany! Jedź dalej i omijaj głęboki śnieg/błoto.")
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
	show_message("Pomoc drogowa: auto stoi na drodze, dolano paliwa/doładowano. Koszt 250 zł. Silnik I, potem bieg D.")
	refresh_touch_controls()

func change_car() -> void:
	if car_pos.distance_to(POS_GARAGE) > 16.0:
		show_message("Auto zmienisz tylko w garażu: podejdź pieszo do garażu i naciśnij przycisk C zmień auto.")
		return
	if owned_cars.size() < 2:
		show_message("Masz tylko jedno auto, więc C nic nie zmieni. Kup lepsze w sklepie albo zbuduj od zera, potem C w garażu.")
		return
	var idx := owned_cars.find(car_id)
	car_id = str(owned_cars[(idx + 1) % owned_cars.size()])
	fuel = maxf(fuel, 30.0)
	spawn_car()
	show_message("Zmieniono auto na: " + str(Logic.CARS[car_id]["nazwa"]))

func take_from_shelf(entry: Dictionary) -> void:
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
		fuel = 80.0
		spawn_car()
		show_message("Kupiono auto: %s! Stoi pod sklepem, wsiadaj (F)." % str(Logic.CARS[new_car]["nazwa"]))
		car_pos = POS_SHOP + Vector3(0, 0, 14)
		car_root.position = car_pos
	elif id == "naprawa_silnika":
		engine_fixed = true
		show_message("Silnik grata naprawiony: odpala od razu i nie gaśnie.")
	elif id == "blacharka":
		body_fixed = true
		car_rust = false
		spawn_car()
		show_message("Blacharka i lakier: rdza i wgniecenia zniknęły!")
	elif id == "mocniejszy_silnik":
		upgrades["silnik"] = true
		show_message("Mocniejszy silnik zamontowany!")
	elif id == "nowe_opony":
		upgrades["opony"] = true
		show_message("Nowe opony: trudniej się zakopać.")
	elif id == "telefon":
		has_phone = true
		show_message("Kupiono telefon! Naciśnij przycisk 📱 navi (klawisz N): położysz telefon na uchwycie albo weźmiesz w rękę.")
		start_sequence("phone", 1.6, {})
	elif id == "lakierowanie":
		paint_menu()
		return
	else:
		parts_owned.append(id)
		show_message("Kupiono: " + str(it["nazwa"]) + ". Część czeka w garażu.")
	update_hud()

func paint_menu() -> void:
	open_menu("🎨 Lakierowanie auta — 1800 zł (z myciem)")
	for color_name in COLORS.keys():
		var cn: String = color_name
		menu_button("Pomaluj na kolor: " + cn, func() -> void:
			if money < 1800:
				show_message("Za mało kasy na lakierowanie (1800 zł).")
				return
			add_money(-1800)
			car_color_name = cn
			car_dirty = false
			spawn_car()
			close_menu()
			show_message("Auto pomalowane na kolor %s i umyte!" % cn))
	menu_button("Zamknij", close_menu)

func buy_item(it: Dictionary) -> void:
	var price := int(it.get("cena", 0))
	if money < price:
		show_message("Za mało kasy: %s kosztuje %d zł, masz %d zł. Zarób u sąsiadów albo weź pożyczkę w banku." % [str(it["nazwa"]), price, money])
		return
	add_money(-price)
	grant_item(it)

func shop_menu() -> void:
	open_menu("🛒 Sklep auto-części")
	menu_text("Kasa: %d zł. Możesz też wejść pieszo do hali, brać części z półek (nazwa po najechaniu) i płacić przy kasie." % money)
	menu_button("🧰 Stół, narzędzia i ulepszenia", func() -> void: shop_list_menu("narzedzia"))
	menu_button("🚗 Auta do kupienia", func() -> void: shop_list_menu("auta"))
	menu_button("🛠️ Przeróbki 100+ (katalog)", func() -> void: conversions_menu(""))
	menu_button("🏗️ Budowa auta od zera (części)", func() -> void: build_parts_menu())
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
			menu_button("%s — %d zł (%s)" % [str(spec["nazwa"]), int(spec["cena"]), str(spec["opis"])], func() -> void: buy_item(item); close_menu())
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
			menu_button("%s — %d zł" % [str(item["nazwa"]), int(item["cena"])], func() -> void: buy_item(item))
		for key in Logic.TOOLS.keys():
			if tools_owned.has(key):
				continue
			var tool: Dictionary = Logic.TOOLS[key]
			var item := {"id": "narzedzie_" + str(key), "nazwa": str(tool["nazwa"]), "cena": int(tool["cena"])}
			menu_button("🧰 %s — %d zł" % [str(tool["nazwa"]), int(tool["cena"])], func() -> void: buy_item(item))
	menu_button("⬅ Wróć", shop_menu)
	menu_button("Zamknij", close_menu)

func conversions_menu(filter: String) -> void:
	open_menu("🛠️ Katalog przeróbek (144 opcje)")
	menu_text("Wybierz przeróbkę, kup część i zamontuj ją w garażu narzędziami. Potem pracuj nią (J) albo sprzedaj auto drożej.")
	for cat in ["Wszystkie", "Praca", "Sport", "Wygląd", "Teren"]:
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

func buy_conversion(conv: Dictionary) -> void:
	if level < int(conv.get("poziom", 1)):
		show_message("Za niski poziom: przeróbka wymaga poziomu %d." % int(conv["poziom"]))
		return
	if money < int(conv["cena"]):
		show_message("Za mało kasy na przeróbkę %s (%d zł)." % [str(conv["nazwa"]), int(conv["cena"])])
		return
	add_money(-int(conv["cena"]))
	parts_owned.append("przerobka:" + str(conv["id"]))
	show_message("Kupiono część: %s. Jedź do garażu i zamontuj ją (E → montaż)." % str(conv["nazwa"]))
	close_menu()

func build_parts_menu() -> void:
	open_menu("🏗️ Budowa auta od zera — części")
	menu_text("Kup części, potem w garażu składaj auto etapami (E). Etap: %s" % ("nie zaczęto" if build_stage < 0 else "%d/17" % (build_stage + 1)))
	for part in Logic.build_parts():
		var item: Dictionary = part
		var owned := parts_owned.has(str(item["id"]))
		menu_button("%s%s — %d zł (dział %s)" % ["✓ " if owned else "", str(item["nazwa"]), int(item["cena"]), str(item["dzial"])],
			func() -> void:
				if not parts_owned.has(str(item["id"])):
					buy_item({"id": str(item["id"]), "nazwa": str(item["nazwa"]), "cena": int(item["cena"])}))
	menu_button("⬅ Wróć", shop_menu)
	menu_button("Zamknij", close_menu)

func till_menu() -> void:
	if carried_item.is_empty():
		show_message("Kasjer: „Dzień dobry! Weź najpierw część z półki, a potem zapłać tutaj.”")
		return
	var it := carried_item
	open_menu("💳 Kasa")
	menu_text("Kasjer: „%s — %d zł. Karta czy gotówka?”" % [str(it["nazwa"]), int(it["cena"])])
	menu_button("💳 Płacę kartą", func() -> void: pay_at_till(it, "kartą"))
	menu_button("💵 Płacę gotówką", func() -> void: pay_at_till(it, "gotówką"))
	menu_button("Zamknij (nie płacę)", close_menu)

func pay_at_till(it: Dictionary, how: String) -> void:
	if money < int(it["cena"]):
		show_message("Za mało kasy przy kasie (%d zł). Odłóż część albo zarób więcej." % int(it["cena"]))
		close_menu()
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
	if has_table and not table_placed:
		table_placed = true
		tutorial_step = 3
		refresh_garage_table()
		show_message("Stół warsztatowy postawiony w garażu! Wybierz zadanie z listy po prawej.")
		add_xp(50)
	open_menu("🔧 Garaż CarEdit")
	menu_text("Auto: %s • narzędzia: %d • przeróbka: %s" % [str(Logic.CARS[car_id]["nazwa"]), tools_owned.size(), conversion_name if conversion_name != "" else "brak"])
	menu_button("🛠️ Montuj kupioną przeróbkę / część", mount_menu)
	menu_button("🏗️ Buduj auto od zera (etap %s)" % ("—" if build_stage < 0 else "%d/17" % (build_stage + 1)), build_step)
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
		menu_button("Montuj: " + pid, func() -> void: mount_stage(pid, 0))
	menu_button("Zamknij", close_menu)

func mount_stage(part_id: String, stage: int) -> void:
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
			conversion_name = kind
			task_reward_pending = {"plug": 1600, "neony": 1050, "opony_terenowe": 1900}.get(kind, 800)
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
	var parts: Array = Logic.build_parts()
	if build_stage < 0:
		build_stage = 0
	if build_stage >= parts.size():
		show_message("Auto od zera jest zbudowane! W garażu naciśnij przycisk C zmień auto.")
		return
	var part: Dictionary = parts[build_stage]
	if not parts_owned.has(str(part["id"])):
		show_message("Etap %d: potrzebujesz części „%s” (%d zł) — kup ją w sklepie, zakładka Budowa od zera." % [build_stage + 1, str(part["nazwa"]), int(part["cena"])])
		return
	var tool := str(part.get("narzedzie", "klucze"))
	if not tools_owned.has(tool) and Logic.TOOLS.has(tool):
		show_message("Do tego etapu trzeba narzędzia: %s." % str(Logic.TOOLS[tool]["nazwa"]))
		return
	parts_owned.erase(str(part["id"]))
	build_stage += 1
	start_sequence("build", 1.4, {})
	refresh_build_car()
	if build_stage >= parts.size():
		if not owned_cars.has("zbudowane"):
			owned_cars.append("zbudowane")
		add_xp(400)
		show_message("🎉 Auto od zera odpala! W garażu naciśnij przycisk C zmień auto.")
	else:
		show_message("Zamontowano: %s. Etap %d/17 — naciskaj E w garażu dalej." % [str(part["nazwa"]), build_stage])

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
	if build_stage < 8:
		for w in built["wheels"]:
			(w as Node3D).visible = false

func bank_menu() -> void:
	open_menu("🏦 Bank — pożyczka jak w IRL")
	if not loan.is_empty():
		menu_text("Masz pożyczkę: do spłaty %d zł, rata %d zł co dzień gry, termin za %d dni gry." % [int(loan["left"]), int(loan["rata"]), int(loan["days_left"])])
		menu_button("Spłać ratę %d zł" % int(loan["rata"]), func() -> void: repay_loan(int(loan["rata"])))
		menu_button("Spłać całość %d zł" % int(loan["left"]), func() -> void: repay_loan(int(loan["left"])))
	else:
		menu_text("Zdolność kredytowa na poziomie %d: do %d zł. Oprocentowanie 10%% łącznie, termin 7 dni gry (dzień = 3 minuty)." % [level, Logic.loan_limit(level)])
		for amount in [1000, 3000, 5000]:
			var a: int = amount
			menu_button("Pożyczka %d zł (oddajesz %d zł)" % [a, Logic.loan_total(a)], func() -> void: loan_contract(a))
	menu_button("Zamknij", close_menu)

func loan_contract(amount: int) -> void:
	if amount > Logic.loan_limit(level):
		show_message("Bank: za mała zdolność kredytowa. Na poziomie %d możesz pożyczyć do %d zł." % [level, Logic.loan_limit(level)])
		return
	open_menu("📄 Umowa pożyczki")
	menu_text("Kwota: %d zł\nKoszt z oprocentowaniem 10%%: %d zł\nRata co dzień gry: %d zł\nTermin spłaty: 7 dni gry\nPo terminie: odsetki karne +2%% dziennie i bank zabiera kasę z konta." % [amount, Logic.loan_total(amount), Logic.loan_total(amount) / 7])
	menu_button("✍️ Podpisz umowę", func() -> void:
		loan = {"left": Logic.loan_total(amount), "rata": maxi(1, Logic.loan_total(amount) / 7), "days_left": 7}
		add_money(amount)
		close_menu()
		show_message("Pożyczka %d zł na koncie! Spłacaj w banku przed terminem." % amount))
	menu_button("Nie, rezygnuję", bank_menu)

func repay_loan(amount: int) -> void:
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
	if true:
		loan["days_left"] = int(loan["days_left"]) - 1
		if int(loan["days_left"]) < 0:
			var penalty := int(float(int(loan["left"])) * 0.02) + 10
			loan["left"] = int(loan["left"]) + penalty
			var seized := mini(money, int(loan["rata"]))
			money -= seized
			loan["left"] = maxi(0, int(loan["left"]) - seized)
			show_message("⏰ Po terminie pożyczki! Odsetki karne +%d zł, bank zabrał z konta %d zł." % [penalty, seized])
			if int(loan["left"]) <= 0:
				loan = {}
		else:
			show_message("Nowy dzień gry. Do terminu pożyczki zostało %d dni." % int(loan["days_left"]))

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
	if money < price:
		show_message("Za mało kasy na myjnię (%d zł)." % price)
		return
	add_money(-price)
	close_menu()
	start_sequence("wash", 4.0, {"how": how})
	show_message("Przyłóż kartę… płatność %s zaakceptowana! Szczotki i piana myją auto…" % how)

func start_fuel(electric_charger: bool) -> void:
	var is_electric: bool = Logic.CARS[car_id]["elektryk"]
	if electric_charger and not is_electric:
		show_message("To ładowarka EV — twój grat tankuje benzynę przy dystrybutorze obok.")
		return
	if not electric_charger and is_electric:
		show_message("Elektryk nie tankuje benzyny — podepnij kabel ładowarki EV obok.")
		return
	if car_pos.distance_to(POS_STATION) > 24.0:
		show_message("Najpierw podjedź autem pod dystrybutor/ładowarkę.")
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
	start_sequence("charge" if electric_charger else "fuel", 5.0, {"amount": amount, "price": int(amount * price_per), "electric": electric_charger})
	show_message("Chwytasz %s, %s… licznik rośnie: %.1f %s za %d zł." % [
		"wtyczkę kabla" if electric_charger else "pistolet z wężem",
		"wpinasz do gniazda auta, dioda ładowania świeci" if electric_charger else "klapka wlewu się otwiera, pistolet wchodzi do wlewu",
		amount, "kWh" if electric_charger else "l", int(amount * price_per)])

func neighbor_knock(idx: int) -> void:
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
		close_menu())

func neighbor_buy(idx: int) -> void:
	close_menu()
	var nb: Dictionary = houses[idx]["neighbor"]
	if sold_to.has(str(nb["imie"])):
		neighbor_say(idx, "Już kupiłem od ciebie auto, dziękuję!")
		return
	neighbor_say(idx, "Pokaż auto… chodzę wokół i oglądam: kolor, czystość, wyposażenie, cena.")
	start_sequence("inspect", 3.0, {"idx": idx})

func finish_neighbor_buy(idx: int) -> void:
	var nb: Dictionary = houses[idx]["neighbor"]
	var price := Logic.sale_price(car_id, not car_dirty, car_color_name == str(nb["kolor"]),
		(1400 if upgrades.get("silnik", false) else 0) + (900 if upgrades.get("opony_terenowe", false) else 0) + (600 if conversion_id != "" else 0))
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
	fuel = 40.0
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
		neighbor_say(idx, "Dziś nie mam pracy, przyjdź później.")
	update_hud()

func neighbor_donation(idx: int) -> void:
	close_menu()
	var nb: Dictionary = houses[idx]["neighbor"]
	var state: Dictionary = neighbor_state.get(str(nb["imie"]), {})
	if float(state.get("donation_refused_until", 0)) > play_time:
		neighbor_say(idx, "Przecież ci %s, że nie!" % ("mówiłem" if str(nb["plec"]) == "m" else "mówiłam"))
		return
	if rng.randf() < 0.05:
		var amount := rng.randi_range(20, 100)
		add_money(amount)
		neighbor_say(idx, "No dobrze, masz %d zł. Tylko nikomu nie mów!" % amount)
	else:
		state["donation_refused_until"] = play_time + 420.0 # 7 minut pamięci odmowy
		neighbor_state[str(nb["imie"])] = state
		neighbor_say(idx, "Nie dam, sam ledwo wiążę koniec z końcem.")

func do_work() -> void:
	if sequence.get("kind", "") != "":
		return
	if not neighbor_job.is_empty():
		var idx := int(neighbor_job.get("idx", -1))
		if idx >= 0 and idx < houses.size() and (player_pos if not in_car else car_pos).distance_to(houses[idx]["door_pos"]) > 7.0:
			show_message("Praca jest przy domu sąsiada — jedź tam według nawigacji, wysiądź (F) i naciśnij J praca.")
			return
		var tool := str(neighbor_job.get("tool", ""))
		if tool != "" and not tools_owned.has(tool):
			show_message("Do tej pracy trzeba: %s (kup w sklepie)." % str(Logic.TOOLS[tool]["nazwa"]))
			return
		start_sequence("job", 2.5, {})
		return
	if conversion_name != "" or upgrades.get("plug", false):
		if not in_car:
			show_message("Praca przeróbką: wsiądź do auta (F), potem naciśnij J praca.")
			return
		start_sequence("conversion_work", 3.0, {})
		return
	if not contract.is_empty():
		if not in_car:
			show_message("Kontrakt wykonasz autem: wsiądź (F), potem naciśnij J praca.")
			return
		start_sequence("contract", 3.0, {})
		return
	show_message("Brak pracy. Zapytaj sąsiada o pracę albo zamontuj przeróbkę.")

func update_police(delta: float) -> void:
	police_cooldown = maxf(0.0, police_cooldown - delta)
	if chase:
		# Pościg po kradzieży: radiowóz jedzie za graczem.
		var target := car_pos if in_car else player_pos
		var dir := (target - police_pos)
		dir.y = 0
		var dist := dir.length()
		if dist > 0.1:
			police_pos += dir.normalized() * minf(dist, (13.0 + float(wanted) * 2.0) * delta)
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
	if not carried_item.is_empty() and not chase and player_pos.distance_to(POS_SHOP) > 17.0 and not in_car:
		chase = true
		chase_timer = 26.0
		wanted += 1
		show_message("🚨 ALARM! Ukradłeś część ze sklepu — policja cię ściga! Uciekaj albo złapie cię komornik!")

func bailiff_seize() -> void:
	var stolen_value := int(carried_item.get("cena", 300))
	var total := stolen_value + 300
	carried_item = {}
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
	while total > 0 and not tools_owned.is_empty():
		var key: String = tools_owned.keys()[0]
		taken.append(str(Logic.TOOLS[key]["nazwa"]))
		total -= int(Logic.TOOLS[key]["cena"])
		tools_owned.erase(key)
	while total > 0 and not parts_owned.is_empty():
		taken.append(str(parts_owned[0]))
		total -= 200
		parts_owned.remove_at(0)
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
	elif kind == "enter":
		# Postać widoczna: podchodzi do drzwi i siada / wysiada.
		player.visible = true
		var door_world := car_pos + Vector3(-1.5, 0, 0).rotated(Vector3.UP, car_yaw)
		var seat_world := car_pos + Vector3(-0.39, 0, 0.45).rotated(Vector3.UP, car_yaw)
		var from := seat_world if data.get("exit", false) else door_world
		var to := door_world if data.get("exit", false) else seat_world
		player.position = from.lerp(to, k) + Vector3(0, sin(k * PI) * 0.12, 0)
		player.rotation.y = car_yaw + PI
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
		"enter":
			if data.get("exit", false):
				in_car = false
				player_pos = car_pos + Vector3(-2.4, 0, 0).rotated(Vector3.UP, car_yaw)
				player_yaw = car_yaw
				player.visible = not fpp
				show_message("Wysiadłeś. Teraz masz strzałki chodzenia, E akcja i F wsiądź. Kontrolki auta zniknęły.")
			else:
				in_car = true
				player.visible = false
				player_yaw = 0
				show_message("Siedzisz za kierownicą. I silnik, przycisk D, potem przytrzymaj GAZ.")
			touch_held.clear()
			refresh_touch_controls()
		"wash":
			car_dirty = false
			spawn_car()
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
			contract = Logic.make_contract(rng, level)
		"bailiff":
			bailiff_root.visible = false
	update_hud()

func is_night() -> bool:
	return time_of_day < 6.5 or time_of_day > 19.5

func update_day_night(delta: float) -> void:
	var prev := time_of_day
	time_of_day = fmod(time_of_day + delta * 24.0 / 240.0, 24.0)
	if prev < 7.0 and time_of_day >= 7.0:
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
		return {"pos": POS_SHOP + Vector3(0, 0, 12), "nazwa": "Sklep auto-części"}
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
	}
	var f := FileAccess.open("user://caredit_save.json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))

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
	money = int(d.get("money", money))
	debt = int(d.get("debt", 0))
	level = int(d.get("level", 1))
	xp = int(d.get("xp", 0))
	for t in d.get("tools", []):
		tools_owned[str(t)] = true
	has_table = bool(d.get("has_table", false))
	table_placed = bool(d.get("table_placed", false))
	table_pro = bool(d.get("table_pro", false))
	tutorial_step = int(d.get("tutorial_step", 0))
	car_id = str(d.get("car_id", "golfik"))
	owned_cars = d.get("owned_cars", ["golfik"])
	car_color_name = str(d.get("car_color_name", "szary"))
	car_dirty = bool(d.get("car_dirty", true))
	engine_fixed = bool(d.get("engine_fixed", false))
	body_fixed = bool(d.get("body_fixed", false))
	upgrades = d.get("upgrades", upgrades)
	conversion_id = str(d.get("conversion_id", ""))
	conversion_name = str(d.get("conversion_name", ""))
	fuel = float(d.get("fuel", 18.0))
	loan = d.get("loan", {})
	build_stage = int(d.get("build_stage", -1))
	parts_owned = d.get("parts_owned", [])
	sold_to = d.get("sold_to", [])
	wanted = int(d.get("wanted", 0))
	has_phone = bool(d.get("has_phone", false))
	task_reward_pending = int(d.get("task_reward_pending", 0))
	car_rust = not body_fixed

func run_self_test() -> void:
	var ok := true
	ok = ok and Logic.conversions().size() >= 100
	ok = ok and Logic.build_parts().size() == 17
	ok = ok and Logic.NEIGHBORS.size() == 12
	ok = ok and Logic.fine_for_speed(80.0) == 400
	ok = ok and Logic.loan_total(1000) == 1100
	ok = ok and shop_shelf_items.size() >= 32
	ok = ok and houses.size() == 12
	ok = ok and Updater.self_test()
	# Ścieżka gracza: silnik -> D -> GAZ rusza, HAMULEC zatrzymuje, R cofa.
	in_car = true
	engine_on = true
	gear = 3
	speed = 0.0
	car_pos = Vector3(0, 0, 0)
	car_yaw = 0.0
	touch_held = {"gas": true}
	for i in range(30):
		drive(1.0 / 30.0)
	ok = ok and speed > 2.0 and car_pos.z < -0.5
	touch_held = {"brake": true}
	for i in range(60):
		drive(1.0 / 30.0)
	ok = ok and absf(speed) < 0.2
	gear = 1
	for i in range(30):
		drive(1.0 / 30.0)
	ok = ok and speed < -1.0
	# H bez potrzeby: bez opłaty i bez przesunięcia auta.
	speed = 0.0
	gear = 0
	stuck = false
	fuel = 18.0
	var money_before := money
	var pos_before := car_pos
	roadside_help()
	ok = ok and money == money_before and car_pos == pos_before
	# Kontrolki zależne od stanu.
	show_touch = true
	touch_layer.visible = true
	in_car = false
	refresh_touch_controls()
	var foot_ok := true
	var car_hidden := true
	for entry in touch_buttons:
		var b := entry["button"] as Button
		if str(entry["group"]) == "car" and b.visible:
			car_hidden = false
		if str(entry["group"]) == "foot" and not b.visible:
			foot_ok = false
	ok = ok and foot_ok and car_hidden
	in_car = true
	refresh_touch_controls()
	for entry in touch_buttons:
		var b2 := entry["button"] as Button
		if str(entry["group"]) == "foot" and b2.visible:
			ok = false
	touch_held.clear()
	# Ścieżka zarabiania: zestaw startowy -> stół -> zadanie -> montaż -> nagroda J.
	money = 1000
	has_table = false
	table_placed = false
	tools_owned.clear()
	parts_owned.clear()
	conversion_name = ""
	task_reward_pending = 0
	buy_item({"id": "zestaw_startowy", "nazwa": "Zestaw", "cena": 650})
	ok = ok and money == 350 and has_table and tools_owned.size() >= 10
	garage_menu()
	close_menu()
	ok = ok and table_placed
	money += 1000
	parts_owned.append("zadanie:neony")
	for stage in range(8):
		mount_stage("zadanie:neony", stage)
	close_menu()
	ok = ok and conversion_name == "neony" and task_reward_pending == 1050
	in_car = true
	sequence = {}
	var money_before_work := money
	do_work()
	ok = ok and str(sequence.get("kind", "")) == "conversion_work"
	update_sequence(3.1)
	ok = ok and money > money_before_work + 1050 and task_reward_pending == 0
	print("CarEdit self-test: ", "OK" if ok else "FAIL",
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
			player_pos = POS_SHOP + Vector3(0, 0, 7.5)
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
			player_pos = POS_SHOP + Vector3(0, 0, 13)
			player_yaw = 0.0
			show_touch = true
			refresh_touch_controls()
			refresh_touch_controls()
			shot_mode = false
		"menu":
			in_car = false
			fpp = true
			player_pos = POS_SHOP + Vector3(0, 0, 13)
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
	await get_tree().create_timer(1.2).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := "user://podglad-" + which + ".png"
	img.save_png(path)
	print("Zrzut zapisany: ", ProjectSettings.globalize_path(path))
	get_tree().quit(0)
