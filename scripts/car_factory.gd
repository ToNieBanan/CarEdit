class_name CarFactory
extends RefCounted
## Proceduralne, szczegółowe modele aut budowane kodem (bez plików .blend).
## Auto patrzy w stronę -Z (przód na -Z), kierowca po lewej (x ujemne).

static func mat(color: Color, metallic: float = 0.0, roughness: float = 0.6, emission: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	if color.a < 0.999:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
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

static func cyl(parent: Node3D, pos: Vector3, radius: float, height: float, material: Material, node_name: String = "Cyl", rot: Vector3 = Vector3.ZERO, sides: int = 24) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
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

static func label(parent: Node3D, pos: Vector3, text: String, size: int = 64, color: Color = Color.WHITE, rot: Vector3 = Vector3.ZERO) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.006 if size >= 80 else 0.0018
	l.modulate = color
	l.outline_size = 8
	l.outline_modulate = Color(0, 0, 0, 0.85)
	l.position = pos
	l.rotation = rot
	l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	l.no_depth_test = false
	parent.add_child(l)
	return l

static func build_wheel(parent: Node3D, pos: Vector3, side: float, sport: bool) -> Dictionary:
	# Pivot skrętu (przód) -> pivot obrotu koła -> opona/felga/hamulec.
	var steer := Node3D.new()
	steer.name = "WheelSteer"
	steer.position = pos
	parent.add_child(steer)
	var spin := Node3D.new()
	spin.name = "WheelSpin"
	steer.add_child(spin)
	var tire_m := mat(Color(0.05, 0.05, 0.06), 0.0, 0.95)
	var rim_m := mat(Color(0.78, 0.82, 0.88), 0.9, 0.25)
	var disc_m := mat(Color(0.62, 0.65, 0.7), 0.95, 0.35)
	var dark_m := mat(Color(0.12, 0.12, 0.14), 0.4, 0.7)
	# Opona: gruby walec + bieżnik z klocków dookoła + ścianka boczna.
	cyl(spin, Vector3.ZERO, 0.34, 0.26, tire_m, "Opona", Vector3(0, 0, PI / 2.0), 32)
	for i in range(16):
		var a := TAU * float(i) / 16.0
		var p := Vector3(0, sin(a) * 0.345, cos(a) * 0.345)
		box(spin, p, Vector3(0.27, 0.045, 0.09), tire_m, "Bieznik", Vector3(a, 0, 0))
	# Tarcza hamulcowa WIDOCZNA za ramionami felgi + czerwony zacisk.
	var disc_x := -side * 0.045
	cyl(spin, Vector3(disc_x, 0, 0), 0.205, 0.035, disc_m, "TarczaHamulcowa", Vector3(0, 0, PI / 2.0), 32)
	for i in range(10):
		var a := TAU * float(i) / 10.0
		cyl(spin, Vector3(disc_x + side * 0.02, sin(a) * 0.155, cos(a) * 0.155), 0.016, 0.012, dark_m, "OtworTarczy", Vector3(0, 0, PI / 2.0), 10)
	box(spin, Vector3(disc_x, 0.13, -0.13), Vector3(0.09, 0.16, 0.1), mat(Color(0.85, 0.08, 0.08), 0.3, 0.4), "ZaciskHamulca")
	# Felga: obręcz, 5 ramion, piasta i 5 ŚRUB.
	var rim_x := side * 0.105
	var rim := MeshInstance3D.new()
	rim.name = "FelgaObrecz"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.185
	torus.outer_radius = 0.235
	torus.rings = 28
	torus.ring_segments = 10
	torus.material = rim_m
	rim.mesh = torus
	rim.position = Vector3(rim_x, 0, 0)
	rim.rotation = Vector3(0, 0, PI / 2.0)
	spin.add_child(rim)
	for i in range(5):
		var a := TAU * float(i) / 5.0
		var spoke_pos := Vector3(rim_x, sin(a) * 0.115, cos(a) * 0.115)
		box(spin, spoke_pos, Vector3(0.045, 0.24, 0.075 if sport else 0.095), rim_m, "RamieFelgi", Vector3(a + PI / 2.0, 0, 0))
	cyl(spin, Vector3(rim_x, 0, 0), 0.075, 0.06, rim_m, "Piasta", Vector3(0, 0, PI / 2.0), 20)
	for i in range(5):
		var a := TAU * float(i) / 5.0 + 0.31
		cyl(spin, Vector3(rim_x + side * 0.035, sin(a) * 0.045, cos(a) * 0.045), 0.016, 0.03, mat(Color(0.25, 0.27, 0.3), 0.9, 0.3), "SrubaKola", Vector3(0, 0, PI / 2.0), 6)
	return {"steer": steer, "spin": spin}

static func build(car_id: String, paint: Color, dirty: bool = false, rust: bool = false) -> Dictionary:
	var root := Node3D.new()
	root.name = "Auto_" + car_id
	var sport := car_id == "porsze"
	var pickup := car_id == "pickup"
	var teslo := car_id == "teslo"
	var length := 4.4
	var width := 1.82
	var body_y := 0.62
	if pickup:
		length = 5.1
		width = 1.95
		body_y = 0.78
	elif sport:
		length = 4.5
		width = 1.9
		body_y = 0.52
	elif teslo:
		length = 4.7
	var paint_m := mat(paint.darkened(0.18) if dirty else paint, 0.35, 0.38 if not dirty else 0.65)
	var dark_m := mat(Color(0.08, 0.08, 0.1), 0.3, 0.8)
	var chrome_m := mat(Color(0.8, 0.84, 0.9), 0.95, 0.18)
	var glass_m := mat(Color(0.55, 0.78, 0.95, 0.32), 0.25, 0.08)
	var interior_m := mat(Color(0.32, 0.34, 0.4), 0.0, 0.85)
	var dash_m := mat(Color(0.58, 0.6, 0.66), 0.05, 0.7)
	var wheel_m := mat(Color(0.62, 0.5, 0.38), 0.15, 0.55)
	var seat_m := mat(Color(0.36, 0.34, 0.42) if not sport else Color(0.55, 0.1, 0.1), 0.0, 0.85)
	var body := Node3D.new()
	body.name = "Karoseria"
	root.add_child(body)
	# Dolna bryła, progi, zderzaki — koła NIE są schowane w karoserii.
	box(body, Vector3(0, body_y, 0), Vector3(width, 0.62, length), paint_m, "BrylaDolna")
	box(body, Vector3(0, body_y - 0.36, 0), Vector3(width - 0.12, 0.18, length - 0.3), dark_m, "Podloga")
	box(body, Vector3(0, body_y - 0.12, -length / 2.0 - 0.06), Vector3(width - 0.05, 0.34, 0.18), paint_m, "ZderzakPrzod")
	box(body, Vector3(0, body_y - 0.1, length / 2.0 + 0.06), Vector3(width - 0.05, 0.36, 0.18), paint_m, "ZderzakTyl")
	for sx in [-1.0, 1.0]:
		box(body, Vector3(sx * (width / 2.0 + 0.01), body_y - 0.34, 0), Vector3(0.07, 0.14, length - 1.5), dark_m, "Prog")
		# Linie drzwi i klamki osadzone na karoserii.
		box(body, Vector3(sx * (width / 2.0 + 0.006), body_y + 0.05, -0.55), Vector3(0.012, 0.52, 0.02), dark_m, "LiniaDrzwi")
		box(body, Vector3(sx * (width / 2.0 + 0.006), body_y + 0.05, 0.55), Vector3(0.012, 0.52, 0.02), dark_m, "LiniaDrzwi")
		box(body, Vector3(sx * (width / 2.0 + 0.03), body_y + 0.18, -0.18), Vector3(0.05, 0.045, 0.2), chrome_m, "Klamka")
		box(body, Vector3(sx * (width / 2.0 + 0.03), body_y + 0.18, 0.82), Vector3(0.05, 0.045, 0.2), chrome_m, "Klamka")
	# Maska (otwierana) i bagażnik.
	var hood := Node3D.new()
	hood.name = "Maska"
	hood.position = Vector3(0, body_y + 0.31, -0.85)
	body.add_child(hood)
	box(hood, Vector3(0, 0.0, -0.62), Vector3(width - 0.22, 0.07, 1.3), paint_m, "MaskaBlacha", Vector3(0.05, 0, 0))
	var trunk := Node3D.new()
	trunk.name = "Bagaznik"
	trunk.position = Vector3(0, body_y + 0.31, 1.15)
	body.add_child(trunk)
	if not pickup:
		box(trunk, Vector3(0, 0, 0.55), Vector3(width - 0.24, 0.07, 1.05), paint_m, "BagaznikBlacha", Vector3(-0.04, 0, 0))
	else:
		# Paka pickupa ze ściankami.
		box(body, Vector3(0, body_y + 0.05, 1.75), Vector3(width - 0.2, 0.1, 1.7), dark_m, "PakaPodloga")
		for sx in [-1.0, 1.0]:
			box(body, Vector3(sx * (width / 2.0 - 0.06), body_y + 0.32, 1.75), Vector3(0.1, 0.55, 1.7), paint_m, "PakaSciana")
		box(body, Vector3(0, body_y + 0.32, 2.58), Vector3(width - 0.1, 0.55, 0.09), paint_m, "KlapaPaki")
	# Kabina: dach, słupki, szyby (przezroczyste).
	var cabin_z := 0.12 if not pickup else -0.55
	var cabin_len := 2.1 if not pickup else 1.9
	var roof_y := body_y + 1.18
	if sport:
		roof_y = body_y + 0.95
	box(body, Vector3(0, roof_y, cabin_z), Vector3(width - 0.26, 0.1, cabin_len - 0.45), paint_m, "Dach")
	box(body, Vector3(0, roof_y - 0.055, cabin_z), Vector3(width - 0.4, 0.03, cabin_len - 0.6), mat(Color(0.82, 0.8, 0.76), 0, 0.95), "Podsufitka")
	# Szyba przednia i tylna — pochylone, przezroczyste.
	box(body, Vector3(0, (body_y + 0.32 + roof_y) / 2.0, cabin_z - cabin_len / 2.0 + 0.18), Vector3(width - 0.4, 0.72, 0.03), glass_m, "SzybaPrzednia", Vector3(-0.42, 0, 0))
	box(body, Vector3(0, (body_y + 0.32 + roof_y) / 2.0, cabin_z + cabin_len / 2.0 - 0.16), Vector3(width - 0.42, 0.66, 0.03), glass_m, "SzybaTylna", Vector3(0.38, 0, 0))
	for sx in [-1.0, 1.0]:
		box(body, Vector3(sx * (width / 2.0 - 0.2), (body_y + 0.32 + roof_y) / 2.0, cabin_z), Vector3(0.03, 0.62, cabin_len - 0.5), glass_m, "SzybaBoczna")
		# Słupki A i B.
		box(body, Vector3(sx * (width / 2.0 - 0.2), (body_y + 0.32 + roof_y) / 2.0, cabin_z - cabin_len / 2.0 + 0.22), Vector3(0.055, 0.85, 0.07), paint_m, "SlupekA", Vector3(-0.42, 0, 0))
		box(body, Vector3(sx * (width / 2.0 - 0.2), (body_y + 0.32 + roof_y) / 2.0, cabin_z + 0.35), Vector3(0.055, 0.75, 0.07), paint_m, "SlupekB")
		# Lusterka z kierunkowskazem, osadzone na drzwiach.
		box(body, Vector3(sx * (width / 2.0 + 0.05), body_y + 0.48, cabin_z - cabin_len / 2.0 + 0.3), Vector3(0.26, 0.05, 0.06), paint_m, "RamieLusterka")
		box(body, Vector3(sx * (width / 2.0 + 0.18), body_y + 0.5, cabin_z - cabin_len / 2.0 + 0.3), Vector3(0.07, 0.17, 0.26), paint_m, "Lusterko")
		box(body, Vector3(sx * (width / 2.0 + 0.18), body_y + 0.5, cabin_z - cabin_len / 2.0 + 0.44), Vector3(0.06, 0.13, 0.015), chrome_m, "SzkloLusterka")
		box(body, Vector3(sx * (width / 2.0 + 0.2), body_y + 0.42, cabin_z - cabin_len / 2.0 + 0.17), Vector3(0.06, 0.035, 0.02), mat(Color(1, 0.55, 0.05), 0, 0.3, 0.7), "KierunkowskazLusterka")
	for sx in [-1.0, 1.0]:
		box(body, Vector3(sx * (width / 2.0 - 0.2), (body_y + 0.32 + roof_y) / 2.0, cabin_z + cabin_len / 2.0 - 0.2), Vector3(0.07, 0.85, 0.1), paint_m, "SlupekC", Vector3(0.38, 0, 0))
		box(body, Vector3(sx * (width / 2.0 - 0.03), body_y + 0.42, cabin_z + 0.1), Vector3(0.06, 0.24, cabin_len - 0.35), paint_m, "GornyPanelDrzwi")
	box(body, Vector3(0, body_y + 0.42, cabin_z + cabin_len / 2.0 - 0.02), Vector3(width - 0.3, 0.26, 0.08), paint_m, "PanelTylnyKabiny")
	box(body, Vector3(0, roof_y - 0.06, cabin_z - cabin_len / 2.0 + 0.42), Vector3(width - 0.34, 0.09, 0.09), paint_m, "BelkaSzybyPrzedniej")
	# Drzwi kierowcy (otwierane przy wsiadaniu) — panel na zawiasie z przodu.
	var door_l := Node3D.new()
	door_l.name = "DrzwiKierowcy"
	door_l.position = Vector3(-width / 2.0 - 0.01, body_y + 0.05, -0.58)
	body.add_child(door_l)
	box(door_l, Vector3(0, 0, 0.52), Vector3(0.05, 0.58, 1.04), paint_m, "PanelDrzwi")
	box(door_l, Vector3(0.045, 0, 0.52), Vector3(0.03, 0.5, 0.95), interior_m, "TapicerkaDrzwi")
	box(door_l, Vector3(0.075, 0.12, 0.82), Vector3(0.03, 0.04, 0.18), chrome_m, "KlamkaWewnetrzna")
	# Przód: grill (Teslo bez grilla), reflektory z soczewkami i paskiem LED.
	if not teslo:
		box(body, Vector3(0, body_y + 0.08, -length / 2.0 - 0.1), Vector3(0.85, 0.26, 0.06), dark_m, "Grill")
		for i in range(4):
			box(body, Vector3(0, body_y - 0.01 + float(i) * 0.06, -length / 2.0 - 0.135), Vector3(0.8, 0.025, 0.02), chrome_m, "ListwaGrilla")
	else:
		box(body, Vector3(0, body_y + 0.05, -length / 2.0 - 0.1), Vector3(0.7, 0.2, 0.05), paint_m, "NosTeslo")
	var headlights: Array = []
	for sx in [-1.0, 1.0]:
		var lamp_pos := Vector3(sx * (width / 2.0 - 0.34), body_y + 0.14, -length / 2.0 - 0.09)
		box(body, lamp_pos, Vector3(0.52, 0.2, 0.09), mat(Color(0.75, 0.88, 1.0), 0.6, 0.15, 0.35), "Reflektor")
		for k in range(2):
			cyl(body, lamp_pos + Vector3((float(k) - 0.5) * 0.22, 0.01, -0.055), 0.062, 0.04, mat(Color(0.95, 0.98, 1), 0.2, 0.1, 1.2), "Soczewka", Vector3(PI / 2.0, 0, 0), 18)
		box(body, lamp_pos + Vector3(0, 0.075, -0.055), Vector3(0.48, 0.035, 0.02), mat(Color(0.8, 0.95, 1), 0, 0.2, 2.2), "PasekLED")
		box(body, lamp_pos + Vector3(sx * 0.2, -0.06, -0.055), Vector3(0.14, 0.05, 0.02), mat(Color(1, 0.55, 0.05), 0, 0.3, 0.8), "KierunkowskazPrzod")
		var spot := SpotLight3D.new()
		spot.name = "SwiatloDrogowe"
		spot.position = lamp_pos + Vector3(0, 0, -0.15)
		spot.rotation = Vector3(deg_to_rad(-4), 0, 0) # przód auta = -Z
		spot.spot_range = 48.0
		spot.spot_angle = 32.0
		spot.light_energy = 0.0
		spot.light_color = Color(1, 0.97, 0.88)
		body.add_child(spot)
		headlights.append(spot)
		# Tylne światła.
		box(body, Vector3(sx * (width / 2.0 - 0.36), body_y + 0.16, length / 2.0 + 0.13), Vector3(0.5, 0.17, 0.07), mat(Color(0.85, 0.05, 0.08), 0.3, 0.25, 0.9), "SwiatloTylne")
	# Tablice, wydech, antena, wycieraczki, znaczek.
	box(body, Vector3(0, body_y - 0.18, -length / 2.0 - 0.17), Vector3(0.52, 0.13, 0.02), mat(Color.WHITE, 0, 0.4), "TablicaPrzod")
	label(body, Vector3(0, body_y - 0.18, -length / 2.0 - 0.185), "CE 2026", 42, Color(0.05, 0.05, 0.2), Vector3(0, PI, 0))
	box(body, Vector3(0, body_y - 0.05, length / 2.0 + 0.17), Vector3(0.52, 0.13, 0.02), mat(Color.WHITE, 0, 0.4), "TablicaTyl")
	label(body, Vector3(0, body_y - 0.05, length / 2.0 + 0.185), "CE 2026", 42, Color(0.05, 0.05, 0.2))
	if car_id == "golfik" or car_id == "zbudowane":
		cyl(body, Vector3(0.55, body_y - 0.38, length / 2.0 + 0.16), 0.045, 0.22, chrome_m, "Wydech", Vector3(PI / 2.0, 0, 0), 14)
	if sport:
		for sx in [-1.0, 1.0]:
			cyl(body, Vector3(sx * 0.55, body_y - 0.34, length / 2.0 + 0.16), 0.055, 0.24, chrome_m, "WydechSport", Vector3(PI / 2.0, 0, 0), 14)
		box(body, Vector3(0, roof_y - 0.25, length / 2.0 - 0.15), Vector3(width - 0.3, 0.06, 0.34), paint_m, "Spoiler")
		for sx in [-1.0, 1.0]:
			box(body, Vector3(sx * 0.6, roof_y - 0.42, length / 2.0 - 0.15), Vector3(0.07, 0.3, 0.2), dark_m, "NogaSpoilera")
	cyl(body, Vector3(0.45, roof_y + 0.09, cabin_z + 0.55), 0.012, 0.2, dark_m, "Antena", Vector3(0.25, 0, 0), 8)
	for sx in [-1.0, 1.0]:
		box(body, Vector3(sx * 0.38, body_y + 0.36, cabin_z - cabin_len / 2.0 + 0.05), Vector3(0.5, 0.025, 0.04), dark_m, "Wycieraczka", Vector3(0, sx * 0.12, sx * 0.18))
	cyl(body, Vector3(0, body_y + 0.12, -length / 2.0 - 0.15), 0.07, 0.03, chrome_m, "Znaczek", Vector3(PI / 2.0, 0, 0), 20)
	# Rdza i wgniecenia grata.
	if rust:
		var rust_m := mat(Color(0.45, 0.22, 0.1), 0.1, 0.95)
		var rng := RandomNumberGenerator.new()
		rng.seed = 12345
		for i in range(26):
			var sx := -1.0 if i % 2 == 0 else 1.0
			box(body, Vector3(sx * (width / 2.0 + 0.008), body_y + rng.randf_range(-0.28, 0.24), rng.randf_range(-length / 2.0 + 0.3, length / 2.0 - 0.3)), Vector3(0.015, rng.randf_range(0.06, 0.2), rng.randf_range(0.1, 0.4)), rust_m, "Rdza")
		box(body, Vector3(-(width / 2.0 - 0.34), body_y + 0.14, -length / 2.0 - 0.145), Vector3(0.2, 0.1, 0.01), mat(Color(0.4, 0.4, 0.42), 0, 0.9), "PeknietaLampa")
	# Koła + nadkola (ciemna wnęka + łuk błotnika).
	var wheel_z := length / 2.0 - 0.95
	var wheels: Array = []
	var spins: Array = []
	for wz in [-wheel_z, wheel_z]:
		for sx in [-1.0, 1.0]:
			var arch := MeshInstance3D.new()
			arch.name = "Nadkole"
			var at := TorusMesh.new()
			at.inner_radius = 0.37
			at.outer_radius = 0.46
			at.rings = 24
			at.ring_segments = 8
			at.material = dark_m
			arch.mesh = at
			arch.position = Vector3(sx * (width / 2.0 - 0.02), 0.36, wz)
			arch.rotation = Vector3(0, 0, PI / 2.0)
			body.add_child(arch)
			box(body, Vector3(sx * (width / 2.0 - 0.16), 0.42, wz), Vector3(0.1, 0.72, 0.86), mat(Color(0.04, 0.04, 0.05), 0, 1), "WnekaNadkola")
			var w := build_wheel(root, Vector3(sx * (width / 2.0 - 0.02), 0.345, wz), sx, sport)
			wheels.append(w["steer"])
			spins.append(w["spin"])
	# Wnętrze: deska, zegary, ekran, kierownica, fotele, pasy, dźwignia.
	var dash_z := cabin_z - cabin_len / 2.0 + 0.42
	box(body, Vector3(0, body_y - 0.28, cabin_z + 0.25), Vector3(width - 0.34, 0.06, cabin_len + 0.25), mat(Color(0.16, 0.17, 0.2), 0, 0.95), "PodlogaWnetrza")
	box(body, Vector3(0, body_y + 0.24, dash_z), Vector3(width - 0.36, 0.22, 0.42), dash_m, "DeskaRozdzielcza")
	box(body, Vector3(0, body_y + 0.36, dash_z + 0.02), Vector3(width - 0.4, 0.05, 0.38), mat(Color(0.55, 0.57, 0.63), 0.05, 0.7), "DeskaGora")
	for sx in [-1.0, 1.0]:
		for k in range(2):
			box(body, Vector3(sx * (0.32 + float(k) * 0.34), body_y + 0.3, dash_z + 0.22), Vector3(0.24, 0.07, 0.02), dark_m, "Nawiew")
	box(body, Vector3(-0.39, body_y + 0.64, dash_z + 0.16), Vector3(0.78, 0.34, 0.14), dash_m, "ObudowaZegarow")
	var needles: Array = []
	for gx in [-0.6, -0.18]:
		cyl(body, Vector3(gx, body_y + 0.64, dash_z + 0.21), 0.135, 0.04, chrome_m, "ObreczZegara", Vector3(PI / 2.0, 0, 0), 32)
		cyl(body, Vector3(gx, body_y + 0.64, dash_z + 0.23), 0.12, 0.035, mat(Color(0.06, 0.06, 0.09), 0.2, 0.5), "Zegar", Vector3(PI / 2.0, 0, 0), 28)
		for t in range(9):
			var a := deg_to_rad(-225.0 + float(t) * 33.75)
			box(body, Vector3(gx + sin(a) * 0.1, body_y + 0.64 + cos(a) * 0.1, dash_z + 0.255), Vector3(0.014, 0.034, 0.008), mat(Color.WHITE, 0, 0.4, 0.4), "PodzialkaZegara", Vector3(0, 0, -a))
		var needle := Node3D.new()
		needle.name = "Wskazowka"
		needle.position = Vector3(gx, body_y + 0.64, dash_z + 0.26)
		body.add_child(needle)
		box(needle, Vector3(0, 0.055, 0), Vector3(0.02, 0.12, 0.01), mat(Color(1, 0.25, 0.1), 0, 0.4, 0.8), "Igla")
		needle.rotation.z = deg_to_rad(225.0)
		needles.append(needle)
	label(body, Vector3(-0.6, body_y + 0.52, dash_z + 0.26), "km/h", 28, Color(0.8, 0.9, 1))
	label(body, Vector3(-0.18, body_y + 0.52, dash_z + 0.26), "obr/min" if car_id == "golfik" else "kW", 28, Color(0.8, 0.9, 1))
	# Ekran środkowy z mapą.
	var has_screen := car_id != "golfik"
	var nav_label: Label3D = null
	if has_screen:
		box(body, Vector3(0.3, body_y + 0.54, dash_z + 0.2), Vector3(0.52, 0.34, 0.06), dash_m, "EkranRamka")
		box(body, Vector3(0.3, body_y + 0.64, dash_z + 0.235), Vector3(0.42, 0.26, 0.012), mat(Color(0.08, 0.25, 0.4), 0, 0.3, 0.9), "Ekran")
		nav_label = label(body, Vector3(0.3, body_y + 0.52, dash_z + 0.25), "MAPA\nNAWIGACJA", 26, Color(0.75, 0.95, 1))
	else:
		# Grat nie ma ekranu: tylko radio i miejsce na uchwyt telefonu.
		box(body, Vector3(0.28, body_y + 0.44, dash_z + 0.2), Vector3(0.46, 0.2, 0.05), dash_m, "RadioGrata")
		label(body, Vector3(0.28, body_y + 0.42, dash_z + 0.235), "RADIO FM", 28, Color(0.9, 0.8, 0.5))
	var phone_mount := Node3D.new()
	phone_mount.name = "UchwytTelefonu"
	phone_mount.position = Vector3(-0.02, body_y + 0.56, dash_z + 0.28)
	phone_mount.rotation.x = -0.28
	body.add_child(phone_mount)
	box(phone_mount, Vector3(0, -0.1, -0.02), Vector3(0.05, 0.12, 0.05), dark_m, "NozkaUchwytu")
	# Kierownica na kolumnie.
	var steering := Node3D.new()
	steering.name = "Kierownica"
	steering.position = Vector3(-0.39, body_y + 0.5, dash_z + 0.55)
	cyl(body, Vector3(-0.39, body_y + 0.52, dash_z + 0.38), 0.04, 0.34, dash_m, "KolumnaKierownicy", Vector3(PI / 2.0 - 0.31, 0, 0), 12)
	steering.rotation.x = deg_to_rad(-18)
	body.add_child(steering)
	var wheel_rim := MeshInstance3D.new()
	var wt := TorusMesh.new()
	wt.inner_radius = 0.185
	wt.outer_radius = 0.225
	wt.rings = 32
	wt.ring_segments = 10
	wt.material = wheel_m
	wheel_rim.mesh = wt
	wheel_rim.rotation.x = PI / 2.0
	steering.add_child(wheel_rim)
	box(steering, Vector3(0, 0, 0), Vector3(0.38, 0.075, 0.055), wheel_m, "RamieKierownicy")
	box(steering, Vector3(0, -0.11, 0), Vector3(0.085, 0.22, 0.055), wheel_m, "RamieKierownicy")
	cyl(steering, Vector3(0, 0, 0.035), 0.085, 0.05, dash_m, "SrodekKierownicy", Vector3(PI / 2.0, 0, 0), 18)
	# Fotele z zagłówkami, pasy, tunel z dźwignią P R N D, pedały.
	for sx in [-1.0, 1.0]:
		var seat_x: float = sx * 0.4
		box(body, Vector3(seat_x, body_y + 0.02, cabin_z + 0.42), Vector3(0.56, 0.16, 0.55), seat_m, "Siedzisko")
		box(body, Vector3(seat_x, body_y + 0.42, cabin_z + 0.72), Vector3(0.56, 0.72, 0.15), seat_m, "Oparcie", Vector3(0.14, 0, 0))
		box(body, Vector3(seat_x, body_y + 0.86, cabin_z + 0.8), Vector3(0.3, 0.18, 0.11), seat_m, "Zaglowek")
		box(body, Vector3(seat_x + sx * 0.2, body_y + 0.45, cabin_z + 0.62), Vector3(0.055, 0.66, 0.02), mat(Color(0.08, 0.08, 0.1), 0, 0.9), "PasBezpieczenstwa", Vector3(0.14, 0, sx * 0.35))
	box(body, Vector3(0, body_y + 0.05, cabin_z + 0.95), Vector3(width - 0.5, 0.45, 0.35), seat_m, "KanapaTylna")
	box(body, Vector3(0, body_y + 0.12, dash_z + 0.55), Vector3(0.3, 0.24, 0.85), interior_m, "TunelSrodkowy")
	cyl(body, Vector3(-0.14, body_y + 0.26, dash_z + 0.62), 0.09, 0.1, dark_m, "MieszekDzwigni")
	var lever := Node3D.new()
	lever.name = "DzwigniaBiegow"
	lever.position = Vector3(-0.14, body_y + 0.24, dash_z + 0.62)
	body.add_child(lever)
	cyl(lever, Vector3(0, 0.06, 0), 0.02, 0.14, chrome_m, "Drazek", Vector3(0.25, 0, 0), 10)
	sphere(lever, Vector3(0, 0.14, -0.018), 0.04, interior_m, "Galka")
	label(body, Vector3(0, body_y + 0.27, dash_z + 0.86), "P R N D", 40, Color(0.9, 0.95, 1), Vector3(-PI / 2.6, 0, 0))
	for px in [-0.52, -0.34]:
		box(body, Vector3(px, body_y - 0.18, dash_z + 0.18), Vector3(0.11, 0.2, 0.03), dark_m, "Pedal", Vector3(-0.5, 0, 0))
	var cabin_light := OmniLight3D.new()
	cabin_light.position = Vector3(0, roof_y - 0.18, cabin_z)
	cabin_light.light_energy = 0.38
	cabin_light.light_color = Color(1, 0.92, 0.78)
	cabin_light.omni_range = 2.4
	body.add_child(cabin_light)
	# Detale wnętrza: schowek, awaryjne, uchwyty na kubki, dywaniki, głośniki drzwi.
	box(body, Vector3(0.48, body_y + 0.18, dash_z + 0.23), Vector3(0.52, 0.24, 0.03), interior_m, "Schowek")
	box(body, Vector3(0.05, body_y + 0.34, dash_z + 0.24), Vector3(0.09, 0.07, 0.02), mat(Color(0.9, 0.08, 0.08), 0, 0.4, 0.7), "Awaryjne")
	for cx2 in [-0.08, 0.1]:
		cyl(body, Vector3(cx2, body_y + 0.25, dash_z + 0.82), 0.055, 0.025, dark_m, "UchwytKubka", Vector3.ZERO, 18)
	for sx in [-1.0, 1.0]:
		box(body, Vector3(sx * 0.4, body_y - 0.23, cabin_z + 0.15), Vector3(0.52, 0.025, 0.72), mat(Color(0.1, 0.1, 0.13), 0, 1), "Dywanik")
		cyl(body, Vector3(sx * (width / 2.0 - 0.24), body_y + 0.08, cabin_z - 0.25), 0.09, 0.03, dark_m, "GlosnikDrzwi", Vector3(0, 0, PI / 2.0), 18)
		box(body, Vector3(sx * (width / 2.0 + 0.012), body_y - 0.02, 0), Vector3(0.018, 0.07, length - 1.3), chrome_m, "ListwaBoczna")
	cyl(body, Vector3(width / 2.0 + 0.012, body_y + 0.22, length / 2.0 - 0.75), 0.09, 0.02, paint_m, "KlapkaWlewu", Vector3(0, 0, PI / 2.0), 20)
	# Osłony przeciwsłoneczne i lusterko wsteczne.
	for sx in [-1.0, 1.0]:
		box(body, Vector3(sx * 0.42, roof_y - 0.08, cabin_z - cabin_len / 2.0 + 0.5), Vector3(0.46, 0.025, 0.18), mat(Color(0.8, 0.78, 0.72), 0, 0.95), "OslonaPrzeciwsloneczna", Vector3(0.5, 0, 0))
	box(body, Vector3(0, roof_y - 0.12, cabin_z - cabin_len / 2.0 + 0.45), Vector3(0.06, 0.24, 0.06), dark_m, "NozkaLusterka")
	box(body, Vector3(0, roof_y - 0.28, cabin_z - cabin_len / 2.0 + 0.45), Vector3(0.32, 0.11, 0.03), dark_m, "LusterkoWsteczne")
	box(body, Vector3(0, roof_y - 0.28, cabin_z - cabin_len / 2.0 + 0.475), Vector3(0.29, 0.085, 0.008), chrome_m, "SzkloWsteczne")
	return {
		"root": root, "body": body, "wheels": wheels, "spins": spins,
		"steering": steering, "door_l": door_l, "hood": hood, "trunk": trunk,
		"needles": needles, "headlights": headlights, "lever": lever,
		"length": length, "width": width, "roof_y": roof_y, "cabin_z": cabin_z,
		"nav_label": nav_label, "has_screen": has_screen, "phone_mount": phone_mount,
		"seat_pos": Vector3(-0.39, body_y + 0.42, cabin_z + 0.38),
	}

static func add_conversion_visual(root: Node3D, kind: String) -> void:
	# Widoczny efekt przeróbki na aucie.
	var old := root.get_node_or_null("Przerobka")
	if old:
		old.queue_free()
	if kind == "":
		return
	var g := Node3D.new()
	g.name = "Przerobka"
	root.add_child(g)
	var dark_m := mat(Color(0.1, 0.1, 0.12), 0.4, 0.7)
	if kind.contains("plug") or kind.contains("pług"):
		box(g, Vector3(0, 0.42, -2.75), Vector3(2.3, 0.75, 0.12), mat(Color(0.95, 0.6, 0.05), 0.6, 0.4), "PlugSniezny", Vector3(0.18, 0, 0))
		for sx in [-1.0, 1.0]:
			box(g, Vector3(sx * 0.6, 0.45, -2.35), Vector3(0.1, 0.1, 0.8), dark_m, "RamiePluga")
	elif kind.contains("neon"):
		for sx in [-1.0, 1.0]:
			box(g, Vector3(sx * 0.92, 0.16, 0), Vector3(0.05, 0.05, 3.2), mat(Color(0.2, 0.9, 1), 0, 0.3, 3.0), "Neon")
		var glow := OmniLight3D.new()
		glow.light_color = Color(0.2, 0.8, 1)
		glow.light_energy = 1.6
		glow.omni_range = 4.5
		glow.position = Vector3(0, 0.25, 0)
		g.add_child(glow)
	elif kind.contains("taks"):
		box(g, Vector3(0, 1.72, 0.1), Vector3(0.55, 0.16, 0.3), mat(Color(1, 0.85, 0.1), 0, 0.4, 0.8), "SzyldTaxi")
		label(g, Vector3(0, 1.72, -0.06), "TAXI", 56, Color.BLACK, Vector3(0, PI, 0))
	elif kind.contains("karet") or kind.contains("radiow"):
		box(g, Vector3(0, 1.7, 0.1), Vector3(0.9, 0.14, 0.3), dark_m, "BelkaSygnalowa")
		box(g, Vector3(-0.24, 1.7, 0.1), Vector3(0.4, 0.15, 0.28), mat(Color(0.1, 0.3, 1), 0, 0.3, 2.0), "KogutNiebieski")
		box(g, Vector3(0.24, 1.7, 0.1), Vector3(0.4, 0.15, 0.28), mat(Color(1, 0.1, 0.1), 0, 0.3, 2.0), "KogutCzerwony")
	elif kind.contains("monster") or kind.contains("lift") or kind.contains("teren"):
		for wz in [-1.45, 1.45]:
			for sx in [-1.0, 1.0]:
				cyl(g, Vector3(sx * 0.9, 0.36, wz), 0.47, 0.4, mat(Color(0.05, 0.05, 0.06), 0, 0.95), "KoloMonster", Vector3(0, 0, PI / 2.0), 24)
	elif kind.contains("kamper") or kind.contains("food"):
		box(g, Vector3(0, 1.55, 1.15), Vector3(1.7, 0.85, 1.9), mat(Color(0.95, 0.93, 0.88), 0.2, 0.5), "Zabudowa")
		box(g, Vector3(-0.86, 1.6, 1.15), Vector3(0.03, 0.4, 0.9), mat(Color(0.55, 0.8, 0.95, 0.5), 0.3, 0.2), "OknoZabudowy")
	elif kind.contains("spoiler") or kind.contains("drift") or kind.contains("rajd") or kind.contains("wysci"):
		box(g, Vector3(0, 1.35, 2.05), Vector3(1.7, 0.06, 0.4), dark_m, "SpoilerPrzerobka")
		for sx in [-1.0, 1.0]:
			box(g, Vector3(sx * 0.65, 1.15, 2.05), Vector3(0.07, 0.4, 0.24), dark_m, "NogaSpoilera")
	else:
		# Ogólny efekt: dokładki i pasek LED.
		box(g, Vector3(0, 0.28, -2.32), Vector3(1.8, 0.14, 0.1), dark_m, "Dokladka")
		box(g, Vector3(0, 0.42, -2.38), Vector3(1.5, 0.04, 0.03), mat(Color(0.8, 0.95, 1), 0, 0.3, 2.0), "PasekLEDPrzerobka")
