extends Node
## Global data, settings and small helpers (autoload "G").

const HW := 40.0          # arena half width (x)
const HL := 55.0          # arena half length (z)
const CEIL := 24.0
const GOAL_HW := 11.0
const GOAL_H := 8.0
const GOAL_D := 7.5
const BALL_R := 1.8

# --- صوت المعلّق (عدّل هذه الأرقام إن أردت) ---
const VOICE_GAIN_DB := 6.0     # رفع صوت المعلّق
const DUCK_MUSIC_DB := -14.0   # خفض الموسيقى أثناء كلامه
const DUCK_SFX_DB := -6.0      # خفض المؤثرات أثناء كلامه
const FLOOR_HW := 33.0    # flat part of the floor
const FLOOR_HL := 48.0

const TEAM_COLORS := [Color(0.12, 0.47, 1.0), Color(1.0, 0.47, 0.08)]
const TEAM_NAMES := ["BLUE", "ORANGE"]

# fy / ry : front / rear axle (distance from centre), wx: half track, r: wheel radius,
# hl / hw / ht / ct : half length, half width, hull top, cabin top (collision hull)
const CARS := [
	{
		"id": "striker", "name": "STRIKER", "model": "res://car_striker.glb",
		"fy": 1.25, "ry": 1.22, "wx": 0.96, "r": 0.41, "hl": 1.9, "hw": 0.98, "ht": 0.55, "ct": 0.86,
		"max_speed": 27.0, "accel": 1.0, "steer": 1.0, "mass": 180.0, "power": 1.0,
		"s_speed": 0.62, "s_power": 0.6, "s_handling": 0.65,
	},
	{
		"id": "volt", "name": "VOLT", "model": "res://car_volt.glb",
		"fy": 1.38, "ry": 1.30, "wx": 0.93, "r": 0.40, "hl": 2.0, "hw": 0.95, "ht": 0.50, "ct": 0.78,
		"max_speed": 29.0, "accel": 0.95, "steer": 0.9, "mass": 165.0, "power": 0.9,
		"s_speed": 0.85, "s_power": 0.45, "s_handling": 0.5,
	},
	{
		"id": "titan", "name": "TITAN", "model": "res://car_titan.glb",
		"fy": 1.18, "ry": 1.12, "wx": 1.06, "r": 0.46, "hl": 1.8, "hw": 1.05, "ht": 0.75, "ct": 1.06,
		"max_speed": 25.5, "accel": 1.05, "steer": 1.05, "mass": 240.0, "power": 1.28,
		"s_speed": 0.45, "s_power": 0.9, "s_handling": 0.8,
	},
	{"id": "phantom", "name": "PHANTOM", "model": "res://car_phantom.glb", "fy": 1.41, "ry": 1.33, "wx": 0.95, "r": 0.4, "hl": 2.1, "hw": 0.95, "ht": 0.48, "ct": 0.72, "max_speed": 30.0, "accel": 0.92, "steer": 0.9, "mass": 170.0, "power": 0.95, "s_speed": 0.92, "s_power": 0.5, "s_handling": 0.55},
	{"id": "brute", "name": "BRUTE", "model": "res://car_brute.glb", "fy": 1.22, "ry": 1.16, "wx": 1.1, "r": 0.5, "hl": 1.92, "hw": 1.08, "ht": 0.8, "ct": 1.22, "max_speed": 25.0, "accel": 1.0, "steer": 0.95, "mass": 260.0, "power": 1.35, "s_speed": 0.4, "s_power": 0.98, "s_handling": 0.6},
	{"id": "comet", "name": "COMET", "model": "res://car_comet.glb", "fy": 1.1, "ry": 1.07, "wx": 0.94, "r": 0.4, "hl": 1.72, "hw": 0.96, "ht": 0.58, "ct": 0.98, "max_speed": 26.5, "accel": 1.15, "steer": 1.15, "mass": 155.0, "power": 0.85, "s_speed": 0.55, "s_power": 0.4, "s_handling": 0.95},
	{"id": "blade", "name": "BLADE", "model": "res://car_blade.glb", "fy": 1.38, "ry": 1.3, "wx": 0.95, "r": 0.41, "hl": 2.07, "hw": 0.95, "ht": 0.55, "ct": 0.8, "max_speed": 28.5, "accel": 1.0, "steer": 1.0, "mass": 175.0, "power": 1.0, "s_speed": 0.78, "s_power": 0.6, "s_handling": 0.7},
	{"id": "rebel", "name": "REBEL", "model": "res://car_rebel.glb", "fy": 1.33, "ry": 1.29, "wx": 0.97, "r": 0.43, "hl": 2.02, "hw": 0.99, "ht": 0.62, "ct": 0.92, "max_speed": 27.5, "accel": 1.05, "steer": 0.92, "mass": 210.0, "power": 1.15, "s_speed": 0.68, "s_power": 0.75, "s_handling": 0.55},
]

