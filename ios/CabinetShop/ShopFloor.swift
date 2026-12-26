import SwiftUI

struct ShopFloor: View {
    @Environment(Workspace.self) private var store

    var body: some View {
        let jobs = store.jobs
        let active = jobs.filter { $0["stage"] != "Complete" }
        let groups = Dictionary(grouping: jobs) { shopStages.contains($0["stage"]) ? $0["stage"] : "Unassigned" }
        let today = Day.key()
        let visits = store.rows("schedule_events").filter { $0["date"] == today }
        let shifts = store.rows("time_entries").filter { $0["ended_at"].isEmpty }
        let low = store.rows("materials").filter { $0.number("in_stock") <= $0.number("reorder_at") }
        let orders = store.rows("purchase_orders").filter { ["Sent", "Confirmed"].contains($0["status"]) }
        let balance = store.rows("invoices").totalFor(["Sent", "Overdue"], "amount")
        List {
            Section(store.shop.name) {
                HStack(spacing: 20) {
                    metric(active.count, "Active jobs")
                    metric(visits.count, "Visits today")
                    metric(shifts.count, "Clocked in")
                }.padding(.vertical, 6)
            }
            Section {
                NavigationLink { ShopTasks() } label: {
                    let count = store.rows("tasks").filter { $0["kind"] != "callback" && $0.flag("is_blocker") && ["open","in_progress"].contains($0["status"]) }.count
                    LabeledContent { Text("\(count) blocked") } label: { Label("Shop tasks",systemImage:"checklist") }
                }
                NavigationLink { ScheduleView(jobID: nil) } label: {
                    Label("Schedule", systemImage: "calendar")
                }
                NavigationLink { TimeLogView(jobID: nil) } label: {
                    Label("Time log", systemImage: "clock")
                }
                NavigationLink { InventoryView() } label: {
                    LabeledContent { Text("\(low.count) low") } label: {
                        Label("Inventory", systemImage: "shippingbox")
                    }
                }
                NavigationLink { PurchaseView(jobID: nil) } label: {
                    LabeledContent { Text("\(orders.count) on order") } label: {
                        Label("Purchase orders", systemImage: "cart")
                    }
                }
                NavigationLink { InvoiceView(jobID: nil) } label: {
                    LabeledContent { Text(balance.usd).accessibilityLabel(balance.usd + " outstanding") } label: {
                        Label("Invoices", systemImage: "doc.text")
                    }
                }
            } header: { Text("Operations") } footer: {
                Text("Invoice balance includes sent and overdue invoices.")
            }
            if jobs.isEmpty {
                ContentUnavailableView("No booked jobs", systemImage: "hammer",
                    description: Text("Booked jobs appear here by production stage."))
            } else {
                Section("Production board") {
                    ForEach(shopStages + ["Unassigned"], id: \.self) { stage in
                        if let group = groups[stage] {
                            StageGroup(stage: stage, jobs: group, today: today)
                        }
                    }
                }
            }
        }
        .navigationTitle("Shop")
        .refreshable { await store.refresh() }
    }

    private func metric(_ count: Int, _ label: String) -> some View {
        VStack(alignment: .leading) {
            Text(count, format: .number).font(.title.bold()).foregroundStyle(Color.shopAccent)
            Text(label).font(.caption)
        }.frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
    }
}

private struct StageGroup: View {
    let stage: String
    let jobs: [ShopRow]
    let today: String
    @State private var expanded: Bool

    init(stage: String, jobs: [ShopRow], today: String) {
        self.stage = stage
        self.jobs = jobs.sorted { a, b in
            if a["due_date"] == b["due_date"] { return a["name"] < b["name"] }
            return !a["due_date"].isEmpty && (b["due_date"].isEmpty || a["due_date"] < b["due_date"])
        }
        self.today = today
        _expanded = State(initialValue: stage != "Complete")
    }

    var body: some View {
        DisclosureGroup("\(stage) · \(jobs.count)", isExpanded: $expanded) {
            ForEach(jobs) { job in
                NavigationLink { JobDetail(jobID: job.id) } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(job["name"]).font(.headline)
                        if !job["due_date"].isEmpty && stage != "Complete" {
                            let late = job["due_date"] < today
                            Text((late ? "Overdue · " : "Due ") + Day.label(job["due_date"]))
                                .font(.caption).foregroundStyle(late ? Color.red : Color.secondary)
                        }
                    }
                }
            }
        }
    }
}

private extension Decimal {
    var usd: String { formatted(.currency(code: "USD")) }
}

private extension Array where Element == ShopRow {
    func totalFor(_ statuses: [String], _ column: String) -> Decimal {
        filter { statuses.contains($0["status"]) }.reduce(Decimal.zero) { $0 + $1.number(column) }
    }
}

struct JobCost: View {
    @Environment(Workspace.self) private var store
    let jobID: String

    var body: some View {
        Group {
            if let job = store.job(jobID) {
                CostBreakdown(job: job, rateKey: "labor.\(store.shop.id).\(store.userID).\(job.id)")
            } else { ContentUnavailableView("Job unavailable", systemImage: "hammer") }
        }
        .navigationTitle("Job costs")
        .refreshable { await store.refresh() }
    }
}

