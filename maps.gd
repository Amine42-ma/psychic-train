extends RefCounted
## Map themes. Index 0 is the original stadium.
const LIST := [
	{"name": "STADIUM"},
	{"name": "DESERT", "top": Color(.12,.2,.45), "hor": Color(.95,.55,.25), "sun": Color(1,.78,.5), "floor": Color(.34,.22,.1), "prop": Color(.62,.42,.2), "glow": Color(0,0,0), "sides": 4, "top_r": 0.0, "h": 38.0, "w": 26.0, "fx": Color(1,.75,.4,.5), "fall": Vector3(6,-.3,0)},
	{"name": "ICE", "top": Color(.1,.25,.5), "hor": Color(.75,.88,1), "sun": Color(.8,.9,1), "floor": Color(.22,.36,.48), "prop": Color(.65,.85,1), "glow": Color(.2,.55,.9), "sides": 6, "top_r": 0.0, "h": 34.0, "w": 9.0, "fx": Color(1,1,1,.9), "fall": Vector3(0,-3,0), "bounce": 1.15},
	{"name": "VOLCANO", "top": Color(.05,.01,.02), "hor": Color(.55,.12,.03), "sun": Color(1,.55,.35), "floor": Color(.1,.035,.025), "prop": Color(.09,.06,.06), "glow": Color(1,.25,.02), "sides": 9, "top_r": 0.25, "h": 30.0, "w": 24.0, "fx": Color(1,.45,.05,1), "fall": Vector3(0,2.5,0), "bumpers": [Vector2(20,0), Vector2(-20,0)]},
	{"name": "NEON CITY", "top": Color(.02,0,.07), "hor": Color(.32,.05,.42), "sun": Color(.7,.65,1), "floor": Color(.035,.02,.09), "prop": Color(.05,.04,.12), "glow": Color(.1,.8,1), "sides": 4, "top_r": 1.0, "h": 55.0, "w": 9.0, "fx": Color(0,0,0,0), "fall": Vector3.ZERO, "bumpers": [Vector2(18,30), Vector2(-18,30), Vector2(18,-30), Vector2(-18,-30)]},
	{"name": "SPACE", "top": Color(0,0,.01), "hor": Color(.04,.02,.12), "sun": Color(.85,.88,1), "floor": Color(.05,.06,.11), "prop": Color(.3,.2,.55), "glow": Color(.35,.15,.8), "sides": 16, "top_r": -1.0, "h": 26.0, "w": 13.0, "fx": Color(.8,.85,1,1), "fall": Vector3(0,-.15,0), "gravity": 0.6},
]