# --- settings (saved) ---
var car_id := 0
var difficulty := 1       # 0 easy, 1 medium, 2 pro
var minutes := 3
var team_size := 1
var map := 0
var sound := true
var player_name := ""
var paint := Color(0, 0, 0, 0)    # alpha 0 = team colour
var music := true
var auto_throttle := false
var ball_cam := true
var quality := 1          # 0 low, 1 high
const LANGS := ["en", "ar", "fr", "hi", "es"]
var lang := "en"

# --- runtime ---
var touch := false
var test_mode := false
var test_args := {}
var _tex_cache := {}
var _snd_cache := {}
var _music_player: AudioStreamPlayer
var _duck := 0.0          # 0 = عادي، 1 = المعلّق يتكلم

const SAVE_PATH := "user://settings.cfg"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_audio()
	touch = OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
	quality = 0 if OS.has_feature("mobile") else 1
	var os_lang := OS.get_locale_language()
	if os_lang in LANGS:
		lang = os_lang
	load_settings()
	preload("res://lang.gd").install(LANGS)
	TranslationServer.set_locale(lang)
	get_tree().root.set_layout_direction(Window.LAYOUT_DIRECTION_LTR)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			test_args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if test_args.has("touch"):
		touch = true


# ---------------------------------------------------------------- audio mix
func _setup_audio() -> void:
	for b in ["Music", "SFX", "Voice"]:
		var i := AudioServer.bus_count
		AudioServer.add_bus(i)
		AudioServer.set_bus_name(i, b)
		AudioServer.set_bus_send(i, &"Master")
	# يرفع صوت المعلّق بدون تشويه
	var boost := AudioEffectHardLimiter.new()
	boost.pre_gain_db = VOICE_GAIN_DB
	boost.ceiling_db = -0.5
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Voice"), boost)
	var guard := AudioEffectHardLimiter.new()
	guard.ceiling_db = -0.3
	AudioServer.add_bus_effect(0, guard)
	get_tree().node_added.connect(_on_node_added)


# every other sound player goes to the SFX bus
func _on_node_added(n: Node) -> void:
	if (n is AudioStreamPlayer or n is AudioStreamPlayer3D) and n.bus == &"Master":
		n.bus = &"SFX"


func _process(delta: float) -> void:
	var talking := get_tree().get_nodes_in_group("commentator").any(func(v): return v.is_speaking())
	var k := move_toward(_duck, 1.0 if talking else 0.0, delta * (8.0 if talking else 2.0))
	if k == _duck:
		return
	_duck = k
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), DUCK_MUSIC_DB * k)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), DUCK_SFX_DB * k)


func load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) != OK:
		return
	car_id = clampi(int(cf.get_value("game", "car", car_id)), 0, CARS.size() - 1)
	difficulty = clampi(int(cf.get_value("game", "difficulty", difficulty)), 0, 2)
	minutes = clampi(int(cf.get_value("game", "minutes", minutes)), 1, 10)
	map = clampi(int(cf.get_value("game", "map", map)), 0, 5)
	team_size = clampi(int(cf.get_value("game", "team_size", team_size)), 1, 4)
	lang = str(cf.get_value("opt", "lang", lang))
	player_name = str(cf.get_value("opt", "name", player_name))
	paint = cf.get_value("opt", "paint", paint)
	sound = bool(cf.get_value("opt", "sound", sound))
	music = bool(cf.get_value("opt", "music", music))
	auto_throttle = bool(cf.get_value("opt", "auto_gas", auto_throttle))
	ball_cam = bool(cf.get_value("opt", "ball_cam", ball_cam))
	quality = clampi(int(cf.get_value("opt", "gfx", quality)), 0, 1)


