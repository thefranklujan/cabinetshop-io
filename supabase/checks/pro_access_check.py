"""Pro access and estimate checks against the LOCAL stack only (127.0.0.1)."""
# Run from the repo root with the local stack started: python3 -I supabase/checks/pro_access_check.py
import sys, secrets, importlib.util, datetime
sys.argv = [sys.argv[0]]
src = open("supabase/.temp/cabinetshop-local/smoke.py").read().split("run_id = secrets.token_hex(6)")[0]
globals()["__file__"] = "supabase/.temp/cabinetshop-local/smoke.py"; exec(compile(src, "smoke_helpers", "exec"), globals())
spec = importlib.util.spec_from_file_location("local", "supabase/.temp/cabinetshop-local/local.py")
local = importlib.util.module_from_spec(spec); spec.loader.exec_module(local)

def owner(label):
    rid = secrets.token_hex(5)
    email, pw = f"pro-{label}-{rid}@example.com", secrets.token_urlsafe(20)
    api("POST", "/auth/v1/signup", {"email": email, "password": pw, "data": {"shop_name": f"Pro {label} {rid}"}})
    confirm_local_email(email)
    tok = api("POST", "/auth/v1/token?grant_type=password", {"email": email, "password": pw})["access_token"]
    ws = api("GET", "/rest/v1/workspaces?select=id,plan,owner_id", token=tok)[0]
    return tok, ws, email

def fails(fn):
    try: fn(); return False
    except SystemExit: return True

results = []
def check(name, ok): results.append((name, ok)); print(("PASS " if ok else "FAIL ") + name)

today = datetime.date.today()
ta, wa, ea = owner("shop")       # the shop that buys Pro
tc, wc, ec = owner("helper")     # an existing account that will be invited
tb, wb, eb = owner("pilot")      # a pilot shop
tadm, _, eadm = owner("founder") # the founder
local.sql(f"insert into public.platform_admins(email) values ('{eadm}');")
local.sql(f"update public.workspaces set plan = 'starter' where id = '{wb['id']}';")
invite = lambda tok, ws, email: api("POST", "/rest/v1/workspace_invites", {"workspace_id": ws, "email": email, "role": "member"}, tok)
setplan = lambda tok, **kw: api("POST", "/rest/v1/rpc/platform_set_plan", {"p_workspace": wa["id"], "p_kind": "grant", "p_plan": "pro",
    "p_paid_through": None, "p_reference": None, "p_amount": None, "p_note": None, **kw}, tok)

# Free: one person
check("Free shop cannot invite a teammate", fails(lambda: invite(ta, wa["id"], ec)))

# Only the founder can change plans
check("shop owner cannot grant itself Pro", fails(lambda: setplan(ta, p_paid_through=str(today + datetime.timedelta(days=30)))))
api("PATCH", f"/rest/v1/workspaces?id=eq.{wa['id']}", {"plan": "pro", "paid_through": "2099-01-01"}, ta)
row = api("GET", f"/rest/v1/workspaces?id=eq.{wa['id']}&select=plan,paid_through", token=ta)[0]
check("shop owner cannot edit plan or paid-through directly", row == {"plan": "free", "paid_through": None})
check("a payment without a receipt reference is refused", fails(lambda: setplan(tadm, p_kind="payment", p_paid_through=str(today + datetime.timedelta(days=30)))))

# Founder records a payment; the same receipt twice applies once
pt = str(today + datetime.timedelta(days=30))
r1 = setplan(tadm, p_kind="payment", p_paid_through=pt, p_reference=f"rcpt-{secrets.token_hex(4)}", p_amount=149)
ref = local.sql(f"select reference from public.plan_changes where workspace_id = '{wa['id']}';").strip()
r2 = setplan(tadm, p_kind="payment", p_paid_through=str(today + datetime.timedelta(days=60)), p_reference=ref, p_amount=149)
row = api("GET", f"/rest/v1/workspaces?id=eq.{wa['id']}&select=plan,paid_through", token=ta)[0]
n = local.sql(f"select count(*) from public.plan_changes where workspace_id = '{wa['id']}';").strip()
check("payment applies Pro once; repeated receipt is ignored", r1["status"] == "applied" and r2["status"] == "duplicate" and row == {"plan": "pro", "paid_through": pt} and n == "1")
check("shop owner cannot read the payment log", api("GET", "/rest/v1/plan_changes?select=id", token=ta) == [])

