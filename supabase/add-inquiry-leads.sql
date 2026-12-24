-- 업체 대표·팀장이 본인 업체에 온 PT 문의를 처리한다 (여러 번 실행해도 됨). add-inquiries.sql 다음에 실행.
alter table public.profiles add column if not exists lead_org text check (lead_org in ('드림런','템포디올','블랙피쉬'));
alter table public.profiles drop constraint if exists profiles_role_check;
alter table public.profiles add constraint profiles_role_check check (role in ('admin','trainer','rep'));
alter table public.profiles drop constraint if exists profiles_check;
alter table public.profiles add constraint profiles_check check (role <> 'trainer' or trainer_id is not null);

create or replace function public.my_org() returns text language sql stable security definer set search_path = ''
  as $$ select lead_org from public.profiles where user_id = auth.uid() $$;

-- 대표(rep) 계정은 본인 업체의 강사·예약만 보기 전용 (연락처, 등록·수정은 불가)
drop policy if exists read_all on public.trainers;
create policy read_all on public.trainers for select to authenticated using (public.my_role() in ('admin','trainer') or (public.my_role() = 'rep' and org = public.my_org()));
drop policy if exists read_all on public.bookings;
create policy read_all on public.bookings for select to authenticated using (public.my_role() in ('admin','trainer')
  or (public.my_role() = 'rep' and exists (select 1 from public.trainers t where t.id = bookings.trainer_id and t.org = public.my_org())));
drop policy if exists read_all on public.blocks;
create policy read_all on public.blocks for select to authenticated using (public.my_role() in ('admin','trainer'));

-- 업체별 처리 상태
create table if not exists public.inquiry_responses(
  inquiry_id bigint not null references public.inquiries on delete cascade,
  org text not null check (org in ('드림런','템포디올','블랙피쉬')),
  status text not null default '답변 대기' check (status in ('답변 대기','처리 중','처리 완료')),
  memo text not null default '',
  updated_at timestamptz,
  primary key (inquiry_id, org));
alter table public.inquiry_responses enable row level security;
revoke all on public.inquiry_responses from anon, authenticated;
grant select, insert on public.inquiry_responses to authenticated;
grant update (status, memo) on public.inquiry_responses to authenticated;

drop policy if exists admin_read on public.inquiry_responses;
create policy admin_read on public.inquiry_responses for select to authenticated using (public.my_role() = 'admin');
drop policy if exists admin_add on public.inquiry_responses;
create policy admin_add on public.inquiry_responses for insert to authenticated with check (public.my_role() = 'admin');
drop policy if exists lead_read on public.inquiry_responses;
create policy lead_read on public.inquiry_responses for select to authenticated using (org = public.my_org());
drop policy if exists lead_update on public.inquiry_responses;
create policy lead_update on public.inquiry_responses for update to authenticated using (org = public.my_org()) with check (org = public.my_org());

drop policy if exists lead_read on public.inquiries;
create policy lead_read on public.inquiries for select to authenticated
  using (exists (select 1 from public.inquiry_responses r where r.inquiry_id = inquiries.id and r.org = public.my_org()));

create or replace function public.touch_response() returns trigger language plpgsql as $$ begin new.updated_at = now(); return new; end $$;
drop trigger if exists touch on public.inquiry_responses;
create trigger touch before update on public.inquiry_responses for each row execute function public.touch_response();

-- 이미 보낸 문의도 대표에게 보이게
insert into public.inquiry_responses (inquiry_id, org, status, memo)
  select i.id, o, i.status, i.memo from public.inquiries i, unnest(array['드림런','템포디올','블랙피쉬']) o
  where i.recipients like '%' || o || ' %'
  on conflict do nothing;
