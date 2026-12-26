-- Apply as a single transaction. Rollback: supabase/rollback/concurrent_edits.rollback.sql.
-- Revisions are field-specific. Old clients also advance them on writes.
alter table public.projects add column sale_revision uuid not null default gen_random_uuid();
alter table public.schedule_events add column notes_revision uuid not null default gen_random_uuid();

create function public.bump_sale_revision() returns trigger
language plpgsql set search_path = pg_catalog as $$
begin
  if row(new.contract_total,new.sales_status,new.won_at,new.won_amount,new.estimate_sent_at,
         new.lost_reason,new.stage,new.name,new.description,new.lead_source,new.decision_date,new.client_id)
     is distinct from
     row(old.contract_total,old.sales_status,old.won_at,old.won_amount,old.estimate_sent_at,
         old.lost_reason,old.stage,old.name,old.description,old.lead_source,old.decision_date,old.client_id)
  then new.sale_revision := gen_random_uuid();
  else new.sale_revision := old.sale_revision;
  end if;
  return new;
end $$;
create trigger bump_sale_revision before update on public.projects
for each row execute function public.bump_sale_revision();

create function public.bump_notes_revision() returns trigger
language plpgsql set search_path = pg_catalog as $$
begin
  new.notes_revision := case when new.notes is distinct from old.notes
                             then gen_random_uuid() else old.notes_revision end;
  return new;
end $$;
create trigger bump_notes_revision before update on public.schedule_events
for each row execute function public.bump_notes_revision();

-- A waiting SELECT FOR UPDATE rechecks the revision after the other writer commits.
-- Reuse the existing history RPCs under that lock. Stale clients get no side effects.
create function public.save_sale_checked(
  p_workspace uuid, p_project uuid, p_revision uuid, p_action text,
  p_amount numeric default null, p_sent date default null, p_reason text default null,
  p_details jsonb default '{}'::jsonb, p_gates jsonb default '[]'::jsonb
) returns uuid language plpgsql security invoker set search_path = pg_catalog, public as $$
declare
  pr public.projects%rowtype;
  tier text;
  result uuid;
begin
  if public.can_write_workspace(p_workspace) is not true then return null; end if;
  select * into pr from public.projects
    where id = p_project and workspace_id = p_workspace and sale_revision = p_revision
    for update;
  if not found then return null; end if;
  tier := public.workspace_tier(p_workspace);
  if p_amount < 0 or p_amount >= 10000000000 or p_amount <> round(p_amount,2)
     or jsonb_typeof(p_details) is distinct from 'object'
     or p_details - array['name','description','lead_source','decision_date'] <> '{}'::jsonb
     or (p_details ? 'name' and coalesce(trim(p_details->>'name'),'') = '')
     or (tier = 'free' and (p_action = 'estimate' or p_amount is not null
                             or p_details ?| array['lead_source','decision_date']))
  then return null; end if;

  if p_action = 'details' then
    if p_amount is not null then return null; end if;
  elsif pr.sales_status = 'won' or (pr.sales_status is null and pr.stage <> 'Quote')
        or (pr.sales_status = 'lost' and p_action <> 'contacted') then
    return null;
  elsif p_action = 'estimate' then
    if not public.revise_estimate(p_project,p_amount,p_sent) then return null; end if;
  elsif p_action = 'won' then
    if pr.won_at is not null then return null; end if;
    if not public.mark_project_won(p_project,p_amount) then
      raise exception 'Booking could not be recorded';
    end if;
    if tier = 'full' and not exists (select 1 from public.gates where project_id=p_project) then
      insert into public.gates(workspace_id,project_id,gate_key,mode,blocks_stage)
      select p_workspace,p_project,g.gate_key,g.mode,g.blocks_stage
      from jsonb_to_recordset(p_gates) as g(gate_key text, mode text, blocks_stage text);
    end if;
  elsif p_action in ('new','contacted','estimate_sent','lost') then
    update public.projects set sales_status = p_action,
      lost_reason = case when p_action = 'lost' then p_reason else null end,
      estimate_sent_at = case when p_action = 'estimate_sent' then coalesce(estimate_sent_at,p_sent,current_date)
                              else estimate_sent_at end
      where id = p_project and workspace_id = p_workspace;
    if not found then return null; end if;
  else
    return null;
  end if;
  if p_details <> '{}'::jsonb then
    update public.projects set
      name = coalesce(p_details->>'name',name),
      description = case when p_details ? 'description' then p_details->>'description' else description end,
      lead_source = case when p_details ? 'lead_source' then p_details->>'lead_source' else lead_source end,
      decision_date = case when p_details ? 'decision_date' then (p_details->>'decision_date')::date else decision_date end
      where id = p_project and workspace_id = p_workspace;
    if not found then raise exception 'Details could not be saved'; end if;
  end if;
  select sale_revision into strict result from public.projects where id=p_project and workspace_id=p_workspace;
  return result;
end $$;
revoke all on function public.save_sale_checked(uuid,uuid,uuid,text,numeric,date,text,jsonb,jsonb) from public, anon;
grant execute on function public.save_sale_checked(uuid,uuid,uuid,text,numeric,date,text,jsonb,jsonb) to authenticated;
notify pgrst, 'reload schema';
