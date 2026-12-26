"""Run from the repo root: python3 -I supabase/checks/concurrent_edits_check.py

Only synthetic accounts on the local stack. Force real contention by holding the
target row until PostgreSQL reports BOTH signed-in HTTP requests waiting on it.
"""
from concurrent.futures import ThreadPoolExecutor
from datetime import date, timedelta
import importlib.util
from pathlib import Path
import secrets
import subprocess
import time
from uuid import UUID

stack = Path("supabase/.temp/cabinetshop-local").resolve()
smoke = stack / "smoke.py"
helpers = {"__file__": str(smoke)}
exec(compile(smoke.read_text().split("run_id = secrets.token_hex(6)")[0], str(smoke), "exec"), helpers)
api = helpers["api"]  # Fixed loopback gateway; ignores any production environment.
spec = importlib.util.spec_from_file_location("local", stack / "local.py")
local = importlib.util.module_from_spec(spec)
spec.loader.exec_module(local)
today = date.today().isoformat()
tomorrow = (date.today() + timedelta(days=1)).isoformat()


def check(condition, message):
    if not condition:
        raise AssertionError(message)
    print("PASS", message)


def race(table, row, first, second):
    """Block the first writer, then the second. Either may win when released."""
    if table not in ("projects", "schedule_events"):
        raise ValueError(table)
    command = [str(local.PG / "psql"), "-XqAt", "-h", "127.0.0.1", "-p", "57422",
               "-U", "postgres", "-d", "postgres", "-v", "ON_ERROR_STOP=1"]
    with ThreadPoolExecutor(max_workers=2) as pool, subprocess.Popen(
            command, env=local.pg_env, stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True) as lock:
        try:
            lock.stdin.write(f"begin; set local statement_timeout='5s'; "
                             f"select pg_backend_pid() from public.{table} where id='{UUID(row['id'])}' for update;\n")
            lock.stdin.flush()
            pid = int(lock.stdout.readline())
            pending = [pool.submit(first), pool.submit(second)]
            deadline = time.monotonic() + 5
            while True:
                # One request can queue behind another waiting for the same tuple.
                waiting = local.sql(f"""
                    with recursive blocked(pid) as (
                        select {pid}
                        union
                        select a.pid from pg_stat_activity a join blocked b
                          on b.pid = any(pg_blocking_pids(a.pid))
                    )
                    select count(*) from blocked where pid <> {pid};
                """)
                if int(waiting) >= 2:
                    break
                for future in pending:
                    if future.done():
                        future.result()
                        raise AssertionError("A write finished without waiting on its target row")
                if time.monotonic() > deadline:
                    raise AssertionError("Could not verify two simultaneous writes")
                time.sleep(.05)
        finally:
            lock.communicate("rollback;\n", timeout=5)
        return [future.result() for future in pending]


def account():
    suffix = secrets.token_hex(6)
    email, password = f"edits-{suffix}@example.com", secrets.token_urlsafe(24)
    api("POST", "/auth/v1/signup", {"email": email, "password": password, "data": {"shop_name": f"Edits {suffix}"}})
    helpers["confirm_local_email"](email)
    login = api("POST", "/auth/v1/token?grant_type=password", {"email": email, "password": password})
    token = login["access_token"]
    shop, = api("GET", "/rest/v1/workspaces?select=id", token=token)
    return token, shop["id"], email


def invite(token, email, role):
    api("POST", "/rest/v1/workspace_invites", {"workspace_id": ws, "role": role, "email": email}, owner)
    check(api("POST", "/rest/v1/rpc/accept_my_invites", {}, token) == 1, f"local {role} joined")


def read(table, row_id):
    row, = api("GET", f"/rest/v1/{table}?id=eq.{row_id}", token=owner)
    return row


def linked(table, row):
    return api("GET", f"/rest/v1/{table}?project_id=eq.{row['id']}", token=owner)


def inquiry():
    project_id = api("POST", "/rest/v1/rpc/create_inquiry", {
        "p_workspace": ws, "p_client_id": None, "p_client_name": "Local client", "p_client_phone": "",
        "p_client_email": "", "p_client_type": "Homeowner", "p_inquiry_name": "Pantry", "p_request": "",
        "p_callback_date": None, "p_callback_title": "Call back"
    }, owner)
    return read("projects", project_id)


