-- ==========================================================
-- 智椅工坊：訪客模式 Data Center 相容性更新
-- 不刪除資料表、不清空資料、不修改生產紀錄。
--
-- Supabase Anonymous Auth 使用 authenticated role，不是 anon role。
-- event.owner 保留訪客 UUID；本 SQL 只在管理員查詢結果補上訪客標籤。
-- ==========================================================

create or replace function public.admin_data_center_overview()
returns jsonb
language plpgsql
security definer
set search_path = public, auth, pg_catalog
as $$
declare
  v_table text;
  v_label text;
  v_exists boolean;
  v_count bigint;
  v_columns jsonb;
  v_items jsonb := '[]'::jsonb;
begin
  if auth.uid() is null then
    raise exception '請先登入';
  end if;
  if not exists (
    select 1 from public.data_center_admins a
    where a.user_id = auth.uid()
  ) then
    raise exception 'FORBIDDEN: 此帳號不是 Data Center 管理員';
  end if;

  for v_table, v_label in
    select * from (values
      ('event','生產計時紀錄'),
      ('station_flow','工站流程'),
      ('station_wip','在製品 WIP'),
      ('sim_result','數位孿生模擬結果'),
      ('user_settings','使用者設定'),
      ('flow_share','流程分享'),
      ('sim_bom','模擬零件 BOM')
    ) as t(table_name, label)
  loop
    v_exists := to_regclass(format('public.%I', v_table)) is not null;
    v_count := 0;
    v_columns := '[]'::jsonb;

    if v_exists then
      execute format('select count(*) from public.%I', v_table)
        into v_count;

      select coalesce(
        jsonb_agg(
          jsonb_build_object(
            'name', column_name,
            'type', data_type,
            'nullable', is_nullable = 'YES',
            'ordinal', ordinal_position
          ) order by ordinal_position
        ),
        '[]'::jsonb
      )
      into v_columns
      from information_schema.columns
      where table_schema = 'public'
        and table_name = v_table;

      if v_table = 'event' then
        v_columns := v_columns || jsonb_build_array(
          jsonb_build_object('name','user_email','type','text','nullable',true,'ordinal',9998),
          jsonb_build_object('name','user_type','type','text','nullable',false,'ordinal',9999)
        );
      end if;
    end if;

    v_items := v_items || jsonb_build_array(
      jsonb_build_object(
        'name', v_table,
        'label', v_label,
        'exists', v_exists,
        'count', v_count,
        'columns', v_columns
      )
    );
  end loop;

  return jsonb_build_object('generated_at', now(), 'tables', v_items);
end;
$$;

create or replace function public.admin_data_center_table(
  p_table text,
  p_limit integer default 100,
  p_offset integer default 0
)
returns jsonb
language plpgsql
security definer
set search_path = public, auth, pg_catalog
as $$
declare
  v_total bigint;
  v_rows jsonb;
  v_columns jsonb;
begin
  if auth.uid() is null then
    raise exception '請先登入';
  end if;
  if not exists (
    select 1 from public.data_center_admins a
    where a.user_id = auth.uid()
  ) then
    raise exception 'FORBIDDEN: 此帳號不是 Data Center 管理員';
  end if;

  if p_table not in (
    'event','station_flow','station_wip',
    'sim_result','user_settings','flow_share','sim_bom'
  ) then
    raise exception '不允許讀取此資料表';
  end if;

  if to_regclass(format('public.%I', p_table)) is null then
    return jsonb_build_object(
      'table', p_table, 'exists', false, 'total', 0,
      'rows', '[]'::jsonb, 'columns', '[]'::jsonb
    );
  end if;

  p_limit := greatest(1, least(coalesce(p_limit,100),1000));
  p_offset := greatest(0, coalesce(p_offset,0));

  execute format('select count(*) from public.%I', p_table)
    into v_total;

  select coalesce(
    jsonb_agg(
      jsonb_build_object(
        'name', column_name,
        'type', data_type,
        'nullable', is_nullable = 'YES',
        'ordinal', ordinal_position
      ) order by ordinal_position
    ),
    '[]'::jsonb
  )
  into v_columns
  from information_schema.columns
  where table_schema = 'public' and table_name = p_table;

  if p_table = 'event' then
    v_columns := v_columns || jsonb_build_array(
      jsonb_build_object('name','user_email','type','text','nullable',true,'ordinal',9998),
      jsonb_build_object('name','user_type','type','text','nullable',false,'ordinal',9999)
    );

    execute
      'select coalesce(
         jsonb_agg(
           to_jsonb(q) ||
           jsonb_build_object(
             ''user_email'',
             case when coalesce(u.is_anonymous,false)
                  then ''訪客模式''
                  else coalesce(u.email,''未提供'') end,
             ''user_type'',
             case when coalesce(u.is_anonymous,false)
                  then ''GUEST'' else ''ACCOUNT'' end
           )
         ),
         ''[]''::jsonb
       )
       from (
         select * from public.event
         order by ctid
         limit $1 offset $2
       ) q
       left join auth.users u on u.id = q.owner'
    into v_rows
    using p_limit, p_offset;
  else
    execute format(
      'select coalesce(jsonb_agg(to_jsonb(q)), ''[]''::jsonb)
       from (
         select * from public.%I
         order by ctid
         limit $1 offset $2
       ) q',
      p_table
    )
    into v_rows
    using p_limit, p_offset;
  end if;

  return jsonb_build_object(
    'table', p_table,
    'exists', true,
    'total', v_total,
    'offset', p_offset,
    'limit', p_limit,
    'rows', v_rows,
    'columns', v_columns
  );
end;
$$;

create or replace function public.admin_data_center_events()
returns jsonb
language plpgsql
security definer
set search_path = public, auth
as $$
declare result jsonb;
begin
  if auth.uid() is null then
    raise exception '請先登入';
  end if;
  if not exists (
    select 1 from public.data_center_admins a
    where a.user_id = auth.uid()
  ) then
    raise exception 'FORBIDDEN: 此帳號不是 Data Center 管理員';
  end if;

  select coalesce(
    jsonb_agg(
      to_jsonb(e) ||
      jsonb_build_object(
        'user_email',
        case when coalesce(u.is_anonymous,false)
             then '訪客模式' else coalesce(u.email,'未提供') end,
        'user_type',
        case when coalesce(u.is_anonymous,false)
             then 'GUEST' else 'ACCOUNT' end
      )
      order by e.start_time desc nulls last
    ),
    '[]'::jsonb
  )
  into result
  from public.event e
  left join auth.users u on u.id = e.owner;

  return result;
end;
$$;

revoke all on function public.admin_data_center_overview() from public, anon;
revoke all on function public.admin_data_center_table(text,integer,integer) from public, anon;
revoke all on function public.admin_data_center_events() from public, anon;

grant execute on function public.admin_data_center_overview() to authenticated;
grant execute on function public.admin_data_center_table(text,integer,integer) to authenticated;
grant execute on function public.admin_data_center_events() to authenticated;

notify pgrst, 'reload schema';

-- 不要開放 public.anon 角色直接 INSERT。
-- 訪客經 Anonymous Auth 取得 authenticated JWT，現有 owner = auth.uid()
-- 的 RLS policies 就能讓訪客只寫入、讀取自己的資料。