func save_settings() -> void:
	var cf := ConfigFile.new()
	cf.set_value("game", "car", car_id)
	cf.set_value("game", "difficulty", difficulty)
	cf.set_value("game", "minutes", minutes)
	cf.set_value("game", "map", map)
	cf.set_value("game", "team_size", team_size)
	cf.set_value("opt", "lang", lang)
	cf.set_value("opt", "sound", sound)
	cf.set_value("opt", "paint", paint)
	cf.set_value("opt", "name", player_name)
	cf.set_value("opt", "music", music)
	cf.set_value("opt", "auto_gas", auto_throttle)
	cf.set_value("opt", "ball_cam", ball_cam)
	cf.set_value("opt", "gfx", quality)
	cf.save(SAVE_PATH)


# ---------------------------------------------------------------- resources
func tex_exists(n: String) -> bool:
	return ResourceLoader.exists("res://%s.png" % n)


func tex(n: String) -> Texture2D:
	if not _tex_cache.has(n):
		_tex_cache[n] = load("res://%s.png" % n)
	return _tex_cache[n]


func snd(n: String, looped := false) -> AudioStream:
	var key := n + ("#loop" if looped else "")
	if not _snd_cache.has(key):
		var s: AudioStreamWAV = load("res://%s.wav" % n)
		if looped:
			s = s.duplicate()
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_begin = 0
			s.loop_end = int(s.get_length() * s.mix_rate)
		_snd_cache[key] = s
	return _snd_cache[key]


## One-shot UI / world sound (non positional).
func sfx(n: String, vol_db := 0.0, pitch := 1.0) -> void:
	if not sound:
		return
	var p := AudioStreamPlayer.new()
	p.stream = snd(n)
	p.volume_db = vol_db
	p.pitch_scale = pitch
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


func play_music(on: bool, track := "menu") -> void:
	if _music_player == null:
		_music_player = AudioStreamPlayer.new()
		_music_player.process_mode = Node.PROCESS_MODE_ALWAYS
		_music_player.volume_db = -9.0
		_music_player.bus = &"Music"
		add_child(_music_player)
	if not (on and music):
		_music_player.stop()
		return
	var st: AudioStreamMP3 = load("res://music_%s.mp3" % track)
	st.loop = track != "end"
	if _music_player.stream != st or not _music_player.playing:
		_music_player.stream = st
		_music_player.play()


func ogg(n: String) -> AudioStream:
	var s: AudioStreamOggVorbis = load("res://%s.ogg" % n)
	s.loop = true
	return s


# ---------------------------------------------------------------- UI helpers
func style_box(col: Color, radius := 12, border := Color(0, 0, 0, 0), bw := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(radius)
	s.border_color = border
	s.set_border_width_all(bw)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s


func make_button(text: String, col: Color, font := 28, toggle := false) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = toggle
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", font)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_stylebox_override("normal", style_box(col.darkened(0.15), 14, col.lightened(0.15), 2))
	b.add_theme_stylebox_override("hover", style_box(col.lightened(0.08), 14, col.lightened(0.3), 2))
	b.add_theme_stylebox_override("pressed", style_box(col.lightened(0.18), 14, Color.WHITE, 3))
	b.add_theme_stylebox_override("hover_pressed", style_box(col.lightened(0.18), 14, Color.WHITE, 3))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(func(): sfx("click", -6.0))
	return b


func make_label(text: String, size := 28, col := Color.WHITE, outline := 0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if outline > 0:
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		l.add_theme_constant_override("outline_size", outline)
	return l
