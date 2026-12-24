-- 필라테스룸은 1개: 같은 시간에 수업·룸대여를 합쳐 1건만 (이미 있으면 그대로 둠)
create unique index if not exists bookings_pilates_room on public.bookings (date, hour) where sport = '필라테스' and status <> '취소';
