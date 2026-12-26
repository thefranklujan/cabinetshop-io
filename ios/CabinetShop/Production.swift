import Foundation

let shopStages = ["Quote", "Design", "Approved", "Materials", "Cut/CNC", "Assembly", "Sanding",
                  "Finish", "QC", "Delivery", "Install", "Punch List", "Complete"]

// Keep approval thresholds, optional checks and automatic evidence in sync with src/lib/readiness.ts.
private struct Approval: Identifiable {
    let id: String
    let label: String
    let stage: String
    let mode: String
    var row: ShopRow?
    var status: String { row?["status"] ?? "not_started" }
    var satisfied: Bool { status == "approved" || status == "n_a" }

    init(_ id: String, _ label: String, _ stage: String, _ mode: String = "block", row: ShopRow? = nil) {
        self.id = id
        self.label = label
        self.stage = stage
        self.mode = mode
        self.row = row
    }

    static let standard = [
        Approval("estimate_approval", "Estimate approved", "Design"),
        Approval("design_approval", "Design approved", "Materials"),
        Approval("finish_approval", "Finish approved", "Materials"),
        Approval("hardware_approval", "Hardware approved", "Materials", "warn"),
        Approval("appliance_specs", "Appliance/specs confirmed", "Cut/CNC", "warn"),
        Approval("field_measure", "Field measure confirmed", "Cut/CNC"),
        Approval("cut_list_release", "Cut list released", "Cut/CNC"),
        Approval("install_readiness", "Install readiness", "Install"),
        Approval("punch_completion", "Punch list complete", "Complete")
    ]
}

func productionGates(jobID: String) -> [[String: Any]] {
    Approval.standard.map {
        ["project_id": jobID, "gate_key": $0.id, "mode": $0.mode,
         "blocks_stage": $0.stage, "status": "not_started"]
    }
}

private struct ReleaseItem: Identifiable {
    let id: String
    let label: String
    let required: Bool
    let automatic: Bool
    let row: ShopRow?
    var status: String { automatic ? "done" : (row?["status"] ?? "pending") }
}

private struct Readiness {
    let stage: String
    let approvals: [Approval]
    let items: [ReleaseItem]

    static func index(_ stage: String) -> Int { shopStages.firstIndex(of: stage) ?? -1 }
    let unfinished: [ShopRow]
    func pendingItems(to destination: String) -> [ShopRow] {
        unfinished.filter {
            let threshold = $0["item_key"].hasPrefix("cabinet_") ? "Install" : "Complete"
            return Self.index(stage) < Self.index(threshold) && Self.index(destination) >= Self.index(threshold)
        }
    }
    var released: Bool { Self.index(stage) >= Self.index("Materials") }

    init(job: ShopRow, rows: (String) -> [ShopRow]) {
        stage = job["stage"]
        func linked(_ table: String) -> [ShopRow] { rows(table).filter { $0["project_id"] == job.id } }
        let gates = linked("gates")
        let resolved = Approval.standard.map { gate in
            let row = gates.first { $0["gate_key"] == gate.id }
            let mode = gates.isEmpty ? "warn" : (row?["mode"] ?? gate.mode)
            return Approval(gate.id, gate.label, gate.stage, mode, row: row)
        }
        approvals = resolved
        let approved = Set(resolved.filter(\.satisfied).map(\.id))
        let orders = linked("purchase_orders")
        let checks = linked("checklist_items")
        unfinished = checks.filter {
            ($0["item_key"].hasPrefix("cabinet_") || $0["item_key"].hasPrefix("punch_")) && $0["status"] == "pending"
        }
        func check(_ key: String, _ label: String, required: Bool = true, auto: Bool = false) -> ReleaseItem {
            ReleaseItem(id: key, label: label, required: required, automatic: auto,
                        row: checks.first { $0["item_key"] == key })
        }
        let standard = [
            check("signed_proposal", "Signed proposal on file"),
            check("deposit", "Deposit received", auto: linked("invoices").contains { $0.flag("is_deposit") && $0["status"] == "Paid" }),
            check("field_measure", "Field measurements complete", auto: approved.contains("field_measure")),
            check("drawings", "Drawings uploaded/linked"),
            check("finish_selected", "Finish selected", auto: approved.contains("finish_approval")),
            check("hardware_selected", "Hardware selected", auto: approved.contains("hardware_approval")),
            check("appliance_specs", "Appliance/spec notes complete", required: false),
            check("material_ordered", "Material ordered", auto: !orders.isEmpty && orders.allSatisfy { $0["status"] != "Draft" }),
            check("material_received", "Material received", required: false,
                  auto: !orders.isEmpty && orders.allSatisfy { ["Received", "Closed"].contains($0["status"]) }),
            check("cut_list_ready", "Cut list ready", required: false, auto: approved.contains("cut_list_release")),
            check("install_scheduled", "Install date scheduled", required: false, auto: linked("schedule_events").contains { $0["type"] == "Install" })
        ]
        let keys = Set(standard.map(\.id))
        items = standard + checks.filter { !keys.contains($0["item_key"]) && !$0["item_key"].hasPrefix("cabinet_") && !$0["item_key"].hasPrefix("punch_") }.map {
            ReleaseItem(id: $0["item_key"], label: $0["label"].isEmpty ? $0["item_key"] : $0["label"],
                        required: $0.flag("required_for_release"), automatic: false, row: $0)
        }
    }

