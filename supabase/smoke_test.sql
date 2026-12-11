-- ============================================================
-- 橘子自研排課工具 · Supabase SQL 煙霧測試 (Smoke Test)
-- 使用方式：貼到 Supabase Dashboard -> SQL Editor -> Run
-- 說明：會依序測試寫入、關聯查詢、Trigger 更新與 Cascade 刪除，
--       最後會自動清理測試資料，不留垃圾紀錄。
-- ============================================================

do $$
declare
  v_tid uuid;
  v_entry_count integer;
  v_updated_before timestamptz;
  v_updated_after timestamptz;
begin
  -- 1. 測試寫入 timetables（刻意給過去時間，避免同一交易內 now() 相同）
  insert into public.timetables (school_name, term, title, data, total_tasks, unscheduled_count, updated_at)
  values (
    '泰北满星叠大同中学',
    '2025下学期',
    'SMOKE_TEST_課表',
    '{"schoolName":"泰北满星叠大同中学","test":true}'::jsonb,
    2,
    0,
    now() - interval '1 minute'
  )
  returning id, updated_at into v_tid, v_updated_before;

  raise notice '[PASS] 1. timetables 寫入成功，id = %', v_tid;

  -- 2. 測試寫入 schedule_entries（驗證外鍵關聯）
  insert into public.schedule_entries
    (timetable_id, task_id, day, period, start_time, end_time, duration, stage, class_name, subject, teacher_id, teacher_name)
  values
    (v_tid, 'TEST-1', '周四', 3, '20:00', '21:00', 1, 'senior', '高一', '华测', 'T7', '张富佩'),
    (v_tid, 'TEST-2', '周四', 4, '21:00', '22:00', 1, 'senior', '高一', '华测', 'T7', '张富佩');

  select count(*) into v_entry_count
  from public.schedule_entries
  where timetable_id = v_tid;

  if v_entry_count <> 2 then
    raise exception '[FAIL] 2. schedule_entries 筆數不符，預期 2，實際 %', v_entry_count;
  end if;
  raise notice '[PASS] 2. schedule_entries 寫入與查詢成功（% 筆）', v_entry_count;

  -- 3. 測試 updated_at 自動更新 Trigger
  perform pg_sleep(0.05);
  update public.timetables
  set title = 'SMOKE_TEST_課表_UPDATED'
  where id = v_tid
  returning updated_at into v_updated_after;

  if v_updated_after <= v_updated_before then
    raise exception '[FAIL] 3. updated_at Trigger 未觸發';
  end if;
  raise notice '[PASS] 3. updated_at Trigger 運作正常';

  -- 4. 測試刪除與 ON DELETE CASCADE 清理
  delete from public.timetables where id = v_tid;

  select count(*) into v_entry_count
  from public.schedule_entries
  where timetable_id = v_tid;

  if v_entry_count <> 0 then
    raise exception '[FAIL] 4. CASCADE 刪除失敗，殘留 % 筆', v_entry_count;
  end if;
  raise notice '[PASS] 4. 刪除與 CASCADE 清理成功，資料庫保持乾淨';
end $$;

-- 5. 確認兩張表目前結構與 RLS 狀態
select
  tablename,
  rowsecurity as rls_enabled
from pg_tables
where schemaname = 'public'
  and tablename in ('timetables', 'schedule_entries')
order by tablename;
