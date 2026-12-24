-- 기존 DB에 한 번만 실행: 구분(회원/투숙객), 메모, 결제 여부
alter table public.bookings
  add column if not exists kind text not null default '회원' check (kind in ('회원','투숙객')),
  add column if not exists memo text not null default '',
  add column if not exists paid boolean not null default false;
