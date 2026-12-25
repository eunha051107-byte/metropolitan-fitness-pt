-- ON/OFF 변경은 해당 강사 본인만 (own_all). 운영자는 보기만 (read_all)
drop policy if exists admin_all on public.blocks;
drop policy if exists admin_add on public.blocks;
