-- lead_org = '전체' 인 대표 계정: 모든 업체의 예약 보기(전용)와 PT 문의 처리. add-inquiry-leads.sql 다음에 실행.
alter table public.profiles drop constraint if exists profiles_lead_org_check;
alter table public.profiles add constraint profiles_lead_org_check check (lead_org in ('드림런','템포디올','블랙피쉬','전체'));
drop policy if exists read_all on public.trainers;
create policy read_all on public.trainers for select to authenticated using (public.my_role() in ('admin','trainer') or (public.my_role() = 'rep' and public.my_org() in (org,'전체')));
drop policy if exists read_all on public.bookings;
create policy read_all on public.bookings for select to authenticated using (public.my_role() in ('admin','trainer')
  or (public.my_role() = 'rep' and exists (select 1 from public.trainers t where t.id = bookings.trainer_id and public.my_org() in (t.org,'전체'))));
drop policy if exists lead_read on public.inquiry_responses;
create policy lead_read on public.inquiry_responses for select to authenticated using (public.my_org() in (org,'전체'));
drop policy if exists lead_update on public.inquiry_responses;
create policy lead_update on public.inquiry_responses for update to authenticated using (public.my_org() in (org,'전체')) with check (public.my_org() in (org,'전체'));
drop policy if exists lead_read on public.inquiries;
create policy lead_read on public.inquiries for select to authenticated
  using (exists (select 1 from public.inquiry_responses r where r.inquiry_id = inquiries.id and public.my_org() in (r.org,'전체')));
