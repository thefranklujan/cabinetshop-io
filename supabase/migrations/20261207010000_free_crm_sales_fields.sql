-- Free CRM, first slice (CabinetShop-BUILD.md work packages D and part of E).
-- Additive only. Rollback: supabase/rollback/free_crm_sales_fields.rollback.sql
--
-- One project row carries a shop's work from first inquiry, through a sent estimate,
-- to a won job. sales_status is NULL on every row created before this migration
-- ("legacy"): legacy rows past Quote count as booked work, legacy Quote rows as open.

alter table public.projects
  add column if not exists sales_status text
    check (sales_status in ('new','contacted','estimate_sent','won','lost')),
  add column if not exists lead_source text,
  add column if not exists estimate_sent_at date,
  add column if not exists decision_date date,
  add column if not exists lost_reason text,
  add column if not exists won_at timestamptz,
  add column if not exists won_amount numeric(12,2);

-- An inquiry without a price stays unknown (NULL), distinct from an explicit $0.
-- Existing rows keep their stored values.
alter table public.projects alter column contract_total drop default;

-- Callbacks are tasks; marking them lets a callback on a won job stay on Follow-ups.
alter table public.tasks
  add column if not exists kind text not null default 'task'
    check (kind in ('task','callback'));
create index if not exists tasks_callback_due_idx
  on public.tasks(workspace_id, due_date) where kind = 'callback';

-- New independent shops start on Free. Existing rows ('starter', 'shop', 'scale')
-- are untouched and keep full access as pilots until Frank reviews them.
alter table public.workspaces alter column plan set default 'free';

-- Save a contact (new or existing), an inquiry and its first callback together.
-- SECURITY INVOKER: every insert passes the caller's own RLS policies.
create or replace function public.create_inquiry(
  p_workspace uuid,
  p_client_id uuid,
  p_client_name text,
  p_client_phone text,
  p_client_email text,
  p_client_type text,
  p_inquiry_name text,
  p_request text,
  p_callback_date date,
  p_callback_title text
) returns uuid
language plpgsql security invoker set search_path = public as $$
declare
  v_client uuid := p_client_id;
  v_project uuid;
begin
  if v_client is null then
    if coalesce(trim(p_client_name), '') = '' then
      raise exception 'A contact name or label is required';
    end if;
    insert into public.clients(workspace_id, name, phone, email, type)
    values (p_workspace, trim(p_client_name), nullif(trim(p_client_phone), ''),
            nullif(trim(p_client_email), ''), coalesce(nullif(p_client_type, ''), 'Homeowner'))
    returning id into v_client;
  end if;

  insert into public.projects(workspace_id, client_id, name, stage, sales_status, description, contract_total)
  values (p_workspace, v_client,
          coalesce(nullif(trim(p_inquiry_name), ''), 'New inquiry'),
          'Quote', 'new', nullif(trim(p_request), ''), null)
  returning id into v_project;

  if p_callback_date is not null then
    insert into public.tasks(workspace_id, project_id, title, due_date, kind, owner_user_id)
    values (p_workspace, v_project,
            coalesce(nullif(trim(p_callback_title), ''), 'Call back'),
            p_callback_date, 'callback', auth.uid());
  end if;

  return v_project;
end$$;

-- Record a win once. Concurrent or repeated calls keep the first win time and amount;
-- only the call that actually records the win writes the history row.
create or replace function public.mark_project_won(p_project uuid, p_amount numeric)
returns boolean
language plpgsql security invoker set search_path = public as $$
declare
  v_ws uuid;
  v_first boolean;
begin
  update public.projects
     set sales_status = 'won',
         won_at = now(),
         won_amount = coalesce(p_amount, contract_total),
         contract_total = coalesce(p_amount, contract_total),
         stage = case when stage = 'Quote' then 'Design' else stage end
   where id = p_project and won_at is null
  returning workspace_id into v_ws;
  v_first := found;

  if v_first then
    insert into public.activity(workspace_id, project_id, actor_user_id, verb, detail)
    values (v_ws, p_project, auth.uid(), 'sale_won', jsonb_build_object('amount', p_amount));
  else
    -- Already won (or reopened after a loss and won before): just make sure status shows it.
    update public.projects set sales_status = 'won'
     where id = p_project and won_at is not null and sales_status is distinct from 'won';
  end if;
  return v_first;
