-- Supabase SQL Editor에 전체를 붙여넣고 Run 하세요 (새 프로젝트에서 한 번).
create table public.trainers (
  id bigint primary key, org text not null default '', name text not null,
  sport text not null default '', spec text not null default '');
create table public.trainer_contacts (
  trainer_id bigint primary key references public.trainers on delete cascade, phone text not null default '');
create table public.profiles (
  user_id uuid primary key references auth.users on delete cascade,
  role text not null check (role in ('admin','trainer')),
  trainer_id bigint references public.trainers on delete cascade,
  check (role = 'admin' or trainer_id is not null));
create table public.bookings (
  id bigint primary key, trainer_id bigint not null, sport text not null default '', name text not null,
  date date not null, hour int not null check (hour between 0 and 23),
  minute int not null default 0 check (minute in (0,30)),
  status text not null check (status in ('확인대기','예약','완료','취소')), seen boolean not null default false,
  kind text not null default '회원' check (kind in ('회원','투숙객')),
  memo text not null default '', paid boolean not null default false);
create unique index bookings_slot on public.bookings (trainer_id, date, hour, minute) where status <> '취소';
-- 필라테스룸은 1개
create unique index bookings_pilates_room on public.bookings (date, hour) where sport = '필라테스' and status <> '취소';
create table public.booking_contacts (
  booking_id bigint primary key references public.bookings on delete cascade,
  phone text not null default '', email text not null default '');
create table public.blocks (
  trainer_id bigint not null references public.trainers on delete cascade,
  date date not null, hour int not null, primary key (trainer_id, date, hour));

-- 현재 로그인한 계정의 권한
create function public.my_role() returns text language sql stable security definer set search_path = ''
  as $$ select role from public.profiles where user_id = auth.uid() $$;
create function public.my_trainer() returns bigint language sql stable security definer set search_path = ''
  as $$ select trainer_id from public.profiles where user_id = auth.uid() $$;

alter table public.trainers enable row level security;
alter table public.trainer_contacts enable row level security;
alter table public.profiles enable row level security;
alter table public.bookings enable row level security;
alter table public.booking_contacts enable row level security;
alter table public.blocks enable row level security;

-- 비로그인 접근은 전부 차단
revoke all on public.trainers, public.trainer_contacts, public.profiles, public.bookings, public.booking_contacts, public.blocks from anon, authenticated;
grant select, insert, update, delete on public.trainers, public.trainer_contacts, public.bookings, public.booking_contacts, public.blocks to authenticated;
grant select on public.profiles to authenticated;

create policy own_profile on public.profiles for select to authenticated using (user_id = auth.uid());

create policy read_all on public.trainers for select to authenticated using (public.my_role() is not null);
create policy admin_all on public.trainers for all to authenticated using (public.my_role() = 'admin') with check (public.my_role() = 'admin');

create policy own_read on public.trainer_contacts for select to authenticated using (trainer_id = public.my_trainer());
create policy admin_all on public.trainer_contacts for all to authenticated using (public.my_role() = 'admin') with check (public.my_role() = 'admin');

create policy read_all on public.bookings for select to authenticated using (public.my_role() is not null);
create policy own_insert on public.bookings for insert to authenticated with check (trainer_id = public.my_trainer());
create policy own_update on public.bookings for update to authenticated using (trainer_id = public.my_trainer()) with check (trainer_id = public.my_trainer());
create policy admin_all on public.bookings for all to authenticated using (public.my_role() = 'admin') with check (public.my_role() = 'admin');

create policy own_all on public.booking_contacts for all to authenticated
  using (exists (select 1 from public.bookings b where b.id = booking_id and b.trainer_id = public.my_trainer()))
  with check (exists (select 1 from public.bookings b where b.id = booking_id and b.trainer_id = public.my_trainer()));
create policy admin_all on public.booking_contacts for all to authenticated using (public.my_role() = 'admin') with check (public.my_role() = 'admin');

create policy read_all on public.blocks for select to authenticated using (public.my_role() is not null);
create policy own_all on public.blocks for all to authenticated using (trainer_id = public.my_trainer()) with check (trainer_id = public.my_trainer());
create policy admin_all on public.blocks for all to authenticated using (public.my_role() = 'admin') with check (public.my_role() = 'admin');

insert into public.trainers (id, org, name, sport) values
 (1001,'드림런','서민정','헬스'),(1002,'드림런','정해중','헬스'),(1003,'드림런','박근영','헬스'),(1004,'드림런','박다희','헬스'),
 (1005,'드림런','오석','헬스'),(1006,'드림런','이혜인','필라테스'),(1007,'드림런','이윤주','필라테스'),
 (1008,'템포디올','김보이','골프'),(1009,'템포디올','김가희','골프'),(1010,'템포디올','권순우','골프'),(1011,'템포디올','고영빈','골프'),
 (1012,'블랙피쉬','고예린','수영'),(1013,'블랙피쉬','이정민','수영'),(1014,'블랙피쉬','최미현','수영'),(1015,'블랙피쉬','양형우','수영'),(1016,'블랙피쉬','임재엽','수영');

-- ── 계정 연결 (Authentication > Users 에서 계정을 만든 뒤, 따로 실행) ──
-- 운영자:
--   insert into public.profiles (user_id, role) select id, 'admin' from auth.users where email = '운영자이메일';
-- 강사 (1001 = 서민정, 번호는 위 목록 참고):
--   insert into public.profiles (user_id, role, trainer_id) select id, 'trainer', 1001 from auth.users where email = '강사이메일';

-- 업체 대표 연락처 (운영자만 보고 고칠 수 있음)
create table if not exists public.org_contacts(
  id bigint generated always as identity primary key,
  org text not null check (org in ('드림런','템포디올','블랙피쉬','전체')),
  name text not null,
  email text not null,
  unique (org, email));
alter table public.org_contacts drop constraint if exists org_contacts_org_check;
alter table public.org_contacts add constraint org_contacts_org_check check (org in ('드림런','템포디올','블랙피쉬','전체'));
alter table public.org_contacts enable row level security;
revoke all on public.org_contacts from anon;
grant select, insert, update, delete on public.org_contacts to authenticated;
drop policy if exists admin_all on public.org_contacts;
create policy admin_all on public.org_contacts for all to authenticated using (public.my_role() = 'admin') with check (public.my_role() = 'admin');
