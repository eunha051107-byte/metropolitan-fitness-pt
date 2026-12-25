-- OFF 해제는 본인만. 운영자는 다른 강사의 시간을 OFF로 만들 수만 있음
-- (본인 것은 own_all 정책으로, 조회는 read_all 정책으로 계속 가능)
drop policy if exists admin_all on public.blocks;
drop policy if exists admin_add on public.blocks;
create policy admin_add on public.blocks for insert to authenticated with check (public.my_role() = 'admin');
