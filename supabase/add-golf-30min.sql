-- 골프 30분 예약: 기존 DB에 한 번만 실행
alter table public.bookings add column minute int not null default 0 check (minute in (0,30));
drop index public.bookings_slot;
create unique index bookings_slot on public.bookings (trainer_id, date, hour, minute) where status <> '취소';
