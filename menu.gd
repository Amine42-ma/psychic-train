class_name Menu
extends Node3D
## Main menu: rotating 3D car showcase + options panel.

signal play_pressed

var _turn: Node3D
var _car: Car
var _name_lbl: Label
var _bars := {}
var _updaters: Array[Callable] = []
var _cam: Camera3D
var _t := 0.0


func _ready() -> void:
	var greeter: Node = preload("res://voice.gd").new()
	add_child(greeter)
	greeter.say("welcome", "", 0.8)
	_build_world()
	_build_ui()
	_show_car()
	G.play_music(true)


# ------------------------------------------------------------------ 3D showcase
func _build_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.015, 0.03, 0.09)
	sm.sky_horizon_color = Color(0.16, 0.2, 0.38)
	sm.ground_horizon_color = Color(0.16, 0.2, 0.38)
	sm.ground_bottom_color = Color(0.01, 0.015, 0.03)
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.8
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	if G.quality > 0:
		env.glow_enabled = true
		env.glow_intensity = 0.5
		env.glow_bloom = 0.04
		env.glow_hdr_threshold = 1.15
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35.0, 40.0, 0.0)
	key.light_energy = 1.4
	key.shadow_enabled = G.quality > 0
	add_child(key)
	for i in 2:
		var o := OmniLight3D.new()
		o.light_color = G.TEAM_COLORS[i]
		o.light_energy = 3.0
		o.omni_range = 14.0
		o.position = Vector3(-5.0 if i == 0 else 5.0, 2.2, -3.5)
		add_child(o)

	# platform
	var pm := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 5.2
	cyl.bottom_radius = 5.4
	cyl.height = 0.3
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.05, 0.06, 0.1)
	m.metallic = 0.7
	m.roughness = 0.25
	cyl.material = m
	pm.mesh = cyl
	pm.position = Vector3(0, -0.56, 0)
	add_child(pm)
	var ring := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 4.95
	tor.outer_radius = 5.15
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(0.2, 0.6, 1.0)
	rm.emission_enabled = true
	rm.emission = Color(0.2, 0.6, 1.0)
	rm.emission_energy_multiplier = 3.0
	tor.material = rm
	ring.mesh = tor
	ring.position = Vector3(0, -0.4, 0)
	add_child(ring)

	_turn = Node3D.new()
	add_child(_turn)

	_cam = Camera3D.new()
	_cam.fov = 38.0
	_cam.position = Vector3(6.5, 2.3, 8.6)
	_cam.h_offset = -1.9
	add_child(_cam)
	_cam.look_at(Vector3(0, 0.15, 0), Vector3.UP)


func _show_car() -> void:
	if _car:
		_car.queue_free()
	_car = Car.new()
	_car.setup(G.CARS[G.car_id], 0, 0, false, true)
	_turn.add_child(_car)
	var spec: Dictionary = G.CARS[G.car_id]
	_name_lbl.text = spec.name
	_set_bar("SPEED", spec.s_speed)
	_set_bar("POWER", spec.s_power)
	_set_bar("HANDLING", spec.s_handling)


func _process(delta: float) -> void:
	_t += delta
	_turn.rotation.y += delta * 0.55
	_turn.position.y = sin(_t * 1.6) * 0.04


# ------------------------------------------------------------------ UI
func _set_bar(key: String, v: float) -> void:
	var b: ProgressBar = _bars[key]
	var tw := create_tween()
	tw.tween_property(b, "value", v * 100.0, 0.25)


func _segment(labels: Array, current: int, on_change: Callable, col := Color(0.2, 0.4, 0.85)) -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	var grp := ButtonGroup.new()
	for i in labels.size():
		var b := G.make_button(str(labels[i]), col, 24, true)
		b.button_group = grp
		b.button_pressed = (i == current)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 52)
		var idx := i
		b.pressed.connect(func(): on_change.call(idx))
		hb.add_child(b)
	return hb


func _row(title: String, content: Control) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.add_child(G.make_label(title, 18, Color(0.65, 0.75, 1.0)))
	v.add_child(content)
	return v


