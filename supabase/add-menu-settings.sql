-- 지정한 계정(menu_owner)만 사이드 메뉴를 켜고 끌 수 있다. 맨 아래 메일 주소를 바꿔서 실행.
alter table public.profiles add column if not exists menu_owner boolean not null default false;
create table if not exists public.menu_settings(
  id int primary key check (id = 1),
  hidden text[] not null default '{}');
insert into public.menu_settings (id) values (1) on conflict do nothing;
alter table public.menu_settings enable row level security;
revoke all on public.menu_settings from anon, authenticated;
grant select, update on public.menu_settings to authenticated;
drop policy if exists read_all on public.menu_settings;
create policy read_all on public.menu_settings for select to authenticated using (public.my_role() is not null);
drop policy if exists owner_update on public.menu_settings;
create policy owner_update on public.menu_settings for update to authenticated
  using (exists (select 1 from public.profiles p where p.user_id = auth.uid() and p.menu_owner))
  with check (exists (select 1 from public.profiles p where p.user_id = auth.uid() and p.menu_owner));
update public.profiles set menu_owner = true where user_id = (select id from auth.users where email = '지정할계정메일');