end$$;

grant execute on function public.create_inquiry(uuid, uuid, text, text, text, text, text, text, date, text) to authenticated;
grant execute on function public.mark_project_won(uuid, numeric) to authenticated;

-- Founder overview: a Free shop is not a paying shop, and plan labels are not money.
-- MRR reports NULL ("Unmeasured") until subscription receipts are recorded.
create or replace function public.platform_stats()
returns jsonb
language plpgsql
security definer
as $$
declare
  result jsonb;
begin
  if not exists (select 1 from public.platform_admins where email = auth.jwt() ->> 'email') then
    raise exception 'Not authorized';
  end if;

  select jsonb_build_object(
    'total_shops', (select count(*) from public.workspaces),
    'paying_shops', (select count(*) from public.workspaces where plan in ('pro','max')),
    'mrr', null,
    'total_users', (select count(*) from auth.users),
    'users_this_week', (select count(*) from auth.users where created_at > now() - interval '7 days'),
    'shops_this_month', (select count(*) from public.workspaces where created_at > now() - interval '30 days'),
    'shops_this_week', (select count(*) from public.workspaces where created_at > now() - interval '7 days'),
    'total_members', (select count(*) from public.workspace_members),
    'total_projects', (select count(*) from public.projects),
    'total_contract_value', (select coalesce(sum(contract_total), 0) from public.projects),
    'total_clients', (select count(*) from public.clients),
    'total_materials', (select count(*) from public.materials),
    'total_pos', (select count(*) from public.purchase_orders),
    'total_invoices', (select count(*) from public.invoices),
    'invoiced_total', (select coalesce(sum(amount), 0) from public.invoices),
    'total_prospects', (select count(*) from public.shop_database),
    'prospects_contacted', (select count(*) from public.shop_database where status != 'prospect'),
    'total_campaigns', (select count(*) from public.email_campaigns),
    'campaigns_sent', (select count(*) from public.email_campaigns where status = 'sent'),
    'total_opens', (select coalesce(sum(open_count), 0) from public.email_campaigns),
    'total_clicks', (select coalesce(sum(click_count), 0) from public.email_campaigns),
    'recent_shops', (
      select coalesce(jsonb_agg(row_to_json(t)), '[]'::jsonb)
      from (
        select w.id, w.name, w.plan, w.created_at,
          (select raw_user_meta_data ->> 'email' from auth.users where id = w.owner_id) as owner_email,
          (select count(*) from public.workspace_members wm where wm.workspace_id = w.id) as members,
          (select count(*) from public.projects p where p.workspace_id = w.id) as projects,
          (select count(*) from public.clients c where c.workspace_id = w.id) as clients
        from public.workspaces w order by w.created_at desc limit 20
      ) t
    ),
    'stuck_shops', (
      select coalesce(jsonb_agg(row_to_json(t)), '[]'::jsonb)
      from (
        select w.id, w.name, w.created_at,
          (select raw_user_meta_data ->> 'email' from auth.users where id = w.owner_id) as owner_email
        from public.workspaces w
        where w.created_at < now() - interval '3 days'
          and (select count(*) from public.projects p where p.workspace_id = w.id) = 0
          and (select count(*) from public.clients c where c.workspace_id = w.id) = 0
        order by w.created_at desc limit 10
      ) t
    ),
    'recent_prospects', (
      select coalesce(jsonb_agg(row_to_json(t)), '[]'::jsonb)
      from (
        select id, name, owner_name, email, city, state, status, source, created_at
        from public.shop_database order by created_at desc limit 10
      ) t
    )
  ) into result;

  return result;
end;
$$;
