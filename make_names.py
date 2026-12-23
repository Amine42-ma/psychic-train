# محرك الأسماء: ينطق كل اسم في names.txt بصوت المعلّق (استنساخ من tools/commentator_ref.wav).
# سطر لكل اسم. للاسم العربي اكتب: سلطان=Sultan  (النموذج ينطق الإنجليزية فقط).
# النموذج: Kyutai Pocket TTS (CC-BY 4.0)
import hashlib, os, subprocess, sys, tarfile, time, urllib.request, wave
try:
    import numpy as np, sherpa_onnx
except ImportError:
    sys.exit(print("::warning::sherpa-onnx missing, names skipped"))

M = "sherpa-onnx-pocket-tts-int8-2026-01-26"
D = os.environ.get("TTS_DIR", "/tmp")


def load_tts():
    d = f"{D}/{M}"
    if not os.path.isdir(d):
        f, _ = urllib.request.urlretrieve(f"https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/{M}.tar.bz2")
        tarfile.open(f).extractall(D)
    files = dict(lm_flow="lm_flow.int8.onnx", lm_main="lm_main.int8.onnx", encoder="encoder.onnx",
                 decoder="decoder.int8.onnx", text_conditioner="text_conditioner.onnx",
                 vocab_json="vocab.json", token_scores_json="token_scores.json")
    pocket = sherpa_onnx.OfflineTtsPocketModelConfig(**{k: f"{d}/{v}" for k, v in files.items()})
    return sherpa_onnx.OfflineTts(sherpa_onnx.OfflineTtsConfig(model=sherpa_onnx.OfflineTtsModelConfig(pocket=pocket, num_threads=2)))


R = "https://github.com/k2-fsa/sherpa-onnx/releases/download"
TAKES = 8


def ref_audio():
    with wave.open("tools/commentator_ref.wav") as w:
        return np.frombuffer(w.readframes(w.getnframes()), np.int16).astype(np.float32) / 32768, w.getframerate()


def load_scorer():
    f = f"{D}/spk.onnx"
    if not os.path.isfile(f):
        urllib.request.urlretrieve(f"{R}/speaker-recongition-models/wespeaker_en_voxceleb_resnet34_LM.onnx", f)
    ex = sherpa_onnx.SpeakerEmbeddingExtractor(sherpa_onnx.SpeakerEmbeddingExtractorConfig(model=f))

    def emb(x, rate):
        s = ex.create_stream()
        s.accept_waveform(rate, x)
        s.input_finished()
        v = np.array(ex.compute(s))
        return v / np.linalg.norm(v)
    return emb


def best_take(tts, emb, target, name):
    """يولّد عدة محاولات ويختار الأقرب لصوت المعلّق."""
    cfg = sherpa_onnx.GenerationConfig()
    cfg.reference_audio, cfg.reference_sample_rate = ref_audio()
    best = (-1.0, None, 0)
    for _ in range(TAKES):
        a = tts.generate(f"Here he comes. {name}!", cfg)  # النص القصير وحده يخرج مقطوعاً
        x = np.array(a.samples, np.float32)
        n = a.sample_rate // 50
        env = np.array([np.sqrt(np.mean(x[k:k + n] ** 2)) for k in range(0, len(x) - n, n)])
        loud = np.flatnonzero(env > 0.08 * env.max())
        gaps = np.flatnonzero(np.diff(loud) >= 7)  # آخر وقفة قبل الاسم
        if not len(gaps):
            continue
        start = loud[gaps[-1] + 1]
        cut = x[max(start - 4, 0) * n:(loud[-1] + 8) * n]
        if not 0.4 <= len(cut) / a.sample_rate <= 0.4 + 0.11 * len(name):  # أطول من ذلك = بقيت كلمات الجملة
            continue
        score = float(emb(x, a.sample_rate) @ target)
        if score > best[0]:
            best = (score, cut, a.sample_rate)
        if score >= 0.62:
            break
    return best


def save(x, rate, out):
    pcm = (np.clip(x, -1, 1) * 32767).astype(np.int16)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(rate), "-ac", "1", "-i", "-",
                    "-af", "afade=in:d=0.02,loudnorm=I=-14:TP=-1", "-ar", "44100", out], input=pcm.tobytes(), check=True)


def clip(spoken):
    return f"voice_n_{hashlib.md5(spoken.lower().encode()).hexdigest()}.mp3"


def names():
    out = []
    for line in open("names.txt", encoding="utf-8-sig"):
        line = line.strip()
        if line and not line.startswith("#"):
            shown, _, spoken = line.partition("=")
            if shown.strip() not in [n for n, _ in out]:
                out.append((shown.strip(), (spoken or shown).strip()))
    return out


if __name__ == "__main__":
    try:
        todo = [s for _, s in names()[8:] if s.isascii() and not os.path.isfile(clip(s))]
        limit = time.time() + float(os.environ.get("BUDGET", "100000"))
        if todo:
            tts, emb = load_tts(), load_scorer()
            target = emb(*ref_audio())
            for s in todo:
                if time.time() > limit:
                    break
                score, x, rate = best_take(tts, emb, target, s)
                if x is not None:
                    save(x, rate, clip(s))
                    print(s, round(score, 2), round(len(x) / rate, 2), flush=True)
        print("left", sum(not os.path.isfile(clip(s)) for s in todo))
    except Exception as e:  # فشل الأسماء لا يوقف البناء
        print(f"::warning::name voices failed: {e}")
