-- F1 fix: CabinetShop.io security repair, release 1 (contract r2, work/reviews/2026-11-08-cabinetshop-security-repair-contract-r2.md in the spine)
-- Finding F1: any signed-in user could insert their own workspace_members row into any workspace,
-- owner role included, through the self branch of wm_insert (user_id = auth.uid()).
--
-- This migration changes policy and grants only. It touches no row, function, trigger, Auth setting
-- or RLS flag. Applied under the Blueprint 7.0.0 fast lane for a live security hole.
--
-- 1. wm_insert loses its self branch and rejects the owner role (R1, R2).
-- 2. authenticated keeps UPDATE on workspace_members.role only (R3).
-- 3. anon loses INSERT, UPDATE and DELETE on workspace_members (B.1).
-- Read-only assertions at the end abort the transaction if the effective state is not the intended one.

drop policy if exists wm_insert on public.workspace_members;
create policy wm_insert on public.workspace_members
  for insert
  with check (
    public.is_workspace_admin(workspace_id)
    and role in ('admin', 'member', 'viewer')
  );

revoke insert, update, delete on public.workspace_members from anon;
revoke update on public.workspace_members from authenticated;
grant update (role) on public.workspace_members to authenticated;

do $$
declare
  c text;
  r text;
begin
  -- anon: no effective INSERT, UPDATE or DELETE, through any grant path
  if has_table_privilege('anon', 'public.workspace_members', 'INSERT')
     or has_table_privilege('anon', 'public.workspace_members', 'UPDATE')
     or has_table_privilege('anon', 'public.workspace_members', 'DELETE')
     or has_any_column_privilege('anon', 'public.workspace_members', 'INSERT')
     or has_any_column_privilege('anon', 'public.workspace_members', 'UPDATE') then
    raise exception 'F1 assertion failed: anon still holds a write privilege on workspace_members';
  end if;

  -- authenticated: UPDATE on role only; INSERT and DELETE kept (RLS decides)
  foreach c in array array['workspace_id', 'user_id', 'joined_at', 'invited_email'] loop
    if has_column_privilege('authenticated', 'public.workspace_members', c, 'UPDATE') then
      raise exception 'F1 assertion failed: authenticated can still UPDATE %', c;
    end if;
  end loop;
  if not has_column_privilege('authenticated', 'public.workspace_members', 'role', 'UPDATE') then
    raise exception 'F1 assertion failed: authenticated lost UPDATE on role';
  end if;
  if not has_table_privilege('authenticated', 'public.workspace_members', 'INSERT')
     or not has_table_privilege('authenticated', 'public.workspace_members', 'DELETE')
     or not has_table_privilege('authenticated', 'public.workspace_members', 'SELECT') then
    raise exception 'F1 assertion failed: authenticated lost INSERT, DELETE or SELECT';
  end if;

  -- PUBLIC holds nothing on the table
  if exists (
    select 1 from information_schema.role_table_grants
    where table_schema = 'public' and table_name = 'workspace_members' and grantee = 'PUBLIC'
  ) then
    raise exception 'F1 assertion failed: PUBLIC holds a privilege on workspace_members';
  end if;

  -- the new policy: one INSERT policy, no self branch, owner excluded
  select with_check into r from pg_policies
   where schemaname = 'public' and tablename = 'workspace_members' and policyname = 'wm_insert';
  if r is null or r like '%auth.uid()%' or r like '%''owner''%' or r not like '%is_workspace_admin(workspace_id)%' then
    raise exception 'F1 assertion failed: wm_insert predicate is %', r;
  end if;
  if (select count(*) from pg_policies
       where schemaname = 'public' and tablename = 'workspace_members' and cmd in ('INSERT', 'ALL')) <> 1 then
    raise exception 'F1 assertion failed: more than one INSERT-capable policy on workspace_members';
  end if;
end $$;
