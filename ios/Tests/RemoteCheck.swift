#if !LOCAL_TEST
#error("Compile this check with -D LOCAL_TEST so there is no production endpoint.")
#endif
import Foundation

// From the repository root with the isolated local stack running:
// swiftc -D LOCAL_TEST -D PRODUCTION_TEST ios/CabinetShop/{Models,Remote,Workspace,Production}.swift ios/Tests/RemoteCheck.swift -o /tmp/cabinetshop-check
// (set -a; source supabase/.temp/cabinetshop-local/app.env; /tmp/cabinetshop-check)
@main
struct RemoteCheck {
    static func main() async {
        do {
            try await run()
        } catch {
            print("FAIL", String(describing: error))
            exit(1)
        }
    }

    static func run() async throws {
        let env = ProcessInfo.processInfo.environment
        guard ["http://127.0.0.1:57421", "http://localhost:57421"].contains(env["NEXT_PUBLIC_SUPABASE_URL"] ?? ""),
              !(env["NEXT_PUBLIC_SUPABASE_ANON_KEY"] ?? "").isEmpty else {
            throw Remote.Failure("Local gateway URL and anonymous key required.")
        }

        let email = "ios-\(UUID().uuidString.lowercased())@example.com"
        let password = UUID().uuidString
        // Use the repo's existing local GoTrue and Mailpit helpers. Neither contacts the public service.
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = ["python3", "-I", "-c", """
        import os
        __file__ = 'supabase/.temp/cabinetshop-local/smoke.py'
        exec(open(__file__).read().split('run_id = secrets.token_hex(6)')[0])
        email = os.environ['LOCAL_CHECK_EMAIL']
        api('POST', '/auth/v1/signup', {'email': email, 'password': os.environ['LOCAL_CHECK_PASSWORD'],
                                        'data': {'shop_name': 'Local iPhone check'}})
        confirm_local_email(email)
        """]
        process.environment = ["PATH": env["PATH"] ?? "/usr/bin", "LOCAL_CHECK_EMAIL": email, "LOCAL_CHECK_PASSWORD": password]
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw Remote.Failure("Local fixture creation failed.") }

        let remote = try await Remote.login(email: email, password: password)
        let shops = try await remote.shops()
        guard shops.count == 1, let shop = shops.first, shop.name == "Local iPhone check", shop.canWrite else {
            throw Remote.Failure("Expected one writable shop.")
        }
        let empty = try await remote.load(shop)
        guard empty.contacts.isEmpty, empty.callbacks.isEmpty, empty.inquiries.isEmpty else {
            throw Remote.Failure("New shop must start empty.")
        }
        print("PASS local email confirmation, login, shop and empty data")

        let draft = Draft(name: "Test Owner", phone: "713-555-0188", email: "project@example.com",
                          project: "Vanity", notes: "Oak", date: Day.key(), title: "Confirm finish")
        try await remote.add(draft, shop: shop)
        let added = try await remote.load(shop)
        guard added.contacts.count == 1, let client = added.contacts.first, client.name == draft.name,
              client.phone == draft.phone, client.email == draft.email,
              added.inquiries.count == 1, let inquiry = added.inquiries.first, inquiry.open, inquiry.clientID == client.id,
              inquiry.name == draft.project, inquiry.notes == draft.notes,
              added.callbacks.count == 1, let call = added.callbacks.first, call.projectID == inquiry.id,
              call.title == draft.title, call.date == draft.date else { throw Remote.Failure("Inquiry did not round-trip.") }
        print("PASS create and reload contact, inquiry and callback")

