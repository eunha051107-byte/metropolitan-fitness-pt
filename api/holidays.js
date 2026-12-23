// 한국천문연구원 특일 정보에서 공휴일을 가져온다 (키: Vercel 환경변수 HOLIDAY_API_KEY)
const URL_BASE = "https://apis.data.go.kr/B090041/openapi/service/SpcdeInfoService/getRestDeInfo";

module.exports = async (req, res) => {
  const year = Number(req.query.year);
  const now = new Date().getFullYear();
  if (!Number.isInteger(year) || year < now - 1 || year > now + 2) return res.status(400).json({ ok: false, reason: "연도 오류" });
  let key = (process.env.HOLIDAY_API_KEY || "").trim();
  if (!key) return res.status(200).json({ ok: false, reason: "HOLIDAY_API_KEY 없음" });
  try {
    if (key.includes("%")) key = decodeURIComponent(key); // Encoding 키를 넣은 경우
    const q = new URLSearchParams({ serviceKey: key, solYear: String(year), numOfRows: "100", _type: "json" });
    const r = await fetch(`${URL_BASE}?${q}`, { signal: AbortSignal.timeout(8000) });
    const j = await r.json(); // 키 오류는 XML로 와서 여기서 실패한다
    if (j.response?.header?.resultCode !== "00") throw new Error(j.response?.header?.resultMsg || "응답 오류");
    const items = [].concat(j.response.body.items?.item || []);
    const days = {};
    for (const it of items) {
      if (it.isHoliday !== "Y") continue;
      const d = String(it.locdate);
      days[`${d.slice(0, 4)}-${d.slice(4, 6)}-${d.slice(6)}`] = String(it.dateName);
    }
    res.setHeader("Cache-Control", "s-maxage=43200, stale-while-revalidate=86400");
    res.status(200).json({ ok: true, days });
  } catch (e) {
    console.error("holidays", year, String(e.message || e).replaceAll(key, "***"));
    res.status(200).json({ ok: false, reason: "공휴일 조회 실패" });
  }
};
