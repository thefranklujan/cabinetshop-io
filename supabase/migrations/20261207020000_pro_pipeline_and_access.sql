-- Pro, first paid slice (CabinetShop-BUILD.md work packages E and F).
-- Rollback: supabase/rollback/pro_pipeline_and_access.rollback.sql
--
-- Plans:  'free'                      one owner, callback CRM
--         'pro'  + paid_through        estimates, pipeline, simple jobs, team
--         'max'  + paid_through        every module
--         'starter' | 'shop' | 'scale'  existing pilots: every module, no expiry
-- A paid plan whose paid_through date has passed acts as Free. Data is never removed;
-- teammates' access pauses (the owner keeps everything) until access is restored.

alter table public.workspaces add column if not exists paid_through date;

-- Effective tier of a plan on a given day: 'free' | 'pro' | 'full'.
create or replace function public.plan_tier(p_plan text, p_paid_through date)
returns text language sql stable as $$
  select case
    when p_plan = 'free' then 'free'
    when p_plan in ('pro','max') and (p_paid_through is null or p_paid_through < current_date) then 'free'
    when p_plan = 'pro' then 'pro'
    else 'full'
  end
$$;

create or replace function public.workspace_tier(ws uuid)
returns text language sql security definer stable set search_path = public as $$
  select public.plan_tier(plan, paid_through) from public.workspaces where id = ws
$$;

-- Membership counts only while active: the owner always; anyone else only while the
-- shop is on a paid or pilot plan. Every RLS helper below goes through this rule, so a
-- paused teammate can neither read nor write, by screen or by direct API call.
create or replace function public.current_workspaces() returns setof uuid
language sql security definer stable set search_path = public as $$
  select m.workspace_id
    from public.workspace_members m
    join public.workspaces w on w.id = m.workspace_id
   where m.user_id = auth.uid()
     and (m.role = 'owner' or public.plan_tier(w.plan, w.paid_through) <> 'free');
$$;

create or replace function public.workspace_role(ws uuid) returns text
language sql security definer stable set search_path = public as $$
  select m.role from public.workspace_members m
   where m.workspace_id = ws and m.user_id = auth.uid()
     and m.workspace_id in (select public.current_workspaces());
$$;

create or replace function public.is_workspace_admin(ws uuid) returns boolean
language sql security definer stable set search_path = public as $$
  select coalesce(public.workspace_role(ws) in ('owner','admin'), false);
$$;

create or replace function public.can_write_workspace(ws uuid) returns boolean
language sql security definer stable set search_path = public as $$
  select coalesce(public.workspace_role(ws) in ('owner','admin','member'), false);
$$;

-- Shops where the caller's access is paused, so the app can say why instead of
-- sending them to create a new shop.
create or replace function public.my_paused_shops()
returns table (workspace_id uuid, name text)
language sql security definer stable set search_path = public as $$
  select w.id, w.name
    from public.workspace_members m
    join public.workspaces w on w.id = m.workspace_id
   where m.user_id = auth.uid()
     and m.role <> 'owner'
     and public.plan_tier(w.plan, w.paid_through) = 'free';
$$;
grant execute on function public.my_paused_shops() to authenticated;

-- Billing columns can only change through platform_set_plan() below.
create or replace function public.protect_workspace_columns() returns trigger
language plpgsql as $$
begin
  if current_user not in ('postgres','service_role','supabase_admin') then
    new.id := old.id;
    new.owner_id := old.owner_id;
    new.slug := old.slug;
    new.plan := old.plan;
    new.paid_through := old.paid_through;
    new.created_at := old.created_at;
  end if;
  return new;
end$$;

-- Every access change, with the payment or reason behind it. A plan grant is not
-- proof of cash: amount and reference come from the processor receipt.
create table if not exists public.plan_changes (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces(id) on delete cascade,
  kind text not null check (kind in ('payment','grant','cancel','correction')),
  from_plan text,
  to_plan text not null,
  from_paid_through date,
  to_paid_through date,
  amount numeric(12,2),
  currency text not null default 'USD',
  reference text,
  note text,
  actor_email text,
  created_at timestamptz not null default now()
);
-- One receipt can pay for one period, once.
create unique index if not exists plan_changes_reference_key
  on public.plan_changes(reference) where reference is not null;
create index if not exists plan_changes_workspace_idx on public.plan_changes(workspace_id, created_at desc);
alter table public.plan_changes enable row level security;
create policy plan_changes_select on public.plan_changes for select using (public.is_platform_admin());
-- No insert/update/delete policies: rows are written only by platform_set_plan().

create or replace function public.platform_set_plan(
  p_workspace uuid,
  p_kind text,
  p_plan text,
  p_paid_through date,
  p_reference text,
  p_amount numeric,
  p_note text
) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  w public.workspaces;
  v_ref text := nullif(trim(p_reference), '');
