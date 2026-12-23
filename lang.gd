extends RefCounted
## key|ar|fr|hi|es   (empty = stays in English)
const DATA := """TYPE YOUR NAME|اكتب اسمك|||
HEAR YOUR NAME|اسمع اسمك|||
Preparing the name voice...|جارٍ تجهيز صوت الاسم...|||
SPACE|مسافة|||
DELETE|حذف|||
DONE|تم|||
No name changes left|استنفدت مرات تغيير الاسم الثلاث|||
Connection failed|تعذر الاتصال|||
Service unreachable|تعذر الاتصال بالخدمة|||
%d name changes left|باقي لك %d تغييرات|||
ROCKET CAR SOCCER|كرة قدم السيارات الصاروخية|FOOT DE VOITURES-FUSÉES|ROCKET कार फ़ुटबॉल|FÚTBOL DE COCHES COHETE
LANGUAGE|اللغة|LANGUE|भाषा|IDIOMA
SPEED|السرعة|VITESSE|रफ़्तार|VELOCIDAD
POWER|القوة|PUISSANCE|ताक़त|POTENCIA
HANDLING|التحكم|MANIABILITÉ|कंट्रोल|MANEJO
MODE|النمط|MODE||MODO
BOT LEVEL|مستوى الخصم|NIVEAU DES BOTS|BOT लेवल|NIVEL DE BOTS
EASY|سهل|FACILE|आसान|FÁCIL
MEDIUM|متوسط|MOYEN|मध्यम|MEDIO
PRO|محترف|||
MATCH TIME|مدة المباراة|DURÉE DU MATCH|मैच का समय|DURACIÓN
1 MIN|1 دقيقة||1 मिनट|
3 MIN|3 دقائق||3 मिनट|
5 MIN|5 دقائق||5 मिनट|
MAP|الخريطة|CARTE|मैप|MAPA
STADIUM|الملعب|STADE|स्टेडियम|ESTADIO
DESERT|الصحراء|DÉSERT|रेगिस्तान|DESIERTO
ICE|الجليد|GLACE|बर्फ़|HIELO
VOLCANO|البركان|VOLCAN|ज्वालामुखी|VOLCÁN
NEON CITY|مدينة النيون|VILLE NÉON||CIUDAD NEÓN
SPACE|الفضاء|ESPACE|अंतरिक्ष|ESPACIO
9 MIN|9 دقائق||9 मिनट|
10 MIN|10 دقائق||10 मिनट|
SOUND|الصوت|SON|आवाज़|SONIDO
MUSIC|الموسيقى|MUSIQUE|संगीत|MÚSICA
ON|تشغيل|OUI|चालू|SÍ
OFF|إيقاف|NON|बंद|NO
BALL CAM|كاميرا الكرة|CAMÉRA BALLE||CÁMARA BALÓN
AUTO GAS|تسارع تلقائي|GAZ AUTO||ACELERADOR AUTO
HIGH GRAPHICS|رسومات عالية|GRAPHISMES ÉLEVÉS||GRÁFICOS ALTOS
ONLINE 1v1|أونلاين 1 ضد 1|EN LIGNE 1v1||EN LÍNEA 1v1
YOUR NAME|اسمك|VOTRE NOM|आपका नाम|TU NOMBRE
BEST PLAYER|أحسن لاعب|MEILLEUR JOUEUR|सर्वश्रेष्ठ खिलाड़ी|MEJOR JUGADOR
COLOR|اللون|COULEUR|रंग|COLOR
PLAY|العب|JOUER|खेलें|JUGAR
PAUSED|إيقاف مؤقت|PAUSE|रुका हुआ|EN PAUSA
RESUME|متابعة|REPRENDRE|जारी रखें|CONTINUAR
RESTART|إعادة|RECOMMENCER|फिर से शुरू करें|REINICIAR
MAIN MENU|القائمة الرئيسية|MENU PRINCIPAL|मुख्य मेनू|MENÚ PRINCIPAL
REMATCH|مباراة جديدة|REVANCHE||REVANCHA
GO!|انطلق!|PARTEZ !|चलो!|¡YA!
GOAL!|هدف!|BUT !||¡GOL!
REPLAY|إعادة اللقطة|RALENTI||REPETICIÓN
WIN!|فوز!|GAGNÉ !|जीत!|¡VICTORIA!
DEFEATED|خسارة|DÉFAITE|हार गए|DERROTA
YOU WIN!|لقد فزت!|VICTOIRE !|आप जीत गए!|¡HAS GANADO!
DRAW|تعادل|ÉGALITÉ||EMPATE
OVERTIME|وقت إضافي|PROLONGATION||PRÓRROGA
NEXT GOAL WINS|الهدف القادم يحسم|LE PROCHAIN BUT GAGNE|अगला GOAL जीतेगा|EL PRÓXIMO GOL GANA
GOAL BY %s|سجّل الهدف: %s|BUT DE %s|%s का GOAL|GOL DE %s
YOU|أنت|VOUS|आप|TÚ
ALLY|الحليف|ALLIÉ|साथी|ALIADO
ENEMY|الخصم|ADVERSAIRE|दुश्मन|RIVAL
OWN GOAL|هدف عكسي|CONTRE SON CAMP||EN PROPIA
BLUE|الأزرق|BLEU|नीली टीम|AZUL
ORANGE|البرتقالي|||NARANJA
BOOST|تيربو|||TURBO
JUMP|قفز|SAUT||SALTO
SLIDE|انزلاق|DÉRAPAGE||DERRAPE
BALL|الكرة|BALLE|गेंद|BALÓN
FREE|حرة|LIBRE||LIBRE
RANDOM MATCH|مباراة عشوائية|MATCH ALÉATOIRE||PARTIDA ALEATORIA
ENTER ROOM|دخول الغرفة|REJOINDRE|ROOM में जाएँ|ENTRAR A LA SALA
START NOW (bots fill)|ابدأ الآن (مع البوتات)|DÉMARRER (avec bots)|अभी शुरू करें (bots के साथ)|EMPEZAR (con bots)
BACK|رجوع|RETOUR|वापस|VOLVER
HOST|المضيف|HÔTE||ANFITRIÓN
Room code (same for both)|رمز الغرفة (نفسه للاثنين)|Code de salle (le même)|Room code (दोनों का एक ही)|Código de sala (el mismo)
Type a room code first|اكتب رمز الغرفة أولاً|Saisissez d'abord un code|पहले room code लिखें|Escribe primero un código
Connecting...|جارٍ الاتصال...|Connexion...|कनेक्ट हो रहा है...|Conectando...
Connection lost - try again|انقطع الاتصال، حاول مجدداً|Connexion perdue, réessayez|कनेक्शन टूट गया, फिर कोशिश करें|Conexión perdida, reintenta
Waiting for a player...|في انتظار لاعب...|En attente d'un joueur...|खिलाड़ी का इंतज़ार...|Esperando a un jugador...
Players %d/%d|اللاعبون %d/%d|Joueurs %d/%d|खिलाड़ी %d/%d|Jugadores %d/%d
Joined %d/%d - waiting for host|انضم %d/%d، في انتظار المضيف|%d/%d connectés, attente de l'hôte|%d/%d जुड़े, host का इंतज़ार|%d/%d unidos, esperando al anfitrión"""


static func install(codes: Array) -> void:
	for i in range(1, codes.size()):
		var t := Translation.new()
		t.locale = codes[i]
		for line in DATA.split("\n"):
			var p := line.split("|")
			if p.size() > i and p[i] != "":
				t.add_message(p[0], p[i])
		TranslationServer.add_translation(t)
