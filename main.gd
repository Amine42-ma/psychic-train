extends Node
## Scene manager: menu <-> match.

var _current: Node


func _ready() -> void:
	randomize()
	Net.start.connect(_start_match)
	Net.lost.connect(_show_menu)
	if G.test_args.has("test"):
		_start_match()
	else:
		_show_menu()
		_splash()


func _clear() -> void:
	if _current:
		_current.queue_free()
		_current = null


func _show_menu() -> void:
	get_tree().paused = false
	Net.leave()
	_clear()
	var m := Menu.new()
	m.play_pressed.connect(_start_match)
	add_child(m)
	_current = m


func _start_match() -> void:
	_clear()
	if G.test_args.has("car"):
		G.car_id = clampi(int(G.test_args.car), 0, G.CARS.size() - 1)
	if G.test_args.has("team"):
		G.team_size = clampi(int(G.test_args.team), 1, 3)
	if G.test_args.has("minutes"):
		G.minutes = int(G.test_args.minutes)
	var gm := GameMatch.new()
	gm.quit_to_menu.connect(_show_menu)
	gm.restart_match.connect(_start_match)
	add_child(gm)
	_current = gm


# logo screen at game start (tap to skip)
func _splash() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.07)
	layer.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var pic := TextureRect.new()
	pic.texture = load("res://splash.png")
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(pic)
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tw := layer.create_tween()
	tw.tween_interval(3.0)
	tw.tween_property(bg, "modulate:a", 0.0, 0.6)
	tw.tween_callback(layer.queue_free)
	bg.gui_input.connect(func(e):
		if (e is InputEventScreenTouch or e is InputEventMouseButton) and e.pressed:
			layer.queue_free())
