extends RefCounted
## كل العبارات والأسماء بالعربية والإنجليزية في مكان واحد.

const BOT_NAMES := ["أحمد", "عمر", "خالد", "يوسف", "علي", "سالم", "فهد", "ماجد"]
const EN_NAMES := ["Ahmed", "Omar", "Khalid", "Yousef", "Ali", "Salem", "Fahad", "Majed"]
const HYPE := {
	"go": [["يلا ولّعها!", "LIGHT IT UP!"], ["الميدان ميدانك!", "THE PITCH IS YOURS!"], ["وريهم شغلك!", "SHOW THEM WHAT YOU'VE GOT!"]],
	"goal": [["يا سلاااام على الهدف!", "WHAT A GOAL!"], ["قذيفة صاروخية!", "A ROCKET SHOT!"], ["الملعب يشتعل!", "THE STADIUM IS ON FIRE!"], ["هدف ولا في الأحلام!", "A DREAM GOAL!"]],
	"shot": [["تسديدة نارية!", "FIRE SHOT!"], ["يا ساتر على القوة!", "WHAT POWER!"], ["صاروخ أرض جو!", "GUIDED MISSILE!"]],
	"air": [["لمسة جوية خرافية!", "AMAZING AERIAL TOUCH!"], ["طيران ولا أروع!", "WHAT A FLIGHT!"]],
	"save": [["تصدّي أسطوري!", "LEGENDARY SAVE!"], ["الحارس الحديدي!", "THE IRON KEEPER!"]],
	"last": [["اللحظات الأخيرة.. كل شي ممكن!", "FINAL MOMENTS.. ANYTHING CAN HAPPEN!"]],
}


static func pick(kind: String) -> String:
	var list: Array = HYPE[kind]
	return list[randi() % list.size()][0 if G.lang == "ar" else 1]


static func shown(n: String) -> String:
	var i := BOT_NAMES.find(n)
	return EN_NAMES[i] if G.lang != "ar" and i >= 0 else n
