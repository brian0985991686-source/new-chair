-- 智椅工坊：跨手機雙鏡頭計時資料表
-- 只新增同步資料結構，不刪除既有資料、不重建現有資料表。
-- 兩支手機必須登入同一個 Supabase 帳號，才能共享同一個 owner 範圍。

create table if not exists public.station_sessions (
  id uuid primary key,
  owner uuid not null default auth.uid() references auth.users(id) on delete cascade,
  group_id text not null,
  round_id text not null,
  station_id text not null,
  product_id text not null,
  started_at timestamptz not null,
  finished_at timestamptz,
  status text not null default 'IN_PROGRESS'
    check (status in ('IN_PROGRESS','COMPLETED','REWORK')),
  source text not null default 'CAMERA_ENTRY'
    check (source in ('CAMERA_ENTRY','HANDOFF')),
  qc_result jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists station_sessions_lookup_idx
  on public.station_sessions(owner, group_id, round_id, station_id, status, created_at desc);

-- 同一個帳號、組別、場次、工站，同一時間只允許一件正在該站作業，避免雙手機重複開工。
create unique index if not exists station_sessions_one_active_per_station_idx
  on public.station_sessions(owner, group_id, round_id, station_id)
  where status = 'IN_PROGRESS';

alter table public.station_sessions enable row level security;
drop policy if exists station_sessions_owner_all on public.station_sessions;
create policy station_sessions_owner_all
  on public.station_sessions
  for all to authenticated
  using (owner = auth.uid())
  with check (owner = auth.uid());

grant select, insert, update, delete on public.station_sessions to authenticated;

-- 事件記錄引用對應的站內計時 session，讓完工上傳具備冪等性，避免重複建立事件。
alter table public.event
  add column if not exists station_session_id uuid;

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conrelid = 'public.event'::regclass
      and conname = 'event_station_session_id_fkey'
  ) then
    alter table public.event
      add constraint event_station_session_id_fkey
      foreign key (station_session_id)
      references public.station_sessions(id)
      on delete set null;
  end if;
end $$;

create unique index if not exists event_station_session_id_unique_idx
  on public.event(station_session_id)
  where station_session_id is not null;

grant select, insert, update on public.event to authenticated;
notify pgrst, 'reload schema';


-- 相容模式／混合備援：允許按鈕或 QR Code 作為本站開工來源。
-- 只調整來源欄位的 CHECK 範圍，不刪除任何資料。
alter table public.station_sessions
  drop constraint if exists station_sessions_source_check;
alter table public.station_sessions
  add constraint station_sessions_source_check
  check (source in ('CAMERA_ENTRY','HANDOFF','BUTTON_START','QR_SCAN'));

-- 重新載入 PostgREST schema cache。
notify pgrst, 'reload schema';
