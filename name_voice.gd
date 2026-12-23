extends Node
## Generates the player's name with VoiceRSS; each name is kept on the phone.
## The commentator lines are not touched.

const API := "https://api.voicerss.org/"
const KEY := "7b1ff233d82c41798cdb3a8163d263c7"
const MAX_NAMES := 4  # الاسم الأول + 3 تغييرات
const COUNT := "user://name_count.txt"


static func path(n: String) -> String:
	return "user://name_%s.mp3" % n.md5_text()


## returns {"ok": bool, "msg": String}
func submit(n: String) -> Dictionary:
	var used := 0
	if FileAccess.file_exists(COUNT):
		used = FileAccess.get_file_as_string(COUNT).to_int()
	if used >= MAX_NAMES:
		return {"ok": false, "msg": "No name changes left"}
	var voice := "hl=en-us&v=John"
	for i in n.length():
		if n.unicode_at(i) >= 0x600 and n.unicode_at(i) <= 0x6FF:
			voice = "hl=ar-sa&v=Salim"
	var url := "%s?key=%s&%s&c=MP3&f=44khz_16bit_mono&src=%s" % [API, KEY, voice, (n + "!").uri_encode()]
	var http := HTTPRequest.new()
	add_child(http)
	http.timeout = 25.0
	if http.request(url) != OK:
		http.queue_free()
		return {"ok": false, "msg": "Connection failed"}
	var res: Array = await http.request_completed
	http.queue_free()
	var body: PackedByteArray = res[3]
	if res[0] != HTTPRequest.RESULT_SUCCESS or res[1] != 200 or body.is_empty():
		return {"ok": false, "msg": "Service unreachable"}
	if body.slice(0, 5) == "ERROR".to_ascii_buffer():
		return {"ok": false, "msg": body.get_string_from_utf8()}
	var f := FileAccess.open(path(n), FileAccess.WRITE)
	f.store_buffer(body)
	f.close()
	FileAccess.open(COUNT, FileAccess.WRITE).store_string(str(used + 1))
	return {"ok": true, "msg": tr("%d name changes left") % (MAX_NAMES - used - 1)}