    var missing: [String] {
        guard !released else { return [] }
        let checks = items.filter { $0.required && $0.status == "pending" }.map(\.label)
        let gates = approvals.filter { !$0.satisfied && Self.index($0.stage) <= Self.index("Materials") }.map(\.label)
        return Array(Set(checks + gates)).sorted()
    }

    func unmet(to destination: String) -> [Approval] {
        approvals.filter {
            !$0.satisfied && Self.index(stage) < Self.index($0.stage) && Self.index($0.stage) <= Self.index(destination)
        }
    }
}

private struct TaskOwner: Identifiable {
    let id: String
    let name: String

    static func options(_ members: [ShopRow], current: String) -> [TaskOwner] {
        var owners = [TaskOwner(id: "", name: "Unassigned")]
        for member in members where !member["user_id"].isEmpty {
            let id = member["user_id"]
            owners.append(TaskOwner(id: id, name: member["email"].isEmpty ? String(id.prefix(8)) : member["email"]))
        }
        if !owners.contains(where: { $0.id == current }) {
            owners.append(TaskOwner(id: current, name: "Unavailable member"))
        }
        return owners
    }
}

#if !PRODUCTION_TEST
import SwiftUI

private func titleFor(_ key: String) -> String {
    switch key {
    case "n_a": "N/A"
    case "waiting_external": "Waiting on client/vendor"
    default: key.replacingOccurrences(of: "_", with: " ").capitalized
    }
}

private func optionalValue(_ string: String?) -> Any {
    if let string, !string.isEmpty { return string }
    return NSNull()
}

struct ProductionView: View {
    @Environment(Workspace.self) private var store
    let jobID: String
    @State private var target = ""
    @State private var confirmMove = false
    @State private var taskTitle = ""
    @State private var team = "shop"
    @State private var owner = ""
    @State private var priority = "Normal"
    @State private var due = Day.tomorrow
    @State private var blocker = false
    @State private var waiting = "internal"
    @State private var note = ""
    @State private var kind = "internal_note"

    private var editable: Bool { store.shop.canWrite && !store.busy }
    private func linked(_ table: String) -> [ShopRow] {
        store.rows(table).filter { $0["project_id"] == jobID }
    }

