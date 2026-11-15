-- ROLLBACK for the F1 fix (supabase/migrations/*_f1_membership_insert_and_grants.sql).
--
-- WARNING: this is the literal inverse. It restores the pre-fix policy and grants and therefore
-- REOPENS F1 (any signed-in user can enroll themselves in any workspace, owner role included).
-- Contract r2 section 7: production execution of this inverse needs a recorded Lane B decision
-- naming the observed failure, why a forward correction is insufficient, and the exposure restored.
-- The fast-lane brief of 2026-11-14 pre-authorizes it only on a failed 5 or 30 minute verification.
--
-- Prefer the safe recovery below when the failure is a lost legitimate path (for example an
-- admin can no longer change a role): it restores the grants but keeps the F1 denial.

-- ===== Safe recovery (keeps F1 closed): restore authenticated table-level UPDATE only =====
-- grant update on public.workspace_members to authenticated;

-- ===== Literal inverse (reopens F1) =====
drop policy if exists wm_insert on public.workspace_members;
create policy wm_insert on public.workspace_members
  for insert
  with check ((user_id = auth.uid()) or public.is_workspace_admin(workspace_id));

revoke update (role) on public.workspace_members from authenticated;
grant update on public.workspace_members to authenticated;
grant insert, update, delete on public.workspace_members to anon;

-- Pre-fix baseline captured 2026-11-15 02:38 UTC (Supabase ibarpcoigmpnicljeyzu):
--   wm_insert WITH CHECK ((user_id = auth.uid()) OR is_workspace_admin(workspace_id)), roles {public}
--   anon and authenticated: table-level SELECT, INSERT, UPDATE, DELETE, REFERENCES, TRIGGER, TRUNCATE
--   PUBLIC: none
