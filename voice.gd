extends Node
const Phrases := preload("res://phrases.gd")
const NameVoice := preload("res://name_voice.gd")
## Arabic match commentator: res://voice_<key>.mp3, then the player's name.

var _player := AudioStreamPlayer.new()
var _queue: Array = []


func _ready() -> void:
	add_to_group("commentator")
	_player.bus = &"Voice"
	add_child(_player)
	_player.finished.connect(_next)


# الأسماء من names.txt (سطر لكل اسم)، بنفس ترتيب make_names.py
static var NAMES: Array = _load_names()


# أزرار الأسماء السريعة في القائمة
static func _load_names() -> Array:
	var out := []
	for line in FileAccess.get_file_as_string("res://names.txt").split("\n"):
		line = line.replace(char(0xFEFF), "").get_slice("=", 0).strip_edges()
		if line != "" and not line.begins_with("#") and not out.has(line):
			out.append(line)
	return out


static func _norm(n: String) -> String:
	return n.strip_edges().to_lower().replace("أ", "ا").replace("إ", "ا").replace("آ", "ا").replace("ة", "ه").replace("ى", "ي").replace(" ", "")


# صوت الاسم الجاهز: يقبل الكتابة بالعربية أو بالإنجليزية (names.txt)
static func bundled(n: String) -> String:
	var k := _norm(n)
	for b in Phrases.BOT_NAMES.size():
		if k in [_norm(Phrases.BOT_NAMES[b]), _norm(Phrases.EN_NAMES[b])]:
			var ar := "res://voice_name_%d.mp3" % b
			if G.lang == "ar" and ResourceLoader.exists(ar):
				return ar
			var own := "res://voice_%s_bot_%d.mp3" % [G.lang, b]
			if G.lang != "en" and ResourceLoader.exists(own):
				return own
			return "res://voice_en_bot_%d.mp3" % b
	for line in FileAccess.get_file_as_string("res://names.txt").split("\n"):
		line = line.replace(char(0xFEFF), "").strip_edges()
		if line == "" or line.begins_with("#"):
			continue
		var spoken := line.get_slice("=", line.get_slice_count("=") - 1).strip_edges()
		if k in [_norm(line.get_slice("=", 0)), _norm(spoken)]:
			var p := "res://voice_n_%s.mp3" % spoken.to_lower().md5_text()
			if ResourceLoader.exists(p):
				return p
	return ""


# العربي للوضع العربي، وفي الإنجليزي جملة عشوائية من البدائل
static func _line(key: String) -> String:
	var ar := "res://voice_%s.mp3" % key
	if G.lang == "ar" and ResourceLoader.exists(ar):
		return ar
	var own := "res://voice_%s_%s.mp3" % [G.lang, key]
	if G.lang != "en" and ResourceLoader.exists(own):
		return own
	var found: Array = []
	for s in ["", "_2", "_3"]:
		var p := "res://voice_en_%s%s.mp3" % [key, s]
		if ResourceLoader.exists(p):
			found.append(p)
	return ar if found.is_empty() else found.pick_random()


func say(key: String, who := "", delay := 0.0) -> void:
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	if not G.sound:
		return
	if key in ["shot", "air"] and G.lang == "ar":
		return
	if key in ["save", "miss", "shot", "air"] and is_speaking():
		return  # لا تقطع جملة أهم
	stop()
	_queue = [_line(key)]
	if who != "":
		var p := bundled(who)
		_queue.append(p if p != "" else "tts:" + who)
	_next()


func _has_tts() -> bool:
	return DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH)


func is_speaking() -> bool:
	return (_player.playing or (_has_tts() and DisplayServer.tts_is_speaking())) and _player.can_process()


func stop() -> void:
	_queue.clear()
	_player.stop()
	if _has_tts():
		DisplayServer.tts_stop()


func _next() -> void:
	if _queue.is_empty():
		return
	var item: String = _queue.pop_front()
	if item.begins_with("tts:"):
		_speak(item.substr(4))
	elif ResourceLoader.exists(item):
		_player.stream = load(item)
		_player.play()


# الاسم المكتوب يقرؤه محرك النطق في الهاتف (بدون إنترنت)
func _speak(n: String) -> void:
	if not _has_tts():
		return
	var lang := "en"
	for i in n.length():
		if n.unicode_at(i) >= 0x600 and n.unicode_at(i) <= 0x6FF:
			lang = "ar"
	var v := DisplayServer.tts_get_voices_for_language(lang)
	DisplayServer.tts_speak(n, v[0] if v.size() > 0 else "", 100, 1.0, 0.95)
