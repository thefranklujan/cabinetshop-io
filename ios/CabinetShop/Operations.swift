import Foundation

enum OperationValues {
    static func timestamp(_ value: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.date(from: value) ?? ISO8601DateFormatter().date(from: value)
    }

    static func hours(start: String, end: Date) -> Decimal? {
        guard let date = timestamp(start), end >= date else { return nil }
        let hundredths = (end.timeIntervalSince(date) / 36).rounded()
        guard hundredths <= 999999 else { return nil }
        return Decimal(Int(hundredths)) / 100
    }

    static func amount(_ raw: String, locale: Locale = .current) -> Decimal? {
        let normalized = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: locale.decimalSeparator ?? ".", with: ".")
        guard normalized.range(of: #"^[0-9]{1,10}(\.[0-9]{1,2})?$"#, options: .regularExpression) != nil,
              let amount = Decimal(string: normalized, locale: Locale(identifier: "en_US_POSIX")),
              amount > 0 else { return nil }
        return amount
    }
}

#if !OPERATIONS_TEST
import SwiftUI

private func scoped(_ rows: [ShopRow], to jobID: String?) -> [ShopRow] {
    rows.filter { jobID == nil || $0["project_id"] == jobID }
}

private func localDate(_ key: String) -> Date? {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.dateFormat = "yyyy-MM-dd"
    return formatter.date(from: key)
}

private struct JobLabel: View {
    @Environment(Workspace.self) private var store
    let row: ShopRow
    let link: Bool
    var body: some View {
        if let job = store.job(row["project_id"]) {
            if link {
                NavigationLink { JobDetail(jobID: job.id) } label: {
                    Text(job["name"]).font(.subheadline).foregroundStyle(Color.shopAccent)
                }.buttonStyle(.plain)
            } else { Text(job["name"]).font(.subheadline).foregroundStyle(.secondary) }
        } else { Text("Unavailable job").font(.subheadline).foregroundStyle(.secondary) }
    }
}

struct ScheduleView: View {
    @Environment(Workspace.self) private var store
    let jobID: String?
    @State private var selected = Date()
    @State private var adding = false
    @State private var editing: ShopRow?

    var body: some View {
        let events = scoped(store.rows("schedule_events"), to: jobID).sorted { $0["date"] < $1["date"] }
        let day = Day.key(selected)
        List {
            Section {
                DatePicker("Schedule date", selection: $selected, displayedComponents: .date)
                    .datePickerStyle(.graphical)
                if day != Day.key() { Button("Go to today") { selected = Date() } }
            }
            Section(Day.label(day)) {
                if !events.contains(where: { $0["date"] == day }) {
                    Text("No visits scheduled").foregroundStyle(.secondary)
                }
                visits(events.filter { $0["date"] == day })
            }
            let later = events.filter { $0["date"] > day }
            if !later.isEmpty { Section("Coming up") { visits(later) } }
            let earlier = events.filter { $0["date"] < day }
            if !earlier.isEmpty {
                DisclosureGroup("Earlier visits") { visits(Array(earlier.reversed())) }
            }
        }
        .navigationTitle("Schedule")
        .refreshable { await store.refresh() }
        .toolbar {
            if store.shop.canWrite {
                Button("New visit", systemImage: "plus") { adding = true }
            }
        }
        .sheet(isPresented: $adding) { OperationsForm(kind: .visit, jobID: jobID, date: $selected) }
        .sheet(item: $editing) { row in
            OperationsForm(kind: .visit, jobID: row["project_id"], date: $selected, existing: row)
        }
    }

    private func visits(_ events: [ShopRow]) -> some View {
        ForEach(events) { row in
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text(row["type"]).font(.headline)
                    Spacer()
                    Text(Day.label(row["date"])).font(.subheadline)
                }
                JobLabel(row: row, link: jobID == nil)
                if !row["notes"].isEmpty { Text(row["notes"]) }
                if store.shop.canWrite {
                    Button("Edit visit") { editing = row }.buttonStyle(.borderless)
                }
            }
        }
    }
}

struct TimeLogView: View {
    @Environment(Workspace.self) private var store
    let jobID: String?
    @State private var adding = false
    @State private var stopping: ShopRow?