func _toggle(text: String, on: bool, setter: Callable) -> Button:
	var b := G.make_button("", Color(0.25, 0.3, 0.42), 20, true)
	b.button_pressed = on
	b.custom_minimum_size = Vector2(0, 48)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var upd := func():
		b.text = "%s: %s" % [tr(text), tr("ON" if b.button_pressed else "OFF")]
	upd.call()
	_updaters.append(upd)
	b.toggled.connect(func(v: bool):
		setter.call(v)
		upd.call())
	return b


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)

	var panel := PanelContainer.new()
	panel.anchor_bottom = 1.0
	panel.offset_left = 18.0
	panel.offset_top = 14.0
	panel.offset_bottom = -14.0
	panel.offset_right = 590.0
	var sb := G.style_box(Color(0.03, 0.05, 0.11, 0.82), 20, Color(0.25, 0.4, 0.8, 0.8), 2)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", sb)
	root.add_child(panel)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	panel.add_child(outer)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(scroll)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 9)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(vb)

	var title := G.make_label("NITRO NOVA", 58, Color.WHITE, 8)
	title.add_theme_color_override("font_outline_color", Color(0.1, 0.35, 0.9, 0.9))
	vb.add_child(title)
	vb.add_child(G.make_label("ROCKET CAR SOCCER", 20, Color(1.0, 0.6, 0.2)))

	vb.add_child(_row("LANGUAGE", _segment(["EN", "العربية", "FR", "हिन्दी", "ES"], G.LANGS.find(G.lang), func(i):
		G.lang = G.LANGS[i]
		TranslationServer.set_locale(G.lang)
		for u in _updaters:
			u.call()
		G.save_settings())))

	# car selector
	var cr := HBoxContainer.new()
	cr.add_theme_constant_override("separation", 10)
	var bl := G.make_button("<", Color(0.25, 0.3, 0.45), 32)
	var br := G.make_button(">", Color(0.25, 0.3, 0.45), 32)
	bl.custom_minimum_size = Vector2(70, 58)
	br.custom_minimum_size = Vector2(70, 58)
	_name_lbl = G.make_label("", 38, Color.WHITE, 6)
	_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cr.add_child(bl)
	cr.add_child(_name_lbl)
	cr.add_child(br)
	bl.pressed.connect(func():
		G.car_id = (G.car_id + G.CARS.size() - 1) % G.CARS.size()
		_show_car())
	br.pressed.connect(func():
		G.car_id = (G.car_id + 1) % G.CARS.size()
		_show_car())
	vb.add_child(cr)

	var colors := HBoxContainer.new()
	colors.add_theme_constant_override("separation", 6)
	var pick := func(c: Color):
		G.paint = c
		G.save_settings()
		_show_car()
	for c in [Color(0, 0, 0, 0), Color(.85, .05, .05), Color(.05, .6, .15), Color(1, .75, .02), Color(.45, .1, .8), Color(1, .2, .55), Color(.92, .92, .92), Color(.03, .03, .035)]:
		var b := G.make_button("A" if c.a == 0.0 else "", G.TEAM_COLORS[0] if c.a == 0.0 else c, 20)
		if c.a > 0.0:
			for st in ["normal", "hover", "pressed"]:
				b.add_theme_stylebox_override(st, G.style_box(c, 10, Color.WHITE, 2))
		b.custom_minimum_size = Vector2(54, 48)
		b.pressed.connect(pick.bind(c))
		colors.add_child(b)
	vb.add_child(_row("COLOR", colors))
	var hue := HSlider.new()
	hue.max_value = 0.99
	hue.step = 0.01
	hue.value = G.paint.h
	hue.custom_minimum_size = Vector2(0, 40)
	hue.drag_ended.connect(func(_c): pick.call(Color.from_hsv(hue.value, 0.9, 0.85)))
	var rainbow := Gradient.new()
	rainbow.offsets = PackedFloat32Array([0, .17, .33, .5, .67, .83, 1])
	rainbow.colors = PackedColorArray([Color.RED, Color.YELLOW, Color.GREEN, Color.CYAN, Color.BLUE, Color.MAGENTA, Color.RED])
	var strip := TextureRect.new()
	var gt := GradientTexture1D.new()
	gt.gradient = rainbow
	strip.texture = gt
	strip.custom_minimum_size = Vector2(0, 12)
	vb.add_child(strip)
	vb.add_child(hue)

	for k in ["SPEED", "POWER", "HANDLING"]:
		var h := HBoxContainer.new()
		var l := G.make_label(k, 17, Color(0.8, 0.85, 1.0))
		l.custom_minimum_size = Vector2(110, 0)
		h.add_child(l)
		var pb := ProgressBar.new()
		pb.show_percentage = false
		pb.custom_minimum_size = Vector2(0, 14)
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var fill := G.style_box(Color(1.0, 0.6, 0.15), 7)
		var bg := G.style_box(Color(1, 1, 1, 0.12), 7)
		pb.add_theme_stylebox_override("fill", fill)
		pb.add_theme_stylebox_override("background", bg)
		h.add_child(pb)
		vb.add_child(h)
		_bars[k] = pb

	var name_btn := G.make_button(G.player_name if G.player_name != "" else "TYPE YOUR NAME", Color(0.2, 0.45, 0.7), 22)
	name_btn.custom_minimum_size = Vector2(260, 0)
	name_btn.pressed.connect(func(): _keyboard(name_btn))
	vb.add_child(_row("YOUR NAME", name_btn))
	vb.add_child(_row("MODE", _segment(["1 v 1", "2 v 2", "3 v 3", "4 v 4"], G.team_size - 1, func(i): G.team_size = i + 1)))
	vb.add_child(_row("BOT LEVEL", _segment(["EASY", "MEDIUM", "PRO"], G.difficulty, func(i): G.difficulty = i, Color(0.7, 0.35, 0.2))))
	var grid := GridContainer.new()
	grid.columns = 3
	var grp := ButtonGroup.new()
	var maps: Array = preload("res://maps.gd").LIST
	for i in maps.size():
		var b := G.make_button(maps[i].name, Color(0.4, 0.25, 0.7), 20, true)
		b.button_group = grp
		b.button_pressed = i == G.map
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 48)
		var idx: int = i
		b.pressed.connect(func(): G.map = idx)
		grid.add_child(b)
	vb.add_child(_row("MAP", grid))
	var mins := [1, 3, 5, 9, 10]
	vb.add_child(_row("MATCH TIME", _segment(["1 MIN", "3 MIN", "5 MIN", "9 MIN", "10 MIN"], mins.find(G.minutes) if mins.has(G.minutes) else 1,
			func(i): G.minutes = mins[i], Color(0.2, 0.55, 0.45))))
	for b in vb.get_child(vb.get_child_count() - 1).get_child(1).get_children():
		b.add_theme_font_size_override("font_size", 18)

	var tg1 := HBoxContainer.new()
	tg1.add_theme_constant_override("separation", 8)
	tg1.add_child(_toggle("SOUND", G.sound, func(v): G.sound = v))
	tg1.add_child(_toggle("MUSIC", G.music, func(v):
		G.music = v
		G.play_music(v)))
	vb.add_child(tg1)
	var tg2 := HBoxContainer.new()
	tg2.add_theme_constant_override("separation", 8)
	tg2.add_child(_toggle("BALL CAM", G.ball_cam, func(v): G.ball_cam = v))
	pass
	vb.add_child(tg2)
	var tg3 := HBoxContainer.new()
	tg3.add_theme_constant_override("separation", 8)
	tg3.add_child(_toggle("HIGH GRAPHICS", G.quality > 0, func(v): G.quality = 1 if v else 0))
	vb.add_child(tg3)

	var net := G.make_button("ONLINE 1v1", Color(0.15, 0.4, 0.8), 30)
	net.pressed.connect(func(): Net.open_panel(root))
	outer.add_child(net)

	var play := G.make_button("PLAY", Color(0.12, 0.62, 0.3), 46)
	play.custom_minimum_size = Vector2(0, 72)
	play.pressed.connect(func():
		G.save_settings()
		play_pressed.emit())
	outer.add_child(play)  # always visible below the scrolling options

	var help := G.make_label("Keys: WASD / arrows drive - SPACE jump (twice = flip) - SHIFT boost - CTRL slide / air-roll - C camera", 14, Color(0.6, 0.68, 0.85))
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.visible = not G.touch
	vb.add_child(help)


