// cat ios/CabinetShop/{Models,Production}.swift ios/Tests/ProductionTests.swift | swift -D PRODUCTION_TEST -
#if PRODUCTION_TEST
private func runReadinessTests() {
    var tables: [String: [ShopRow]] = [:]
    func state(_ stage: String = "Quote") -> Readiness {
        Readiness(job: ShopRow(["id": "job", "stage": stage]), rows: { tables[$0] ?? [] })
    }
    func row(_ fields: [String: Any]) -> ShopRow {
        ShopRow(fields.merging(["project_id": "job"]) { current, _ in current })
    }
    let gates = productionGates(jobID: "job")
    precondition(shopStages.count == 13 && gates.count == 9)
    tables["gates"] = productionGates(jobID: "other").map(ShopRow.init)
    precondition(state().unmet(to: "Complete").allSatisfy { $0.mode == "warn" })
    precondition(state().items.count == 11 && state().missing.count == 11)
    tables["gates"] = gates.map(ShopRow.init)
    precondition(state().unmet(to: "Design").map(\.id) == ["estimate_approval"])
    precondition(state("Design").unmet(to: "Materials").filter { $0.mode == "block" }.map(\.id) == ["design_approval", "finish_approval"])
    precondition(state("Approved").unmet(to: "Cut/CNC").count == 6)
    precondition(state("Delivery").unmet(to: "Complete").map(\.id) == ["install_readiness", "punch_completion"])
    precondition(state("Install").unmet(to: "Install").isEmpty && state("QC").unmet(to: "Quote").isEmpty)
    precondition(state("Materials").released && state("Materials").missing.isEmpty)
    tables["gates"] = gates.map { gate in
        var updated = gate
        updated["status"] = gate["gate_key"] as? String == "hardware_approval" ? "n_a" : "approved"
        return ShopRow(updated)
    }
    precondition(state().unmet(to: "Complete").isEmpty)
    precondition(state().items.filter(\.automatic).count == 4)
    tables["checklist_items"] = [
        row(["item_key": "drawings", "status": "n_a"]),
        row(["item_key": "signed_proposal", "status": "done"]),
        row(["item_key": "special", "label": "Color sample", "required_for_release": true, "status": "pending"]),
        row(["item_key": "deposit", "status": "n_a"])
    ]
    tables["purchase_orders"] = [row(["status": "Draft"]), row(["status": "Received"])]
    precondition(state().missing == ["Color sample", "Material ordered"])
    tables["purchase_orders"] = [row(["status": "Sent"]), row(["status": "Received"])]
    precondition(state().missing == ["Color sample"])
    tables["purchase_orders"] = [row(["status": "Closed"]), row(["status": "Received"])]
    tables["schedule_events"] = [row(["type": "Install"])]
    tables["invoices"] = [row(["status": "Paid", "is_deposit": true, "project_id": "other"])]
    precondition(state().items.first { $0.id == "deposit" }?.status == "n_a")
    tables["invoices"] = [row(["status": "Paid", "is_deposit": true])]
    precondition(state().items.filter(\.automatic).count == 8)
    tables["checklist_items"]?[2] = row(["item_key": "special", "label": "Color sample", "required_for_release": true, "status": "done"])
    precondition(state().missing.isEmpty)
    tables["gates"] = [row(["gate_key": "design_approval", "status": "declined", "mode": "warn"])]
    precondition(state().unmet(to: "Materials").filter { $0.mode == "block" }.map(\.id) == ["estimate_approval", "finish_approval"])
    tables["checklist_items"] = [
        row(["item_key":"cabinet_B12", "status":"pending"]),
        row(["item_key":"punch_touchup", "status":"pending"]),
        row(["item_key":"cabinet_B14", "status":"done"])
    ]
    precondition(state("Delivery").pendingItems(to:"Install").count == 1)
    precondition(state("Delivery").pendingItems(to:"Complete").count == 2)
    precondition(state("Punch List").pendingItems(to:"Complete").count == 1)
    precondition(state("Delivery").pendingItems(to:"Assembly").isEmpty)
    let members = [ShopRow(["user_id": "person", "email": "shop@example.com"]), ShopRow(["user_id": "other"])]
    let options = TaskOwner.options(members, current: "person")
    precondition(options.map(\.id) == ["", "person", "other"])
    precondition(options.map(\.name) == ["Unassigned", "shop@example.com", "other"])
    precondition(TaskOwner.options([], current: "former").last?.id == "former")
    print("Passed production stage, approval, checklist and task owner tests")
}
runReadinessTests()
#endif