    var body: some View {
        let entries = scoped(store.rows("time_entries"), to: jobID)
            .sorted { $0["started_at"] > $1["started_at"] }
        let active = entries.filter { $0["ended_at"].isEmpty }
        let logged = entries.filter { !$0["ended_at"].isEmpty }
        let today = logged.filter { OperationValues.timestamp($0["started_at"]).map(Calendar.current.isDateInToday) == true }
        List {
            Section("Completed shifts") {
                LabeledContent("Started today", value: hours(today))
                LabeledContent("All time", value: hours(logged))
            }
            Section("Clocked in") {
                if active.isEmpty { Text("No active shifts").foregroundStyle(.secondary) }
                ForEach(active) { row in
                    VStack(alignment: .leading, spacing: 5) {
                        shift(row)
                        if let start = OperationValues.timestamp(row["started_at"]) {
                            Text(start, style: .timer).monospacedDigit()
                        }
                        if store.shop.canWrite {
                            Button("Clock out") { stopping = row }.buttonStyle(.bordered).disabled(store.busy)
                        }
                    }
                }
            }
            Section("History") {
                ForEach(logged) { row in
                    VStack(alignment: .leading, spacing: 5) {
                        shift(row)
                        Text(hours([row])).font(.headline)
                    }
                }
            }
        }
        .navigationTitle("Time log")
        .refreshable { await store.refresh() }
        .toolbar { if store.shop.canWrite { Button("Clock in") { adding = true } } }
        .sheet(isPresented: $adding) { OperationsForm(kind: .shift, jobID: jobID) }
        .alert("Clock out \(stopping?["worker_name"] ?? "")?", isPresented: Binding(
            get: { stopping != nil }, set: { if !$0 { stopping = nil } }
        ), presenting: stopping) { row in
            Button("Clock out") { Task { await stop(row) } }
            Button("Cancel", role: .cancel) {}
        }
    }

    @ViewBuilder private func shift(_ row: ShopRow) -> some View {
        Text(row["worker_name"] + " · " + row["stage"]).font(.headline)
        JobLabel(row: row, link: jobID == nil)
        if let start = OperationValues.timestamp(row["started_at"]) {
            let end = OperationValues.timestamp(row["ended_at"])
            Text(start.formatted(date: .abbreviated, time: .shortened) +
                 (end.map { " – " + $0.formatted(date: .abbreviated, time: .shortened) } ?? ""))
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private func hours(_ rows: [ShopRow]) -> String {
        let total = rows.reduce(Decimal.zero) { $0 + $1.number("hours") }
        return total.formatted(.number.precision(.fractionLength(2))) + " h"
    }

    private func stop(_ row: ShopRow) async {
        let now = Date()
        guard let hours = OperationValues.hours(start: row["started_at"], end: now) else {
            store.error = "Check this shift’s start time and your device clock."
            return
        }
        do {
            try await store.update("time_entries", row.id, ["ended_at": now.ISO8601Format(), "hours": hours],
                                   matching: ["ended_at": NSNull()])
        } catch { store.error = error.localizedDescription }
    }
}

private let invoiceStatuses = ["Draft", "Sent", "Overdue", "Paid"]

struct InvoiceView: View {
    @Environment(Workspace.self) private var store
    let jobID: String?
    @State private var adding = false
    @State private var changing: ShopRow?

    var body: some View {
        let rows = scoped(store.rows("invoices"), to: jobID).sorted { $0["due_date"] < $1["due_date"] }
        List {
            Section {
                LabeledContent("Outstanding", value: total(rows, ["Sent", "Overdue"])).font(.headline)
                ForEach(invoiceStatuses, id: \.self) { status in
                    LabeledContent(status, value: total(rows, [status]))
                }
            } footer: {
                Text("Outstanding includes Sent and Overdue. Status changes are manual. No emails or payments are sent.")
            }
            Section("Invoices") {
                if rows.isEmpty { Text("No invoices yet").foregroundStyle(.secondary) }
                ForEach(rows) { row in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("#" + row["invoice_number"])
                            if row.flag("is_deposit") { Text("Deposit").foregroundStyle(Color.shopAccent) }
                            Spacer()
                            Text(row.number("amount").formatted(.currency(code: "USD")))
                        }.font(.headline)
                        JobLabel(row: row, link: jobID == nil)
                        if !row["issued_at"].isEmpty { Text("Issued " + Day.label(row["issued_at"])).font(.caption) }
                        if !row["due_date"].isEmpty { Text("Due " + Day.label(row["due_date"])).font(.caption) }
                        if store.shop.canWrite {
                            Button { changing = row } label: {
                                Label(row["status"], systemImage: "chevron.up.chevron.down")
                            }.buttonStyle(.bordered).disabled(store.busy)
                        } else { Text(row["status"]) }
                        let jobName = store.job(row["project_id"])?["name"] ?? ""
                        let description = [store.shop.name, jobName, "Invoice #" + row["invoice_number"],
                            row.flag("is_deposit") ? "Deposit" : "", row["status"],
                            row.number("amount").formatted(.currency(code:"USD")),
                            "Issued " + row["issued_at"], "Due " + row["due_date"]]
                        ShareLink(item:description.filter { !$0.isEmpty }.joined(separator:"\n")) {
                            Label("Share invoice summary",systemImage:"square.and.arrow.up")
                        }.buttonStyle(.borderless)
                    }
                }
            }
        }
        .navigationTitle("Invoices")
        .refreshable { await store.refresh() }
        .toolbar {
            if store.shop.canWrite { Button("New invoice", systemImage: "plus") { adding = true } }
        }
        .sheet(isPresented: $adding) { OperationsForm(kind: .invoice, jobID: jobID) }
        .confirmationDialog("Set status for #\(changing?["invoice_number"] ?? "")", isPresented: Binding(
            get: { changing != nil }, set: { if !$0 { changing = nil } }
        ), titleVisibility: .visible, presenting: changing) { row in
            ForEach(invoiceStatuses.filter { $0 != row["status"] }, id: \.self) { status in
                Button("Mark " + status) {
                    Task {
                        do {
                            try await store.update("invoices", row.id, ["status": status], matching: ["status": row["status"]])
                        } catch { store.error = error.localizedDescription }
                    }
                }
            }
        }
    }

