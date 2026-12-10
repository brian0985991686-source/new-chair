-- 智椅工坊：訪客 Anonymous Auth 權限修正（不刪資料、不開放 anon 公開寫入）
-- 先在 Supabase Dashboard > Authentication > Sign In / Providers 啟用 Anonymous Sign-Ins。
-- Supabase Anonymous Auth 的資料庫角色是 authenticated，不是 anon。
-- 這份 SQL 只為現有 owner 欄位建立 user-owned RLS，並提供必要的 authenticated 權限。

begin;

do $$
declare
  t text;
  policy_name text := 'guest_auth_owner_access';
  tbls text[] := array[
    'event', 'station_flow', 'station_wip', 'user_settings',
    'sim_result', 'flow_share', 'sim_bom', 'station_sessions'
  ];
begin
  foreach t in array tbls loop
    if to_regclass('public.' || t) is null then
      continue;
    end if;

    if not exists (
      select 1 from information_schema.columns
      where table_schema='public' and table_name=t and column_name='owner'
    ) then
      raise exception '資料表 public.% 缺少 owner 欄位；為避免開放跨帳號存取，已停止更新。請先確認該表的 owner/auth_setup 設定。', t;
    end if;

    execute format('alter table public.%I enable row level security', t);
    execute format('drop policy if exists %I on public.%I', policy_name, t);
    execute format(
      'create policy %I on public.%I for all to authenticated using (owner = auth.uid()) with check (owner = auth.uid())',
      policy_name, t
    );
    -- Restrictive guard 會與其他 permissive policies 以 AND 結合，避免舊政策意外放寬跨帳號讀寫。
    execute format('drop policy if exists guest_auth_owner_guard on public.%I', t);
    execute format(
      'create policy guest_auth_owner_guard on public.%I as restrictive for all to authenticated using (owner = auth.uid()) with check (owner = auth.uid())',
      t
    );
    execute format('grant select, insert, update, delete on table public.%I to authenticated', t);
    execute format('revoke insert, update, delete on table public.%I from anon', t);

    -- 限制匿名訪客不能直接刪除資料；一般帳號仍依 owner RLS 與原有管理功能運作。
    execute format('drop policy if exists guest_auth_no_delete on public.%I', t);
    execute format(
      'create policy guest_auth_no_delete on public.%I as restrictive for delete to authenticated using ((auth.jwt() ->> ''is_anonymous'') is distinct from ''true'')',
      t
    );
  end loop;
end $$;

-- station_sessions 是雙手機共用的計時資料；只允許同一 owner 讀寫自己的 Session。
notify pgrst, 'reload schema';
commit;
