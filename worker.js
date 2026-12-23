// خدمة أسماء NITRO NOVA (Cloudflare Worker)
// المطلوب: D1 باسم DB، وسرّان SPEECHGEN_TOKEN و SPEECHGEN_EMAIL (واختيارياً VOICE)
const NAMES = ["أحمد","عمر","خالد","يوسف","علي","سالم","فهد","ماجد"];
const LINES = {
  "01_start":"انطلقت المباراة!", "02_goal":"قووول! هدف خيالي من", "02b_goal":"هدف رائع من",
  "03_own_goal":"يا للهول! هدف عكسي من", "04_overtime":"وقت إضافي! الهدف القادم يحسم",
  "05_final":"صافرة النهاية", "06_mvp":"أحسن لاعب في المباراة", "07_win":"مبروك! لقد فزتم بالمباراة",
  "08_lose":"حظاً أوفر! خسرتم المباراة", "10s":"عشر ثوان فقط", "30s":"ثلاثون ثانية متبقية",
  "1min":"دقيقة واحدة متبقية", "save":"تصدي مذهل!", "miss":"يا إلهي! كادت أن تدخل",
  "hattrick":"هاتريك! ثلاثة أهداف من", "welcome":"أهلا بكم في نيترو نوفا", "resume":"هيا نعود إلى اللعب",
  "equal":"تعادل! المباراة تشتعل", "comeback":"لا تستسلم! ما زال هناك وقت", "dominate":"يا لها من سيطرة!"
};
NAMES.forEach((n, i) => LINES["name_" + i] = n + "!");
const MAX_CHANGES = 3;
const fail = (msg, status, extra = {}) => Response.json({ ok: false, msg, ...extra }, { status });

async function speak(env, text) {
  const voice = env.VOICE || "Jamal";
  // مسافات زائدة أو تطويل أو حروف كبيرة لا تجعل الاسم "جديداً"
  const same = text.replace(/ـ/g, "").replace(/\s+/g, " ").toLowerCase();
  const k = `${voice}|${same}`;
  const hit = await env.DB.prepare("SELECT mp3 FROM audio WHERE k=?").bind(k).first();
  if (hit) return new Uint8Array(hit.mp3);
  const day = new Date().toISOString().slice(0, 10);
  const used = await env.DB.prepare("SELECT COUNT(*) AS n FROM audio WHERE day=?").bind(day).first();
  if (used.n >= Number(env.DAILY_LIMIT || 200)) throw new Error("انتهى الحد اليومي، حاول غداً");
  const r = await fetch("https://speechgen.io/index.php?r=api/text", {
    method: "POST",
    body: new URLSearchParams({
      token: env.SPEECHGEN_TOKEN, email: env.SPEECHGEN_EMAIL, voice, text,
      format: "mp3", speed: "1.08", pitch: "1", sample_rate: "24000", bitrate: "96", channels: "1"
    })
  });
  const j = await r.json().catch(() => ({}));
  if (j.status != 1 || !j.file) throw new Error("SpeechGen: " + (j.error || "خطأ " + r.status));
  const audio = await fetch(j.file);
  if (!audio.ok) throw new Error("تعذر تنزيل الصوت من SpeechGen");
  const buf = await audio.arrayBuffer();
  await env.DB.prepare("INSERT OR IGNORE INTO audio(k,mp3,day) VALUES(?,?,?)").bind(k, buf, day).run();
  // لو طلب لاعبان الاسم نفسه في اللحظة ذاتها، يأخذان التسجيل المحفوظ أولاً
  const saved = await env.DB.prepare("SELECT mp3 FROM audio WHERE k=?").bind(k).first();
  return new Uint8Array(saved.mp3);
}

export default {
  async fetch(req, env) {
    try {
      await env.DB.batch([
        env.DB.prepare("CREATE TABLE IF NOT EXISTS players(id TEXT PRIMARY KEY,name TEXT,changes INTEGER DEFAULT 0)"),
        env.DB.prepare("CREATE TABLE IF NOT EXISTS audio(k TEXT PRIMARY KEY,mp3 BLOB,day TEXT)")
      ]);
      const path = new URL(req.url).pathname;
      if (path.startsWith("/line/")) {
        const key = path.slice(6);
        if (!Object.hasOwn(LINES, key)) return fail("غير موجود", 404);
        return new Response(await speak(env, LINES[key]), { headers: { "Content-Type": "audio/mpeg" } });
      }
      if (path !== "/name" || req.method !== "POST") return fail("غير موجود", 404);
      const body = await req.json();
      const id = String(body.id || ""), name = String(body.name || "").trim();
      if (id.length < 8 || id.length > 80) return fail("معرّف غير صالح", 400);
      if (!/^[\p{L}\p{M}\p{N} ]{2,16}$/u.test(name)) return fail("الاسم من حرفين إلى 16 حرفاً", 400);
      if ((env.BLOCKED || "").split(",").some(w => w.trim() && name.includes(w.trim()))) return fail("هذا الاسم غير مسموح", 400);
      const get = () => env.DB.prepare("SELECT name,changes FROM players WHERE id=?").bind(id).first();
      let p = await get();
      const refused = () => fail("استنفدت مرات تغيير الاسم الثلاث", 403, { left: 0 });
      if (p && p.name !== name && p.changes >= MAX_CHANGES) return refused();
      const mp3 = await speak(env, name + "!"); // يولَّد أولاً: الفشل لا يستهلك محاولة
      if (!p || p.name !== name) {
        const res = await env.DB.prepare(
          "INSERT INTO players(id,name) VALUES(?,?) ON CONFLICT(id) DO UPDATE SET name=excluded.name, changes=changes+1 WHERE changes<?"
        ).bind(id, name, MAX_CHANGES).run();
        if (!res.meta.changes) return refused();
        p = await get();
      }
      let bin = "";
      for (const b of mp3) bin += String.fromCharCode(b);
      return Response.json({ ok: true, left: MAX_CHANGES - p.changes, audio: btoa(bin) });
    } catch (e) {
      return fail(e.message, 502);
    }
  }
};