    private func total(_ rows: [ShopRow], _ statuses: [String]) -> String {
        rows.filter { statuses.contains($0["status"]) }.reduce(Decimal.zero) { $0 + $1.number("amount") }
            .formatted(.currency(code: "USD"))
    }
}

private struct OperationsForm: View {
    enum Kind: String { case visit = "New visit", shift = "Clock in", invoice = "New invoice" }
    @Environment(Workspace.self) private var store
    @Environment(\.dismiss) private var dismiss
    let kind: Kind
    let jobID: String?
    @Binding var date: Date
    @State private var existing: ShopRow?
    @State private var project: String
    @State private var day: Date
    @State private var type: String
    @State private var notes: String
    @State private var name = ""
    @State private var stage = ""
    @State private var amount = ""
    @State private var deposit = false
    @State private var status = "Draft"
    @State private var due = Calendar.current.date(byAdding: .day, value: 30, to: Date()) ?? Date()
    @State private var failure = ""
    @State private var saving = false

    init(kind: Kind, jobID: String?, date: Binding<Date> = .constant(Date()), existing: ShopRow? = nil) {
        self.kind = kind
        self.jobID = jobID
        _existing = State(initialValue:existing)
        _date = date
        _project = State(initialValue: jobID ?? "")
        _day = State(initialValue: localDate(existing?["date"] ?? "") ?? date.wrappedValue)
        _type = State(initialValue: existing?["type"] ?? "Install")
        _notes = State(initialValue: existing?["notes"] ?? "")
    }

    private var conflict: ShopRow? {
        guard let existing, let latest = store.rows("schedule_events").first(where:{ $0.id == existing.id }) else { return nil }
        let changed = ["date","type","project_id"].contains { existing[$0] != latest[$0] }
        let staleNotes = notes != existing["notes"] && existing["notes_revision"] != latest["notes_revision"]
        return changed || staleNotes ? latest : nil
    }

    private func compare(_ saved: ShopRow) -> some View {
        Section {
            Label("Visit changed",systemImage:"exclamationmark.triangle").font(.headline)
            Text(saved["type"] + " · " + Day.label(saved["date"]))
            Text(saved["notes"].isEmpty ? "No saved notes" : saved["notes"]).textSelection(.enabled)
            if let original = existing, original["project_id"] == saved["project_id"] {
                Button("Keep my edits for review") {
                    // Rebase only fields the editor actually changed. Saving is a separate action.
                    if notes == original["notes"] { notes = saved["notes"] }
                    if type == original["type"] { type = saved["type"] }
                    if Day.key(day) == original["date"], let updated = localDate(saved["date"]) { day = updated }
                    existing = saved
                    failure = ""
                }
                Button("Use saved visit") {
                    notes = saved["notes"]
                    type = saved["type"]
                    day = localDate(saved["date"]) ?? day
                    existing = saved
                    failure = ""
                }
            } else { Text("The job changed. Copy your notes and reopen this visit.") }
        } header: { Text("Latest saved visit") } footer: {
            Text("Your draft is still above. Review both versions and combine notes before saving.")
        }
    }

