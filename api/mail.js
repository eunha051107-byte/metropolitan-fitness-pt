const nodemailer = require("nodemailer");

const HOSTS = {
  "gmail.com": ["smtp.gmail.com", 465],
  "naver.com": ["smtp.naver.com", 465],
  "daum.net": ["smtp.daum.net", 465],
  "hanmail.net": ["smtp.daum.net", 465],
  "kakao.com": ["smtp.kakao.com", 465],
  "outlook.com": ["smtp-mail.outlook.com", 587],
  "hotmail.com": ["smtp-mail.outlook.com", 587],
};

const SB_URL = "https://yauslabubeiidbgokwrl.supabase.co";
const SB_KEY = "sb_publishable_pOXVaGNzixM8lXEfk8z4-g_iHUTmhMV";

// 로그인한 운영자만 사용할 수 있다
async function isAdmin(req) {
  const auth = req.headers.authorization || "";
  if (!auth.startsWith("Bearer ")) return false;
  const r = await fetch(`${SB_URL}/rest/v1/profiles?select=role&role=eq.admin`, { headers: { apikey: SB_KEY, Authorization: auth } });
  return r.ok && (await r.json()).length > 0;
}

function config() {
  const user = process.env.SMTP_USER || "";
  const pass = process.env.SMTP_PASSWORD || "";
  const auto = HOSTS[user.split("@")[1]] || [];
  const host = process.env.SMTP_HOST || auto[0];
  const port = Number(process.env.SMTP_PORT || auto[1] || 465);
  const admin = process.env.ADMIN_EMAIL || user;
  return { user, pass, host, port, admin, from: process.env.MAIL_FROM || user };
}

const EMAIL_RE = /^[^\s@<>]+@[^\s@<>]+\.[^\s@<>]+$/;
const clean = (v, n = 60) => String(v ?? "").replace(/[\r\n<>]/g, " ").slice(0, n);

function build(type, b, admin) {
  const when = `${clean(b.date, 10)} ${String(clean(b.hour, 2)).padStart(2, "0")}:${b.min === 30 ? "30" : "00"}`;
  const info = `회원: ${clean(b.name)}\n연락처: ${clean(b.phone, 20)}\n이메일: ${clean(b.email, 80)}\n종목: ${clean(b.sport, 10)}\n강사: ${clean(b.trainer, 20)}\n일시: ${when}`;
  switch (type) {
    case "request":
      return { to: admin, subject: `[PT 예약 요청] ${clean(b.name)} · ${when}`,
        text: `새 PT 예약 요청이 들어왔습니다.\n\n${info}\n\n운영자 화면 > 예약 확인에서 확정 또는 거절해 주세요.` };
    case "confirm":
      return { to: b.email, subject: `[PT 예약 확정] ${when}`,
        text: `${clean(b.name)}님, PT 예약이 확정되었습니다.\n\n종목: ${clean(b.sport, 10)}\n강사: ${clean(b.trainer, 20)}\n일시: ${when}\n\n이용해 주셔서 감사합니다.` };
    case "reject":
      return { to: b.email, subject: `[PT 예약 안내] ${when} 예약이 거절되었습니다`,
        text: `${clean(b.name)}님, 요청하신 ${when} PT 예약이 확정되지 못했습니다.\n다른 시간으로 다시 예약해 주세요.` };
    case "test":
      return { to: admin, subject: "[테스트 메일] PT 예약 시스템", text: "메일 발송 설정이 정상입니다." };
  }
  return null;
}

// 업체별 Teams 채널 웹훅 (Vercel 환경변수). 주소가 등록된 업체만 게시한다
const TEAMS = { "드림런": "TEAMS_WEBHOOK_URL", "블랙피쉬": "TEAMS_WEBHOOK_BLACKFISH", "템포디올": "TEAMS_WEBHOOK_TEMPODIALL" };

async function postTeams(url, subject, text) {
  // Teams 카드는 줄바꿈 한 번을 무시하므로 줄마다 나눠 넣는다
  const lines = text.split(/\r?\n/).map(line => ({ type: "TextBlock", text: line || " ", wrap: true, spacing: "None" }));
  const card = { type: "AdaptiveCard", $schema: "http://adaptivecards.io/schemas/adaptive-card.json", version: "1.4",
    body: [{ type: "TextBlock", text: subject, weight: "Bolder", size: "Medium", wrap: true }, ...lines,
      { type: "TextBlock", text: "Metropolitan Fitness Club", isSubtle: true, wrap: true }],
    actions: [{ type: "Action.OpenUrl", title: "PT 문의 처리하기", url: "https://hotel-fitness-pt.vercel.app" }] };
  const r = await fetch(url, { method: "POST", headers: { "Content-Type": "application/json" }, signal: AbortSignal.timeout(8000),
    body: JSON.stringify({ type: "message", attachments: [{ contentType: "application/vnd.microsoft.card.adaptive", content: card }] }) });
  if (!r.ok) throw new Error("HTTP " + r.status);
}