        try await remote.finish(call.id, shop: shop)
        let done = try await remote.load(shop)
        guard done.callbacks.isEmpty, done.inquiries.first?.open == true else {
            throw Remote.Failure("Completion should leave an open inquiry.")
        }
        let tomorrow = Day.key(Day.tomorrow)
        try await remote.schedule(project: inquiry.id, date: tomorrow, shop: shop)
        try await remote.add(Draft(clientID: client.id, project: "Pantry"), shop: shop)
        let fresh = try await Remote.login(email: email, password: password)
        let saved = try await fresh.load(shop)
        guard saved.contacts.count == 1, saved.inquiries.count == 2, saved.callbacks.count == 1,
              let next = saved.callbacks.first, next.id != call.id, next.projectID == inquiry.id, next.date == tomorrow else {
            throw Remote.Failure("New session did not restore scheduled work.")
        }
        print("PASS completion, next day scheduling, existing contact, undated inquiry and new session reload")
        guard shop.tier == .free, saved.tables?["materials"] == nil else { throw Remote.Failure("Free scope") }
        do {
            try await fresh.write(shop, "materials", nil, ["name": "Unavailable"])
            throw Remote.Failure("Free unexpectedly wrote inventory")
        } catch let error as Remote.Failure where error.message == "This action is unavailable." {}
        guard let other = saved.inquiries.first(where: { $0.id != inquiry.id }) else { throw Remote.Failure("Missing second inquiry") }
        func project(_ snapshot: Snapshot, _ id: String) throws -> ShopRow {
            guard let row = snapshot.tables?["projects"]?.first(where: { $0.id == id }) else { throw Remote.Failure("Missing inquiry") }
            return row
        }
        try await fresh.sale(shop,project:project(saved,other.id),action:"won")
        let won = try await fresh.load(shop)
        guard won.tables?["projects"]?.first(where: { $0.id == other.id })?.booked == true else { throw Remote.Failure("Free booking") }
        print("PASS Free booking and inventory restriction")

        try setLocalPlan("pro", id: shop.id, owner: fresh.userID)
        guard let pro = try await fresh.shops().first, pro.tier == .pro, pro.canWrite else { throw Remote.Failure("Pro membership") }
        try await fresh.sale(pro,project:project(won,inquiry.id),action:"estimate",amount:24000)
        #if PRODUCTION_TEST
        let secondPhone = await Workspace(key:"local." + UUID().uuidString)
        try await secondPhone.login(email,password)
        let previous = await secondPhone.job(inquiry.id)!
        #endif
        try await fresh.sale(pro,project:project(try await fresh.load(pro),inquiry.id),action:"estimate",amount:25200)
        #if PRODUCTION_TEST
        do {
            try await secondPhone.sale(previous,amount:24000,win:true)
            throw Remote.Failure("Stale quote accepted")
        } catch let failure as Remote.Failure where failure.message.contains("Someone updated") {}
        print("PASS second phone rejected an outdated quote")
        guard let draft = await secondPhone.job(inquiry.id) else { throw Remote.Failure("Quote reload missing") }
        try await fresh.sale(pro,project:draft,action:"details",details:["description":"Scope from web"])
        do {
            try await secondPhone.saveDetails("projects",original:draft,patch:["description":"Stale phone scope"])
            throw Remote.Failure("Stale details accepted")
        } catch let failure as Remote.Failure where failure.message.contains("record changed") {}
        guard let latestScope = await secondPhone.job(inquiry.id), latestScope["description"] == "Scope from web"
            else { throw Remote.Failure("Stale phone replaced the web scope") }
        try await secondPhone.saveDetails("projects",original:latestScope,patch:["description":"Reviewed scope"])
        do {
            try await fresh.sale(pro,project:latestScope,action:"won")
            throw Remote.Failure("Old web quote accepted")
        } catch let failure as Remote.Failure where failure.message.contains("Someone updated") {}
        print("PASS web scope versus native details and stale booking after native edit")
        #endif
        let estimate = try await fresh.load(pro)
        guard estimate.tables?["members"]?.contains(where: { $0["user_id"] == fresh.userID && $0["email"] == email && $0["role"] == "owner" }) == true,
              estimate.tables?["activity"]?.contains(where: { $0["verb"] == "estimate_revised" }) == true,
              estimate.tables?["projects"]?.first(where: { $0.id == inquiry.id })?.amount == 25200,
              estimate.tables?["materials"] == nil else { throw Remote.Failure("Estimate, activity or member lookup") }
        print("PASS Pro membership, revised estimate, activity and plan scope")