begin
  if not public.is_platform_admin() then
    raise exception 'Not authorized';
  end if;
  if p_plan not in ('free','pro','max','starter','shop','scale') then
    raise exception 'Unknown plan %', p_plan;
  end if;
  if p_kind = 'payment' and (v_ref is null or p_amount is null) then
    raise exception 'A payment needs the receipt reference and amount';
  end if;
  if v_ref is not null and exists (select 1 from public.plan_changes where reference = v_ref) then
    return jsonb_build_object('status', 'duplicate', 'reference', v_ref);
  end if;

  select * into w from public.workspaces where id = p_workspace for update;
  if not found then raise exception 'Shop not found'; end if;

  update public.workspaces
     set plan = p_plan,
         paid_through = case when p_plan in ('pro','max') then p_paid_through else null end
   where id = p_workspace;

  insert into public.plan_changes(workspace_id, kind, from_plan, to_plan, from_paid_through,
                                  to_paid_through, amount, reference, note, actor_email)
  values (p_workspace, p_kind, w.plan, p_plan, w.paid_through,
          case when p_plan in ('pro','max') then p_paid_through else null end,
          p_amount, v_ref, nullif(trim(p_note), ''), auth.jwt() ->> 'email');

  -- Moving to Free: pending invitations would add seats Free does not include.
  if public.plan_tier(p_plan, p_paid_through) = 'free' then
    delete from public.workspace_invites where workspace_id = p_workspace;
  end if;

  return jsonb_build_object('status', 'applied', 'plan', p_plan, 'paid_through', p_paid_through);
end$$;
grant execute on function public.platform_set_plan(uuid, text, text, date, text, numeric, text) to authenticated;

-- Free shops have one person. Invites need a paid or pilot plan, when sent and when accepted.
drop policy if exists invites_insert on public.workspace_invites;
create policy invites_insert on public.workspace_invites for insert with check (
  public.is_workspace_admin(workspace_id) and public.workspace_tier(workspace_id) <> 'free'
);

-- Signup accepts invites only into shops that can take another person.
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  shop_name text;
  base_slug text;
  final_slug text;
  joined int;
begin
  with accepted as (
    insert into public.workspace_members(workspace_id, user_id, role)
    select i.workspace_id, new.id, i.role from public.workspace_invites i
     where lower(i.email) = lower(new.email)
       and public.workspace_tier(i.workspace_id) <> 'free'
    on conflict do nothing
    returning 1
  )
  select count(*) into joined from accepted;
  delete from public.workspace_invites where lower(email) = lower(new.email)
     and public.workspace_tier(workspace_id) <> 'free';

  if joined > 0 then
    return new;
  end if;

  shop_name := coalesce(new.raw_user_meta_data->>'shop_name', split_part(new.email, '@', 1) || '''s Shop');
  base_slug := regexp_replace(lower(shop_name), '[^a-z0-9]+', '-', 'g');
  base_slug := trim(both '-' from base_slug);
  final_slug := base_slug || '-' || substr(md5(random()::text), 1, 6);

  insert into public.workspaces(name, slug, owner_id) values (shop_name, final_slug, new.id);
  return new;
end$$;

-- An existing account accepts its invites on its next visit, no new signup needed.
-- Matches the signed-in (confirmed) email only.
create or replace function public.accept_my_invites() returns int
language plpgsql security definer set search_path = public as $$
declare
  v_email text := lower(coalesce(auth.jwt() ->> 'email', ''));
  joined int;
begin
  if auth.uid() is null or v_email = '' then return 0; end if;
  with accepted as (
    insert into public.workspace_members(workspace_id, user_id, role)
    select i.workspace_id, auth.uid(), i.role from public.workspace_invites i
     where lower(i.email) = v_email
       and public.workspace_tier(i.workspace_id) <> 'free'
    on conflict do nothing
    returning 1
  )
  select count(*) into joined from accepted;
  delete from public.workspace_invites
   where lower(email) = v_email and public.workspace_tier(workspace_id) <> 'free';
  return joined;
end$$;
grant execute on function public.accept_my_invites() to authenticated;

-- Revise an estimate's amount and record the old and new values in one transaction.
create or replace function public.revise_estimate(p_project uuid, p_amount numeric, p_sent date)
returns boolean
language plpgsql security invoker set search_path = public as $$
declare
  v_ws uuid;
  v_old numeric;
begin
  select workspace_id, contract_total into v_ws, v_old
    from public.projects where id = p_project for update;
  if not found then return false; end if;
  if v_old is not distinct from p_amount then return true; end if;

  update public.projects
     set contract_total = p_amount,
         sales_status = case when sales_status in ('new','contacted') or sales_status is null
                             then 'estimate_sent' else sales_status end,
         estimate_sent_at = coalesce(estimate_sent_at, p_sent, current_date)
   where id = p_project;
  if not found then return false; end if;

  insert into public.activity(workspace_id, project_id, actor_user_id, verb, detail)
  values (v_ws, p_project, auth.uid(),
          case when v_old is null then 'estimate_logged' else 'estimate_revised' end,
          jsonb_build_object('from', v_old, 'to', p_amount));
  return true;
end$$;
grant execute on function public.revise_estimate(uuid, numeric, date) to authenticated;

-- Every shop with its plan and size, for the founder's Shops page. Shop rows are otherwise
-- visible only to their own members, so the founder could not see who to grant Pro to.
create or replace function public.platform_shops()
returns table (id uuid, name text, slug text, plan text, paid_through date, created_at timestamptz,
               member_count bigint, project_count bigint, client_count bigint)
language plpgsql security definer stable set search_path = public as $$
begin
  if not public.is_platform_admin() then
    raise exception 'Not authorized';
  end if;
  return query
    select w.id, w.name, w.slug, w.plan, w.paid_through, w.created_at,
           (select count(*) from public.workspace_members m where m.workspace_id = w.id),
           (select count(*) from public.projects p where p.workspace_id = w.id),
           (select count(*) from public.clients c where c.workspace_id = w.id)
      from public.workspaces w
     order by w.created_at desc;
end$$;
grant execute on function public.platform_shops() to authenticated;
