-- Rollback for 20261207020000_pro_pipeline_and_access.sql
-- Data note: dropping plan_changes discards the record of payments and access changes made
-- after rollout. Export it first (select * from public.plan_changes) and keep the copy.
-- Shops moved to 'pro'/'max' keep that label; without paid_through they behave as pilots
-- under the old rules, so review those rows by hand after rolling back.

drop function if exists public.platform_shops();
drop function if exists public.revise_estimate(uuid, numeric, date);
drop function if exists public.accept_my_invites();
drop function if exists public.platform_set_plan(uuid, text, text, date, text, numeric, text);
drop function if exists public.my_paused_shops();
drop table if exists public.plan_changes;

create or replace function public.current_workspaces() returns setof uuid
language sql security definer stable as $$
  select workspace_id from workspace_members where user_id = auth.uid();
$$;
create or replace function public.workspace_role(ws uuid) returns text
language sql security definer stable set search_path = public as $$
  select role from public.workspace_members where workspace_id = ws and user_id = auth.uid();
$$;
create or replace function public.is_workspace_admin(ws uuid) returns boolean
language sql security definer stable set search_path = public as $$
  select exists (select 1 from public.workspace_members
    where workspace_id = ws and user_id = auth.uid() and role in ('owner','admin'));
$$;
create or replace function public.can_write_workspace(ws uuid) returns boolean
language sql security definer stable set search_path = public as $$
  select exists (select 1 from public.workspace_members
    where workspace_id = ws and user_id = auth.uid() and role in ('owner','admin','member'));
$$;
drop policy if exists invites_insert on public.workspace_invites;
create policy invites_insert on public.workspace_invites for insert with check (public.is_workspace_admin(workspace_id));
-- handle_new_user(): re-apply the version in 20260408181156_invites_and_platform_admin.sql.
-- protect_workspace_columns(): re-apply the version in 20260608181638_workspace_settings_columns_and_guard.sql.

drop function if exists public.workspace_tier(uuid);
drop function if exists public.plan_tier(text, date);
alter table public.workspaces drop column if exists paid_through;
