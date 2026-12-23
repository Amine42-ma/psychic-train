# تعليق الإسبانية والفرنسية والهندية. النموذج: Supertonic 3 (مجلده في ST_DIR)
import os, subprocess, sys, time
sys.path.insert(0, "."); os.environ.setdefault("TTS_DIR", "/tmp/t")
import numpy as np, sherpa_onnx as so

K = "01_start 02_goal 02b_goal 03_own_goal 04_overtime 05_final 06_mvp 07_win 08_lose 10s 30s 1min save miss hattrick welcome resume equal comeback dominate shot air count_1 count_2 count_3".split()
T = {
"es": """¡Arranca el partido!|¡Golazo de|¡Qué gol tan espectacular de|¡Vaya! Gol en propia puerta de|¡Prórroga! El próximo gol gana|¡Final del partido!|El mejor jugador del partido es|¡Enhorabuena, has ganado!|Has perdido. ¡La próxima será!|¡Diez segundos!|¡Treinta segundos!|¡Queda un minuto!|¡Qué paradón!|¡Uy, por muy poco!|¡Triplete! Tres goles de|¡Bienvenidos a Nitro Nova!|¡Volvemos al juego!|¡Empate en el marcador!|¡No os rindáis, aún hay tiempo!|¡Dominio absoluto!|¡Menudo trallazo!|¡Qué toque por los aires!|¡Uno!|¡Dos!|¡Tres!""",
"fr": """C'est parti !|Quel but magnifique de|Frappe splendide de|Aïe ! But contre son camp de|Prolongation ! Le prochain but gagne|Coup de sifflet final !|L'homme du match est|Bravo, vous avez gagné !|C'est perdu. La prochaine sera la bonne !|Plus que dix secondes !|Trente secondes !|Une minute restante !|Quel arrêt incroyable !|Oh, c'était tout près !|Triplé ! Trois buts de|Bienvenue dans Nitro Nova !|Le jeu reprend !|Égalité parfaite !|Ne lâchez rien, il reste du temps !|Domination totale !|Quelle frappe puissante !|Quelle touche dans les airs !|Un !|Deux !|Trois !""",
"hi": """मैच शुरू हो गया!|शानदार गोल! गोल करने वाले हैं|क्या ज़बरदस्त शॉट! गोल किया|अरे नहीं! अपने ही गोल में डाल दिया|अतिरिक्त समय! अगला गोल जीतेगा|मैच समाप्त!|मैन ऑफ द मैच हैं|बधाई हो, आप जीत गए!|आप हार गए, अगली बार पक्का!|अब केवल दस सेकंड बचे हैं!|तीस सेकंड बाकी!|एक मिनट बाकी!|क्या कमाल का बचाव!|ओह, बाल-बाल चूक गए!|हैट्रिक! तीन गोल किए|नाइट्रो नोवा में आपका स्वागत है!|खेल दोबारा शुरू होता है!|मुकाबला बराबरी पर!|हार मत मानो, अभी समय है!|पूरा दबदबा!|क्या दमदार शॉट!|हवा में क्या कमाल!|एक!|दो!|तीन!"""}
BOTS = "Ahmed Omar Khalid Yousef Ali Salem Fahad Majed".split()

d = os.environ.get("ST_DIR", "/tmp/t/sherpa-onnx-supertonic-3-tts-int8-2026-05-11") + "/"
tts = so.OfflineTts(so.OfflineTtsConfig(model=so.OfflineTtsModelConfig(supertonic=so.OfflineTtsSupertonicModelConfig(
    duration_predictor=d + "duration_predictor.int8.onnx", text_encoder=d + "text_encoder.int8.onnx",
    vector_estimator=d + "vector_estimator.int8.onnx", vocoder=d + "vocoder.int8.onnx",
    tts_json=d + "tts.json", unicode_indexer=d + "unicode_indexer.bin", voice_style=d + "voice.bin"))))

def gen(text, lang, sid):
    c = so.GenerationConfig()
    c.sid, c.num_steps, c.speed, c.extra = sid, 10, 1.1, {"lang": lang}
    a = tts.generate(text, c)
    return np.array(a.samples, np.float32), a.sample_rate

sid = 5  # صوت رجالي حماسي ثابت
for lang in sys.argv[1:] or list(T):
    block = T[lang]
    lines = dict(zip(K, block.split("|"))); assert len(lines) == len(K), lang
    lines.update({f"bot_{i}": n + "!" for i, n in enumerate(BOTS)})
    for key, text in lines.items():
        x, rate = gen(text, lang, sid)
        x = x * (0.89 / np.abs(x).max())
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(rate), "-ac", "1", "-i", "-",
                        "-af", "silenceremove=start_periods=1:start_threshold=-45dB", "-ar", "44100", "-b:a", "128k",
                        f"voice_{lang}_{key}.mp3"], input=x.astype(np.float32).tobytes(), check=True)
    print(lang, len(lines), flush=True)