static func mat(col: Color, glow := Color(0,0,0), energy := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.6
	if glow != Color(0,0,0):
		m.emission_enabled = true
		m.emission = glow
		m.emission_energy_multiplier = energy
	return m


static func add(parent: Node, mesh: Mesh, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func apply(game: Node3D, arena: Node, ball: RigidBody3D) -> void:
	var d: Dictionary = LIST[clampi(G.map, 0, LIST.size() - 1)]
	if not d.has("top"):
		return
	for n in game.get_children():
		if n is WorldEnvironment:
			var sm := (n as WorldEnvironment).environment.sky.sky_material as ProceduralSkyMaterial
			sm.sky_top_color = d.top
			sm.sky_horizon_color = d.hor
			sm.ground_horizon_color = d.hor
		elif n is DirectionalLight3D and n.light_energy > 1.0:
			n.light_color = d.sun
	for n in arena.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var m := mi.get_surface_override_material(i) as StandardMaterial3D
			if m == null:
				continue
			# أرضية وجمهور خاصّان بكل ملعب
			var tex := ""
			if m.resource_name == "floor":
				tex = "res://map%d_floor" % G.map
				m.emission_texture = load(tex + "_em.png")
				m.albedo_texture = load(tex + ".png")
				m.albedo_color = Color.WHITE
				m.metallic = 0.0
				m.roughness = 0.3 if d.name == "ICE" else 0.7
			elif m.resource_name.begins_with("crowd"):
				tex = "res://map%d_%s.png" % [G.map, m.resource_name]
				m.albedo_texture = load(tex)
				m.emission_texture = load(tex)
	ball.gravity_scale *= float(d.get("gravity", 1.0))
	if d.has("bounce") and ball.physics_material_override:
		var pm := ball.physics_material_override.duplicate() as PhysicsMaterial
		pm.bounce = minf(1.0, pm.bounce * float(d.bounce))
		ball.physics_material_override = pm
	_scenery(game, d)
	_weather(game, d)
	_fans(game)
	for p in d.get("bumpers", []):
		_bumper(game, p, d.glow)


static func _scenery(game: Node3D, d: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = G.map * 77
	var glow: Color = d.glow
	for i in 22:
		var a := TAU * i / 22.0 + rng.randf() * 0.15
		var r := rng.randf_range(105.0, 160.0)
		var h: float = d.h * rng.randf_range(0.55, 1.4)
		var w: float = d.w * rng.randf_range(0.7, 1.3)
		var pos := Vector3(cos(a) * r, h * 0.5 - 4.0, sin(a) * r)
		var mesh: PrimitiveMesh
		if d.top_r < 0.0:  # planets and asteroids
			var s := SphereMesh.new()
			s.radius = w * (1.0 if i % 5 == 0 else 0.25)
			s.height = s.radius * 2.0
			mesh = s
			pos.y = rng.randf_range(20.0, 80.0)
		else:
			var c := CylinderMesh.new()
			c.bottom_radius = w
			c.top_radius = w * float(d.top_r)
			c.height = h
			c.radial_segments = d.sides
			c.rings = 1
			mesh = c
		mesh.material = mat(d.prop, glow, 0.35)
		add(game, mesh, pos)
		if glow != Color(0,0,0) and d.top_r > 0.0:  # lava craters / neon roofs
			var cap := CylinderMesh.new()
			cap.top_radius = w * float(d.top_r) * 1.05
			cap.bottom_radius = cap.top_radius
			cap.height = 1.2
			cap.radial_segments = d.sides
			cap.material = mat(glow, glow, 3.0)
			add(game, cap, pos + Vector3(0, h * 0.5, 0))


# مشجّعون عملاقون فوق المدرجات
static func _fans(game: Node3D) -> void:
	var tex: Texture2D = load("res://map%d_fan.png" % G.map)
	var spots: Array = []
	for k in 6:
		for side in [-1.0, 1.0]:
			spots.append(Vector3(side * 42.5, 15.5, (k - 2.5) * 19.0))
	for x in [-22.0, 0.0, 22.0]:
		for side in [-1.0, 1.0]:
			spots.append(Vector3(x, 15.5, side * 64.5))
	for p in spots:
		var s := Sprite3D.new()
		s.texture = tex
		s.pixel_size = 0.0125
		s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		s.position = p
		game.add_child(s)


static func _weather(game: Node3D, d: Dictionary) -> void:
	var col: Color = d.fx
	if col.a == 0.0:
		return
	var p := CPUParticles3D.new()
	p.amount = 350 if G.quality > 0 else 120
	p.lifetime = 8.0
	p.preprocess = 8.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(G.HW, 11.0, G.HL)
	p.position.y = 12.0
	p.gravity = Vector3.ZERO
	var v: Vector3 = d.fall
	p.direction = v.normalized()
	p.spread = 12.0
	p.initial_velocity_min = v.length() * 0.6
	p.initial_velocity_max = v.length() * 1.3
	var q := QuadMesh.new()
	q.size = Vector2(0.18, 0.18)
	var m := mat(col)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = G.tex("particle")
	q.material = m
	p.mesh = q
	game.add_child(p)


static func _bumper(game: Node3D, at: Vector2, glow: Color) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = Vector3(at.x, 1.8, at.y)
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.8
	body.physics_material_override = pm
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 2.0
	shape.height = 3.6
	cs.shape = shape
	body.add_child(cs)
	var c := CylinderMesh.new()
	c.top_radius = 2.0
	c.bottom_radius = 2.0
	c.height = 3.6
	c.material = mat(Color(.07,.07,.1), glow, 0.5)
	add(body, c, Vector3.ZERO)
	var ring := TorusMesh.new()
	ring.inner_radius = 1.85
	ring.outer_radius = 2.25
	ring.material = mat(glow, glow, 3.0)
	add(body, ring, Vector3(0, 1.8, 0))
	game.add_child(body)