// 업체 대표 문의: 받는 주소는 화면에서 받지 않고 DB(org_contacts)에 등록된 것만 쓴다
async function inquiry(req, res, c, body) {
  const fail = reason => res.status(200).json({ ok: false, reason });
  const ids = Array.isArray(body.ids) ? [...new Set(body.ids)].filter(Number.isSafeInteger) : [];
  const subject = clean(body.subject, 100).trim();
  const text = String(body.text ?? "").slice(0, 3000).trim();
  if (ids.length > 10 || !subject || !text) return fail("받는 사람, 제목, 내용을 확인해 주세요");
  try {
    const headers = { apikey: SB_KEY, Authorization: req.headers.authorization };
    // org가 "전체"인 연락처는 어느 업체에 보내든 함께 받는다
    const all = `org.eq.${encodeURIComponent("전체")}`;
    const filter = ids.length ? `or=(id.in.(${ids.join(",")}),${all})` : `org=eq.${encodeURIComponent("전체")}`;
    const r = await fetch(`${SB_URL}/rest/v1/org_contacts?select=id,org,name,email&${filter}`, { headers });
    const list = r.ok ? await r.json() : [];
    if (!list.length || ids.some(id => !list.some(x => x.id === id)) || list.some(x => !EMAIL_RE.test(x.email))) return fail("대표 정보를 확인할 수 없습니다");
    const targets = list.filter(x => x.org !== "전체").map(x => `${x.org} ${x.name}`).join(", ") || "없음";
    // 답장은 문의를 작성한 운영자에게 가도록
    const u = await fetch(`${SB_URL}/auth/v1/user`, { headers });
    const me = u.ok ? (await u.json()).email : "";
    const replyTo = EMAIL_RE.test(me || "") && !me.endsWith("@pt.example.com") ? me : c.admin;
    const t = nodemailer.createTransport({ host: c.host, port: c.port, secure: c.port === 465, auth: { user: c.user, pass: c.pass } });
    // 서로의 주소가 보이지 않게 한 명씩 보낸다
    const failed = [], mailed = new Set();
    for (const x of list) {
      try {
        await t.sendMail({ from: `"Metropolitan Fitness Club" <${c.from}>`, to: x.email, replyTo, subject, text: `${x.org === "전체" ? `[사본] 받는 대표: ${targets}` : `${x.org} ${x.name} 대표님께`}\n\n${text}\n\nMetropolitan Fitness Club` });
        mailed.add(x.org);
      } catch (e) {
        console.error("inquiry mail failed:", e.message);
        failed.push(`${x.org} ${x.name}`);
      }
    }
    // 메일이 나간 업체의 Teams 채널에도 게시. Teams가 실패해도 메일 결과는 그대로다
    const teams = [], teamsFailed = [];
    for (const org of mailed) {
      const url = process.env[TEAMS[org]];
      if (!url) continue;
      try { await postTeams(url, subject, text); teams.push(org); }
      catch (e) { console.error("teams post failed:", org, e.name); teamsFailed.push(org); }
    }
    if (failed.length) return res.status(200).json({ ok: false, reason: `${list.length - failed.length}명 발송, 실패: ${failed.join(", ")}`, teams, teamsFailed });
    res.status(200).json({ ok: true, sent: list.length, teams, teamsFailed });
  } catch (e) {
    console.error("inquiry failed:", e.message);
    fail("서버 오류가 발생했습니다");
  }
}

module.exports = async (req, res) => {
  if (!(await isAdmin(req).catch(() => false))) return res.status(401).json({ ok: false, reason: "운영자 로그인이 필요합니다" });
  const c = config();
  const ready = !!(c.user && c.pass && c.host && c.admin);
  if (req.method === "GET") {
    const mask = e => (e ? e.replace(/^(.{2}).*(@.*)$/, "$1***$2") : "");
    return res.status(200).json({ ready, admin: mask(c.admin), sender: mask(c.user), host: c.host || "" });
  }
  if (req.method !== "POST") return res.status(405).json({ ok: false, reason: "허용되지 않은 요청" });
  if (!ready) return res.status(200).json({ ok: false, reason: "서버 메일 설정(SMTP_USER, SMTP_PASSWORD) 없음" });

  const body = typeof req.body === "string" ? JSON.parse(req.body || "{}") : req.body || {};
  if (body.type === "inquiry") return inquiry(req, res, c, body);
  const msg = build(body.type, body.booking || {}, c.admin);
  if (!msg) return res.status(400).json({ ok: false, reason: "알 수 없는 메일 종류" });
  if (!EMAIL_RE.test(msg.to || "")) return res.status(200).json({ ok: false, reason: "수신 이메일 주소 오류" });

  try {
    const t = nodemailer.createTransport({ host: c.host, port: c.port, secure: c.port === 465, auth: { user: c.user, pass: c.pass } });
    await t.sendMail({ from: `"Metropolitan Fitness Club" <${c.from}>`, to: msg.to, subject: msg.subject, text: msg.text });
    res.status(200).json({ ok: true, to: msg.to });
  } catch (e) {
    res.status(200).json({ ok: false, reason: String(e.message || e).slice(0, 200) });
  }
};
