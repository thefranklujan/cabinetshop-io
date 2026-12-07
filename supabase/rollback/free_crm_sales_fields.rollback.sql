-- Rollback for 20261207010000_free_crm_sales_fields.sql
-- Data note: dropping the columns discards sales status, win dates, lost reasons and
-- callback markers recorded after rollout. Contacts, inquiries (projects) and callbacks
-- (tasks) themselves are kept. Export those columns first if they must be preserved.

drop function if exists public.mark_project_won(uuid, numeric);
drop function if exists public.create_inquiry(uuid, uuid, text, text, text, text, text, text, date, text);

alter table public.workspaces alter column plan set default 'starter';
alter table public.projects alter column contract_total set default 0;

drop index if exists public.tasks_callback_due_idx;
alter table public.tasks drop column if exists kind;

alter table public.projects
  drop column if exists won_amount,
  drop column if exists won_at,
  drop column if exists lost_reason,
  drop column if exists decision_date,
  drop column if exists estimate_sent_at,
  drop column if exists lead_source,
  drop column if exists sales_status;

-- platform_stats(): re-apply supabase/migrations/20260411232054_update_platform_stats_rpc.sql
