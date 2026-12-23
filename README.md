# Metropolitan Fitness Club · PT 예약

호텔 피트니스 클럽 PT 예약 웹사이트입니다. 투숙객이 예약을 요청하면 운영자가 확인·확정하고, 이메일이 발송됩니다.

**배포 주소:** https://hotel-fitness-pt.vercel.app

## 기능

- **투숙객**: 종목 → 강사 → 날짜 → 시간 선택 후 예약 요청, 내 예약 조회·취소, 강사 소개
- **강사**: 주간 시간표, 근무 ON/OFF 스케줄(클릭·드래그), 예약 완료·취소 처리
- **운영자**: 주간 시간표, 예약 확인(확정/거절, 새 예약 빨간 점 알림), 대시보드, 전체 예약, 강사 관리, 메일 설정 상태

## 구성

| 경로 | 설명 |
|---|---|
| `index.html` | 화면 전체 (HTML/CSS/JS) |
| `api/mail.js` | 메일 발송 서버리스 함수 (Nodemailer, SMTP) |
| `package.json` | 의존성 (`nodemailer`) |

## 메일 설정 (Vercel 환경변수)

| 변수 | 설명 |
|---|---|
| `SMTP_USER` | 발송 계정 이메일 (Gmail·네이버·다음 등, 서버 자동 설정) |
| `SMTP_PASSWORD` | 앱 비밀번호 |
| `ADMIN_EMAIL` | 예약 요청 알림을 받을 운영자 이메일 |
| `SMTP_HOST`, `SMTP_PORT`, `MAIL_FROM` | 선택 |

## 배포

```
vercel deploy --prod
```

## 데이터베이스 (Supabase)

`supabase/schema.sql`을 SQL Editor에서 실행한 뒤, Authentication에서 계정을 만들고 파일 아래쪽 안내대로 권한을 연결합니다.

## 공휴일

`HOLIDAY_API_KEY`(공공데이터포털 한국천문연구원_특일 정보 인증키)를 Vercel 환경변수에 넣으면 `api/holidays.js`가 공휴일을 가져옵니다.
