-- ============================================================
-- 橘子自研排課工具 · Supabase PostgreSQL 資料表結構
-- 使用方式：複製全部內容貼到 Supabase Dashboard -> SQL Editor -> Run
-- ============================================================

-- 1. 課表主表（儲存每份課表專案與完整 JSON 快照，可直接對應前端匯入/匯出）
create table if not exists public.timetables (
  id uuid primary key default gen_random_uuid(),
  school_name text not null default '',
  term text not null default '',
  title text not null default '未命名課表',
  -- 完整儲存工具的 JSON 狀態（classes, subjects, teachers, slots, rules, schedule 等）
  data jsonb not null default '{}'::jsonb,
  total_tasks integer not null default 0,
  unscheduled_count integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- 2. 課表細項表（每節課一筆，方便 SQL 查詢老師課表、班級課表、統計時數）
create table if not exists public.schedule_entries (
  id bigint generated always as identity primary key,
  timetable_id uuid not null references public.timetables(id) on delete cascade,
  task_id text,
  block_id text,
  slot_id text,
  day text not null,              -- 例如：周一 ~ 周六
  period integer not null,        -- 第幾節
  start_time text,                -- 例如：20:00
  end_time text,                  -- 例如：21:00
  duration integer not null default 1,
  stage text not null,            -- primary / junior / senior
  class_name text not null,       -- 例如：高一、初三(忠)
  subject text not null,          -- 例如：华测、数学
  teacher_id text,                -- 例如：T7
  teacher_name text,              -- 例如：张富佩
  merged_group_id text,           -- 合班編號（若有）
  created_at timestamptz not null default now()
);

-- 常用查詢索引
create index if not exists idx_schedule_entries_timetable
  on public.schedule_entries (timetable_id);
create index if not exists idx_schedule_entries_class
  on public.schedule_entries (timetable_id, class_name, day, period);
create index if not exists idx_schedule_entries_teacher
  on public.schedule_entries (timetable_id, teacher_name, day, period);

-- 3. 自動更新 updated_at 觸發器
create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists trg_timetables_updated_at on public.timetables;
create trigger trg_timetables_updated_at
before update on public.timetables
for each row execute function public.set_updated_at();

-- 4. 開啟 Row Level Security (RLS)
alter table public.timetables enable row level security;
alter table public.schedule_entries enable row level security;

-- ⚠️ 測試階段政策：允許透過 anon key 讀寫（正式上線建議改為 authenticated 並綁定 user_id）
drop policy if exists "Allow anon read/write timetables" on public.timetables;
create policy "Allow anon read/write timetables"
  on public.timetables
  for all
  to anon, authenticated
  using (true)
  with check (true);

drop policy if exists "Allow anon read/write schedule_entries" on public.schedule_entries;
create policy "Allow anon read/write schedule_entries"
  on public.schedule_entries
  for all
  to anon, authenticated
  using (true)
  with check (true);