## In-game keyboard, so typing does not depend on the phone's keyboard.
func _keyboard(target: Button) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.08, 0.97)
	layer.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	bg.add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shown := Label.new()
	shown.text = G.player_name
	shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shown.add_theme_font_size_override("font_size", 40)
	box.add_child(shown)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 110)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var quick := HFlowContainer.new()
	quick.alignment = FlowContainer.ALIGNMENT_CENTER
	quick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(quick)
	for n in preload("res://voice.gd").NAMES:
		var q := G.make_button(n, Color(0.6, 0.4, 0.1), 22)
		q.pressed.connect(func(): shown.text = n)
		quick.add_child(q)
	var grid := GridContainer.new()
	grid.columns = 12
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(grid)
	var push := func(t: String):
		if shown.text.length() < 16:
			shown.text += t
	var fill := func(letters: String, dir: int):
		for old in grid.get_children():
			old.queue_free()
		grid.layout_direction = dir
		for ch in letters:
			var key := G.make_button(ch, Color(0.25, 0.25, 0.5), 28)
			key.custom_minimum_size = Vector2(72, 64)
			key.pressed.connect(push.bind(ch))
			grid.add_child(key)
	var ar := func(): fill.call("ضصثقفغعهخحجدشسيبلاتنمكطذئءؤرىةوزظأإآ", Control.LAYOUT_DIRECTION_RTL)
	var en := func(): fill.call("QWERTYUIOPASDFGHJKLZXCVBNM0123456789", Control.LAYOUT_DIRECTION_LTR)
	var bar := HBoxContainer.new()
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(bar)
	var sample: Node = preload("res://voice.gd").new()
	layer.add_child(sample)
	var status := Label.new()
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var NameVoice := preload("res://name_voice.gd")
	var nv: Node = NameVoice.new()
	layer.add_child(nv)
	var busy := [false]
	var done := func():
		if busy[0]:
			return
		var n: String = shown.text.strip_edges()
		G.player_name = n
		G.save_settings()
		target.text = n if n != "" else "TYPE YOUR NAME"
		layer.queue_free()
	var erase := func():
		shown.text = shown.text.left(-1)
	var actions := {"عربي": ar, "ABC": en, "SPACE": push.bind(" "), "DELETE": erase, "DONE": done}
	for label in actions:
		var a := G.make_button(label, Color(0.15, 0.5, 0.35), 26)
		a.custom_minimum_size = Vector2(150, 60)
		a.pressed.connect(actions[label])
		bar.add_child(a)
	var test := func():
		sample.say("02_goal", shown.text.strip_edges())
	var x := G.make_button("HEAR YOUR NAME", Color(0.55, 0.3, 0.15), 22)
	x.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	x.pressed.connect(test)
	box.add_child(x)
	box.add_child(status)
	ar.call()
