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
