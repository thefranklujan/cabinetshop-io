import SwiftUI

struct JobAdjustments {
    let entries: [ShopRow]
    let changes: Decimal
    let costs: Decimal

    init(jobID: String, activity: [ShopRow]) {
        let records = activity.filter {
            $0["project_id"] == jobID && ["change_order", "extra_cost"].contains($0["verb"])
        }
        func total(_ verb: String) -> Decimal {
            records.filter { $0["verb"] == verb }.reduce(Decimal.zero) {
                $0 + ($1.object("detail")?.number("amount") ?? 0)
            }
        }
        entries = records.sorted { $0["created_at"] > $1["created_at"] }
        changes = total("change_order")
        costs = total("extra_cost")
    }

    static func amount(_ text: String, subtract: Bool, allowZero: Bool, locale: Locale = .current) -> Decimal? {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: locale.decimalSeparator ?? ".", with: ".")
        if allowZero && value.range(of: #"^0{1,10}(\.0{1,2})?$"#, options: .regularExpression) != nil { return 0 }
        guard let amount = OperationValues.amount(value, locale: locale) else { return nil }
        return subtract ? -amount : amount
    }
}

private enum RecordKind: String, Identifiable {
    case change = "change_order", cost = "extra_cost"
    var id: String { rawValue }
    var title: String { self == .change ? "Change order" : "Extra cost" }
}

struct ChangeLog: View {
    @Environment(Workspace.self) private var store
    let jobID: String
    @State private var adding: RecordKind?

    var body: some View {
        let log = JobAdjustments(jobID: jobID, activity: store.rows("activity"))
        List {
            if let job = store.job(jobID) {
                Section(job["name"]) {
                    LabeledContent("Approved changes", value: log.changes.formatted(.currency(code: "USD")))
                    LabeledContent("Extra costs", value: log.costs.formatted(.currency(code: "USD")))
                }
                if store.shop.canWrite {
                    Section {
                        Button("Log change order", systemImage: "doc.badge.plus") { adding = .change }
                        Button("Log extra cost", systemImage: "plus.circle") { adding = .cost }
                    } footer: {
                        Text("Entries are permanent. To correct one, log the opposite amount in the same category and reference the original. Then enter the corrected details.")
                    }
                }
                Section("History") {
                    if log.entries.isEmpty { Text("No changes or extra costs").foregroundStyle(.secondary) }
                    ForEach(log.entries) { row in
                        if let detail = row.object("detail") {
                            VStack(alignment: .leading, spacing: 5) {
                                HStack {
                                    Text(detail["category"])
                                    Spacer()
                                    Text(detail.number("amount").formatted(.currency(code: "USD")))
                                }.font(.headline)
                                Text(detail["scope"])
                                if !detail["cabinets"].isEmpty { Text("Cabinets · " + detail["cabinets"]) }
                                if !detail["reference"].isEmpty { Text("Reference · " + detail["reference"]) }
                                if let date = OperationValues.timestamp(row["created_at"]) {
                                    Text(date.formatted()).font(.caption).foregroundStyle(.secondary)
                                }
                            }.textSelection(.enabled)
                        }
                    }
                }
            } else { ContentUnavailableView("Job unavailable", systemImage: "hammer") }
        }
        .navigationTitle("Changes & costs")
        .refreshable { await store.refresh() }
        .sheet(item: $adding) { kind in
            RecordForm(jobID: jobID, kind: kind)
        }
    }
}

private struct RecordForm: View {
    @Environment(Workspace.self) private var store
    @Environment(\.dismiss) private var dismiss
    let jobID: String
    let kind: RecordKind
    @State private var category = "Waste"
    @State private var scope = ""
    @State private var cabinets = ""
    @State private var reference = ""
    @State private var amount = ""
    @State private var subtract = false
    @State private var confirm = false
    @State private var saving = false
    @State private var failure = ""

    private var change: Bool { kind == .change }
    private var signedAmount: Decimal? {
        JobAdjustments.amount(amount, subtract: subtract, allowZero: change)
    }
    private var detail: [String: String]? {
        let description = scope.trimmingCharacters(in: .whitespacesAndNewlines)
        let affected = cabinets.trimmingCharacters(in: .whitespacesAndNewlines)
        let source = reference.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let signedAmount, !description.isEmpty, !change || (!affected.isEmpty && !source.isEmpty) else { return nil }
        return ["category": change ? kind.title : category, "scope": description, "cabinets": affected,
                "reference": source, "amount": NSDecimalNumber(decimal: signedAmount).stringValue]
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text(store.job(jobID)?["name"] ?? "Unavailable job").font(.headline)
                    if !change {
                        Picker("Category", selection: $category) {
                            ForEach(["Waste", "Rework", "Other"], id: \.self) { Text($0) }
                        }
                    }
                    TextField(change ? "Approved scope" : "Describe the cost", text: $scope, axis: .vertical)
                    TextField(change ? "Affected cabinets or entire job" : "Affected cabinets (optional)", text: $cabinets)
                    TextField(change ? "Written approval reference" : "Receipt or reference (optional)", text: $reference, axis: .vertical)
                } footer: {
                    Text(change
                         ? "Use an existing written authorization, such as a signed change number or dated email. This log does not request approval or issue an invoice."
                         : "Only record costs outside job purchase orders and time logs. A correction should identify the original entry.")
                }
                Section {
                    Picker("Direction", selection: $subtract) {
                        Text(change ? "Increase" : "Add cost").tag(false)
                        Text(change ? "Decrease" : "Credit").tag(true)
                    }.pickerStyle(.segmented)
                    TextField("Amount (USD)", text: $amount).keyboardType(.decimalPad)
                    if let signedAmount {
                        LabeledContent(change ? "Price change" : "Cost change", value: signedAmount.formatted(.currency(code: "USD")))
                    } else if !amount.isEmpty {
                        Text("Use the direction above and enter a positive amount with up to two decimal places.").foregroundStyle(.red)
                    }
                } footer: {
                    if change { Text("Enter only the price difference. Use 0 for a scope change with no price impact. The original booked price stays unchanged.") }
                }
                if !failure.isEmpty { Text(failure).foregroundStyle(.red) }
            }
            .navigationTitle(kind.title)
            .navigationBarTitleDisplayMode(.inline)
            .disabled(saving)
            .interactiveDismissDisabled(saving)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.disabled(saving) }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Review") { confirm = true }
                        .disabled(detail == nil || saving || store.busy || !store.shop.canWrite || store.job(jobID) == nil)
                }
            }
            .confirmationDialog("Log this permanent entry?", isPresented: $confirm, titleVisibility: .visible) {
                Button(change ? "Confirm written approval and log" : "Confirm and log cost") {
                    Task { await save() }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                if let signedAmount {
                    Text((change ? kind.title : category) + " · " + signedAmount.formatted(.currency(code: "USD")) +
                         "\n" + scope + "\n" + cabinets + "\n" + reference)
                }
            }
        }
    }

    private func save() async {
        guard !saving, let detail, store.job(jobID) != nil else { return }
        saving = true
        defer { saving = false }
        do {
            try await store.insert("activity", ["project_id": jobID, "actor_user_id": store.userID,
                                               "verb": kind.rawValue, "detail": detail])
            dismiss()
        } catch { failure = error.localizedDescription }
    }
}