def save(token, row, action, amount=None, **options):
    return api("POST", "/rest/v1/rpc/save_sale_checked", {
        "p_workspace": ws, "p_project": row["id"], "p_revision": row["sale_revision"],
        "p_action": action, "p_amount": amount, "p_sent": today, "p_reason": None, **options
    }, token)


def changed(row, action, amount=None, **options):
    revision = save(owner, row, action, amount, **options)
    current = read("projects", row["id"])
    if revision != current["sale_revision"] or revision == row["sale_revision"]:
        raise AssertionError(f"{action} did not return the new project revision")
    return current


def edit_visit(token, event, **changes):
    filters = ["id", "workspace_id", "date", "type", "project_id"]
    if "notes" in changes:
        filters.append("notes_revision")
    query = "&".join(f"{field}=eq.{event[field]}" for field in filters)
    return api("PATCH", "/rest/v1/schedule_events?" + query, changes, token)


owner, ws, _ = account()
member, own_shop, member_email = account()
viewer, _, viewer_email = account()
other, _, _ = account()

free = inquiry()
check(save(owner, free, "estimate", 100) is None and read("projects", free["id"]) == free,
      "Free cannot save a priced estimate")
free = changed(free, "contacted")
free = changed(free, "won")
check(free["won_amount"] is None and free["sales_status"] == "won", "Free can win an unpriced job")

local.sql(f"update public.workspaces set plan='pro',paid_through=current_date+7 where id='{UUID(ws)}';")
invite(member, member_email, "member")
invite(viewer, viewer_email, "viewer")

quote = changed(inquiry(), "estimate", 0)
check(quote["contract_total"] == 0 and quote["sales_status"] == "estimate_sent", "explicit zero estimate")
check(save(viewer, quote, "estimate", 1) is None and save(other, quote, "won") is None
      and save(member, quote, "estimate", 99, p_workspace=own_shop) is None
      and read("projects", quote["id"]) == quote, "read-only, foreign and mismatched workspace rejected")

values = [24000.01, 25200.02]
outcomes = race("projects", quote,
                lambda: save(owner, quote, "estimate", values[0], p_details={"name": "Oak"}),
                lambda: save(member, quote, "estimate", values[1], p_details={"name": "Maple"}))
saved = read("projects", quote["id"])
winner = outcomes.index(saved["sale_revision"])
history = linked("activity", saved)
check(outcomes.count(None) == 1 and saved["contract_total"] == values[winner]
      and saved["name"] == ["Oak", "Maple"][winner] and len(history) == 2
      and any(a["verb"] == "estimate_revised" and a["detail"] == {"from": 0, "to": values[winner]} for a in history),
      "two simultaneous Pro estimates commit one price, matching details and one revision history row")

back = changed(saved, "estimate", 0)
check(save(member, quote, "won", 0) is None and read("projects", quote["id"]) == back,
      "changing a price back does not revive a stale win")
details = changed(back, "details", p_details={"description": "New dimensions"})
check(save(member, back, "estimate", 1) is None and read("projects", back["id"]) == details,
      "new project details invalidate a stale estimate")
lost = changed(details, "lost", p_reason="Deferred")
check(save(member, details, "won", 10) is None and read("projects", details["id"]) == lost,
      "a late win cannot overwrite a loss")
reopened = changed(lost, "contacted")
check(reopened["sales_status"] == "contacted", "fresh loss can be reopened")

local.sql(f"update public.workspaces set plan='starter',paid_through=null where id='{UUID(ws)}';")
pilot = changed(inquiry(), "estimate", 100)
gates = [{"project_id": pilot["id"], "gate_key": "design_approval", "mode": "block",
          "blocks_stage": "Materials", "status": "not_started"}]
try:
    save(owner, pilot, "won", 100, p_gates=[{**gates[0], "mode": "invalid"}])
except SystemExit as error:
    if "23514" not in str(error):  # CHECK constraint on gates.mode
        raise
else:
    raise AssertionError("Expected invalid gate to abort booking")
