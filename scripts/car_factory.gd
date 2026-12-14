class_name CarFactory
extends RefCounted
## Proceduralne, szczegółowe modele aut budowane kodem (bez plików .blend).
## Auto patrzy w stronę -Z (przód na -Z), kierowca po lewej (x ujemne).
## Sylwetka budowana jest z profilu bocznego (maska opada, klin, nadkola
## wycięte w panelach bocznych), więc koła są widoczne i równo z błotnikami,
## a z tyłu widać tylną szybę, klapę i detalowane światła.

static func mat(color: Color, metallic: float = 0.0, roughness: float = 0.6, emission: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	m.metallic_specular = 0.35
	if color.a < 0.999:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	return m

static func paint_mat(color: Color, dirty: bool, rust: bool) -> StandardMaterial3D:
	# Lakier metaliczny z warstwą clearcoat — odbija otoczenie jak prawdziwy.
	var c := color.darkened(0.16) if dirty else color
	if rust:
		c = c.lerp(Color(0.55, 0.5, 0.45), 0.18) # wyblakły lakier grata
	var m := mat(c, 0.38 if not rust else 0.12, 0.62 if dirty else (0.55 if rust else 0.3))
	m.clearcoat_enabled = true
	m.clearcoat = 0.25 if (dirty or rust) else 0.85
	m.clearcoat_roughness = 0.5 if (dirty or rust) else 0.18
	return m

static func box(parent: Node3D, pos: Vector3, size: Vector3, material: Material, node_name: String = "Box", rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi

static func cyl(parent: Node3D, pos: Vector3, radius: float, height: float, material: Material, node_name: String = "Cyl", rot: Vector3 = Vector3.ZERO, sides: int = 24, top_radius: float = -1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius if top_radius < 0.0 else top_radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = sides
	mesh.material = material
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi

static func sphere(parent: Node3D, pos: Vector3, radius: float, material: Material, node_name: String = "Sphere", scale_v: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 20
	mesh.rings = 12
	mesh.material = material
	mi.mesh = mesh
	mi.position = pos
	mi.scale = scale_v
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi

static func torus(parent: Node3D, pos: Vector3, inner_r: float, outer_r: float, material: Material, node_name: String = "Torus", rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner_r
	mesh.outer_radius = outer_r
	mesh.rings = 36
	mesh.ring_segments = 12
	mesh.material = material
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi

static func label(parent: Node3D, pos: Vector3, text: String, size: int = 64, color: Color = Color.WHITE, rot: Vector3 = Vector3.ZERO, pixel: float = -1.0) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = pixel if pixel > 0.0 else (0.0042 if size >= 80 else 0.0018)
	l.modulate = color
	l.outline_size = 6
	l.outline_modulate = Color(0, 0, 0, 0.85)
	l.position = pos
	l.rotation = rot
	l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	l.no_depth_test = false
	l.double_sided = false
	parent.add_child(l)
	return l

## Pochylony panel w płaszczyźnie YZ (maska, szyby, klapa): od (z1,y1) do (z2,y2).
static func slope(parent: Node3D, x: float, width: float, z1: float, y1: float, z2: float, y2: float, thick: float, material: Material, node_name: String) -> MeshInstance3D:
	var dz := z2 - z1
	var dy := y2 - y1
	var len := sqrt(dz * dz + dy * dy)
	return box(parent, Vector3(x, (y1 + y2) / 2.0, (z1 + z2) / 2.0), Vector3(width, thick, len + thick * 0.6), material, node_name, Vector3(-atan2(dy, dz), 0, 0))

## Belka (słupek, ramię, pasek) między dwoma punktami, przekrój sx × sy.
static func beam(parent: Node3D, a: Vector3, b: Vector3, sx: float, sy: float, material: Material, node_name: String) -> MeshInstance3D:
	var dir := b - a
	var len := dir.length()
	var mi := box(parent, (a + b) / 2.0, Vector3(sx, sy, len), material, node_name)
	var up := Vector3.UP
	if absf(dir.normalized().dot(up)) > 0.95:
		up = Vector3.RIGHT
	mi.transform = Transform3D(Basis.looking_at(dir.normalized(), up), (a + b) / 2.0)
	return mi

## Walec między dwoma punktami (wąż, antena, drążek, wydech).
static func rod(parent: Node3D, a: Vector3, b: Vector3, radius: float, material: Material, node_name: String, sides: int = 12) -> MeshInstance3D:
	var dir := b - a
	var mi := cyl(parent, (a + b) / 2.0, radius, dir.length(), material, node_name, Vector3.ZERO, sides)
	mi.transform = Transform3D(Basis(Quaternion(Vector3.UP, dir.normalized())), (a + b) / 2.0)
	return mi

static func build_wheel(parent: Node3D, pos: Vector3, side: float, sport: bool, style: String = "alloy", rusty: bool = false) -> Dictionary:
	# Pivot skrętu (przód) -> pivot obrotu koła -> opona/felga/tarcza.
	# Zacisk hamulca siedzi w pivocie skrętu, więc NIE wiruje z kołem.
	var steer := Node3D.new()
	steer.name = "WheelSteer"
	steer.position = pos
	parent.add_child(steer)
	var spin := Node3D.new()
	spin.name = "WheelSpin"
	steer.add_child(spin)
	var tire_m := mat(Color(0.045, 0.045, 0.05), 0.0, 0.96)
	var rim_m := mat(Color(0.42, 0.3, 0.2) if rusty else Color(0.82, 0.86, 0.92), 0.25 if rusty else 0.55, 0.8 if rusty else 0.3)
	if style == "steel":
		rim_m = mat(Color(0.16, 0.16, 0.18), 0.6, 0.55)
	var disc_m := mat(Color(0.68, 0.71, 0.76), 0.65, 0.35)
	var dark_m := mat(Color(0.1, 0.1, 0.12), 0.4, 0.75)
	var out := side # kierunek na zewnątrz auta
	# Opona: bieżnik (walec) + zaokrąglone barki (torusy) + ścianka boczna.
	cyl(spin, Vector3.ZERO, 0.338, 0.2, tire_m, "Opona", Vector3(0, 0, PI / 2.0), 40)
	for fx in [-0.068, 0.068]:
		torus(spin, Vector3(fx, 0, 0), 0.24, 0.34, tire_m, "BarkOpony", Vector3(0, 0, PI / 2.0))
	# Bieżnik: klocki dookoła, lekko skośne, z rowkami obwodowymi.
	for i in range(24):
		var a := TAU * float(i) / 24.0
		var p := Vector3(0, sin(a) * 0.34, cos(a) * 0.34)
		box(spin, p, Vector3(0.21, 0.028, 0.075), tire_m, "KlocekBieznika", Vector3(a, 0.16 if i % 2 == 0 else -0.16, 0))
	for gx in [-0.055, 0.0, 0.055]:
		torus(spin, Vector3(gx, 0, 0), 0.336, 0.344, mat(Color(0.02, 0.02, 0.02), 0, 1), "RowekBieznika", Vector3(0, 0, PI / 2.0))
	# Pierścień i napisy na ściance bocznej.
	torus(spin, Vector3(out * 0.108, 0, 0), 0.262, 0.272, mat(Color(0.35, 0.36, 0.38), 0, 0.8), "PierscienScianki", Vector3(0, 0, PI / 2.0))
	# Tarcza hamulcowa WIDOCZNA za ramionami felgi: nawiercana, z piastą.
	var disc_x := out * 0.02
	cyl(spin, Vector3(disc_x, 0, 0), 0.165, 0.028, disc_m, "TarczaHamulcowa", Vector3(0, 0, PI / 2.0), 36)
	cyl(spin, Vector3(disc_x, 0, 0), 0.07, 0.04, dark_m, "PiastaTarczy", Vector3(0, 0, PI / 2.0), 20)
	for i in range(12):
		var a := TAU * float(i) / 12.0
		cyl(spin, Vector3(disc_x + out * 0.016, sin(a) * 0.128, cos(a) * 0.128), 0.011, 0.01, dark_m, "OtworTarczy", Vector3(0, 0, PI / 2.0), 8)
	# Zacisk (nie wiruje): z tyłu przedniego koła / z przodu tylnego — tu stała pozycja.
	var caliper_m := mat(Color(0.9, 0.75, 0.05) if sport else Color(0.85, 0.08, 0.08), 0.35, 0.4)
	box(steer, Vector3(disc_x, 0.1, 0.115), Vector3(0.075, 0.15, 0.09), caliper_m, "ZaciskHamulca", Vector3(-0.7, 0, 0))
	# Felga: głęboki bęben, polerowany rant, ramiona, piasta, 5 ŚRUB, dekielek.
	var rim_x := out * 0.085
	cyl(spin, Vector3(-out * 0.035, 0, 0), 0.215, 0.11, dark_m, "BebenFelgi", Vector3(0, 0, PI / 2.0), 32)
	torus(spin, Vector3(rim_x, 0, 0), 0.196, 0.232, rim_m, "RantFelgi", Vector3(0, 0, PI / 2.0))
	if style == "steel":
		# Stalówka z otworami wentylacyjnymi i małym kołpakiem.
		cyl(spin, Vector3(rim_x - out * 0.02, 0, 0), 0.205, 0.035, rim_m, "TarczaStalowa", Vector3(0, 0, PI / 2.0), 32)
		for i in range(10):
			var a := TAU * float(i) / 10.0
			cyl(spin, Vector3(rim_x - out * 0.001, sin(a) * 0.15, cos(a) * 0.15), 0.032, 0.012, mat(Color(0.03, 0.03, 0.03), 0, 1), "OtworStalowki", Vector3(0, 0, PI / 2.0), 12)
		cyl(spin, Vector3(rim_x + out * 0.012, 0, 0), 0.085, 0.03, rim_m, "Kolpak", Vector3(0, 0, PI / 2.0), 20)
	else:
		var spokes := 10 if (sport or style == "teslo") else (6 if style == "pickup" else 5)
		var spoke_w := 0.042 if spokes >= 10 else 0.085
		for i in range(spokes):
			var a := TAU * float(i) / float(spokes)
			var sp := Vector3(rim_x - out * 0.012, sin(a) * 0.118, cos(a) * 0.118)
			box(spin, sp, Vector3(0.045, 0.235, spoke_w), rim_m, "RamieFelgi", Vector3(a + PI / 2.0, 0, 0))
		cyl(spin, Vector3(rim_x, 0, 0), 0.068, 0.055, rim_m, "PiastaFelgi", Vector3(0, 0, PI / 2.0), 20)
		cyl(spin, Vector3(rim_x + out * 0.03, 0, 0), 0.027, 0.014, mat(Color(0.95, 0.75, 0.1), 0.6, 0.35), "Dekielek", Vector3(0, 0, PI / 2.0), 16)
	for i in range(5):
		var a := TAU * float(i) / 5.0 + 0.31
		cyl(spin, Vector3(rim_x + out * 0.032, sin(a) * 0.047, cos(a) * 0.047), 0.0155, 0.032, mat(Color(0.3, 0.32, 0.36), 0.95, 0.3), "SrubaKola", Vector3(0, 0, PI / 2.0), 6)
	# Wentyl.
	rod(spin, Vector3(rim_x - out * 0.02, 0.19, 0.05), Vector3(rim_x + out * 0.02, 0.205, 0.055), 0.008, dark_m, "Wentyl", 8)
	return {"steer": steer, "spin": spin}

static func build(car_id: String, paint: Color, dirty: bool = false, rust: bool = false) -> Dictionary:
	var root := Node3D.new()
	root.name = "Auto_" + car_id
	var sport := car_id == "porsze"
	var pickup := car_id == "pickup"
	var teslo := car_id == "teslo"
	var built := car_id == "zbudowane"
	# --- Wymiary i profil boczny (prawdziwe proporcje, w metrach) ---
	var length := 4.32
	var width := 1.8
	var wheel_z := 1.32
	var belt_y := 0.98 # linia szyb / górna krawędź drzwi
	var roof_y := 1.46
	var nose_top := 0.8 # górna krawędź nosa (maska opada do przodu)
	var hood_rear_z := -0.88 # podszybie
	var cowl_y := 0.99
	var ws_top_z := -0.38 # góra szyby przedniej
	var roof_rear_z := 0.62
	var rear_glass_bot_z := 1.38 # dół tylnej szyby (hatchback)
	var tail_top := 0.97
	var dash_z := -0.72
	var seat_z := 0.28
	var eye_y := 1.24
	var model_name := "GOLFI K"
	if built:
		length = 4.45; width = 1.84; wheel_z = 1.36; belt_y = 1.0; roof_y = 1.48
		nose_top = 0.83; hood_rear_z = -0.92; cowl_y = 1.01; ws_top_z = -0.42
		roof_rear_z = 0.66; rear_glass_bot_z = 1.5; tail_top = 0.99
		dash_z = -0.75; seat_z = 0.3; eye_y = 1.26; model_name = "BANAN GT"
	elif teslo:
		length = 4.72; width = 1.86; wheel_z = 1.45; belt_y = 1.02; roof_y = 1.45
		nose_top = 0.76; hood_rear_z = -0.95; cowl_y = 0.98; ws_top_z = -0.42
		roof_rear_z = 0.72; rear_glass_bot_z = 1.62; tail_top = 0.96
		dash_z = -0.78; seat_z = 0.32; eye_y = 1.23; model_name = "TESLO 3"
	elif sport:
		length = 4.52; width = 1.92; wheel_z = 1.42; belt_y = 0.88; roof_y = 1.3
		nose_top = 0.64; hood_rear_z = -0.72; cowl_y = 0.88; ws_top_z = -0.22
		roof_rear_z = 0.58; rear_glass_bot_z = 1.55; tail_top = 0.84
		dash_z = -0.58; seat_z = 0.3; eye_y = 1.04; model_name = "PORSZE 911"
	elif pickup:
		length = 5.12; width = 1.96; wheel_z = 1.68; belt_y = 1.16; roof_y = 1.8
		nose_top = 1.08; hood_rear_z = -1.05; cowl_y = 1.17; ws_top_z = -0.72
		roof_rear_z = 0.28; rear_glass_bot_z = 0.42; tail_top = 1.16
		dash_z = -0.92; seat_z = -0.18; eye_y = 1.46; model_name = "PICKUP 4x4"
	var half_l := length / 2.0
	var half_w := width / 2.0
	var cabin_z := (ws_top_z + roof_rear_z) / 2.0
	var cabin_w := width - 0.3 # szklarnia węższa od karoserii
	var wheel_y := 0.352
	var arch_r := 0.43
	var door_front_z := dash_z + 0.1
	var door_rear_z := seat_z + 0.42
	# --- Materiały ---
	var paint_m := paint_mat(paint, dirty, rust)
	var paint_dark := paint_mat(paint.darkened(0.22), dirty, rust)
	var dark_m := mat(Color(0.09, 0.09, 0.11), 0.35, 0.75)
	var black_trim := mat(Color(0.05, 0.05, 0.06), 0.2, 0.6)
	var chrome_m := mat(Color(0.85, 0.88, 0.93), 0.7, 0.22)
	var glass_m := mat(Color(0.55, 0.75, 0.9, 0.15), 0.0, 0.4)
	var glass_dark := mat(Color(0.2, 0.32, 0.45, 0.5), 0.2, 0.1)
	var interior_m := mat(Color(0.3, 0.31, 0.36), 0.0, 0.9)
	var dash_m := mat(Color(0.27, 0.28, 0.33), 0.05, 0.8)
	var dash_low_m := mat(Color(0.42, 0.43, 0.48), 0.0, 0.9)
	var trim_m := mat(Color(0.45, 0.3, 0.16), 0.3, 0.45) if not sport else mat(Color(0.55, 0.08, 0.08), 0.4, 0.4)
	var wheel_m := mat(Color(0.13, 0.13, 0.15), 0.1, 0.7)
	var seat_m := mat(Color(0.34, 0.33, 0.42) if not sport else Color(0.5, 0.09, 0.09), 0.0, 0.95)
	var seat_side_m := mat(Color(0.24, 0.23, 0.3) if not sport else Color(0.32, 0.05, 0.05), 0.0, 0.95)
	var headliner_m := mat(Color(0.78, 0.76, 0.72), 0.0, 0.95)
	var body := Node3D.new()
	body.name = "Karoseria"
	root.add_child(body)
	root.set_meta("roof_y", roof_y)
	root.set_meta("length", length)
	root.set_meta("width", width)
	root.set_meta("wheel_z", wheel_z)
	root.set_meta("cabin_z", cabin_z)
	# --- Podłoga i rdzeń (wnętrze kabiny zostaje puste) ---
	box(body, Vector3(0, 0.3, 0), Vector3(width - 0.34, 0.22, length - 0.5), dark_m, "Podloga")
	box(body, Vector3(0, 0.44, cabin_z + 0.25), Vector3(width - 0.36, 0.08, 2.6 if not pickup else 1.9), mat(Color(0.15, 0.15, 0.18), 0, 0.98), "PodlogaWnetrza")
	# Komora silnika (rdzeń pod maską) i bagażnik (rdzeń pod klapą).
	box(body, Vector3(0, (0.32 + nose_top - 0.06) / 2.0, (-half_l + 0.12 + hood_rear_z) / 2.0), Vector3(width - 0.3, nose_top - 0.38, hood_rear_z + half_l - 0.12), dark_m, "KomoraSilnika")
	if not pickup:
		box(body, Vector3(0, 0.55, (rear_glass_bot_z + half_l) / 2.0), Vector3(width - 0.34, 0.5, half_l - rear_glass_bot_z), dark_m, "WnekaBagaznika")
	# --- Panele boczne z profilu: opadająca maska, klin, wycięte nadkola ---
	var slice := 0.16
	var z := -half_l + slice / 2.0
	while z < half_l - 0.01:
		var top_y: float
		if z < hood_rear_z:
			var t := clampf((z + half_l) / (hood_rear_z + half_l), 0.0, 1.0)
			top_y = lerpf(nose_top, cowl_y, pow(t, 0.8))
		elif pickup or z <= rear_glass_bot_z:
			top_y = belt_y
			if sport and absf(z - wheel_z) < 0.55:
				top_y = belt_y + 0.05 # poszerzone tylne błotniki porsze
		else:
			top_y = lerpf(belt_y, tail_top, clampf((z - rear_glass_bot_z) / (half_l - rear_glass_bot_z), 0.0, 1.0))
		var bot_y := 0.27
		for wz in [-wheel_z, wheel_z]:
			var dz: float = z - wz
			if absf(dz) < arch_r:
				bot_y = maxf(bot_y, wheel_y + sqrt(arch_r * arch_r - dz * dz) - 0.04)
		if z < -half_l + 0.35 or z > half_l - 0.35:
			bot_y = 0.24
		for sx in [-1.0, 1.0]:
			# Lewy panel drzwi jest osobnym, otwieranym elementem (door_l).
			if sx < 0.0 and z > door_front_z - 0.02 and z < door_rear_z + 0.02 and bot_y < belt_y - 0.05:
				continue
			box(body, Vector3(sx * (half_w - 0.055), (top_y + bot_y) / 2.0, z), Vector3(0.11, top_y - bot_y, slice + 0.012), paint_m, "PanelBoczny")
		z += slice
	# Ciemne wnęki nadkoli za kołami (koło nie wisi w pustce).
	for wz in [-wheel_z, wheel_z]:
		for sx in [-1.0, 1.0]:
			box(body, Vector3(sx * (half_w - 0.2), 0.39, wz), Vector3(0.06, 0.78, 0.9), mat(Color(0.03, 0.03, 0.035), 0, 1), "WnekaNadkola")
			# Listwa nadkola w kolorze karoserii (pickup: czarna nakładka terenowa).
			for ai in range(11):
				var th := lerpf(-0.12, PI + 0.12, float(ai) / 10.0)
				box(body, Vector3(sx * (half_w - 0.02), wheel_y + sin(th) * arch_r, wz + cos(th) * arch_r), Vector3(0.075, 0.085, 0.17), black_trim if pickup else paint_m, "ListwaNadkola", Vector3(th - PI / 2.0, 0, 0))
	# Progi i listwa progowa między kołami.
	for sx in [-1.0, 1.0]:
		box(body, Vector3(sx * (half_w - 0.04), 0.24, 0), Vector3(0.12, 0.13, wheel_z * 2.0 - 0.8), black_trim if pickup else paint_dark, "Prog")
		# Przetłoczenie boczne (linia charakteru) + chromowana listwa dolna.
		box(body, Vector3(sx * (half_w + 0.004), belt_y - 0.2, (door_front_z + door_rear_z) / 2.0 + 0.35), Vector3(0.014, 0.035, door_rear_z - door_front_z + 1.5), paint_dark, "Przetloczenie")
		box(body, Vector3(sx * (half_w + 0.004), 0.36, 0), Vector3(0.014, 0.045, wheel_z * 2.0 - 0.95), chrome_m if not pickup else black_trim, "ListwaDolna")
		# Linie drzwi (przód/tył), klamki, kierunkowskaz boczny.
		for lz in [door_front_z, door_rear_z, door_rear_z + 0.92]:
			if pickup and lz > 0.2:
				continue
			box(body, Vector3(sx * (half_w + 0.003), (belt_y + 0.3) / 2.0, lz), Vector3(0.012, belt_y - 0.32, 0.018), dark_m, "LiniaDrzwi")
		box(body, Vector3(sx * (half_w + 0.005), belt_y - 0.03, (door_front_z + door_rear_z) / 2.0), Vector3(0.012, 0.02, door_rear_z - door_front_z), dark_m, "LiniaDrzwiGora")
		for hz in [door_rear_z - 0.2, door_rear_z + 0.72]:
			if pickup and hz > 0.2:
				continue
			box(body, Vector3(sx * (half_w + 0.012), belt_y - 0.13, hz), Vector3(0.035, 0.04, 0.19), chrome_m, "Klamka")
			box(body, Vector3(sx * (half_w + 0.006), belt_y - 0.13, hz), Vector3(0.014, 0.07, 0.24), dark_m, "WnekaKlamki")
		box(body, Vector3(sx * (half_w + 0.008), belt_y - 0.22, -wheel_z + 0.62), Vector3(0.02, 0.045, 0.13), mat(Color(1, 0.55, 0.05), 0.2, 0.3, 0.6), "KierunkowskazBoczny")
	# Klapka wlewu paliwa (prawy tylny błotnik).
	cyl(body, Vector3(half_w + 0.004, belt_y - 0.18, wheel_z + 0.42), 0.085, 0.014, paint_dark, "KlapkaWlewu", Vector3(0, 0, PI / 2.0), 24)
	# --- Przód: nos, zderzak, grill, wlot dolny, reflektory ---
	var nose_y := nose_top - 0.17
	slope(body, 0, width - 0.14, -half_l - 0.03, 0.3, -half_l + 0.16, nose_top, 0.09, paint_m, "Nos")
	box(body, Vector3(0, 0.34, -half_l - 0.045), Vector3(width - 0.1, 0.24, 0.1), paint_m, "ZderzakPrzod")
	box(body, Vector3(0, 0.235, -half_l - 0.06), Vector3(width - 0.24, 0.09, 0.14), black_trim, "DokladkaPrzod")
	# Dolny wlot powietrza z żebrami i halogenami.
	box(body, Vector3(0, 0.36, -half_l - 0.1), Vector3(width - 0.55, 0.15, 0.04), black_trim, "WlotDolny")
	for i in range(3):
		box(body, Vector3(0, 0.315 + float(i) * 0.045, -half_l - 0.125), Vector3(width - 0.6, 0.016, 0.015), dark_m, "ZebroWlotu")
	for sx in [-1.0, 1.0]:
		cyl(body, Vector3(sx * (half_w - 0.24), 0.36, -half_l - 0.1), 0.055, 0.04, mat(Color(0.9, 0.95, 1), 0.4, 0.2, 0.7), "Halogen", Vector3(PI / 2.0, 0, 0), 18)
		cyl(body, Vector3(sx * (half_w - 0.24), 0.36, -half_l - 0.085), 0.07, 0.025, black_trim, "ObudowaHalogenu", Vector3(PI / 2.0, 0, 0), 18)
	# Grill (teslo: zamknięty nos) + emblemat.
	if not teslo:
		box(body, Vector3(0, nose_y, -half_l - 0.055), Vector3(width - 1.18, 0.2, 0.05), black_trim, "Grill")
		for i in range(3):
			box(body, Vector3(0, nose_y - 0.06 + float(i) * 0.06, -half_l - 0.085), Vector3(width - 1.24, 0.022, 0.015), chrome_m, "ListwaGrilla")
	else:
		slope(body, 0, width - 1.1, -half_l - 0.06, nose_y - 0.12, -half_l + 0.05, nose_y + 0.13, 0.04, paint_m, "NosTeslo")
	cyl(body, Vector3(0, nose_y + 0.01, -half_l - 0.095), 0.062, 0.03, chrome_m, "EmblematPrzod", Vector3(PI / 2.0, 0, 0), 24)
	label(body, Vector3(0, nose_y + 0.01, -half_l - 0.115), "B", 40, Color(0.95, 0.75, 0.1), Vector3(0, PI, 0), 0.0016)
	# Reflektory: obudowa, soczewki projektorowe, pasek LED, kierunkowskaz.
	var headlights: Array = []
	for sx in [-1.0, 1.0]:
		var lamp := Vector3(sx * (half_w - 0.33), nose_y + 0.02, -half_l - 0.03)
		box(body, lamp, Vector3(0.56, 0.19, 0.12), black_trim, "ObudowaReflektora", Vector3(0, sx * 0.1, 0))
		box(body, lamp + Vector3(0, 0, -0.055), Vector3(0.52, 0.155, 0.03), mat(Color(0.72, 0.85, 0.98, 0.85), 0.7, 0.1, 0.25), "KloszReflektora", Vector3(0, sx * 0.1, 0))
		for k in range(2):
			var lx := lamp.x + (float(k) - 0.5) * 0.24
			cyl(body, Vector3(lx, lamp.y - 0.015, lamp.z - 0.07), 0.058, 0.045, chrome_m, "ReflektorSoczewki", Vector3(PI / 2.0, 0, 0), 20)
			sphere(body, Vector3(lx, lamp.y - 0.015, lamp.z - 0.09), 0.042, mat(Color(0.92, 0.97, 1), 0.3, 0.08, 1.4), "Soczewka", Vector3(1, 1, 0.55))
		box(body, Vector3(lamp.x, lamp.y + 0.062, lamp.z - 0.075), Vector3(0.48, 0.032, 0.018), mat(Color(0.82, 0.95, 1), 0, 0.2, 2.4), "PasekLED")
		box(body, Vector3(lamp.x + sx * 0.21, lamp.y - 0.055, lamp.z - 0.075), Vector3(0.13, 0.045, 0.018), mat(Color(1, 0.55, 0.05), 0.2, 0.3, 0.9), "KierunkowskazPrzod")
		# Zawijanie lampy na błotnik.
		box(body, Vector3(sx * (half_w - 0.02), lamp.y, -half_l + 0.12), Vector3(0.05, 0.1, 0.24), mat(Color(0.45, 0.6, 0.75), 0.5, 0.2, 0.25), "ReflektorBok")
		var spot := SpotLight3D.new()
		spot.name = "SwiatloDrogowe"
		spot.position = lamp + Vector3(0, 0, -0.16)
		spot.rotation = Vector3(deg_to_rad(-4), 0, 0)
		spot.spot_range = 48.0
		spot.spot_angle = 32.0
		spot.light_energy = 0.0
		spot.light_color = Color(1, 0.97, 0.88)
		body.add_child(spot)
		headlights.append(spot)
	# --- Tył: klapa, zderzak, światła z segmentami, tablica, wydech ---
	slope(body, 0, width - 0.14, half_l - 0.14, tail_top, half_l + 0.02, 0.34, 0.09, paint_m, "PanelTylny")
	box(body, Vector3(0, 0.36, half_l + 0.03), Vector3(width - 0.1, 0.26, 0.11), paint_m, "ZderzakTyl")
	box(body, Vector3(0, 0.24, half_l + 0.045), Vector3(width - 0.3, 0.1, 0.13), black_trim, "Dyfuzor")
	if sport or teslo:
		for i in range(5):
			box(body, Vector3(-0.4 + float(i) * 0.2, 0.22, half_l + 0.09), Vector3(0.025, 0.11, 0.1), dark_m, "ZebroDyfuzora")
	var tail_y := tail_top - 0.17
	for sx in [-1.0, 1.0]:
		var tl := Vector3(sx * (half_w - 0.36), tail_y, half_l + 0.015)
		box(body, tl, Vector3(0.6, 0.19, 0.09), black_trim, "ObudowaSwiatlaTyl", Vector3(0, -sx * 0.08, 0))
		# Czerwony klosz główny + jasny pasek LED + cofania (białe) + kierunek (bursztyn).
		box(body, tl + Vector3(-sx * 0.1, 0.01, 0.045), Vector3(0.36, 0.14, 0.03), mat(Color(0.78, 0.04, 0.07), 0.4, 0.18, 0.85), "SwiatloTylne")
		box(body, tl + Vector3(-sx * 0.1, 0.045, 0.062), Vector3(0.34, 0.03, 0.012), mat(Color(1, 0.16, 0.18), 0, 0.2, 2.0), "PasekLEDTyl")
		box(body, tl + Vector3(sx * 0.2, 0.035, 0.045), Vector3(0.15, 0.06, 0.03), mat(Color(0.92, 0.95, 0.98), 0.4, 0.2, 0.5), "SwiatloCofania")
		box(body, tl + Vector3(sx * 0.2, -0.045, 0.045), Vector3(0.15, 0.055, 0.03), mat(Color(1, 0.55, 0.05), 0.3, 0.25, 0.8), "KierunkowskazTyl")
		box(body, Vector3(sx * (half_w - 0.02), tail_y, half_l - 0.13), Vector3(0.05, 0.12, 0.28), mat(Color(0.78, 0.04, 0.07), 0.4, 0.2, 0.7), "SwiatloTylBok")
		box(body, Vector3(sx * (half_w - 0.3), 0.4, half_l + 0.095), Vector3(0.3, 0.045, 0.02), mat(Color(0.85, 0.06, 0.08), 0.3, 0.3, 0.7), "OdblaskTyl")
	# Listwa nad tablicą, emblemat, napisy modelu.
	box(body, Vector3(0, tail_y + 0.02, half_l + 0.045), Vector3(0.62, 0.07, 0.04), chrome_m, "ListwaTylna")
	cyl(body, Vector3(0, tail_y + 0.02, half_l + 0.07), 0.05, 0.025, chrome_m, "EmblematTyl", Vector3(PI / 2.0, 0, 0), 20)
	label(body, Vector3(-half_w + 0.34, tail_y - 0.16, half_l + 0.075), "BANAN", 34, chrome_m.albedo_color, Vector3.ZERO, 0.0013)
	label(body, Vector3(half_w - 0.36, tail_y - 0.16, half_l + 0.075), model_name, 34, chrome_m.albedo_color, Vector3.ZERO, 0.0013)
	# Tablice rejestracyjne z ramką i paskiem UE.
	for front in [true, false]:
		var pz := -half_l - 0.115 if front else half_l + 0.1
		var py := 0.36 if front else tail_y - 0.34
		var prot := Vector3(0, PI, 0) if front else Vector3.ZERO
		box(body, Vector3(0, py, pz), Vector3(0.54, 0.145, 0.018), black_trim, "RamkaTablicy")
		box(body, Vector3(0, py, pz + (-0.012 if front else 0.012)), Vector3(0.52, 0.13, 0.01), mat(Color(0.97, 0.97, 0.96), 0.1, 0.35), "Tablica")
		box(body, Vector3(-0.225, py, pz + (-0.02 if front else 0.02)), Vector3(0.055, 0.13, 0.006), mat(Color(0.1, 0.25, 0.75), 0.1, 0.4), "PasekUE")
		label(body, Vector3(0.03, py, pz + (-0.028 if front else 0.028)), "CE 2026", 44, Color(0.05, 0.05, 0.18), prot, 0.0015)
	# Wydech: końcówka chromowana z ciemnym wnętrzem (teslo: brak).
	var exhausts: Array = []
	if sport:
		exhausts = [-0.58, 0.58]
	elif not teslo:
		exhausts = [0.56]
	for ex in exhausts:
		rod(body, Vector3(ex, 0.27, half_l - 0.25), Vector3(ex, 0.27, half_l + 0.1), 0.042, dark_m, "RuraWydechowa", 16)
		cyl(body, Vector3(ex, 0.27, half_l + 0.1), 0.052, 0.09, chrome_m, "KoncowkaWydechu", Vector3(PI / 2.0, 0, 0), 18)
		cyl(body, Vector3(ex, 0.27, half_l + 0.145), 0.04, 0.012, mat(Color(0.02, 0.02, 0.02), 0, 1), "WnetrzeWydechu", Vector3(PI / 2.0, 0, 0), 16)
	# Hak holowniczy pickupa.
	if pickup:
		box(body, Vector3(0, 0.3, half_l + 0.12), Vector3(0.09, 0.09, 0.22), dark_m, "HakHolowniczy")
		sphere(body, Vector3(0, 0.37, half_l + 0.2), 0.045, chrome_m, "KulaHaka")
	# --- Maska (otwierana) + komora silnika ---
	# Zawias z przodu: gra obraca maskę o -0.85 rad, więc panel rośnie ku
	# kabinie i przy otwieraniu unosi się, zamiast wchodzić w silnik.
	var hood := Node3D.new()
	hood.name = "Maska"
	hood.position = Vector3(0, nose_top + 0.015, -half_l + 0.14)
	body.add_child(hood)
	var hood_len := hood_rear_z - (-half_l + 0.14)
	var hood_rise := cowl_y - nose_top
	slope(hood, 0, width - 0.26, 0.0, 0.0, hood_len, hood_rise, 0.045, paint_m, "MaskaBlacha")
	slope(hood, 0, width - 0.4, 0.05, -0.035, hood_len - 0.05, hood_rise - 0.035, 0.02, dark_m, "MaskaWygłuszenie")
	for sx in [-1.0, 1.0]:
		# Przetłoczenia maski i linie cięcia przy błotnikach.
		slope(hood, sx * (half_w - 0.34), 0.035, 0.08, 0.028, hood_len - 0.1, hood_rise + 0.028, 0.014, paint_dark, "PrzetloczenieMaski")
		slope(hood, sx * (half_w - 0.145), 0.018, 0.02, 0.012, hood_len - 0.02, hood_rise + 0.012, 0.01, dark_m, "LiniaMaski")
		box(hood, Vector3(sx * 0.3, hood_rise + 0.015, hood_len - 0.12), Vector3(0.07, 0.025, 0.05), black_trim, "DyszaSpryskiwacza")
	if sport:
		slope(hood, 0, 0.62, hood_len * 0.35, hood_rise * 0.35 + 0.03, hood_len * 0.72, hood_rise * 0.72 + 0.03, 0.03, black_trim, "WlotMaski")
	# Silnik / frunk pod maską — góra zawsze poniżej linii maski.
	var eng_z := (-half_l + hood_rear_z) / 2.0 + 0.05
	var eng_top := nose_top - 0.04
	if teslo:
		box(body, Vector3(0, eng_top - 0.2, eng_z), Vector3(width - 0.55, 0.36, hood_len - 0.25), mat(Color(0.12, 0.12, 0.14), 0, 0.95), "Frunk")
		box(body, Vector3(0, eng_top - 0.025, eng_z), Vector3(width - 0.65, 0.05, hood_len - 0.35), dark_m, "PokrywaFrunk")
	else:
		box(body, Vector3(-0.08, (0.34 + eng_top - 0.09) / 2.0, eng_z), Vector3(0.78, eng_top - 0.43, 0.85), mat(Color(0.22, 0.23, 0.26), 0.7, 0.5), "Silnik")
		box(body, Vector3(-0.08, eng_top - 0.045, eng_z), Vector3(0.84, 0.09, 0.9), black_trim, "PokrywaSilnika")
		label(body, Vector3(-0.08, eng_top + 0.005, eng_z), "BANAN 1.6" if not sport else "V8 TURBO", 36, Color(0.9, 0.8, 0.4), Vector3(-PI / 2.0, 0, 0), 0.0014)
		box(body, Vector3(half_w - 0.32, eng_top - 0.17, eng_z - 0.25), Vector3(0.3, 0.26, 0.42), black_trim, "Akumulator")
		box(body, Vector3(half_w - 0.32, eng_top - 0.025, eng_z - 0.25), Vector3(0.32, 0.05, 0.44), mat(Color(0.75, 0.1, 0.1), 0.2, 0.5), "PokrywaAkumulatora")
		cyl(body, Vector3(-half_w + 0.3, eng_top - 0.15, eng_z + 0.3), 0.11, 0.22, mat(Color(0.75, 0.85, 0.95, 0.75), 0.1, 0.3), "ZbiornikPlynu", Vector3.ZERO, 16)
		box(body, Vector3(-half_w + 0.32, eng_top - 0.15, eng_z - 0.32), Vector3(0.34, 0.24, 0.4), black_trim, "ObudowaFiltra")
		rod(body, Vector3(-half_w + 0.32, eng_top - 0.08, eng_z - 0.15), Vector3(-0.3, eng_top - 0.07, eng_z), 0.05, dark_m, "WazDolotu", 14)
		rod(body, Vector3(0.25, eng_top - 0.12, eng_z + 0.3), Vector3(half_w - 0.3, eng_top - 0.15, eng_z + 0.42), 0.038, dark_m, "WazChlodnicy", 12)
		for sx in [-1.0, 1.0]:
			cyl(body, Vector3(sx * (half_w - 0.24), eng_top - 0.16, -wheel_z), 0.17, 0.26, paint_dark, "KielichAmortyzatora", Vector3.ZERO, 18)
	# --- Klapa bagażnika (otwierana) + wnętrze / paka pickupa ---
	var trunk := Node3D.new()
	trunk.name = "Bagaznik"
	if not pickup:
		trunk.position = Vector3(0, belt_y + 0.01, rear_glass_bot_z)
		body.add_child(trunk)
		var deck_len := half_l - rear_glass_bot_z
		slope(trunk, 0, width - 0.26, 0.0, 0.0, deck_len, tail_top - belt_y, 0.045, paint_m, "KlapaBagaznika")
		for sx in [-1.0, 1.0]:
			slope(trunk, sx * (half_w - 0.145), 0.018, 0.02, 0.012, deck_len - 0.02, tail_top - belt_y + 0.012, 0.01, dark_m, "LiniaKlapa")
		if sport:
			# Spoiler na klapie ze wspornikami.
			box(trunk, Vector3(0, 0.28, deck_len - 0.12), Vector3(width - 0.34, 0.045, 0.34), paint_m, "Spoiler", Vector3(0.1, 0, 0))
			for sx in [-1.0, 1.0]:
				box(trunk, Vector3(sx * 0.58, 0.13, deck_len - 0.12), Vector3(0.06, 0.28, 0.2), black_trim, "NogaSpoilera")
		elif teslo:
			box(trunk, Vector3(0, 0.045, deck_len - 0.1), Vector3(width - 0.5, 0.035, 0.16), paint_dark, "LotkaKlapa", Vector3(0.12, 0, 0))
		# Wnętrze bagażnika: podłoga, koło zapasowe, trójkąt.
		box(body, Vector3(0, 0.72, (rear_glass_bot_z + half_l) / 2.0), Vector3(width - 0.42, 0.05, half_l - rear_glass_bot_z - 0.06), mat(Color(0.18, 0.18, 0.2), 0, 0.98), "PodlogaBagaznika")
		torus(body, Vector3(-0.35, 0.8, half_l - 0.42), 0.13, 0.26, mat(Color(0.05, 0.05, 0.06), 0, 0.95), "KoloZapasowe", Vector3.ZERO)
		cyl(body, Vector3(-0.35, 0.8, half_l - 0.42), 0.13, 0.1, dark_m, "FelgaZapasowa", Vector3.ZERO, 20)
		box(body, Vector3(0.42, 0.82, half_l - 0.35), Vector3(0.34, 0.3, 0.04), mat(Color(0.9, 0.12, 0.1), 0.1, 0.5, 0.4), "TrojkatOstrzegawczy", Vector3(0, 0.4, 0))
	else:
		# Paka: podłoga z ryflami, ścianki, klapa tylna (otwierana), nadkola w pace.
		var bed_front := 0.5
		var bed_len := half_l - bed_front
		box(body, Vector3(0, 0.82, bed_front + bed_len / 2.0), Vector3(width - 0.24, 0.07, bed_len), mat(Color(0.14, 0.14, 0.16), 0.3, 0.9), "PakaPodloga")
		for i in range(7):
			box(body, Vector3(-0.72 + float(i) * 0.24, 0.865, bed_front + bed_len / 2.0), Vector3(0.09, 0.025, bed_len - 0.1), dark_m, "RyfelPaki")
		for sx in [-1.0, 1.0]:
			box(body, Vector3(sx * (half_w - 0.09), (0.82 + belt_y) / 2.0, bed_front + bed_len / 2.0), Vector3(0.07, belt_y - 0.82, bed_len), paint_m, "PakaScianaWew")
			box(body, Vector3(sx * (half_w - 0.06), belt_y + 0.015, bed_front + bed_len / 2.0), Vector3(0.14, 0.04, bed_len), black_trim, "PakaRant")
			box(body, Vector3(sx * (half_w - 0.24), 0.98, wheel_z), Vector3(0.3, 0.34, 0.95), black_trim, "NadkolePaki")
		box(body, Vector3(0, (0.82 + belt_y) / 2.0, bed_front + 0.03), Vector3(width - 0.2, belt_y - 0.82, 0.07), paint_m, "PakaScianaPrzod")
		trunk.position = Vector3(0, belt_y, half_l - 0.04)
		body.add_child(trunk)
		box(trunk, Vector3(0, -(belt_y - 0.82) / 2.0, 0.02), Vector3(width - 0.22, belt_y - 0.82, 0.06), paint_m, "KlapaPaki")
		box(trunk, Vector3(0, -0.08, 0.06), Vector3(0.34, 0.05, 0.03), black_trim, "KlamkaPaki")
		label(trunk, Vector3(0, -0.22, 0.06), "BANAN 4x4", 40, chrome_m.albedo_color, Vector3.ZERO, 0.0016)
		# Pałąk (roll bar) za kabiną.
		for sx in [-1.0, 1.0]:
			rod(body, Vector3(sx * (half_w - 0.16), belt_y, 0.62), Vector3(sx * (half_w - 0.16), belt_y + 0.42, 0.78), 0.035, black_trim, "Palak", 14)
		rod(body, Vector3(-half_w + 0.16, belt_y + 0.42, 0.78), Vector3(half_w - 0.16, belt_y + 0.42, 0.78), 0.035, black_trim, "PalakGora", 14)
	# --- Kabina: dach, szyby, słupki, lusterka, wycieraczki ---
	var glass_x := cabin_w / 2.0
	# Dach z lekkim sklepieniem + podsufitka + listwy dachowe.
	box(body, Vector3(0, roof_y, cabin_z), Vector3(cabin_w + 0.06, 0.055, roof_rear_z - ws_top_z + 0.22), paint_m, "Dach")
	box(body, Vector3(0, roof_y + 0.032, cabin_z), Vector3(cabin_w - 0.34, 0.03, roof_rear_z - ws_top_z - 0.05), paint_m, "DachSklepienie")
	box(body, Vector3(0, roof_y - 0.045, cabin_z), Vector3(cabin_w - 0.08, 0.025, roof_rear_z - ws_top_z + 0.05), headliner_m, "Podsufitka")
	if teslo or sport:
		box(body, Vector3(0, roof_y + 0.05, cabin_z), Vector3(cabin_w - 0.5, 0.018, roof_rear_z - ws_top_z - 0.3), glass_dark, "Szyberdach")
	if pickup:
		for sx in [-1.0, 1.0]:
			rod(body, Vector3(sx * (glass_x - 0.08), roof_y + 0.075, ws_top_z + 0.12), Vector3(sx * (glass_x - 0.08), roof_y + 0.075, roof_rear_z - 0.05), 0.022, chrome_m, "RelingDachowy", 10)
			for rz in [ws_top_z + 0.16, roof_rear_z - 0.1]:
				box(body, Vector3(sx * (glass_x - 0.08), roof_y + 0.04, rz), Vector3(0.05, 0.05, 0.09), black_trim, "StopkaRelingu")
	# Szyba przednia: czarna ramka (frit) + szkło + listwa podszybia.
	slope(body, 0, cabin_w - 0.04, hood_rear_z + 0.03, cowl_y, ws_top_z - 0.01, roof_y - 0.02, 0.014, glass_m, "SzybaPrzednia")
	for sx in [-1.0, 1.0]:
		beam(body, Vector3(sx * (glass_x - 0.01), cowl_y, hood_rear_z + 0.03), Vector3(sx * (glass_x - 0.01), roof_y - 0.02, ws_top_z - 0.01), 0.045, 0.03, black_trim, "RamkaSzybyPrzedniej")
	beam(body, Vector3(-glass_x, roof_y - 0.025, ws_top_z - 0.01), Vector3(glass_x, roof_y - 0.025, ws_top_z - 0.01), 0.04, 0.045, black_trim, "RamkaSzybyPrzedniejGora")
	box(body, Vector3(0, cowl_y - 0.015, hood_rear_z + 0.06), Vector3(cabin_w + 0.1, 0.035, 0.16), black_trim, "Podszybie")
	for i in range(9):
		box(body, Vector3(-0.56 + float(i) * 0.14, cowl_y + 0.005, hood_rear_z + 0.06), Vector3(0.07, 0.012, 0.1), dark_m, "KratkaPodszybia")
	# Tylna szyba: hatch/sedan pochylona, pickup pionowa; ogrzewanie + światło stop.
	if pickup:
		box(body, Vector3(0, (belt_y + roof_y) / 2.0, rear_glass_bot_z), Vector3(cabin_w - 0.1, roof_y - belt_y - 0.04, 0.02), glass_m, "SzybaTylna")
		box(body, Vector3(0, belt_y + 0.02, rear_glass_bot_z + 0.03), Vector3(cabin_w + 0.04, 0.12, 0.07), paint_m, "PanelZaKabina")
	else:
		slope(body, 0, cabin_w - 0.12, roof_rear_z + 0.03, roof_y - 0.02, rear_glass_bot_z - 0.01, belt_y + 0.02, 0.014, glass_dark if (teslo or sport) else glass_m, "SzybaTylna")
		for sx in [-1.0, 1.0]:
			beam(body, Vector3(sx * (glass_x - 0.03), roof_y - 0.02, roof_rear_z + 0.03), Vector3(sx * (glass_x - 0.03), belt_y + 0.02, rear_glass_bot_z - 0.01), 0.04, 0.03, black_trim, "RamkaSzybyTylnej")
		# Nitki ogrzewania tylnej szyby.
		for i in range(6):
			var t := 0.18 + float(i) * 0.13
			var hz := lerpf(roof_rear_z + 0.03, rear_glass_bot_z - 0.01, t)
			var hy := lerpf(roof_y - 0.02, belt_y + 0.02, t) + 0.012
			box(body, Vector3(0, hy, hz), Vector3(cabin_w - 0.3, 0.008, 0.014), mat(Color(0.55, 0.35, 0.2), 0.6, 0.5), "OgrzewanieSzyby")
		# Trzecie światło stop u góry tylnej szyby.
		box(body, Vector3(0, roof_y - 0.07, roof_rear_z + 0.1), Vector3(0.34, 0.035, 0.03), mat(Color(0.9, 0.08, 0.1), 0.3, 0.3, 1.2), "SwiatloStop3")
		# Wycieraczka tylna (hatchback).
		if not teslo and not sport:
			rod(body, Vector3(0.05, belt_y + 0.05, rear_glass_bot_z - 0.03), Vector3(-0.34, belt_y + 0.16, rear_glass_bot_z - 0.14), 0.012, black_trim, "RamieWycieraczkiTyl", 8)
			beam(body, Vector3(-0.52, belt_y + 0.13, rear_glass_bot_z - 0.11), Vector3(-0.16, belt_y + 0.19, rear_glass_bot_z - 0.17), 0.025, 0.012, black_trim, "PioroWycieraczkiTyl")
	# Szyby boczne: przód + tył, chromowane obramowanie, słupki A/B/C.
	var b_pillar_z := door_rear_z + 0.04
	for sx in [-1.0, 1.0]:
		var gx: float = sx * glass_x
		# Przednia szyba boczna (trapez uproszczony do panelu + trójkąt przy A).
		box(body, Vector3(gx, (belt_y + roof_y) / 2.0 - 0.01, (hood_rear_z + 0.18 + b_pillar_z) / 2.0), Vector3(0.016, roof_y - belt_y - 0.06, b_pillar_z - hood_rear_z - 0.18), glass_m, "SzybaBocznaPrzod")
		if not pickup:
			box(body, Vector3(gx, (belt_y + roof_y) / 2.0 - 0.01, (b_pillar_z + roof_rear_z + 0.2) / 2.0), Vector3(0.016, roof_y - belt_y - 0.08, roof_rear_z + 0.2 - b_pillar_z), glass_dark if teslo else glass_m, "SzybaBocznaTyl")
		else:
			box(body, Vector3(gx, (belt_y + roof_y) / 2.0 - 0.01, (b_pillar_z + rear_glass_bot_z) / 2.0), Vector3(0.016, roof_y - belt_y - 0.06, rear_glass_bot_z - b_pillar_z), glass_m, "SzybaBocznaTyl")
		# Ramki szyb: dolna listwa zgarniająca, górna chromowana.
		box(body, Vector3(sx * (glass_x + 0.045), belt_y + 0.005, cabin_z + 0.12), Vector3(0.1, 0.035, roof_rear_z - hood_rear_z + 0.35), black_trim, "ListwaZgarniajaca")
		beam(body, Vector3(gx, roof_y - 0.045, ws_top_z - 0.02), Vector3(gx, roof_y - 0.045, roof_rear_z + 0.24), 0.03, 0.035, chrome_m, "RamkaSzybyGora")
		# Słupek A (pochylony, w kolorze), B (czarny), C (szeroki, w kolorze).
		beam(body, Vector3(gx, cowl_y - 0.02, hood_rear_z + 0.05), Vector3(gx, roof_y - 0.01, ws_top_z), 0.055, 0.075, paint_m, "SlupekA")
		beam(body, Vector3(sx * (glass_x - 0.045), cowl_y, hood_rear_z + 0.07), Vector3(sx * (glass_x - 0.045), roof_y - 0.03, ws_top_z + 0.02), 0.04, 0.06, headliner_m, "TapicerkaSlupkaA")
		# Trójkątna szybka przy słupku A (wypełnia lukę przed szybą drzwi).
		beam(body, Vector3(gx, belt_y + 0.03, hood_rear_z + 0.1), Vector3(gx, roof_y - 0.06, ws_top_z + 0.04), 0.014, 0.3, glass_m, "SzybkaTrojkatna")
		box(body, Vector3(gx, (belt_y + roof_y) / 2.0, b_pillar_z), Vector3(0.045, roof_y - belt_y, 0.07), black_trim, "SlupekB")
		if pickup:
			beam(body, Vector3(gx, belt_y, rear_glass_bot_z), Vector3(gx, roof_y, roof_rear_z + 0.04), 0.06, 0.1, paint_m, "SlupekC")
		else:
			beam(body, Vector3(sx * (glass_x + 0.02), belt_y - 0.02, rear_glass_bot_z - 0.06), Vector3(gx, roof_y - 0.01, roof_rear_z + 0.06), 0.07, 0.17, paint_m, "SlupekC")
		# Lusterko boczne na nóżce przy słupku A: obudowa, szkło, kierunkowskaz.
		var mir_z := hood_rear_z + 0.16
		var mir_y := belt_y + 0.13
		beam(body, Vector3(sx * (half_w - 0.06), mir_y - 0.05, mir_z), Vector3(sx * (half_w + 0.1), mir_y, mir_z), 0.045, 0.04, paint_m, "NozkaLusterka")
		box(body, Vector3(sx * (half_w + 0.16), mir_y + 0.01, mir_z), Vector3(0.075, 0.155, 0.25), paint_m, "ObudowaLusterka")
		sphere(body, Vector3(sx * (half_w + 0.16), mir_y + 0.01, mir_z - 0.1), 0.078, paint_m, "ObudowaLusterkaPrzod", Vector3(0.5, 0.98, 0.7))
		box(body, Vector3(sx * (half_w + 0.16), mir_y + 0.01, mir_z + 0.128), Vector3(0.06, 0.135, 0.012), mat(Color(0.45, 0.58, 0.7), 0.95, 0.08), "SzkloLusterka")
		box(body, Vector3(sx * (half_w + 0.2), mir_y - 0.055, mir_z - 0.06), Vector3(0.05, 0.03, 0.16), mat(Color(1, 0.55, 0.05), 0.2, 0.3, 0.9), "KierunkowskazLusterka")
	# Wycieraczki przednie zaparkowane na podszybiu, przylegające do szyby.
	for sx in [-1.0, 1.0]:
		var pivot := Vector3(sx * 0.42, cowl_y + 0.015, hood_rear_z + 0.05)
		cyl(body, pivot, 0.028, 0.035, black_trim, "OsWycieraczki", Vector3.ZERO, 12)
		var blade_c := Vector3(sx * 0.34, cowl_y + 0.055, hood_rear_z + 0.115)
		rod(body, pivot, blade_c + Vector3(sx * 0.18, 0, 0.01), 0.011, black_trim, "RamieWycieraczki", 8)
		beam(body, blade_c + Vector3(-0.27, -0.012, -0.02), blade_c + Vector3(0.27, 0.02, 0.045), 0.028, 0.014, black_trim, "PioroWycieraczki")
	# Antena: płetwa rekina (nowsze) albo bat (golfik).
	if car_id == "golfik":
		rod(body, Vector3(0.42, roof_y + 0.03, roof_rear_z - 0.12), Vector3(0.46, roof_y + 0.34, roof_rear_z + 0.02), 0.008, black_trim, "AntenaBat", 8)
		sphere(body, Vector3(0.46, roof_y + 0.35, roof_rear_z + 0.025), 0.016, black_trim, "KoncowkaAnteny")
		cyl(body, Vector3(0.42, roof_y + 0.035, roof_rear_z - 0.12), 0.035, 0.03, black_trim, "PodstawaAnteny", Vector3.ZERO, 12)
	else:
		box(body, Vector3(0, roof_y + 0.085, roof_rear_z - 0.14), Vector3(0.035, 0.13, 0.24), paint_m, "AntenaPletwa", Vector3(-0.45, 0, 0))
	# Drzwi kierowcy (otwierane): poszycie, tapicerka, klamki, głośnik, kieszeń.
	var door_l := Node3D.new()
	door_l.name = "DrzwiKierowcy"
	door_l.position = Vector3(-half_w + 0.055, 0.0, door_front_z)
	body.add_child(door_l)
	var door_len := door_rear_z - door_front_z
	var door_h := belt_y - 0.28
	box(door_l, Vector3(0, 0.28 + door_h / 2.0, door_len / 2.0), Vector3(0.11, door_h, door_len), paint_m, "PanelDrzwi")
	box(door_l, Vector3(-0.058, belt_y - 0.2, door_len / 2.0 + 0.18), Vector3(0.014, 0.035, door_len - 0.2), paint_dark, "PrzetloczenieDrzwi")
	box(door_l, Vector3(-0.062, 0.36, door_len / 2.0), Vector3(0.014, 0.045, door_len - 0.15), chrome_m, "ListwaDrzwi")
	box(door_l, Vector3(-0.075, belt_y - 0.13, door_len - 0.2), Vector3(0.035, 0.04, 0.19), chrome_m, "KlamkaDrzwi")
	box(door_l, Vector3(0.07, 0.28 + door_h / 2.0, door_len / 2.0), Vector3(0.035, door_h - 0.08, door_len - 0.08), interior_m, "TapicerkaDrzwi")
	box(door_l, Vector3(0.1, belt_y - 0.24, door_len / 2.0), Vector3(0.05, 0.07, door_len - 0.3), dash_low_m, "PodlokietnikDrzwi")
	box(door_l, Vector3(0.095, belt_y - 0.13, door_len - 0.24), Vector3(0.03, 0.035, 0.17), chrome_m, "KlamkaWewnetrzna")
	box(door_l, Vector3(0.095, belt_y - 0.2, 0.3), Vector3(0.03, 0.025, 0.22), black_trim, "PanelSzybDrzwi")
	cyl(door_l, Vector3(0.095, 0.44, 0.28), 0.095, 0.03, black_trim, "GlosnikDrzwi", Vector3(0, 0, PI / 2.0), 20)
	box(door_l, Vector3(0.095, 0.42, door_len - 0.32), Vector3(0.04, 0.16, 0.5), dash_m, "KieszenDrzwi")
	# Prawa tapicerka drzwi (stała) dla symetrii wnętrza.
	box(body, Vector3(half_w - 0.135, 0.28 + door_h / 2.0, (door_front_z + door_rear_z) / 2.0), Vector3(0.035, door_h - 0.08, door_len - 0.08), interior_m, "TapicerkaDrzwiP")
	box(body, Vector3(half_w - 0.165, belt_y - 0.24, (door_front_z + door_rear_z) / 2.0), Vector3(0.05, 0.07, door_len - 0.3), dash_low_m, "PodlokietnikDrzwiP")
	cyl(body, Vector3(half_w - 0.16, 0.44, door_front_z + 0.28), 0.095, 0.03, black_trim, "GlosnikDrzwiP", Vector3(0, 0, PI / 2.0), 20)
	# --- Koła: zewnętrzna ścianka równo z błotnikiem ---
	var wheel_style := "alloy"
	if built:
		wheel_style = "steel"
	elif teslo:
		wheel_style = "teslo"
	elif pickup:
		wheel_style = "pickup"
	var wheels: Array = []
	var spins: Array = []
	for wz in [-wheel_z, wheel_z]:
		for sx in [-1.0, 1.0]:
			var w := build_wheel(root, Vector3(sx * (half_w - 0.115), wheel_y, wz), sx, sport, wheel_style, rust and wz > 0.0 and sx < 0.0)
			wheels.append(w["steer"])
			spins.append(w["spin"])
			# Chlapacz za kołem.
			box(body, Vector3(sx * (half_w - 0.1), 0.2, wz + 0.42), Vector3(0.2, 0.34, 0.03), black_trim, "Chlapacz")
	# --- Rdza, wgniecenia i pęknięta lampa grata / brud ---
	if rust:
		var rust_m := mat(Color(0.36, 0.18, 0.09), 0.05, 0.98)
		var rust2_m := mat(Color(0.48, 0.26, 0.12), 0.05, 0.98)
		var rng := RandomNumberGenerator.new()
		rng.seed = 12345
		for i in range(44):
			var sx := -1.0 if i % 2 == 0 else 1.0
			var rz := rng.randf_range(-half_l + 0.25, half_l - 0.25)
			var ry := rng.randf_range(0.3, belt_y - 0.12)
			if i < 14: # rdza głównie na nadkolach i progach
				rz = (wheel_z if i % 4 < 2 else -wheel_z) + rng.randf_range(-0.42, 0.42)
				ry = rng.randf_range(0.3, 0.72)
			sphere(body, Vector3(sx * (half_w + 0.001), ry, rz), rng.randf_range(0.025, 0.075), rust_m if i % 3 else rust2_m, "Rdza", Vector3(0.07, rng.randf_range(0.45, 0.9), rng.randf_range(0.8, 1.7)))
		# Wgniecenia: ciemniejsze, lekko wklęsłe plamy na drzwiach i błotniku.
		for dent in [Vector3(-half_w - 0.004, 0.62, 0.15), Vector3(half_w + 0.004, 0.7, -1.55), Vector3(half_w + 0.004, 0.55, 1.5)]:
			sphere(body, dent, 0.12, paint_mat(paint.darkened(0.08), true, true), "Wgniecenie", Vector3(0.05, 0.55, 1.1))
		# Błotnik w innym odcieniu (wymieniany po stłuczce) i pęknięta lampa.
		box(body, Vector3(-half_w - 0.002, (nose_top + 0.42) / 2.0, -half_l + 0.24), Vector3(0.012, nose_top - 0.46, 0.44), paint_mat(paint.lerp(Color(0.2, 0.35, 0.7), 0.35), true, true), "BlotnikInnyKolor")
		box(body, Vector3(-(half_w - 0.33), nose_y + 0.02, -half_l - 0.115), Vector3(0.3, 0.13, 0.012), mat(Color(0.62, 0.64, 0.66, 0.9), 0.1, 0.85), "PeknietaLampa")
		for i in range(4):
			beam(body, Vector3(-(half_w - 0.33), nose_y + 0.02, -half_l - 0.125), Vector3(-(half_w - 0.33) + cos(float(i) * 1.7) * 0.16, nose_y + 0.02 + sin(float(i) * 1.7) * 0.06, -half_l - 0.125), 0.006, 0.006, mat(Color(0.95, 0.95, 0.95), 0, 0.4), "PekniecieLampy")
		# Taśma na lusterku i brakujący kołpak robią klimat grata.
		box(body, Vector3(-half_w - 0.16, belt_y + 0.09, hood_rear_z + 0.16), Vector3(0.09, 0.04, 0.13), mat(Color(0.75, 0.72, 0.68), 0, 0.9), "TasmaLusterka", Vector3(0, 0, 0.3))
	if dirty:
		var mud_m := mat(Color(0.3, 0.22, 0.14), 0, 1)
		var rng2 := RandomNumberGenerator.new()
		rng2.seed = 777
		for i in range(26):
			var sx := -1.0 if i % 2 == 0 else 1.0
			sphere(body, Vector3(sx * (half_w + 0.002), rng2.randf_range(0.26, 0.52), rng2.randf_range(-half_l + 0.3, half_l - 0.3)), rng2.randf_range(0.04, 0.11), mud_m, "Bloto", Vector3(0.12, 0.6, 1.4))
	# --- Wnętrze FPP: deska, zegary, ekran, kierownica ---
	var dash_face_z := dash_z + 0.24
	var dash_top_y := cowl_y - 0.035
	# Górna poduszka deski pochylona ku szybie + czoło deski ku kierowcy.
	slope(body, 0, width - 0.42, hood_rear_z + 0.1, cowl_y - 0.02, dash_face_z, dash_top_y, 0.05, dash_m, "DeskaGora")
	box(body, Vector3(0, dash_top_y - 0.16, dash_face_z), Vector3(width - 0.42, 0.3, 0.09), dash_m, "DeskaCzolo", Vector3(0.1, 0, 0))
	box(body, Vector3(0, dash_top_y - 0.36, dash_face_z - 0.02), Vector3(width - 0.46, 0.16, 0.12), dash_low_m, "DeskaDol")
	# Listwa ozdobna przez całą deskę + przeszycia.
	box(body, Vector3(0, dash_top_y - 0.09, dash_face_z + 0.05), Vector3(width - 0.48, 0.045, 0.02), trim_m, "ListwaDeski")
	for i in range(14):
		box(body, Vector3(-0.65 + float(i) * 0.1, dash_top_y - 0.035, dash_face_z + 0.045), Vector3(0.045, 0.008, 0.008), mat(Color(0.85, 0.8, 0.7), 0, 0.8), "PrzeszycieDeski")
	# Nawiewy z żaluzjami (4 szt.) w chromowanych ramkach.
	for vx in [-0.62, -0.14, 0.24, 0.62]:
		box(body, Vector3(vx, dash_top_y - 0.17, dash_face_z + 0.05), Vector3(0.24, 0.085, 0.025), chrome_m, "RamkaNawiewu")
		box(body, Vector3(vx, dash_top_y - 0.17, dash_face_z + 0.058), Vector3(0.21, 0.06, 0.02), black_trim, "Nawiew")
		for s in range(3):
			box(body, Vector3(vx, dash_top_y - 0.19 + float(s) * 0.02, dash_face_z + 0.07), Vector3(0.2, 0.007, 0.008), dash_low_m, "ZaluzjaNawiewu")
	# Schowek pasażera z klamką, przycisk awaryjnych, pokrętła klimatyzacji.
	box(body, Vector3(0.5, dash_top_y - 0.34, dash_face_z + 0.045), Vector3(0.52, 0.2, 0.025), dash_low_m, "Schowek")
	box(body, Vector3(0.5, dash_top_y - 0.27, dash_face_z + 0.065), Vector3(0.16, 0.025, 0.02), chrome_m, "KlamkaSchowka")
	box(body, Vector3(0.05, dash_top_y - 0.24, dash_face_z + 0.055), Vector3(0.075, 0.06, 0.02), mat(Color(0.9, 0.08, 0.08), 0.2, 0.4, 0.8), "Awaryjne")
	label(body, Vector3(0.05, dash_top_y - 0.24, dash_face_z + 0.07), "▲", 30, Color.WHITE, Vector3.ZERO, 0.0011)
	for kx in [-0.02, 0.14, 0.3]:
		cyl(body, Vector3(kx, dash_top_y - 0.4, dash_face_z + 0.05), 0.038, 0.035, black_trim, "PokretloKlimy", Vector3(PI / 2.0, 0, 0), 18)
		box(body, Vector3(kx, dash_top_y - 0.375, dash_face_z + 0.07), Vector3(0.01, 0.03, 0.01), mat(Color(0.4, 0.8, 1), 0, 0.4, 0.8), "WskaznikPokretla")
	# Zestaw zegarów pod daszkiem: dwa proporcjonalne cyferblaty z liczbami.
	var cluster_y := eye_y - 0.23
	var cluster_z := dash_face_z + 0.03
	box(body, Vector3(-0.39, cluster_y, cluster_z - 0.05), Vector3(0.56, 0.3, 0.1), dash_m, "ObudowaZegarow")
	slope(body, -0.39, 0.6, cluster_z - 0.07, cluster_y + 0.165, cluster_z + 0.07, cluster_y + 0.135, 0.03, dash_m, "DaszekZegarow")
	var needles: Array = []
	var gauge_data := [
		{"x": -0.53, "unit": "km/h", "max": 220.0, "step": 20.0, "label_step": 40.0},
		{"x": -0.25, "unit": "x1000 obr" if car_id == "golfik" or built or pickup else ("kW" if teslo else "obr/min"), "max": 8.0, "step": 1.0, "label_step": 1.0},
	]
	for g in gauge_data:
		var gx: float = float(g["x"])
		cyl(body, Vector3(gx, cluster_y, cluster_z), 0.098, 0.035, chrome_m, "ObreczZegara", Vector3(PI / 2.0, 0, 0), 36)
		cyl(body, Vector3(gx, cluster_y, cluster_z + 0.012), 0.088, 0.03, mat(Color(0.07, 0.08, 0.11), 0.3, 0.45), "Cyferblat", Vector3(PI / 2.0, 0, 0), 36)
		var gmax: float = g["max"]
		var gstep: float = g["step"]
		var ticks := int(gmax / gstep)
		for t in range(ticks + 1):
			var f := float(t) / float(ticks)
			# Wskazówka gry: rot.z = 225° - 270°*f, igła wzdłuż +X.
			var ang := deg_to_rad(225.0 - 270.0 * f)
			var dir := Vector2(cos(ang), sin(ang))
			var big := int(round(float(t) * gstep)) % int(g["label_step"]) == 0
			box(body, Vector3(gx + dir.x * 0.074, cluster_y + dir.y * 0.074, cluster_z + 0.03), Vector3(0.02 if big else 0.012, 0.006, 0.006), mat(Color(1, 0.3, 0.2) if f > 0.82 else Color.WHITE, 0, 0.4, 0.5), "PodzialkaZegara", Vector3(0, 0, ang))
			if big:
				var num := int(round(float(t) * gstep))
				label(body, Vector3(gx + dir.x * 0.056, cluster_y + dir.y * 0.056, cluster_z + 0.032), str(num), 30, Color(0.92, 0.95, 1), Vector3.ZERO, 0.00075)
		label(body, Vector3(gx, cluster_y - 0.045, cluster_z + 0.032), str(g["unit"]), 26, Color(0.65, 0.8, 1), Vector3.ZERO, 0.0007)
		var needle := Node3D.new()
		needle.name = "Wskazowka"
		needle.position = Vector3(gx, cluster_y, cluster_z + 0.038)
		body.add_child(needle)
		box(needle, Vector3(0.034, 0, 0), Vector3(0.082, 0.009, 0.006), mat(Color(1, 0.25, 0.1), 0, 0.4, 0.9), "Igla")
		box(needle, Vector3(-0.014, 0, 0), Vector3(0.028, 0.013, 0.006), mat(Color(1, 0.25, 0.1), 0, 0.4, 0.9), "IglaOgon")
		needle.rotation.z = deg_to_rad(225.0)
		needles.append(needle)
		cyl(body, Vector3(gx, cluster_y, cluster_z + 0.04), 0.014, 0.014, chrome_m, "OsWskazowki", Vector3(PI / 2.0, 0, 0), 14)
	# Mały wyświetlacz między zegarami: bieg i przebieg.
	box(body, Vector3(-0.39, cluster_y - 0.02, cluster_z + 0.02), Vector3(0.082, 0.13, 0.02), mat(Color(0.05, 0.14, 0.22), 0.2, 0.3, 0.9), "WyswietlaczZegarow")
	label(body, Vector3(-0.39, cluster_y + 0.015, cluster_z + 0.035), "P", 40, Color(0.5, 1, 0.6), Vector3.ZERO, 0.001)
	label(body, Vector3(-0.39, cluster_y - 0.05, cluster_z + 0.035), "128450 km", 24, Color(0.75, 0.9, 1), Vector3.ZERO, 0.00065)
	# Kontrolki pod zegarami.
	for i in range(5):
		var cc: Color = [Color(0.2, 0.9, 0.3), Color(1, 0.75, 0.1), Color(0.3, 0.6, 1), Color(1, 0.3, 0.2), Color(0.2, 0.9, 0.3)][i]
		cyl(body, Vector3(-0.51 + float(i) * 0.06, cluster_y - 0.125, cluster_z + 0.02), 0.011, 0.01, mat(cc, 0, 0.4, 1.2), "Kontrolka", Vector3(PI / 2.0, 0, 0), 10)
	# Ekran środkowy z mapą (grat: radio + uchwyt telefonu).
	var has_screen := car_id != "golfik"
	var nav_label: Label3D = null
	if has_screen:
		var scr := Node3D.new()
		scr.name = "EkranSrodkowy"
		scr.position = Vector3(0.22, dash_top_y - 0.13, dash_face_z + 0.06)
		scr.rotation.x = -0.12
		body.add_child(scr)
		box(scr, Vector3.ZERO, Vector3(0.44, 0.28, 0.035), black_trim, "RamkaEkranu")
		box(scr, Vector3(0, 0.01, 0.02), Vector3(0.4, 0.24, 0.012), mat(Color(0.07, 0.2, 0.34), 0.2, 0.25, 1.0), "Ekran")
		# Rysowana mapa: drogi i strzałka nawigacji na ekranie.
		box(scr, Vector3(-0.08, 0.0, 0.028), Vector3(0.035, 0.22, 0.004), mat(Color(0.85, 0.88, 0.8), 0, 0.5, 0.6), "DrogaMapa", Vector3(0, 0, 0.25))
		box(scr, Vector3(0.05, 0.03, 0.028), Vector3(0.3, 0.03, 0.004), mat(Color(0.85, 0.88, 0.8), 0, 0.5, 0.6), "DrogaMapa", Vector3(0, 0, -0.18))
		box(scr, Vector3(-0.02, -0.05, 0.03), Vector3(0.05, 0.07, 0.005), mat(Color(0.2, 0.7, 1), 0, 0.4, 1.4), "StrzalkaNawigacji", Vector3(0, 0, 0.5))
		nav_label = label(scr, Vector3(0, -0.095, 0.032), "MAPA", 30, Color(0.8, 0.95, 1), Vector3.ZERO, 0.0012)
	else:
		box(body, Vector3(0.24, dash_top_y - 0.28, dash_face_z + 0.045), Vector3(0.44, 0.17, 0.04), black_trim, "RadioGrata")
		box(body, Vector3(0.24, dash_top_y - 0.245, dash_face_z + 0.07), Vector3(0.3, 0.055, 0.012), mat(Color(0.12, 0.2, 0.1), 0.1, 0.4, 0.8), "WyswietlaczRadia")
		label(body, Vector3(0.24, dash_top_y - 0.245, dash_face_z + 0.08), "FM 98.5", 30, Color(0.55, 1, 0.45), Vector3.ZERO, 0.001)
		for kx in [0.07, 0.41]:
			cyl(body, Vector3(kx, dash_top_y - 0.33, dash_face_z + 0.07), 0.032, 0.03, dash_low_m, "GalkaRadia", Vector3(PI / 2.0, 0, 0), 16)
		for i in range(5):
			box(body, Vector3(0.13 + float(i) * 0.055, dash_top_y - 0.33, dash_face_z + 0.068), Vector3(0.04, 0.022, 0.012), dash_low_m, "PrzyciskRadia")
	var phone_mount := Node3D.new()
	phone_mount.name = "UchwytTelefonu"
	phone_mount.position = Vector3(-0.08, dash_top_y - 0.1, dash_face_z + 0.14)
	phone_mount.rotation.x = -0.28
	body.add_child(phone_mount)
	rod(body, Vector3(-0.08, dash_top_y - 0.16, dash_face_z + 0.05), Vector3(-0.08, dash_top_y - 0.13, dash_face_z + 0.12), 0.014, black_trim, "RamieUchwytu", 10)
	box(phone_mount, Vector3(0, -0.105, -0.012), Vector3(0.11, 0.025, 0.04), black_trim, "PolkaUchwytu")
	for sx in [-1.0, 1.0]:
		box(phone_mount, Vector3(sx * 0.055, -0.02, 0.005), Vector3(0.018, 0.13, 0.03), black_trim, "SzczekaUchwytu")
	# Kierownica: cała w kadrze FPP, na kolumnie z manetkami.
	var steering := Node3D.new()
	steering.name = "Kierownica"
	steering.position = Vector3(-0.39, eye_y - 0.28, dash_face_z + 0.3)
	steering.rotation.x = deg_to_rad(-16)
	body.add_child(steering)
	rod(body, Vector3(-0.39, eye_y - 0.33, dash_face_z - 0.02), Vector3(-0.39, eye_y - 0.285, dash_face_z + 0.26), 0.045, dash_m, "KolumnaKierownicy", 14)
	box(body, Vector3(-0.39, eye_y - 0.31, dash_face_z + 0.1), Vector3(0.17, 0.11, 0.24), dash_m, "ObudowaKolumny", Vector3(-0.28, 0, 0))
	rod(body, Vector3(-0.47, eye_y - 0.3, dash_face_z + 0.16), Vector3(-0.62, eye_y - 0.27, dash_face_z + 0.2), 0.013, black_trim, "ManetkaKierunkowskazow", 10)
	rod(body, Vector3(-0.31, eye_y - 0.3, dash_face_z + 0.16), Vector3(-0.17, eye_y - 0.27, dash_face_z + 0.2), 0.013, black_trim, "ManetkaWycieraczek", 10)
	torus(steering, Vector3.ZERO, 0.158, 0.196, wheel_m, "WieniecKierownicy", Vector3(PI / 2.0, 0, 0))
	torus(steering, Vector3(0, 0, -0.012), 0.168, 0.19, mat(Color(0.5, 0.35, 0.2) if car_id == "golfik" else Color(0.3, 0.3, 0.34), 0.2, 0.6), "ObszycieKierownicy", Vector3(PI / 2.0, 0, 0))
	for sx in [-1.0, 1.0]:
		box(steering, Vector3(sx * 0.105, -0.01, 0), Vector3(0.14, 0.055, 0.04), wheel_m, "RamieKierownicy", Vector3(0, 0, sx * 0.12))
		box(steering, Vector3(sx * 0.115, 0.005, 0.028), Vector3(0.07, 0.04, 0.016), black_trim, "PrzyciskiKierownicy")
	box(steering, Vector3(0, -0.105, 0), Vector3(0.06, 0.15, 0.04), wheel_m, "RamieKierownicyDol")
	sphere(steering, Vector3(0, 0, 0.012), 0.075, dash_m, "PoduszkaKierownicy", Vector3(1.2, 0.9, 0.5))
	cyl(steering, Vector3(0, 0, 0.055), 0.032, 0.016, chrome_m, "EmblematKierownicy", Vector3(PI / 2.0, 0, 0), 18)
	label(steering, Vector3(0, 0, 0.068), "B", 32, Color(0.95, 0.75, 0.1), Vector3.ZERO, 0.0012)
	# Fotele przednie: siedzisko z boczkami, oparcie, zagłówek na prętach, pasy.
	var cushion_y := eye_y - 0.62
	for sx in [-1.0, 1.0]:
		var seat_x: float = sx * 0.4
		box(body, Vector3(seat_x, cushion_y - 0.14, seat_z), Vector3(0.5, 0.1, 0.5), black_trim, "PodstawaFotela")
		for rx in [-0.18, 0.18]:
			box(body, Vector3(seat_x + rx, cushion_y - 0.2, seat_z), Vector3(0.05, 0.04, 0.56), dark_m, "SzynaFotela")
		box(body, Vector3(seat_x, cushion_y, seat_z), Vector3(0.54, 0.15, 0.54), seat_m, "Siedzisko")
		for bx in [-1.0, 1.0]:
			cyl(body, Vector3(seat_x + bx * 0.26, cushion_y + 0.05, seat_z), 0.075, 0.5, seat_side_m, "BoczekSiedziska", Vector3(PI / 2.0, 0, 0), 14)
		var back := Node3D.new()
		back.name = "OparcieFotela"
		back.position = Vector3(seat_x, cushion_y + 0.05, seat_z + 0.28)
		back.rotation.x = 0.16
		body.add_child(back)
		box(back, Vector3(0, 0.26, 0), Vector3(0.54, 0.56, 0.14), seat_m, "Oparcie")
		for bx in [-1.0, 1.0]:
			cyl(back, Vector3(bx * 0.26, 0.26, -0.03), 0.075, 0.5, seat_side_m, "BoczekOparcia", Vector3.ZERO, 14)
		for i in range(4):
			box(back, Vector3(0, 0.08 + float(i) * 0.12, -0.075), Vector3(0.4, 0.016, 0.01), seat_side_m, "PrzeszycieFotela")
		for hx in [-0.09, 0.09]:
			rod(back, Vector3(hx, 0.5, 0.02), Vector3(hx, 0.62, 0.02), 0.011, chrome_m, "PretZaglowka", 8)
		box(back, Vector3(0, 0.69, 0.02), Vector3(0.3, 0.16, 0.11), seat_m, "Zaglowek")
		# Pas bezpieczeństwa: taśma po oparciu, klamra z czerwonym przyciskiem.
		beam(body, Vector3(seat_x + sx * 0.24, cushion_y + 0.52, seat_z + 0.34), Vector3(seat_x - sx * 0.16, cushion_y + 0.1, seat_z + 0.2), 0.055, 0.012, mat(Color(0.08, 0.08, 0.1), 0, 0.95), "PasBezpieczenstwa")
		box(body, Vector3(seat_x - sx * 0.3, cushion_y + 0.1, seat_z + 0.18), Vector3(0.05, 0.13, 0.07), black_trim, "KlamraPasa")
		box(body, Vector3(seat_x - sx * 0.3, cushion_y + 0.15, seat_z + 0.18), Vector3(0.052, 0.04, 0.05), mat(Color(0.9, 0.1, 0.1), 0.2, 0.5), "PrzyciskKlamry")
	# Kanapa tylna (pickup: schowek za fotelami).
	if not pickup:
		var bench_z := seat_z + 0.58
		box(body, Vector3(0, cushion_y - 0.02, bench_z), Vector3(width - 0.55, 0.16, 0.5), seat_m, "KanapaSiedzisko")
		box(body, Vector3(0, cushion_y + 0.22, bench_z + 0.27), Vector3(width - 0.55, 0.48, 0.14), seat_m, "KanapaOparcie", Vector3(0.18, 0, 0))
		for hx in [-0.42, 0.0, 0.42]:
			box(body, Vector3(hx, cushion_y + 0.5, bench_z + 0.33), Vector3(0.28, 0.13, 0.1), seat_m, "ZaglowekTyl")
		box(body, Vector3(0, cushion_y + 0.12, bench_z + 0.18), Vector3(0.24, 0.09, 0.34), seat_side_m, "PodlokietnikTyl")
		# Półka za kanapą pod tylną szybą.
		slope(body, 0, width - 0.6, bench_z + 0.34, cushion_y + 0.34, rear_glass_bot_z - 0.04, belt_y - 0.06, 0.03, interior_m, "PolkaTylna")
	else:
		box(body, Vector3(0, cushion_y - 0.05, seat_z + 0.62), Vector3(width - 0.6, 0.34, 0.3), interior_m, "SchowekZaFotelami")
	# Tunel środkowy, dźwignia P R N D, kubki, podłokietnik.
	var console_top := cushion_y + 0.12
	box(body, Vector3(0, console_top - 0.16, (dash_face_z + seat_z + 0.45) / 2.0), Vector3(0.32, 0.34, seat_z + 0.45 - dash_face_z), interior_m, "TunelSrodkowy")
	box(body, Vector3(0, console_top + 0.01, seat_z + 0.32), Vector3(0.3, 0.09, 0.42), dash_m, "PodlokietnikSrodkowy")
	var lever_z := dash_face_z + 0.42
	box(body, Vector3(-0.07, console_top + 0.005, lever_z), Vector3(0.17, 0.02, 0.34), black_trim, "BramkaDzwigni")
	cyl(body, Vector3(-0.07, console_top + 0.02, lever_z), 0.075, 0.07, mat(Color(0.1, 0.1, 0.12), 0, 0.95), "MieszekDzwigni", Vector3.ZERO, 18, 0.045)
	var lever := Node3D.new()
	lever.name = "DzwigniaBiegow"
	lever.position = Vector3(-0.07, console_top + 0.03, lever_z)
	body.add_child(lever)
	rod(lever, Vector3.ZERO, Vector3(0, 0.13, -0.015), 0.016, chrome_m, "DrazekDzwigni", 10)
	sphere(lever, Vector3(0, 0.145, -0.018), 0.037, dash_m, "GalkaDzwigni", Vector3(0.85, 1.15, 1.25))
	box(lever, Vector3(0, 0.155, -0.065), Vector3(0.045, 0.06, 0.02), chrome_m, "PrzyciskDzwigni")
	var gear_letters := ["P", "R", "N", "D"]
	for i in range(4):
		label(body, Vector3(0.045, console_top + 0.018, lever_z - 0.12 + float(i) * 0.08), gear_letters[i], 30, Color(0.5, 1, 0.6) if i == 0 else Color(0.9, 0.93, 1), Vector3(-PI / 2.0, 0, 0), 0.0011)
	for cx2 in [-0.08, 0.08]:
		torus(body, Vector3(cx2, console_top + 0.012, lever_z + 0.3), 0.042, 0.058, black_trim, "UchwytKubka", Vector3.ZERO)
		cyl(body, Vector3(cx2, console_top - 0.01, lever_z + 0.3), 0.045, 0.05, dark_m, "DnoKubka", Vector3.ZERO, 18)
	box(body, Vector3(0.09, console_top + 0.015, lever_z - 0.02), Vector3(0.07, 0.02, 0.11), black_trim, "HamulecPostojowy")
	label(body, Vector3(0.09, console_top + 0.028, lever_z - 0.02), "(P)", 26, Color(0.9, 0.9, 0.9), Vector3(-PI / 2.0, 0, 0), 0.0009)
	# Pedały, podnóżek, dywaniki.
	for px in [-0.5, -0.33]:
		rod(body, Vector3(px, cushion_y - 0.05, dash_face_z - 0.12), Vector3(px, cushion_y - 0.22, dash_face_z + 0.02), 0.016, dark_m, "RamiePedalu", 8)
		box(body, Vector3(px, cushion_y - 0.26, dash_face_z + 0.04), Vector3(0.11, 0.17, 0.025), black_trim, "Pedal", Vector3(-0.45, 0, 0))
	box(body, Vector3(-0.66, cushion_y - 0.28, dash_face_z + 0.02), Vector3(0.13, 0.2, 0.03), dark_m, "Podnozek", Vector3(-0.45, 0, 0))
	for sx in [-1.0, 1.0]:
		box(body, Vector3(sx * 0.4, 0.5, seat_z - 0.25), Vector3(0.52, 0.02, 0.78), mat(Color(0.1, 0.1, 0.13), 0, 1), "Dywanik")
		box(body, Vector3(sx * 0.4, 0.512, seat_z - 0.25), Vector3(0.46, 0.006, 0.7), mat(Color(0.16, 0.15, 0.2), 0, 1), "DywanikSrodek")
	# Osłony przeciwsłoneczne, lusterko wsteczne, lampka, uchwyty sufitowe.
	for sx in [-1.0, 1.0]:
		box(body, Vector3(sx * 0.4, roof_y - 0.065, ws_top_z + 0.1), Vector3(0.44, 0.018, 0.17), headliner_m, "OslonaPrzeciwsloneczna", Vector3(0.35, 0, 0))
		box(body, Vector3(sx * 0.4, roof_y - 0.088, ws_top_z + 0.125), Vector3(0.18, 0.01, 0.1), mat(Color(0.45, 0.58, 0.7), 0.95, 0.08), "LusterkoOslony", Vector3(0.35, 0, 0))
		beam(body, Vector3(sx * (glass_x - 0.06), roof_y - 0.07, cabin_z - 0.25), Vector3(sx * (glass_x - 0.06), roof_y - 0.07, cabin_z + 0.05), 0.03, 0.025, interior_m, "UchwytSufitowy")
	rod(body, Vector3(0, roof_y - 0.04, ws_top_z + 0.06), Vector3(0, roof_y - 0.17, ws_top_z + 0.12), 0.016, black_trim, "NozkaLusterkaWstecznego", 10)
	box(body, Vector3(0, roof_y - 0.21, ws_top_z + 0.13), Vector3(0.34, 0.12, 0.03), black_trim, "LusterkoWsteczne")
	box(body, Vector3(0, roof_y - 0.21, ws_top_z + 0.148), Vector3(0.31, 0.095, 0.008), mat(Color(0.4, 0.52, 0.65), 0.95, 0.06), "SzkloWsteczne")
	box(body, Vector3(0, roof_y - 0.065, cabin_z - 0.15), Vector3(0.3, 0.025, 0.14), mat(Color(1, 0.95, 0.85), 0.1, 0.4, 0.9), "LampkaSufitowa")
	var cabin_light := OmniLight3D.new()
	cabin_light.position = Vector3(0, roof_y - 0.22, cabin_z)
	cabin_light.light_energy = 0.42
	cabin_light.light_color = Color(1, 0.93, 0.8)
	cabin_light.omni_range = 2.6
	body.add_child(cabin_light)
	return {
		"root": root, "body": body, "wheels": wheels, "spins": spins,
		"steering": steering, "door_l": door_l, "hood": hood, "trunk": trunk,
		"needles": needles, "headlights": headlights, "lever": lever,
		"length": length, "width": width, "roof_y": roof_y, "cabin_z": cabin_z,
		"nav_label": nav_label, "has_screen": has_screen, "phone_mount": phone_mount,
		"seat_pos": Vector3(-0.39, eye_y - 0.5, seat_z),
	}

static func add_conversion_visual(root: Node3D, kind: String) -> void:
	# Widoczny efekt przeróbki na aucie; wymiary bierze z metadanych modelu,
	# więc nic nie lewituje ani nie tonie w karoserii niezależnie od auta.
	var old := root.get_node_or_null("Przerobka")
	if old:
		old.queue_free()
	if kind == "":
		return
	var g := Node3D.new()
	g.name = "Przerobka"
	root.add_child(g)
	var roof_y: float = root.get_meta("roof_y", 1.46)
	var length: float = root.get_meta("length", 4.32)
	var width: float = root.get_meta("width", 1.8)
	var wheel_z: float = root.get_meta("wheel_z", 1.32)
	var cabin_z: float = root.get_meta("cabin_z", 0.12)
	var half_l := length / 2.0
	var half_w := width / 2.0
	var dark_m := mat(Color(0.1, 0.1, 0.12), 0.45, 0.65)
	var chrome_m := mat(Color(0.85, 0.88, 0.93), 1.0, 0.15)
	if kind.contains("plug") or kind.contains("pług"):
		var blade_m := mat(Color(0.95, 0.6, 0.05), 0.55, 0.42)
		box(g, Vector3(0, 0.44, -half_l - 0.62), Vector3(2.35, 0.72, 0.09), blade_m, "PlugSniezny", Vector3(0.16, 0, 0))
		box(g, Vector3(0, 0.1, -half_l - 0.56), Vector3(2.35, 0.09, 0.16), dark_m, "LemieszPluga")
		box(g, Vector3(0, 0.82, -half_l - 0.68), Vector3(2.35, 0.07, 0.12), blade_m, "RantPluga", Vector3(0.5, 0, 0))
		for sx in [-1.0, 1.0]:
			beam(g, Vector3(sx * 0.55, 0.42, -half_l - 0.55), Vector3(sx * 0.55, 0.36, -half_l + 0.25), 0.09, 0.11, dark_m, "RamiePluga")
			rod(g, Vector3(sx * 0.3, 0.78, -half_l - 0.6), Vector3(sx * 0.3, 0.62, -half_l + 0.1), 0.032, chrome_m, "SilownikPluga", 12)
			box(g, Vector3(sx * 1.08, 0.86, -half_l - 0.62), Vector3(0.16, 0.12, 0.06), mat(Color(1, 0.9, 0.6), 0.3, 0.3, 1.6), "LampaPluga")
	elif kind.contains("neon"):
		var neon_m := mat(Color(0.2, 0.9, 1), 0, 0.3, 3.2)
		for sx in [-1.0, 1.0]:
			rod(g, Vector3(sx * (half_w - 0.06), 0.15, -wheel_z + 0.3), Vector3(sx * (half_w - 0.06), 0.15, wheel_z - 0.3), 0.026, neon_m, "NeonBok", 12)
		rod(g, Vector3(-half_w + 0.25, 0.15, -half_l + 0.12), Vector3(half_w - 0.25, 0.15, -half_l + 0.12), 0.026, neon_m, "NeonPrzod", 12)
		rod(g, Vector3(-half_w + 0.25, 0.15, half_l - 0.12), Vector3(half_w - 0.25, 0.15, half_l - 0.12), 0.026, neon_m, "NeonTyl", 12)
		var glow := OmniLight3D.new()
		glow.light_color = Color(0.2, 0.8, 1)
		glow.light_energy = 1.7
		glow.omni_range = 4.5
		glow.position = Vector3(0, 0.28, 0)
		g.add_child(glow)
	elif kind.contains("taks"):
		for sx in [-1.0, 1.0]:
			box(g, Vector3(sx * 0.2, roof_y + 0.055, cabin_z), Vector3(0.06, 0.05, 0.2), dark_m, "StopkaSzyldTaxi")
		box(g, Vector3(0, roof_y + 0.16, cabin_z), Vector3(0.58, 0.17, 0.3), mat(Color(1, 0.85, 0.1), 0.2, 0.4, 0.9), "SzyldTaxi")
		label(g, Vector3(0, roof_y + 0.16, cabin_z - 0.16), "TAXI", 56, Color.BLACK, Vector3(0, PI, 0), 0.0022)
		label(g, Vector3(0, roof_y + 0.16, cabin_z + 0.16), "TAXI", 56, Color.BLACK, Vector3.ZERO, 0.0022)
		for sx in [-1.0, 1.0]:
			box(g, Vector3(sx * (half_w + 0.004), 0.62, 0), Vector3(0.014, 0.16, wheel_z * 2.0 - 0.7), mat(Color(0.08, 0.08, 0.09), 0.3, 0.6), "PasTaxi")
	elif kind.contains("karet") or kind.contains("radiow"):
		box(g, Vector3(0, roof_y + 0.075, cabin_z), Vector3(0.96, 0.05, 0.34), dark_m, "PodstawaBelki")
		box(g, Vector3(-0.25, roof_y + 0.16, cabin_z), Vector3(0.44, 0.13, 0.3), mat(Color(0.1, 0.3, 1), 0.3, 0.25, 2.2), "KogutNiebieski")
		box(g, Vector3(0.25, roof_y + 0.16, cabin_z), Vector3(0.44, 0.13, 0.3), mat(Color(1, 0.1, 0.1), 0.3, 0.25, 2.2), "KogutCzerwony")
		var beacon := OmniLight3D.new()
		beacon.light_color = Color(0.4, 0.45, 1)
		beacon.light_energy = 1.4
		beacon.omni_range = 6.0
		beacon.position = Vector3(0, roof_y + 0.35, cabin_z)
		g.add_child(beacon)
		for sx in [-1.0, 1.0]:
			box(g, Vector3(sx * (half_w + 0.004), 0.66, 0), Vector3(0.014, 0.2, wheel_z * 2.0 - 0.6), mat(Color(0.95, 0.95, 0.95) if kind.contains("karet") else Color(0.1, 0.25, 0.8), 0.3, 0.5), "PasSluzbowy")
			if kind.contains("karet"):
				box(g, Vector3(sx * (half_w + 0.012), 0.66, 0.2), Vector3(0.014, 0.26, 0.08), mat(Color(0.9, 0.1, 0.12), 0.2, 0.5), "KrzyzKaretki")
				box(g, Vector3(sx * (half_w + 0.012), 0.66, 0.2), Vector3(0.014, 0.08, 0.26), mat(Color(0.9, 0.1, 0.12), 0.2, 0.5), "KrzyzKaretki")
	elif kind.contains("monster") or kind.contains("lift") or kind.contains("teren"):
		for wz in [-wheel_z, wheel_z]:
			for sx in [-1.0, 1.0]:
				var big := Node3D.new()
				big.position = Vector3(sx * (half_w - 0.02), 0.53, wz)
				g.add_child(big)
				cyl(big, Vector3.ZERO, 0.46, 0.36, mat(Color(0.05, 0.05, 0.06), 0, 0.96), "KoloMonster", Vector3(0, 0, PI / 2.0), 28)
				for i in range(16):
					var a := TAU * float(i) / 16.0
					box(big, Vector3(0, sin(a) * 0.465, cos(a) * 0.465), Vector3(0.38, 0.07, 0.14), mat(Color(0.05, 0.05, 0.06), 0, 0.96), "BieznikMonster", Vector3(a, 0.3 if i % 2 == 0 else -0.3, 0))
				cyl(big, Vector3(sx * 0.17, 0, 0), 0.2, 0.05, mat(Color(0.25, 0.26, 0.3), 0.8, 0.4), "FelgaMonster", Vector3(0, 0, PI / 2.0), 20)
				box(g, Vector3(sx * (half_w - 0.05), 0.32, wz + 0.58), Vector3(0.3, 0.5, 0.04), dark_m, "ChlapaczMonster")
	elif kind.contains("kamper") or kind.contains("food"):
		var box_m := mat(Color(0.95, 0.93, 0.88), 0.25, 0.5)
		var cz := cabin_z + 0.95
		box(g, Vector3(0, roof_y + 0.34, cz), Vector3(width - 0.18, 0.72, 1.95), box_m, "ZabudowaKamper")
		# Boczne osłony zabudowy schodzące do klapy — nic nie wisi w powietrzu.
		for sx in [-1.0, 1.0]:
			box(g, Vector3(sx * (half_w - 0.13), (roof_y + 0.98) / 2.0, cz + 0.52), Vector3(0.06, roof_y - 0.94, 0.95), box_m, "OslonaZabudowy")
		box(g, Vector3(0, (roof_y + 0.98) / 2.0, cz + 0.98), Vector3(width - 0.24, roof_y - 0.94, 0.06), box_m, "TylZabudowy")
		box(g, Vector3(0, roof_y + 0.71, cz), Vector3(width - 0.05, 0.07, 2.05), mat(Color(0.85, 0.83, 0.78), 0.3, 0.5), "DachZabudowy")
		for sx in [-1.0, 1.0]:
			box(g, Vector3(sx * (half_w - 0.08), roof_y + 0.42, cz - 0.35), Vector3(0.03, 0.38, 0.85), mat(Color(0.45, 0.68, 0.85, 0.55), 0.8, 0.12), "OknoZabudowy")
			box(g, Vector3(sx * (half_w - 0.08), roof_y + 0.1, cz), Vector3(0.03, 0.12, 1.8), mat(Color(0.2, 0.55, 0.8), 0.4, 0.45), "PasZabudowy")
		box(g, Vector3(half_w - 0.08, roof_y + 0.28, cz + 0.62), Vector3(0.03, 0.62, 0.5), mat(Color(0.88, 0.86, 0.8), 0.3, 0.55), "DrzwiZabudowy")
		if kind.contains("food"):
			box(g, Vector3(-half_w - 0.28, roof_y + 0.62, cz - 0.2), Vector3(0.55, 0.04, 1.3), mat(Color(0.9, 0.25, 0.2), 0.3, 0.5), "MarkizaFoodTruck", Vector3(0, 0, 0.18))
			label(g, Vector3(-half_w - 0.1, roof_y + 0.42, cz - 0.35), "BURGERY", 48, Color(0.9, 0.25, 0.2), Vector3(0, -PI / 2.0, 0), 0.002)
	elif kind.contains("spoiler") or kind.contains("drift") or kind.contains("rajd") or kind.contains("wysci"):
		box(g, Vector3(0, roof_y - 0.08, half_l - 0.22), Vector3(width - 0.16, 0.045, 0.42), dark_m, "SpoilerPrzerobka", Vector3(0.12, 0, 0))
		for sx in [-1.0, 1.0]:
			box(g, Vector3(sx * (half_w - 0.12), roof_y - 0.1, half_l - 0.22), Vector3(0.03, 0.16, 0.44), dark_m, "BoczekSpoilera")
			beam(g, Vector3(sx * 0.6, roof_y - 0.12, half_l - 0.22), Vector3(sx * 0.6, roof_y - 0.52, half_l - 0.3), 0.055, 0.16, dark_m, "NogaSpoilera")
			box(g, Vector3(sx * (half_w - 0.03), 0.2, 0), Vector3(0.09, 0.16, wheel_z * 2.0 - 0.75), dark_m, "ProgSportowy")
		box(g, Vector3(0, 0.2, -half_l - 0.08), Vector3(width - 0.14, 0.1, 0.24), dark_m, "Splitter")
		box(g, Vector3(0, 0.62, -half_l + 0.5), Vector3(0.5, 0.05, 0.7), dark_m, "WlotMaskiSport", Vector3(0.14, 0, 0))
	else:
		# Ogólny efekt: dokładki, progi i pasek LED.
		box(g, Vector3(0, 0.22, -half_l - 0.06), Vector3(width - 0.16, 0.13, 0.18), dark_m, "DokladkaPrzod")
		box(g, Vector3(0, 0.34, -half_l - 0.14), Vector3(width - 0.5, 0.04, 0.03), mat(Color(0.8, 0.95, 1), 0, 0.3, 2.2), "PasekLEDPrzerobka")
		for sx in [-1.0, 1.0]:
			box(g, Vector3(sx * (half_w - 0.03), 0.2, 0), Vector3(0.09, 0.15, wheel_z * 2.0 - 0.8), dark_m, "ProgPrzerobka")
		box(g, Vector3(0, 0.24, half_l + 0.05), Vector3(width - 0.24, 0.12, 0.16), dark_m, "DokladkaTyl")
