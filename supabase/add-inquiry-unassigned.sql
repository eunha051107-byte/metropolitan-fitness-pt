-- 업체 없이 보낸 문의도 '전체' 대표 계정이 보고 처리한다. add-inquiry-operator.sql 다음에 실행.
alter table public.inquiry_responses drop constraint if exists inquiry_responses_org_check;
alter table public.inquiry_responses add constraint inquiry_responses_org_check check (org in ('드림런','템포디올','블랙피쉬','전체'));
insert into public.inquiry_responses (inquiry_id, org, status, memo)
  select i.id, '전체', i.status, i.memo from public.inquiries i
  where not exists (select 1 from public.inquiry_responses r where r.inquiry_id = i.id);
