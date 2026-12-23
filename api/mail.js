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