private struct CostBreakdown: View {
    @Environment(Workspace.self) private var store
    let job: ShopRow
    @AppStorage private var rate: String

    init(job: ShopRow, rateKey: String) {
        self.job = job
        _rate = AppStorage(wrappedValue: "", rateKey)
    }

    private func linked(_ table: String) -> [ShopRow] {
        store.rows(table).filter { $0["project_id"] == job.id }
    }

    var body: some View {
        let adjustments = JobAdjustments(jobID: job.id, activity: store.rows("activity"))
        let shifts = linked("time_entries")
        let orders = linked("purchase_orders")
        let invoices = linked("invoices")
        let hours = shifts.filter { !$0["ended_at"].isEmpty }.reduce(Decimal.zero) { $0 + $1.number("hours") }
        let labor = OperationValues.amount(rate).map { cost in
            var raw = hours * cost, rounded = Decimal.zero
            NSDecimalRound(&rounded, &raw, 2, .plain)
            return rounded
        }
        let committed = orders.totalFor(["Sent", "Confirmed"], "total")
        let received = orders.totalFor(["Received", "Closed"], "total")
        let paid = invoices.totalFor(["Paid"], "amount")
        let outstanding = invoices.totalFor(["Sent", "Overdue"], "amount")
        Form {
            Section {
                LabeledContent("Booked price", value: job.amount?.usd ?? "Not recorded")
                LabeledContent("Approved changes", value: adjustments.changes.usd)
                if let value = job.amount {
                    LabeledContent("Revised price", value: (value + adjustments.changes).usd)
                }
                LabeledContent("Extra costs", value: adjustments.costs.usd)
                NavigationLink("Changes & costs") { ChangeLog(jobID: job.id) }
                if let value = job.amount, let labor {
                    let remaining = value + adjustments.changes - committed - received - labor - adjustments.costs
                    LabeledContent("Estimated remaining", value: remaining.usd)
                        .font(.headline).foregroundStyle(remaining < 0 ? Color.red : Color.primary)
                } else {
                    Text("An agreed price and hourly cost are needed to estimate what remains.")
                        .foregroundStyle(.secondary)
                }
            } header: { Text(job["name"]) } footer: {
                Text("Revised price less completed labor, job purchases and extra costs. Excludes open shifts, future work and unrecorded costs. Enter each cost only once.")
            }
            Section {
                LabeledContent("Hourly cost (USD)") {
                    TextField("Enter rate", text: $rate)
                        .keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                }
                if !rate.isEmpty && labor == nil { Text("Use a positive rate with up to two decimal places.").foregroundStyle(.red) }
                NavigationLink { TimeLogView(jobID: job.id) } label: {
                    LabeledContent("Logged hours", value: hours.formatted(.number.precision(.fractionLength(2))))
                }
                LabeledContent("Labor cost", value: labor?.usd ?? "Enter rate")
            } header: { Text("Labor") } footer: {
                Text("This rate applies to every completed shift on this job and stays on this device.")
            }
            Section {
                LabeledContent("On order", value: committed.usd)
                LabeledContent("Received or closed", value: received.usd)
                NavigationLink("Purchase orders") { PurchaseView(jobID: job.id) }
            } header: { Text("Purchases") } footer: { Text("Draft orders are excluded.") }
            Section("Billing") {
                LabeledContent("Invoiced", value: (paid + outstanding).usd)
                LabeledContent("Paid", value: paid.usd)
                LabeledContent("Outstanding", value: outstanding.usd)
                NavigationLink("Invoices") { InvoiceView(jobID: job.id) }
            }
        }
        .scrollDismissesKeyboard(.interactively)
    }
}

private struct ShopTasks: View {
    @Environment(Workspace.self) private var store
    @State private var filter = "All"
    var body: some View {
        let tasks = store.rows("tasks").filter {
            $0["kind"] != "callback" && ["open","in_progress"].contains($0["status"]) &&
            (filter == "All" || (filter == "Mine" ? $0["owner_user_id"] == store.userID : $0.flag("is_blocker")))
        }.sorted { $0["due_date"] < $1["due_date"] }
        List {
            Picker("Open tasks",selection:$filter) {
                ForEach(["All","Mine","Blocked"],id:\.self) { Text($0) }
            }.pickerStyle(.segmented)
            if tasks.isEmpty { ContentUnavailableView("No open tasks",systemImage:"checkmark.circle") }
            ForEach(tasks) { task in
                let project = store.job(task["project_id"])
                NavigationLink { ProductionView(jobID:task["project_id"]) } label: {
                    VStack(alignment:.leading,spacing:4) {
                        Text(task["title"]).font(.headline)
                        Text(project?["name"] ?? "No job assigned").foregroundStyle(.secondary)
                        if task.flag("is_blocker") {
                            Label("Waiting on " + task["waiting_on"].replacingOccurrences(of:"_",with:" "),systemImage:"exclamationmark.triangle")
                                .foregroundStyle(Color.shopAccent)
                        }
                        let date = task["due_date"]
                        Text(Day.label(date)).font(.caption).foregroundStyle(!date.isEmpty && date < Day.key() ? Color.red : Color.secondary)
                    }
                }.disabled(project == nil)
            }
        }.navigationTitle("Shop tasks").refreshable { await store.refresh() }
    }
}
