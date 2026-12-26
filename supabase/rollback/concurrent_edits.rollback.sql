-- Roll back clients first. Run as one transaction. No job or visit records are removed.
drop function public.save_sale_checked(uuid,uuid,uuid,text,numeric,date,text,jsonb,jsonb);
drop trigger bump_sale_revision on public.projects;
drop trigger bump_notes_revision on public.schedule_events;
drop function public.bump_sale_revision();
drop function public.bump_notes_revision();
alter table public.projects drop column sale_revision;
alter table public.schedule_events drop column notes_revision;
notify pgrst, 'reload schema';
