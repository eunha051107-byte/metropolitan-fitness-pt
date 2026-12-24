-- 지정한 운영자 계정(lead_org = '전체')은 모든 업체의 PT 문의를 처리한다. add-inquiry-leads.sql 다음에 실행.
alter table public.profiles drop constraint if exists profiles_lead_org_check;
alter table public.profiles add constraint profiles_lead_org_check check (lead_org in ('드림런','템포디올','블랙피쉬','전체'));
drop policy if exists lead_update on public.inquiry_responses;
create policy lead_update on public.inquiry_responses for update to authenticated
  using (org = public.my_org() or public.my_org() = '전체') with check (org = public.my_org() or public.my_org() = '전체');
