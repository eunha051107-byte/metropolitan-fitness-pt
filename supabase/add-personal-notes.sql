-- 강사 개인 일정 (OFF 칸 메모). 본인만 보고 쓸 수 있음 (운영자도 못 봄)
create table if not exists public.personal_notes(
  trainer_id bigint not null references public.trainers(id) on delete cascade,
  date text not null check (date ~ '^\d{4}-\d{2}-\d{2}$'),
  hour int not null check (hour between 0 and 23),
  memo text not null check (char_length(memo) between 1 and 200),
  primary key (trainer_id, date, hour));
alter table public.personal_notes enable row level security;
revoke all on public.personal_notes from anon, authenticated;
grant select, insert, update, delete on public.personal_notes to authenticated;
drop policy if exists own_all on public.personal_notes;
create policy own_all on public.personal_notes for all to authenticated
  using (trainer_id = public.my_trainer()) with check (trainer_id = public.my_trainer());
