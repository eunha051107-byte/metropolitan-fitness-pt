-- 직원 근무 스케줄 (운영자만 보고 올릴 수 있음). 월마다 한 건, 다시 올리면 바뀐다.
create table if not exists public.schedules(
  month text primary key check (month ~ '^\d{4}-\d{2}$'),
  data jsonb not null,
  updated_at timestamptz not null default now());
alter table public.schedules enable row level security;
revoke all on public.schedules from anon, authenticated;
grant select, insert, update on public.schedules to authenticated;
drop policy if exists admin_all on public.schedules;
create policy admin_all on public.schedules for all to authenticated using (public.my_role() = 'admin') with check (public.my_role() = 'admin');