    private var trimmed: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var problem: String? {
        guard store.job(project) != nil else {
            return store.jobs.isEmpty ? "Book a job first." : "Choose a job."
        }
        switch kind {
        case .visit: return nil
        case .shift:
            if trimmed.isEmpty { return "Enter a worker’s name." }
            if store.rows("time_entries").contains(where: {
                $0["ended_at"].isEmpty && $0["worker_name"].localizedCaseInsensitiveCompare(trimmed) == .orderedSame
            }) { return "This worker is already clocked in. Use a full name to distinguish workers." }
        case .invoice:
            if trimmed.isEmpty { return "Enter an invoice number." }
            if store.rows("invoices").contains(where: {
                $0["invoice_number"].localizedCaseInsensitiveCompare(trimmed) == .orderedSame
            }) { return "That invoice number is in use." }
            if OperationValues.amount(amount) == nil { return "Enter a positive dollar amount with up to two decimal places." }
            if Day.key(due) < Day.key(day) { return "The due date must be on or after the issue date." }
        }
        return nil
    }

    var body: some View {
        NavigationStack {
            Form {
                if let jobID {
                    LabeledContent("Job", value: store.job(jobID)?["name"] ?? "Unavailable job")
                } else {
                    Picker("Job", selection: $project) {
                        Text("Choose job").tag("")
                        ForEach(store.jobs) { Text($0["name"]).tag($0.id) }
                    }
                }
                Section {
                    switch kind {
                    case .visit:
                        Picker("Visit", selection: $type) {
                            ForEach(["Measure", "Delivery", "Install", "Site Visit", "Punch List"], id: \.self) { Text($0) }
                        }
                        DatePicker("Date", selection: $day, displayedComponents: .date)
                        TextField("Notes", text: $notes, axis: .vertical)
                    case .shift:
                        TextField("Worker name", text: $name).textInputAutocapitalization(.words)
                        Picker("Stage", selection: $stage) {
                            Text(store.job(project)?["stage"] ?? "Current stage").tag("")
                            ForEach(shopStages.filter { $0 != store.job(project)?["stage"] }, id: \.self) { Text($0) }
                        }.onChange(of: project) { stage = "" }
                    case .invoice:
                        TextField("Invoice number", text: $name).autocorrectionDisabled()
                        TextField("Amount (USD)", text: $amount).keyboardType(.decimalPad)
                        Toggle("Deposit", isOn: $deposit)
                        DatePicker("Issued", selection: $day, displayedComponents: .date)
                        DatePicker("Due", selection: $due, displayedComponents: .date)
                        Picker("Status", selection: $status) {
                            ForEach(invoiceStatuses, id: \.self) { Text($0) }
                        }
                        Text("For recordkeeping only. No invoice is sent and no money moves.").font(.footnote)
                    }
                }
                if let conflict { compare(conflict) }
                if let problem { Text(problem).foregroundStyle(.secondary) }
                if !failure.isEmpty { Text(failure).foregroundStyle(.red) }
            }
            .navigationTitle(existing == nil ? kind.rawValue : "Edit visit")
            .navigationBarTitleDisplayMode(.inline)
            .disabled(saving)
            .interactiveDismissDisabled(saving)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.disabled(saving) }
                ToolbarItem(placement: .confirmationAction) {
                    Button(kind == .shift ? "Clock in" : "Save") { Task { await save() } }
                        .disabled(saving || store.busy || !store.shop.canWrite || problem != nil || conflict != nil)
                }
            }
        }
    }

    private func save() async {
        guard !saving, conflict == nil, problem == nil, let job = store.job(project) else { return }
        saving = true
        defer { saving = false }
        do {
            switch kind {
            case .visit:
                let fields = ["project_id": project, "type": type, "date": Day.key(day), "notes": notes]
                if let existing {
                    try await store.saveVisit(existing, type:type, date:Day.key(day), notes:notes)
                } else { try await store.insert("schedule_events", fields) }
                date = day
            case .shift:
                try await store.insert("time_entries", ["project_id": project, "worker_name": trimmed,
                    "stage": stage.isEmpty ? job["stage"] : stage, "started_at": Date().ISO8601Format()])
            case .invoice:
                guard let value = OperationValues.amount(amount) else { return }
                try await store.insert("invoices", ["project_id": project, "invoice_number": trimmed,
                    "amount": value, "is_deposit": deposit, "issued_at": Day.key(day),
                    "due_date": Day.key(due), "status": status])
            }
            dismiss()
        } catch { failure = error.localizedDescription }
    }
}
#endif
