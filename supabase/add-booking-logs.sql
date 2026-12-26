-- 예약 변경 기록 (누가 언제 등록·변경·취소했는지). 운영자만 보고, 아무도 고치거나 지울 수 없음. 여러 번 실행해도 됨.
create table if not exists public.booking_logs(
  id bigint generated always as identity primary key,
  booking_id bigint not null,
  at timestamptz not null default now(),
  actor text not null,
  action text not null,
  detail text not null default '');
create index if not exists booking_logs_booking on public.booking_logs (booking_id, id);
alter table public.booking_logs enable row level security;
revoke all on public.booking_logs from anon, authenticated;
grant select on public.booking_logs to authenticated;
drop policy if exists admin_read on public.booking_logs;
create policy admin_read on public.booking_logs for select to authenticated using (public.my_role() = 'admin');

create or replace function public.log_booking() returns trigger language plpgsql security definer set search_path = '' as $$
declare
  who text; act text := '예약 변경'; d text[] := '{}';
  tn_old text; tn_new text;
begin
  -- 강사는 이름, 운영자는 메일 앞부분만 남긴다 (핸드폰번호로 만든 계정은 번호를 남기지 않음)
  select coalesce(t.name || ' 강사', case p.role when 'admin' then '운영자' else '대표·팀장' end
      || case when u.email like '%@pt.example.com' then '' else ' ' || split_part(u.email, '@', 1) end)
    into who from public.profiles p join auth.users u on u.id = p.user_id
    left join public.trainers t on t.id = p.trainer_id and p.role = 'trainer' where p.user_id = auth.uid();
  who := coalesce(who, 'DB에서 직접');
  if tg_op <> 'INSERT' then
    tn_old := case when old.trainer_id = 0 then '룸대여' else coalesce((select name from public.trainers where id = old.trainer_id), '(삭제됨)') end;
  end if;
  if tg_op <> 'DELETE' then
    tn_new := case when new.trainer_id = 0 then '룸대여' else coalesce((select name from public.trainers where id = new.trainer_id), '(삭제됨)') end;
  end if;
  if tg_op = 'INSERT' then
    insert into public.booking_logs (booking_id, actor, action, detail) values (new.id, who, '예약 등록',
      concat_ws(' · ', new.date || ' ' || lpad(new.hour::text, 2, '0') || ':' || lpad(new.minute::text, 2, '0'), tn_new, new.name));
    return null;
  elsif tg_op = 'DELETE' then
    insert into public.booking_logs (booking_id, actor, action, detail) values (old.id, who, '예약 삭제',
      concat_ws(' · ', old.date || ' ' || lpad(old.hour::text, 2, '0') || ':' || lpad(old.minute::text, 2, '0'), tn_old, old.name));
    return null;
  end if;
  if old.status is distinct from new.status then
    act := case new.status when '취소' then '예약 취소' when '완료' then '수업 완료' else '상태 변경' end;
    d := d || (old.status || ' → ' || new.status);
  elsif old.paid is distinct from new.paid then
    act := case when new.paid then '결제 완료' else '결제 되돌림' end;
  end if;
  if (old.date, old.hour, old.minute) is distinct from (new.date, new.hour, new.minute) then
    d := d || ('일시 ' || old.date || ' ' || lpad(old.hour::text, 2, '0') || ':' || lpad(old.minute::text, 2, '0')
      || ' → ' || new.date || ' ' || lpad(new.hour::text, 2, '0') || ':' || lpad(new.minute::text, 2, '0'));
  end if;
  if old.trainer_id is distinct from new.trainer_id then d := d || ('강사 ' || tn_old || ' → ' || tn_new); end if;
  if old.name is distinct from new.name then d := d || ('이름 ' || old.name || ' → ' || new.name); end if;
  if old.kind is distinct from new.kind then d := d || ('구분 ' || old.kind || ' → ' || new.kind); end if;
  if old.memo is distinct from new.memo then d := d || ('메모 ' || coalesce(nullif(old.memo, ''), '없음') || ' → ' || coalesce(nullif(new.memo, ''), '없음')); end if;
  if act = '예약 변경' and cardinality(d) = 0 then return null; end if; -- 바뀐 내용이 없으면 남기지 않음
  insert into public.booking_logs (booking_id, actor, action, detail) values (new.id, who, act, array_to_string(d, ', '));
  return null;
end $$;
revoke all on function public.log_booking() from public, anon, authenticated;
drop trigger if exists log_booking on public.bookings;
create trigger log_booking after insert or update or delete on public.bookings for each row execute function public.log_booking();