# Pro: invite an account that already exists; it joins on its next visit
invite(ta, wa["id"], ec)
joined = api("POST", "/rest/v1/rpc/accept_my_invites", {}, tc)
ws_c = {w["id"] for w in api("GET", "/rest/v1/workspaces?select=id", token=tc)}
check("existing account accepts the invite and sees both shops", joined == 1 and ws_c == {wa["id"], wc["id"]})

# Miller: log $24,000, revise to $25,200 with history, then win
pid = api("POST", "/rest/v1/rpc/create_inquiry", {"p_workspace": wa["id"], "p_client_id": None, "p_client_name": "Sarah Miller",
    "p_client_phone": "555-0100", "p_client_email": "", "p_client_type": "Homeowner", "p_inquiry_name": "Walnut kitchen",
    "p_request": "", "p_callback_date": str(today), "p_callback_title": "Call about estimate"}, ta)
api("POST", "/rest/v1/rpc/revise_estimate", {"p_project": pid, "p_amount": 24000, "p_sent": str(today)}, ta)
api("POST", "/rest/v1/rpc/revise_estimate", {"p_project": pid, "p_amount": 25200, "p_sent": None}, tc)  # the teammate revises
acts = api("GET", f"/rest/v1/activity?project_id=eq.{pid}&select=verb,detail&order=created_at", token=ta)
p = api("GET", f"/rest/v1/projects?id=eq.{pid}&select=contract_total,sales_status,estimate_sent_at", token=ta)[0]
check("estimate logged then revised, both with history", [a["verb"] for a in acts] == ["estimate_logged", "estimate_revised"]
      and float(acts[1]["detail"]["from"]) == 24000 and float(acts[1]["detail"]["to"]) == 25200
      and float(p["contract_total"]) == 25200 and p["sales_status"] == "estimate_sent" and p["estimate_sent_at"] == str(today))
check("other shop cannot revise this estimate", api("POST", "/rest/v1/rpc/revise_estimate", {"p_project": pid, "p_amount": 1, "p_sent": None}, tb) is False)
won = api("POST", "/rest/v1/rpc/mark_project_won", {"p_project": pid, "p_amount": 25200}, ta)
p = api("GET", f"/rest/v1/projects?id=eq.{pid}&select=stage,won_amount", token=ta)[0]
check("Miller job won at $25,200 and moves to Design", won is True and p["stage"] == "Design" and float(p["won_amount"]) == 25200)

# Expiry: teammate pauses, owner keeps everything, data stays
invite(ta, wa["id"], f"later-{secrets.token_hex(3)}@example.com")
setplan(tadm, p_kind="correction", p_paid_through=str(today - datetime.timedelta(days=1)), p_note="lapsed")
check("expired Pro: teammate can no longer read the shop", api("GET", f"/rest/v1/projects?id=eq.{pid}&select=id", token=tc) == [])
check("expired Pro: teammate cannot write either", fails(lambda: api("POST", "/rest/v1/clients", {"workspace_id": wa["id"], "name": "x"}, tc)))
paused = api("POST", "/rest/v1/rpc/my_paused_shops", {}, tc)
check("expired Pro: teammate is told which shop is paused", [s["workspace_id"] for s in paused] == [wa["id"]])
check("expired Pro: owner still reads everything", len(api("GET", f"/rest/v1/projects?id=eq.{pid}&select=id", token=ta)) == 1)
check("expired Pro: new invites refused", fails(lambda: invite(ta, wa["id"], f"x-{secrets.token_hex(3)}@example.com")))
check("pending invites cleared when Pro lapses", local.sql(f"select count(*) from public.workspace_invites where workspace_id = '{wa['id']}';").strip() == "0")

# Renewal restores the teammate with nothing lost
setplan(tadm, p_kind="grant", p_paid_through=str(today + datetime.timedelta(days=30)), p_note="renewed")
check("renewal restores the teammate's access", len(api("GET", f"/rest/v1/projects?id=eq.{pid}&select=id", token=tc)) == 1)

# Pilot shops are untouched
invite(tb, wb["id"], f"pilot-mate-{secrets.token_hex(3)}@example.com")
check("pilot shop still invites with no paid-through date", local.sql(f"select public.workspace_tier('{wb['id']}');").strip() == "full")

# Founder's shop list
check("shop owner cannot list every shop", fails(lambda: api("POST", "/rest/v1/rpc/platform_shops", {}, ta)))
ids = {r["id"] for r in api("POST", "/rest/v1/rpc/platform_shops", {}, tadm)}
check("founder lists every shop", {wa["id"], wb["id"], wc["id"]} <= ids)

bad = [n for n, ok in results if not ok]
print(f"\n{len(results) - len(bad)}/{len(results)} passed")
sys.exit(1 if bad else 0)
