-- PT 문의 내역 (운영자만 보고 고칠 수 있음). 삭제 권한은 주지 않아 기록이 남는다.
create table if not exists public.inquiries(
  id bigint generated always as identity primary key,
  created_at timestamptz not null default now(),
  recipients text not null,
  subject text not null,
  body text not null,
  send_result text not null default '발송 중',
  status text not null default '답변 대기' check (status in ('답변 대기','처리 중','처리 완료')),
  memo text not null default '');
alter table public.inquiries enable row level security;
revoke all on public.inquiries from anon, authenticated;
grant select, insert, update on public.inquiries to authenticated;
drop policy if exists admin_all on public.inquiries;
create policy admin_all on public.inquiries for all to authenticated using (public.my_role() = 'admin') with check (public.my_role() = 'admin');
