import SwiftUI

private extension Decimal {
    var price: String { formatted(.currency(code:"USD")) }
}

private extension ShopRow {
    var statusLabel: String {
        if booked { return self["stage"] }
        switch self["sales_status"] {
        case "lost": return "Lost"
        case "contacted": return "Contacted"
        case "estimate_sent": return "Estimate sent"
        default: return "New"
        }
    }
}

struct JobsView: View {
    @Environment(Workspace.self) private var store
    @Binding var sheet: Panel?
    @State private var filter = "Open"
    @State private var search = ""
    var body: some View {
        let clients = Dictionary(uniqueKeysWithValues:store.data.contacts.map { ($0.id,$0.name) })
        let projects = store.rows("projects").filter { project in
            let match = filter == "Open" ? project.open : filter == "Booked" ? project.booked : project["sales_status"] == "lost"
            return match && (search.isEmpty || [project["job_number"],project["name"],clients[project["client_id"]] ?? ""]
                .contains { $0.localizedCaseInsensitiveContains(search) })
        }.sorted { $0["created_at"] > $1["created_at"] }
        let amounts = projects.compactMap(\.amount)
        List {
            Section {
                Picker("Sales status", selection:$filter) {
                    ForEach(["Open","Booked","Lost"], id:\.self) { Text($0) }
                }.pickerStyle(.segmented)
                if !projects.isEmpty {
                    VStack(alignment:.leading,spacing:5) {
                        Text(amounts.isEmpty ? "No amounts yet" : amounts.reduce(0,+).price).font(.title.bold())
                        Text("\(projects.count) \(filter.lowercased()) · \(projects.count - amounts.count) unpriced")
                            .foregroundStyle(.secondary).font(.subheadline)
                    }
                }
            }
            if projects.isEmpty {
                ContentUnavailableView("No matching jobs",systemImage:"tray",description:Text("Change the filter or add an inquiry."))
            }
            ForEach(projects) { project in
                NavigationLink { JobDetail(jobID:project.id) } label: {
                    VStack(alignment:.leading,spacing:5) {
                        Text(project["name"]).font(.headline)
                        Text(clients[project["client_id"]] ?? "Unassigned").foregroundStyle(.secondary)
                        HStack {
                            Text(project.statusLabel).foregroundStyle(Color.shopAccent)
                            Spacer()
                            Text(project.amount?.price ?? "Unpriced").monospacedDigit()
                        }.font(.subheadline.weight(.medium))
                        if !project["due_date"].isEmpty && project.booked {
                            Text("Due " + Day.label(project["due_date"])).font(.caption)
                        }
                    }.padding(.vertical,4)
                }
            }
            Section("Team") {
                ForEach(store.rows("members"),id:\.fieldsID) { person in
                    LabeledContent(person["email"], value:person["role"].capitalized)
                }
            }
        }
        .navigationTitle("Jobs")
        .searchable(text:$search,prompt:"Job, number or client")
        .refreshable { await store.refresh() }
        .toolbar { if store.shop.canWrite { Button("New inquiry",systemImage:"plus") { sheet = .add(nil) } } }
    }
}

private extension ShopRow {
    var fieldsID: String { self["user_id"] }
}

struct JobDetail: View {
    @Environment(Workspace.self) private var store
    let jobID: String
    @State private var scheduling = false
    var body: some View {
        List {
            if let project = store.job(jobID) {
                overview(project)
                if store.shop.tier == .full {
                    NavigationLink { SitePhotos(jobID:jobID) } label: { Label("Site photos",systemImage:"photo.on.rectangle") }
                }
                if project.open && (store.shop.canWrite || (store.shop.tier != .free && project.amount != nil)) { sales(project) }
                if store.shop.tier == .full && project.booked { production }
                if store.shop.tier == .pro && project.booked && store.shop.canWrite {
                    let closed = project["stage"] == "Complete"
                    Button(closed ? "Reopen job" : "Mark complete") {
                        Task {
                            do { try await store.update("projects",jobID,["stage":closed ? "Design" : "Complete"],
                                                        matching:["stage":project["stage"]]) }
                            catch { store.error = error.localizedDescription }
                        }
                    }.disabled(store.busy)
                }
                if (project.open && store.shop.canWrite) || store.data.callbacks.contains(where: { $0.projectID == jobID }) {
                    callbacks
                }
                if store.shop.tier != .free && store.rows("activity").contains(where: {
                    $0["project_id"] == jobID && $0["verb"].hasPrefix("estimate_")
                }) { history }
            } else { ContentUnavailableView("Job unavailable",systemImage:"folder.badge.questionmark") }
        }.navigationTitle(store.job(jobID)?["name"] ?? "Job").navigationBarTitleDisplayMode(.inline)
        .refreshable { await store.refresh() }
    }