    var body: some View {
        List {
            if store.shop.tier == .full, let job = store.job(jobID) {
                let state = Readiness(job: job, rows: { store.rows($0) })
                stageSection(job, state)
                taskSection(state.stage)
                Section {
                    DisclosureGroup("Approvals") {
                        ForEach(state.approvals) { approvalRow($0) }
                    }
                    DisclosureGroup("Release checklist") {
                        ForEach(state.items) { checklistRow($0) }
                    }
                }
                timeline
            } else {
                ContentUnavailableView("Job unavailable", systemImage: "hammer")
            }
        }
        .navigationTitle("Production")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await store.refresh() }
        .scrollDismissesKeyboard(.interactively)
    }

    private func stageSection(_ job: ShopRow, _ state: Readiness) -> some View {
        let destination = target.isEmpty ? state.stage : target
        let unmet = state.unmet(to: destination)
        let blocks = unmet.filter { $0.mode == "block" }
        let warnings = unmet.filter { $0.mode == "warn" }
        let crossing = !state.released && Readiness.index(destination) >= Readiness.index("Materials")
        let outstanding = crossing ? state.missing.filter { !unmet.map(\.label).contains($0) } : []
        return Section {
            Text(job["name"]).font(.headline)
            LabeledContent("Current stage", value: state.stage)
            if state.released {
                let date = String(job["released_to_production_at"].prefix(10))
                Label(date.isEmpty ? "Released" : "Released · " + Day.label(date), systemImage: "checkmark.seal")
            } else if state.missing.isEmpty {
                Label("Ready for production", systemImage: "checkmark.seal").foregroundStyle(.green)
            } else {
                DisclosureGroup("\(state.missing.count) open before release") {
                    ForEach(state.missing, id: \.self) { Text($0).font(.subheadline) }
                }
            }
            if store.shop.canWrite {
                Picker("Move to", selection: Binding(get: { destination }, set: { target = $0 })) {
                    ForEach(shopStages, id: \.self) { Text($0) }
                }.disabled(!editable)
                if destination != state.stage {
                    ForEach(blocks) { Label($0.label, systemImage: "lock.fill").foregroundStyle(.red) }
                    ForEach(warnings) { Label($0.label, systemImage: "exclamationmark.triangle") }
                    if !state.pendingItems(to:destination).isEmpty {
                        NavigationLink("Finish remaining cabinets or punch work") { CabinetRegister(jobID:jobID) }
                    } else if !blocks.isEmpty {
                        Text("Resolve the locked items under Approvals to continue.").font(.footnote)
                    } else {
                        Button("Move to \(destination)") { confirmMove = true }
                            .disabled(!editable)
                            .confirmationDialog("Move to \(destination)?", isPresented: $confirmMove, titleVisibility: .visible) {
                                Button("Confirm move") { move(job, to: destination) }
                            } message: {
                                let pending = warnings.map(\.label) + outstanding
                                Text(pending.isEmpty ? "This move will appear on the timeline." : "Still open\n" + pending.joined(separator: "\n"))
                            }
                    }
                }
            }
        }
    }

    private func write(_ operation: @escaping @MainActor () async throws -> Void) {
        guard editable else { return }
        Task { @MainActor in
            do { try await operation() }
            catch { store.error = error.localizedDescription }
        }
    }

    private func activity(_ verb: String, detail: [String: Any]) async {
        do {
            try await store.insert("activity", ["project_id": jobID, "actor_user_id": store.userID, "verb": verb, "detail": detail])
        } catch {
            store.error = "Change saved, but the timeline entry failed. " + error.localizedDescription
        }
    }

    private func move(_ job: ShopRow, to destination: String) {
        write {
            guard let latest = store.job(jobID), latest["stage"] == job["stage"], shopStages.contains(destination) else {
                store.error = "The job changed. Review its stage and try again."
                return
            }
            let state = Readiness(job: latest, rows: { store.rows($0) })
            let gates = state.unmet(to: destination)
            guard state.pendingItems(to:destination).isEmpty, !gates.contains(where: { $0.mode == "block" }) else {
                store.error = "Resolve the outstanding approvals first."
                return
            }
            var patch: [String: Any] = ["stage": destination]
            if !state.released && latest["released_to_production_at"].isEmpty && Readiness.index(destination) >= Readiness.index("Materials") {
                patch["released_to_production_at"] = Date().ISO8601Format()
            }
            try await store.update("projects", jobID, patch, matching: ["stage": state.stage])
            target = ""
            await activity(gates.isEmpty ? "stage_moved" : "stage_moved_past_warnings",
                           detail: ["from": state.stage, "to": destination, "gates": gates.map(\.id)])
        }
    }

    private func approvalRow(_ gate: Approval) -> some View {
        let date = gate.row?["due_date"] ?? ""
        return DisclosureGroup {
            Picker("Status", selection: Binding(get: { gate.status }, set: { changeApproval(gate, status: $0) })) {
                ForEach(["not_started", "in_progress", "waiting_external", "approved", "declined", "n_a"], id: \.self) {
                    Text(titleFor($0))
                }
            }.disabled(!editable)
            if store.shop.canWrite {
                ApprovalDueDate(date: date) { changeApproval(gate, dueDate: $0) }
                    .id(date).disabled(!editable)
            }
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(gate.label)
                Text(titleFor(gate.status) + " · " + (gate.mode == "block" ? "Blocks " : "Warns at ") + gate.stage)
                    .font(.caption).foregroundStyle(.secondary)
                if !date.isEmpty {
                    Text("Due " + Day.label(date)).font(.caption)
                        .foregroundStyle(!gate.satisfied && date < Day.key() ? Color.red : Color.secondary)
                }
            }
        }
    }

    private func changeApproval(_ gate: Approval, status: String? = nil, dueDate: String? = nil) {
        write {
            var patch: [String: Any] = [:]
            if let status {
                let resolved = ["approved", "declined", "n_a"].contains(status)
                patch["status"] = status
                patch["resolved_at"] = optionalValue(resolved ? Date().ISO8601Format() : nil)
                patch["resolved_by"] = optionalValue(resolved ? store.userID : nil)
            }
            if let dueDate { patch["due_date"] = optionalValue(dueDate) }
            if let row = gate.row {
                try await store.update("gates", row.id, patch, matching: ["status": gate.status])
            } else {
                patch["project_id"] = jobID
                patch["gate_key"] = gate.id
                patch["mode"] = gate.mode
                patch["blocks_stage"] = gate.stage
                patch["status"] = status ?? "not_started"
                try await store.insert("gates", patch)
            }
            guard let status else { return }
            await activity("gate_status_changed", detail: ["gate": gate.id, "status": status])
            if status == "waiting_external" {
                let gateID = linked("gates").first { $0["gate_key"] == gate.id }?.id
                do {
                    try await store.insert("messages", ["project_id": jobID, "kind": "approval_request",
                        "body": "Approval requested: " + gate.label, "gate_id": optionalValue(gateID), "author_user_id": store.userID])
                } catch {
                    store.error = "Approval updated, but the request record failed. " + error.localizedDescription
                }
            }
        }
    }

    private func checklistRow(_ item: ReleaseItem) -> some View {
        HStack {
            VStack(alignment: .leading) {
                Text(item.label)
                Text(item.required ? "Required" : "Optional").font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if item.automatic {
                Label("Auto", systemImage: "checkmark.circle.fill").foregroundStyle(.green).font(.caption)
            } else {
                Menu(titleFor(item.status)) {
                    ForEach(["pending", "done", "n_a"], id: \.self) { status in
                        Button(titleFor(status)) {
                            write {
                                var patch: [String: Any] = ["status": status,
                                    "done_at": optionalValue(status == "done" ? Date().ISO8601Format() : nil),
                                    "done_by": optionalValue(status == "done" ? store.userID : nil)]
                                if let row = item.row {
                                    try await store.update("checklist_items", row.id, patch, matching: ["status": item.status])
                                } else {
                                    patch["project_id"] = jobID
                                    patch["item_key"] = item.id
                                    patch["label"] = item.label
                                    patch["required_for_release"] = item.required
                                    try await store.insert("checklist_items", patch)
                                }
                            }
                        }
                    }
                }.disabled(!editable)
            }
        }
    }

    private func ownerPicker(_ selection: Binding<String>) -> some View {
        let options = TaskOwner.options(store.rows("members"), current: selection.wrappedValue)
        return Picker("Assigned to", selection: selection) {
            ForEach(options) { owner in Text(owner.name).tag(owner.id) }
        }.disabled(!editable)
    }

    private func taskSection(_ stage: String) -> some View {
        let tasks = linked("tasks").filter { $0["kind"] != "callback" }.sorted { $0["due_date"] < $1["due_date"] }
        let open = tasks.filter { !["done", "canceled"].contains($0["status"]) }
        let closed = tasks.filter { ["done", "canceled"].contains($0["status"]) }
        return Section("Shop tasks · \(open.filter { $0.flag("is_blocker") }.count) blockers") {
            ForEach(open) { taskRow($0) }
            if !closed.isEmpty {
                DisclosureGroup("Closed tasks (\(closed.count))") {
                    ForEach(closed) { taskRow($0) }
                }
            }
            if store.shop.canWrite {
                DisclosureGroup("New task") {
                    TextField("What needs doing?", text: $taskTitle, axis: .vertical)
                    DatePicker("Due", selection: $due, displayedComponents: .date)
                    Picker("Team", selection: $team) {
                        ForEach(["office", "shop", "field", "design"], id: \.self) { Text(titleFor($0)) }
                    }
                    ownerPicker($owner)
                    Picker("Priority", selection: $priority) {
                        ForEach(["Low", "Normal", "High", "Rush"], id: \.self) { Text($0) }
                    }
                    Toggle("Blocks work", isOn: $blocker)
                    if blocker {
                        Picker("Waiting on", selection: $waiting) {
                            ForEach(["client", "design", "material", "vendor", "install_date", "internal"], id: \.self) {
                                Text(titleFor($0))
                            }
                        }
                    }
                    let title = taskTitle.trimmingCharacters(in: .whitespacesAndNewlines)
                    Button("Add task") {
                        write {
                            try await store.insert("tasks", ["project_id": jobID, "kind": "task", "title": title,
                                "team": team, "owner_user_id": optionalValue(owner), "priority": priority, "status": "open", "stage": stage, "due_date": Day.key(due),
                                "is_blocker": blocker, "waiting_on": optionalValue(blocker ? waiting : nil)])
                            taskTitle = ""
                            owner = ""
                            blocker = false
                            priority = "Normal"
                        }
                    }.disabled(title.isEmpty)
                }.disabled(!editable)
            }
        }
    }

    private func taskRow(_ task: ShopRow) -> some View {
        let date = task["due_date"]
        let open = !["done", "canceled"].contains(task["status"])
        let detail = [titleFor(task["team"]), task["priority"], task["stage"]].filter { !$0.isEmpty }.joined(separator: " · ")
        return VStack(alignment: .leading, spacing: 5) {
            if open && task.flag("is_blocker") {
                let reason = task["waiting_on"]
                Label(reason.isEmpty ? "Blocked" : "Waiting on " + titleFor(reason), systemImage: "exclamationmark.triangle")
                    .font(.caption.bold()).foregroundStyle(.red)
            }
            Text(task["title"]).font(.headline)
            Text(detail).font(.caption).foregroundStyle(.secondary)
            ownerPicker(Binding(get: { task["owner_user_id"] }, set: { newOwner in
                write {
                    try await store.update("tasks", task.id, ["owner_user_id": optionalValue(newOwner)],
                                           matching: ["owner_user_id": optionalValue(task["owner_user_id"])])
                }
            }))
            HStack {
                Text(Day.label(date)).font(.subheadline)
                    .foregroundStyle(open && !date.isEmpty && date < Day.key() ? Color.red : Color.secondary)
                Spacer()
                Menu(titleFor(task["status"])) {
                    ForEach(["open", "in_progress", "done", "canceled"], id: \.self) { status in
                        Button(titleFor(status)) {
                            write {
                                try await store.update("tasks", task.id,
                                    ["status": status, "done_at": optionalValue(status == "done" ? Date().ISO8601Format() : nil)],
                                    matching: ["status": task["status"]])
                            }
                        }
                    }
                }.disabled(!editable)
            }
        }
    }

    private var timeline: some View {
        let entries = (linked("messages") + linked("activity")).sorted { $0["created_at"] > $1["created_at"] }
        return Section("Job timeline") {
            if store.shop.canWrite {
                Picker("Record", selection: $kind) {
                    ForEach(["internal_note", "client_note", "client_response"], id: \.self) { Text(titleFor($0)) }
                }
                TextField("Add a note", text: $note, axis: .vertical).lineLimit(2...8).disabled(!editable)
                let body = note.trimmingCharacters(in: .whitespacesAndNewlines)
                Button("Save note") {
                    write {
                        try await store.insert("messages", ["project_id": jobID, "kind": kind, "body": body, "author_user_id": store.userID])
                        note = ""
                        kind = "internal_note"
                    }
                }.disabled(!editable || body.isEmpty)
                Text("Saved to the job only. No messages are sent.").font(.caption).foregroundStyle(.secondary)
            }
            ForEach(entries) { row in
                VStack(alignment: .leading, spacing: 4) {
                    let title = row["kind"].isEmpty ? titleFor(row["verb"]) : titleFor(row["kind"])
                    Text(title + " · " + Day.label(String(row["created_at"].prefix(10))))
                        .font(.caption).foregroundStyle(.secondary)
                    Text(entryText(row)).textSelection(.enabled)
                }
            }
        }
    }

    private func entryText(_ row: ShopRow) -> String {
        if !row["body"].isEmpty { return row["body"] }
        guard let detail = row.object("detail") else { return titleFor(row["verb"]) }
        if row["verb"] == "gate_status_changed" {
            let gate = Approval.standard.first { $0.id == detail["gate"] }
            return (gate?.label ?? titleFor(detail["gate"])) + " · " + titleFor(detail["status"])
        }
        let move = detail["from"] + " → " + detail["to"]
        return detail["reason"].isEmpty ? move : move + " · " + detail["reason"]
    }
}

private struct ApprovalDueDate: View {
    let date: String
    let save: (String) -> Void
    @State private var value: Date

    init(date: String, save: @escaping (String) -> Void) {
        self.date = date
        self.save = save
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        _value = State(initialValue: formatter.date(from: date) ?? Day.tomorrow)
    }

    var body: some View {
        DatePicker("Due", selection: $value, displayedComponents: .date)
        Button("Save date") { save(Day.key(value)) }.disabled(date == Day.key(value))
        if !date.isEmpty { Button("Clear date") { save("") } }
    }
}
#endif