        try setLocalPlan("max", id: shop.id, owner: fresh.userID)
        guard let full = try await fresh.shops().first, full.tier == .full, full.canWrite else { throw Remote.Failure("Max membership") }
        let gates = [["gate_key":"design_approval","mode":"block","blocks_stage":"Materials"]]
        try await fresh.sale(full,project:project(estimate,inquiry.id),action:"won",gates:gates)
        try await exerciseFloor(fresh, shop: full, job: inquiry.id)

        try setLocalPlan("starter", id: shop.id, owner: fresh.userID)
        let pilotSession = try await Remote.login(email: email, password: password)
        guard let pilot = try await pilotSession.shops().first, pilot.id == shop.id, pilot.tier == .full else {
            throw Remote.Failure("Pilot access without a paid-through date")
        }
        let restored = try await pilotSession.load(pilot)
        guard restored.tables?["materials"]?.first?.number("in_stock") == 3,
              restored.tables?["tasks"]?.first(where: { $0["kind"] == "task" })?["owner_user_id"] == fresh.userID,
              restored.tables?["members"]?.first?["email"] == email else { throw Remote.Failure("Pilot reload") }
        print("PASS synthetic pilot preserves full access and saved work after sign-in")
        #if PRODUCTION_TEST
        await secondPhone.refresh()
        guard let visit = await secondPhone.rows("schedule_events").first else { throw Remote.Failure("Missing visit") }
        let newNote = "Keep this note • left & right, #1? + 3/8″"
        try await fresh.write(pilot,"schedule_events",visit.id,["notes":newNote],matching:["notes_revision":visit["notes_revision"]])
        do {
            try await secondPhone.saveVisit(visit,type:visit["type"],date:tomorrow,notes:"Stale draft")
            throw Remote.Failure("Overwrote visit")
        } catch let failure as Remote.Failure where failure.message.contains("record changed") {}
        guard let latest = await secondPhone.rows("schedule_events").first,
              latest["notes"] == newNote, latest["date"] == visit["date"] else { throw Remote.Failure("Partial stale save or missing recovery") }
        try await secondPhone.saveVisit(visit,type:visit["type"],date:tomorrow,notes:visit["notes"])
        let moved = try await fresh.load(pilot).tables!["schedule_events"]!.first!
        guard moved["notes"] == newNote, moved["date"] == tomorrow else { throw Remote.Failure("Reschedule lost notes") }
        try await secondPhone.saveVisit(moved,type:moved["type"],date:tomorrow,notes:newNote + " / merged")
        let merged = try await fresh.load(pilot).tables!["schedule_events"]!.first!
        guard merged["notes"] == newNote + " / merged" else { throw Remote.Failure("Reviewed note retry") }
        print("PASS second phone preserved newer notes, rejected partial save, rescheduled and merged on retry")
        #endif
    }

    // This fixture connects through local.py's loopback psql only, constrained to the new owner and shop.
    static func setLocalPlan(_ plan: String, id: String, owner: String) throws {
        guard UUID(uuidString: id) != nil, UUID(uuidString: owner) != nil, ["pro", "max", "starter"].contains(plan) else {
            throw Remote.Failure("Invalid local shop fixture")
        }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = ["python3", "-I", "-c", """
        import importlib.util
        spec = importlib.util.spec_from_file_location("local", "supabase/.temp/cabinetshop-local/local.py")
        local = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(local)
        result = local.sql("update public.workspaces set plan='\(plan)', paid_through=case when '\(plan)'='starter' then null else current_date+30 end where id='\(id)' and owner_id='\(owner)' and name='Local iPhone check' returning id;")
        if result.strip() != '\(id)': raise SystemExit('Wrong local fixture')
        """]
        process.environment = ["PATH": ProcessInfo.processInfo.environment["PATH"] ?? "/usr/bin"]
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw Remote.Failure("Local plan fixture failed") }
    }

    static func exerciseFloor(_ api: Remote, shop: Shop, job: String) async throws {
        let now = Date(), tomorrow = Day.key(Day.tomorrow), user = api.userID
        let stamp = now.ISO8601Format()
        func write(_ table: String, _ fields: [String:Any], id: String? = nil, matching: [String:Any] = [:]) async throws {
            var data = fields
            if id == nil && table != "materials" { data["project_id"] = job }
            do { try await api.write(shop, table, id, data, matching: matching) }
            catch { throw Remote.Failure("\(table) \(id == nil ? "insert" : "update") failed: \(error.localizedDescription)") }
        }
        func record(_ snapshot: Snapshot, _ table: String) throws -> ShopRow {
            let rows = snapshot.tables?[table]?.filter { row in
                row["workspace_id"] == shop.id && (table == "materials" || (table == "projects" ? row.id == job : row["project_id"] == job))
                    && (table != "tasks" || row["kind"] == "task")
            } ?? []
            guard rows.count == 1, let row = rows.first else { throw Remote.Failure("Expected one \(table) record for this job") }
            return row
        }

        let first = try await api.load(shop)
        let project = try record(first, "projects"), gate = try record(first, "gates")
        guard project.booked, project.amount == 25200, project["stage"] == "Design" else { throw Remote.Failure("Won job") }
        try await write("gates", ["status": "approved", "resolved_at": stamp, "resolved_by": user], id: gate.id, matching: ["status": "not_started"])
        try await write("messages", ["kind": "approval_request", "gate_id": gate.id, "body": "Approve drawing", "author_user_id": user])
        try await write("activity", ["actor_user_id": user, "verb": "gate_status_changed", "detail": ["gate": "design_approval", "status": "approved"]])
        try await write("checklist_items", ["item_key": "signed_proposal", "label": "Signed proposal on file", "required_for_release": true,
            "status": "done", "done_at": stamp, "done_by": user])
        try await write("tasks", ["title": "Mill rails", "kind": "task", "team": "shop", "priority": "High", "status": "open", "stage": "Design",
            "owner_user_id": user, "due_date": tomorrow, "is_blocker": true, "waiting_on": "material"])
        try await write("projects", ["stage": "Approved"], id: job, matching: ["stage": "Design"])
        do {
            try await api.write(shop, "projects", job, ["stage": "Complete"], matching: ["stage": "Design"])
            throw Remote.Failure("Stale project update succeeded")
        } catch let error as Remote.Failure where error.message.contains("record changed") {}
        print("PASS Max booking, gate seeding, approved stage and stale update rejection")

        let price = Decimal(14225) / 100
        try await write("materials", ["name": "Oak", "sku": "OAK-1", "category": "Sheet Goods", "supplier": "Local yard", "unit": "sheet",
            "cost_per_unit": price, "in_stock": 5, "reorder_at": 4])
        let items: [[String:Any]] = [["name": "Oak", "qty": 2, "cost": price], ["name": "Edge banding", "qty": 1, "cost": 15]]
        try await write("purchase_orders", ["po_number": "PO-100", "supplier": "Local yard", "items": items,
            "total": price * 2 + 15, "status": "Draft", "expected_date": tomorrow])
        let part = "Panel • Exact L×W×T 12 3/8″ × 8″ × 3/4″"
        try await write("cut_list_items", ["part": part, "material": "Oak", "qty": 2, "length": Decimal(1238)/100, "width": 8, "thickness": Decimal(3)/4, "done": false])
        try await write("schedule_events", ["type": "Install", "date": Day.key(), "notes": "Kitchen"])
        try await write("time_entries", ["worker_name": "Local", "stage": "Assembly", "started_at": now.addingTimeInterval(-5400).ISO8601Format()])
        try await write("invoices", ["invoice_number": "D-100", "amount": 2500, "is_deposit": true, "issued_at": Day.key(), "due_date": tomorrow, "status": "Sent"])

        let snapshot = try await api.load(shop)
        let taskID = try record(snapshot, "tasks").id
        try await write("tasks", ["owner_user_id": NSNull()], id: taskID, matching: ["owner_user_id": user])
        try await write("tasks", ["owner_user_id": user], id: taskID, matching: ["owner_user_id": NSNull()])
        try await write("tasks", ["status": "done", "done_at": stamp], id: taskID, matching: ["status": "open"])
        let initial = try record(snapshot, "materials")
        try await write("materials", ["in_stock": 3], id: initial.id, matching: ["in_stock": initial.fields["in_stock"] ?? NSNull()])
        do {
            try await api.write(shop, "materials", initial.id, ["in_stock": 10], matching: ["in_stock": 5])
            throw Remote.Failure("Stale stock update succeeded")
        } catch let error as Remote.Failure where error.message.contains("record changed") {}
        print("PASS nullable task owner updates and stale inventory rejection")
        try await write("purchase_orders", ["status": "Received"], id: record(snapshot, "purchase_orders").id, matching: ["status": "Draft"])
        try await write("cut_list_items", ["done": true], id: record(snapshot, "cut_list_items").id, matching: ["done": false, "project_id": job])
        try await write("schedule_events", ["date": tomorrow], id: record(snapshot, "schedule_events").id, matching: ["date": Day.key()])
        try await write("time_entries", ["ended_at": stamp, "hours": Decimal(3)/2], id: record(snapshot, "time_entries").id, matching: ["ended_at": NSNull()])
        try await write("invoices", ["status": "Paid"], id: record(snapshot, "invoices").id, matching: ["status": "Sent"])

        let saved = try await api.load(shop)
        guard try record(saved, "tasks")["status"] == "done", try record(saved, "projects")["stage"] == "Approved",
              try record(saved, "gates")["resolved_by"] == user, try record(saved, "messages")["gate_id"] == gate.id,
              try record(saved, "checklist_items")["done_by"] == user,
              saved.tables?["activity"]?.contains(where: { $0.object("detail")?["gate"] == "design_approval" }) == true else {
            throw Remote.Failure("Production reload")
        }
        print("PASS approval, history, checklist, message and assigned task reload")
        let stock = try record(saved, "materials"), order = try record(saved, "purchase_orders"), cut = try record(saved, "cut_list_items")
        guard stock.number("in_stock") == 3, stock.number("cost_per_unit") == price, order["status"] == "Received",
              order.number("total") == price * 2 + 15, order.array("items").count == 2, order.array("items").first?.number("cost") == price,
              cut.flag("done"), cut["part"] == part, cut.number("length") == Decimal(1238) / 100 else { throw Remote.Failure("Supply reload") }
        print("PASS stock count, itemized order, receipt and exact cut instruction reload")
        let shift = try record(saved, "time_entries"), invoice = try record(saved, "invoices")
        guard try record(saved, "schedule_events")["date"] == tomorrow, shift.number("hours") == Decimal(3)/2, !shift["ended_at"].isEmpty,
              invoice.flag("is_deposit"), invoice["status"] == "Paid", invoice.number("amount") == 2500 else { throw Remote.Failure("Operations reload") }
        print("PASS schedule, time clock and paid deposit reload")
        let event = try record(saved,"schedule_events")
        try await write("schedule_events",["notes":"Revised entry"],id:event.id)
        try await write("schedule_events",["date":Day.key()],id:event.id,matching:["date":tomorrow,"project_id":job,"type":event["type"]])
        for (verb,amount) in [("change_order","220.05"),("extra_cost","-12.30")] {
            try await write("activity",["actor_user_id":user,"verb":verb,
                "detail":["scope":"Finish revision","reference":"Fixture","cabinets":"B12","amount":amount]])
        }
        for prefix in ["cabinet_","punch_"] {
            try await write("checklist_items",["item_key":prefix + UUID().uuidString,"label":"B12","status":"pending","required_for_release":false])
        }
        let latest = try await api.load(shop)
        guard try record(latest,"schedule_events")["notes"] == "Revised entry",
              try record(latest,"projects").amount == 25200,
              latest.tables?["checklist_items"]?.filter({ $0["label"] == "B12" }).count == 2,
              latest.tables?["activity"]?.first(where: { $0["verb"] == "extra_cost" })?.object("detail")?.number("amount") == Decimal(-123)/10,
              latest.tables?["activity"]?.first(where: { $0["verb"] == "change_order" })?.object("detail")?["cabinets"] == "B12"
              else { throw Remote.Failure("Changes and cabinet records") }
        print("PASS visit notes preserved, cabinet and punch lists, change order and extra costs with original price intact")
    }
}