    private func overview(_ row:ShopRow) -> some View {
        let client = store.rows("clients").first { $0.id == row["client_id"] }
        return Section {
            if let client {
                Text(client["name"]).font(.title3.bold())
                if !client["phone"].isEmpty {
                    if !store.local, let url = phoneURL(client["phone"]) { Link(client["phone"],destination:url) }
                    else { Text(client["phone"]) }
                }
                if !client["address"].isEmpty { Text(client["address"]).textSelection(.enabled) }
            }
            LabeledContent("Status",value:row.statusLabel)
            if store.shop.tier != .free {
                LabeledContent(row.booked ? "Booked" : "Estimate",value:row.amount?.price ?? "Unpriced")
                ForEach(["job_number","priority","start_date","due_date","wood_species","finish","hardware","cabinet_count","square_feet","lead_source"],id:\.self) { field in
                    if !row[field].isEmpty {
                        LabeledContent(field.replacingOccurrences(of:"_",with:" ").capitalized,
                                       value:field.hasSuffix("_date") ? Day.label(row[field]) : row[field])
                    }
                }
            }
            if !row["description"].isEmpty { Text(row["description"]).textSelection(.enabled) }
            if !row["lost_reason"].isEmpty { LabeledContent("Lost reason",value:row["lost_reason"]) }
            if store.shop.canWrite { NavigationLink("Edit details") { ProjectEditor(project:row) } }
        }
    }

    private func sales(_ row:ShopRow) -> some View {
        Section("Next step") {
            if store.shop.canWrite {
                if row["sales_status"] == "new" {
                    Button("Mark contacted") {
                        Task {
                            do { try await store.saveSale(row,action:"contacted") }
                            catch { store.error = error.localizedDescription }
                        }
                    }.disabled(store.busy)
                }
                if store.shop.tier != .free {
                    NavigationLink(row.amount == nil ? "Create estimate" : "Revise estimate") { SaleForm(project:row,action:.estimate) }
                }
                NavigationLink("Mark won") { SaleForm(project:row,action:.win) }
                NavigationLink("Mark lost") { SaleForm(project:row,action:.lose) }
            }
            if let price = row.amount, store.shop.tier != .free {
                ShareLink(item:[store.shop.name,row["name"],"Estimate " + price.price].joined(separator:"\n")) {
                    Label("Share estimate",systemImage:"square.and.arrow.up")
                }
            }
        }
    }

    private var production: some View {
        let deposits = store.rows("invoices").filter { $0["project_id"] == jobID && $0.flag("is_deposit") && $0["status"] == "Paid" }
        let visits = store.rows("schedule_events").filter { $0["project_id"] == jobID && $0["type"] == "Install" && $0["date"] >= Day.key() }
        let changes = store.rows("activity").filter { $0["project_id"] == jobID && $0["verb"] == "change_order" }
        return Section("Shop work") {
            LabeledContent("Deposits paid",value:deposits.isEmpty ? "None logged" : deposits.reduce(Decimal.zero) { $0 + $1.number("amount") }.price)
            if let date = visits.map({ $0["date"] }).min() { LabeledContent("Install",value:Day.label(date)) }
            if !changes.isEmpty {
                let affected = Set(changes.compactMap { $0.object("detail")?["cabinets"] }).sorted().joined(separator:", ")
                Label("Review changes · " + affected,systemImage:"exclamationmark.triangle").foregroundStyle(Color.shopAccent)
            }
            NavigationLink { CabinetRegister(jobID:jobID) } label: { Label("Cabinets & punch list",systemImage:"cabinet") }
            NavigationLink { ChangeLog(jobID:jobID) } label: { Label("Changes & extra costs",systemImage:"doc.badge.plus") }
            NavigationLink { ProductionView(jobID:jobID) } label: { Label("Production & approvals",systemImage:"checklist") }
            NavigationLink { CutView(jobID:jobID) } label: { Label("Cut list",systemImage:"ruler") }
            NavigationLink { PurchaseView(jobID:jobID) } label: { Label("Purchase orders",systemImage:"shippingbox") }
            NavigationLink { ScheduleView(jobID:jobID) } label: { Label("Schedule",systemImage:"calendar") }
            NavigationLink { TimeLogView(jobID:jobID) } label: { Label("Time log",systemImage:"clock") }
            NavigationLink { InvoiceView(jobID:jobID) } label: { Label("Invoices",systemImage:"doc.text") }
            NavigationLink { JobCost(jobID:jobID) } label: { Label("Job costs",systemImage:"dollarsign.circle") }
        }
    }

    private var callbacks: some View {
        let calls = store.data.callbacks.filter { $0.projectID == jobID }
        return Section("Callbacks") {
            ForEach(calls) { call in
                LabeledContent(call.title,value:Day.label(call.date))
                if store.shop.canWrite {
                    Button("Complete callback") {
                        Task {
                            do { try await store.save(.finish(call.id)) }
                            catch { store.error = error.localizedDescription }
                        }
                    }.disabled(store.busy)
                }
            }
            if calls.isEmpty, let inquiry = store.data.inquiries.first(where: { $0.id == jobID }), inquiry.open, store.shop.canWrite {
                Button("Schedule callback") { scheduling = true }.sheet(isPresented:$scheduling) { Editor(inquiry:inquiry) }
            }
        }
    }