check(read("projects", pilot["id"]) == pilot and not linked("gates", pilot)
      and len(linked("activity", pilot)) == 1, "failed gate write rolls back booking and history")

result = race("projects", pilot,
              lambda: save(owner, pilot, "won", 100, p_gates=gates),
              lambda: save(member, pilot, "estimate", 120))
current = read("projects", pilot["id"])
booked = current["sales_status"] == "won"
check(result.count(None) == 1 and result[0 if booked else 1] == current["sale_revision"]
      and current["contract_total"] == (100 if booked else 120) and len(linked("activity", pilot)) == 2
      and len(linked("gates", pilot)) == int(booked), "pilot estimate versus booking has one winner and no orphan gates")
before_booking = pilot if booked else current
if not booked:
    current = changed(current, "won", current["contract_total"], p_gates=gates)
check(save(owner, before_booking, "won", before_booking["contract_total"], p_gates=gates) is None
      and read("projects", pilot["id"]) == current, "retry after a lost booking response leaves the saved job intact")
check(current["won_amount"] == current["contract_total"] and len(linked("gates", current)) == 1
      and sum(a["verb"] == "sale_won" for a in linked("activity", current)) == 1,
      "one approved quote amount, one win history row and one gate")

event, = api("POST", "/rest/v1/schedule_events", {
    "workspace_id": ws, "project_id": pilot["id"], "type": "Install", "date": today, "notes": None
}, owner)
check(edit_visit(viewer, event, notes="Denied") == [] and edit_visit(other, event, notes="Denied") == []
      and read("schedule_events", event["id"]) == event, "viewer and other shop cannot edit visit notes")
texts = ["Island #1 & wall=left?\n½″ × 4' (oak) + 10%", "Door, C-2: “Maple” | José 🪵"]
edits = race("schedule_events", event,
             lambda: edit_visit(owner, event, notes=texts[0]),
             lambda: edit_visit(member, event, notes=texts[1]))
visit = read("schedule_events", event["id"])
winner = texts.index(visit["notes"])
check(edits[winner] == [visit] and edits[1 - winner] == [] and visit["date"] == today
      and visit["notes_revision"] != event["notes_revision"], "same-date note edits have only one winner")
check(edit_visit(member, event, notes="Stale", date=tomorrow) == []
      and read("schedule_events", event["id"]) == visit, "stale notes and date patch leaves both untouched")
blank, = edit_visit(owner, visit, notes="")
cleared, = edit_visit(member, blank, notes=None, date=today)
check(cleared["notes"] is None and edit_visit(owner, event, notes="Stale") == [],
      "null to text to empty to null invalidates the original note revision")
updated, = edit_visit(member, cleared, notes=texts[0])
rescheduled, = edit_visit(owner, cleared, date=tomorrow)
check(rescheduled["notes"] == texts[0] and rescheduled["notes_revision"] == updated["notes_revision"]
      and rescheduled["date"] == tomorrow and edit_visit(member, updated, notes="Stale") == [],
      "date-only save retains special characters and a stale visit date blocks later edits")

# Older clients can still write through the original APIs. Their changes must
# invalidate any checked draft already open on an updated phone or web client.
legacy = inquiry()
api("POST", "/rest/v1/rpc/revise_estimate", {
    "p_project": legacy["id"], "p_amount": 320, "p_sent": today
}, member)
updated = read("projects", legacy["id"])
check(save(owner, legacy, "won", p_gates=gates) is None and updated["contract_total"] == 320
      and read("projects", legacy["id"]) == updated and not linked("gates", legacy),
      "older estimate writer invalidates a newer client's pending booking")
api("PATCH", f"/rest/v1/schedule_events?id=eq.{event['id']}", {"notes": "Door moved"}, member)
check(edit_visit(owner, rescheduled, notes="Stale") == []
      and read("schedule_events", event["id"])["notes"] == "Door moved",
      "older visit writer invalidates a newer client's pending note")
check(save(owner, updated, "estimate", 123.456) is None
      and save(owner, updated, "estimate", -1) is None
      and save(owner, updated, "details", p_details={"contract_total": 42}) is None
      and read("projects", legacy["id"]) == updated, "invalid prices and restricted details leave the price and revision unchanged")
