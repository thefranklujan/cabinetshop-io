"""Two-shop checks of the Free CRM database functions against the LOCAL gateway only."""
# Run from the repo root with the local stack started: python3 -I supabase/checks/free_crm_check.py
import sys, secrets, threading, json
sys.argv = [sys.argv[0]]
src = open( "supabase/.temp/cabinetshop-local/smoke.py").read().split("run_id = secrets.token_hex(6)")[0]
globals()["__file__"] = "supabase/.temp/cabinetshop-local/smoke.py"; exec(compile(src, "smoke_helpers", "exec"), globals())

def owner(label):
    rid = secrets.token_hex(5)
    email, pw = f"check-{label}-{rid}@example.com", secrets.token_urlsafe(20)
    api("POST", "/auth/v1/signup", {"email": email, "password": pw, "data": {"shop_name": f"Check {label} {rid}"}})
    confirm_local_email(email)
    tok = api("POST", "/auth/v1/token?grant_type=password", {"email": email, "password": pw})["access_token"]
    ws = api("GET", "/rest/v1/workspaces?select=id,plan", token=tok)[0]
    return tok, ws

ta, wa = owner("a"); tb, wb = owner("b")
results = []
def check(name, ok): results.append((name, ok)); print(("PASS " if ok else "FAIL ") + name)

check("new shop starts on the Free plan", wa["plan"] == "free")
pid = api("POST", "/rest/v1/rpc/create_inquiry", {"p_workspace": wa["id"], "p_client_id": None, "p_client_name": "Sarah Miller",
    "p_client_phone": "555-0100", "p_client_email": "", "p_client_type": "Homeowner", "p_inquiry_name": "Walnut kitchen",
    "p_request": "Island priced separately", "p_callback_date": "2026-12-11", "p_callback_title": "Call about estimate"}, ta)
proj = api("GET", f"/rest/v1/projects?id=eq.{pid}&select=stage,sales_status,contract_total,client_id", token=ta)[0]
check("inquiry saved as Quote / new with unknown amount", proj["stage"] == "Quote" and proj["sales_status"] == "new" and proj["contract_total"] is None)
cb = api("GET", f"/rest/v1/tasks?project_id=eq.{pid}&select=kind,due_date,title", token=ta)
check("first callback saved with the inquiry", cb == [{"kind": "callback", "due_date": "2026-12-11", "title": "Call about estimate"}])
gates = api("GET", f"/rest/v1/gates?project_id=eq.{pid}&select=id", token=ta)
check("no production gates created for an inquiry", gates == [])

# second inquiry for the same contact (repeat builder / two kitchens)
pid2 = api("POST", "/rest/v1/rpc/create_inquiry", {"p_workspace": wa["id"], "p_client_id": proj["client_id"], "p_client_name": "", "p_client_phone": "",
    "p_client_email": "", "p_client_type": "", "p_inquiry_name": "Laundry room", "p_request": "", "p_callback_date": None, "p_callback_title": ""}, ta)
clients = api("GET", "/rest/v1/clients?select=id", token=ta)
check("second inquiry reuses the contact; undated inquiry has no callback", len(clients) == 1 and api("GET", f"/rest/v1/tasks?project_id=eq.{pid2}&select=id", token=ta) == [])

# failed inquiry (blank contact) must leave nothing behind
try:
    api("POST", "/rest/v1/rpc/create_inquiry", {"p_workspace": wa["id"], "p_client_id": None, "p_client_name": " ", "p_client_phone": "",
        "p_client_email": "", "p_client_type": "", "p_inquiry_name": "x", "p_request": "", "p_callback_date": "2026-12-12", "p_callback_title": ""}, ta)
    check("blank contact rejected", False)
except SystemExit:
    check("blank contact rejected with nothing half-saved", len(api("GET", "/rest/v1/projects?select=id", token=ta)) == 2)

# shop B cannot read or win shop A's inquiry
check("other shop cannot read the inquiry", api("GET", f"/rest/v1/projects?id=eq.{pid}&select=id", token=tb) == [])
won_by_b = api("POST", "/rest/v1/rpc/mark_project_won", {"p_project": pid, "p_amount": 1}, tb)
check("other shop cannot mark it won", won_by_b is False and api("GET", f"/rest/v1/projects?id=eq.{pid}&select=won_at", token=ta)[0]["won_at"] is None)
try:
    api("POST", "/rest/v1/rpc/create_inquiry", {"p_workspace": wa["id"], "p_client_id": None, "p_client_name": "Intruder", "p_client_phone": "",
        "p_client_email": "", "p_client_type": "", "p_inquiry_name": "x", "p_request": "", "p_callback_date": None, "p_callback_title": ""}, tb)
    check("other shop cannot write inquiries into this shop", False)
except SystemExit:
    check("other shop cannot write inquiries into this shop", True)

# price it, then two simultaneous wins
api("PATCH", f"/rest/v1/projects?id=eq.{pid}", {"contract_total": 25200, "sales_status": "estimate_sent"}, ta)
out = []
ts = [threading.Thread(target=lambda: out.append(api("POST", "/rest/v1/rpc/mark_project_won", {"p_project": pid, "p_amount": 25200}, ta))) for _ in range(2)]
[t.start() for t in ts]; [t.join() for t in ts]
row = api("GET", f"/rest/v1/projects?id=eq.{pid}&select=stage,sales_status,won_amount,won_at", token=ta)[0]
acts = api("GET", f"/rest/v1/activity?project_id=eq.{pid}&verb=eq.sale_won&select=id", token=ta)
check("two simultaneous wins record exactly one win", sorted(out) == [False, True] and len(acts) == 1)
check("won job moves to Design at the agreed amount", row["stage"] == "Design" and row["sales_status"] == "won" and float(row["won_amount"]) == 25200)
first = row["won_at"]
api("POST", "/rest/v1/rpc/mark_project_won", {"p_project": pid, "p_amount": 99999}, ta)
row2 = api("GET", f"/rest/v1/projects?id=eq.{pid}&select=won_amount,won_at", token=ta)[0]
check("a later win tap changes nothing", row2["won_at"] == first and float(row2["won_amount"]) == 25200)

fails = [n for n, ok in results if not ok]
print(f"\n{len(results) - len(fails)}/{len(results)} passed")
sys.exit(1 if fails else 0)