    private var history: some View {
        let changes = store.rows("activity").filter { $0["project_id"] == jobID && $0["verb"].hasPrefix("estimate_") }
            .sorted { $0["created_at"] > $1["created_at"] }
        return Section("Estimate history") {
            ForEach(changes) { change in
                if let detail = change.object("detail") {
                    let old = detail["from"].isEmpty ? "" : detail.number("from").price + " → "
                    LabeledContent(Day.label(String(change["created_at"].prefix(10))), value:old + detail.number("to").price)
                }
            }
        }
    }
}

private struct SaleForm: View {
    enum Action: String { case estimate = "Log estimate", win = "Mark won", lose = "Mark lost" }
    @Environment(Workspace.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var project: ShopRow
    let action: Action
    @State private var reason = ""
    @State private var quote: String
    @State private var costs = ["","","","",""]
    @State private var calculate = false
    @State private var error = ""
    private let labels = ["Materials","Hardware","Labor hours","Cost per hour","Markup %"]

    init(project: ShopRow, action: Action) {
        _project = State(initialValue:project)
        self.action = action
        _quote = State(initialValue:project.amount?.formatted(.number.grouping(.never)) ?? "")
    }

    private var conflict: ShopRow? {
        guard let current = store.job(project.id), current["sale_revision"] != project["sale_revision"] else { return nil }
        return current
    }

    private func compare(_ saved: ShopRow) -> some View {
        Section("Latest saved inquiry") {
            Label("Inquiry changed",systemImage:"exclamationmark.triangle").font(.headline)
            Text(saved["name"] + " · " + saved.statusLabel)
            if !saved["description"].isEmpty { Text(saved["description"]).textSelection(.enabled) }
            if store.shop.tier != .free {
                LabeledContent("Saved amount", value:saved.amount?.price ?? "Unpriced")
            }
            if saved.open && saved["client_id"] == project["client_id"] {
                Text("Your draft is still above. Check the saved version before continuing.")
                Button("Keep my draft for review") {
                    project = saved
                    error = ""
                }
                if showAmount {
                    Button("Use saved amount") {
                        project = saved
                        calculate = false
                        quote = saved.amount?.formatted(.number.grouping(.never)) ?? ""
                        error = ""
                    }
                }
            } else { Text("This inquiry is closed or the contact changed. Return to the job to review it.") }
        }
    }

    private var showAmount: Bool { action != .lose && store.shop.tier != .free }
    private var total: Decimal? {
        if !showAmount { return nil }
        if !calculate { return parse(quote) }
        let inputs = costs.compactMap { $0.isEmpty ? 0 : parse($0) }
        return Estimate.total(inputs)
    }
    private func parse(_ text: String) -> Decimal? {
        if ["0","0.0","0.00"].contains(text.replacingOccurrences(of:",",with:".")) { return 0 }
        return OperationValues.amount(text)
    }

    var body: some View {
        Form {
            Section { Text(project["name"]).font(.headline) }
            if action == .lose {
                TextField("Reason for loss (optional)",text:$reason,axis:.vertical)
            } else if showAmount {
                if action == .estimate { Toggle("Calculate from costs",isOn:$calculate) }
                if calculate {
                    Section {
                        ForEach(labels.indices,id:\.self) { index in
                            LabeledContent(labels[index]) {
                                TextField("0",text:$costs[index]).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                                    .accessibilityLabel(labels[index])
                            }
                        }
                    } header: { Text("Estimate worksheet") } footer: { Text("Markup applies to materials, hardware and labor. Only the total goes into estimate history.") }
                } else {
                    TextField("Amount in USD",text:$quote).keyboardType(.decimalPad)
                }
                LabeledContent("Total",value:total?.price ?? "Enter a valid amount")
            }
            if let conflict { compare(conflict) }
            Section {
                Button(action.rawValue) { Task { await save() } }
                    .disabled(store.busy || conflict != nil || (showAmount && total == nil && !(action == .win && quote.isEmpty)) ||
                              (action == .estimate && total == project.amount))
                if !error.isEmpty { Text(error).foregroundStyle(.red) }
            } footer: {
                if action == .estimate { Text("Records an estimate as sent. Share it separately from the job.") }
                else if action == .win { Text("Moves this inquiry into booked work. Any scheduled callbacks stay on your list.") }
            }
        }.navigationTitle(action.rawValue)
    }
    private func save() async {
        do {
            if action == .lose {
                try await store.saveSale(project, action:"lost", reason:reason)
            } else { try await store.sale(project,amount:total,win:action == .win) }
            dismiss()
        } catch { self.error = error.localizedDescription }
    }
}
