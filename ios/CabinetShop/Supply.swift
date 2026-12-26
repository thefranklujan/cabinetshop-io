import Foundation

private extension String {
    var trimmedSupply: String { trimmingCharacters(in: .whitespacesAndNewlines) }

    func supplyNumber(scale: Int = 2, wholeDigits: Int = 10) -> Decimal? {
        let value = trimmedSupply.replacingOccurrences(of: ",", with: ".")
        let fields = value.split(separator: ".", omittingEmptySubsequences: false)
        guard (1...2).contains(fields.count), !fields.last!.isEmpty,
              fields[0].count <= wholeDigits, fields.count == 1 || fields[1].count <= scale,
              fields.allSatisfy({ $0.allSatisfy { "0123456789".contains($0) } }) else { return nil }
        return Decimal(string: value, locale: Locale(identifier: "en_US_POSIX"))
    }
}

private extension Decimal {
    var dollars: String { formatted(.currency(code: "USD")) }
    var plain: String { NSDecimalNumber(decimal: self).stringValue }
    func roundedSupply(_ places: Int) -> Decimal {
        var input = self, output = Decimal()
        NSDecimalRound(&output, &input, places, .plain)
        return output
    }
}

private struct PurchaseLine: Identifiable {
    let id = UUID()
    var name = ""
    var qty = "1"
    var cost = ""

    var amount: Decimal? {
        guard let quantity = qty.supplyNumber(), quantity > 0, let price = cost.supplyNumber() else { return nil }
        return (quantity * price).roundedSupply(2)
    }

    var fields: [String: Any]? {
        guard !name.trimmedSupply.isEmpty, let quantity = qty.supplyNumber(), quantity > 0, let price = cost.supplyNumber() else { return nil }
        return ["name": name.trimmedSupply, "qty": quantity, "cost": price]
    }
}

private func inches(_ input: String) -> Decimal? {
    var text = input.trimmedSupply
    if text.last == "\"" || text.last == "″" { text.removeLast(); text = text.trimmedSupply }
    if let decimal = text.supplyNumber(scale: 6, wholeDigits: 6) { return decimal > 0 ? decimal : nil }
    let parts = text.replacingOccurrences(of: "-", with: " ").components(separatedBy: " ")
    guard (1...2).contains(parts.count), !parts[0].isEmpty else { return nil }
    let fraction = parts[parts.count - 1].components(separatedBy: "/")
    guard fraction.count == 2, let numerator = fraction[0].supplyNumber(scale: 0, wholeDigits: 2),
          let denominator = fraction[1].supplyNumber(scale: 0, wholeDigits: 2),
          [2, 4, 8, 16, 32, 64].contains(denominator), numerator > 0, numerator < denominator,
          let whole = (parts.count == 2 ? parts[0] : "0").supplyNumber(scale: 0, wholeDigits: 6) else { return nil }
    return whole + numerator / denominator
}

private func dimensionLabel(_ value: Decimal) -> String {
    guard value > 0 else { return "—" }
    let whole = NSDecimalNumber(decimal: value).intValue
    let remainder = value - Decimal(whole)
    if remainder > 0 {
        for denominator in [2, 4, 8, 16, 32, 64] {
            let ticks = remainder * Decimal(denominator)
            if ticks == ticks.roundedSupply(0) {
                return (whole == 0 ? "" : "\(whole) ") + "\(ticks.plain)/\(denominator)″"
            }
        }
    }
    return value.plain + "″"
}

// The web schema stores length/width at scale 2, thickness at scale 3.
// Keep an exact, human-readable cut instruction in the shared part name when necessary.
private let exactMarker = " • Exact L×W×T "
private struct CutSize {
    let exact: [Decimal]
    let stored: [Decimal]
    init?(_ l: String, _ w: String, _ t: String) {
        guard let length = inches(l), let width = inches(w), let thickness = inches(t) else { return nil }
        exact = [length, width, thickness]
        stored = [length.roundedSupply(2), width.roundedSupply(2), thickness.roundedSupply(3)]
        guard stored.allSatisfy({ $0 > 0 }), stored[0] < 1_000_000, stored[1] < 1_000_000, stored[2] < 100_000 else { return nil }
    }
    var label: String { exact.map(dimensionLabel).joined(separator: " × ") }
    var note: String { exact == stored ? "" : exactMarker + label }
}

private func cutDescription(_ part: String, _ stored: [Decimal]) -> (part: String, size: String) {
    let fields = part.components(separatedBy: exactMarker)
    if fields.count == 2 {
        let values = fields[1].components(separatedBy: " × ")
        if values.count == 3, let size = CutSize(values[0], values[1], values[2]), !size.note.isEmpty {
            guard size.stored == stored else { return (part, "Conflicting dimensions — verify before cutting") }
            return (fields[0], size.label)
        }
    }
    return (part, stored.map(dimensionLabel).joined(separator: " × "))
}

#if !SUPPLY_TEST
import SwiftUI

private struct SupplyForm<Content: View>: View {
    @Environment(Workspace.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var failure = ""
    let title: String
    let valid: Bool
    let save: () async throws -> Void
    @ViewBuilder let content: () -> Content

    var body: some View {
        NavigationStack {
            Form { content() }
                .disabled(store.busy)
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .interactiveDismissDisabled(store.busy)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }.disabled(store.busy)
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            Task {
                                do { try await save(); dismiss() }
                                catch { failure = error.localizedDescription }
                            }
                        }.disabled(!valid || store.busy || !store.shop.canWrite)
                    }
                }
                .alert("Couldn’t save", isPresented: Binding(get: { !failure.isEmpty }, set: { if !$0 { failure = "" } })) {
                    Button("OK") { failure = "" }
                } message: { Text(failure) }
        }
    }
}

private func amountField(_ label: String, _ value: Binding<String>) -> some View {
    LabeledContent(label) {
        TextField(label, text: value)
            .multilineTextAlignment(.trailing).keyboardType(.decimalPad)
    }
}

private let stockTypes = ["Sheet Goods", "Hardwood", "Hardware", "Finish", "Edge Banding", "Misc"]
private func lowStock(_ row: ShopRow) -> Bool { row.number("in_stock") <= row.number("reorder_at") }

struct InventoryView: View {
    @Environment(Workspace.self) private var store
    @State private var search = ""
    @State private var category = ""
    @State private var reorder = false
    @State private var adding = false
    @State private var editing: ShopRow?

    var body: some View {
        let all = store.rows("materials")
        let value = all.reduce(Decimal.zero) { $0 + $1.number("cost_per_unit") * $1.number("in_stock") }
        let filtered = all.filter { row in
            (!reorder || lowStock(row)) && (category.isEmpty || row["category"] == category)
                && (search.isEmpty || ["name", "sku", "supplier"].contains { row[$0].localizedCaseInsensitiveContains(search) })
        }.sorted { $0["name"].localizedStandardCompare($1["name"]) == .orderedAscending }
        List {
            Section {
                LabeledContent("Total stock value", value: value.dollars)
                Toggle("Reorder only (\(all.filter(lowStock).count))", isOn: $reorder)
                Picker("Category", selection: $category) {
                    Text("All").tag("")
                    ForEach(stockTypes, id: \.self) { Text($0) }
                }
            }
            Section {
                ForEach(filtered) { row in
                    if store.shop.canWrite {
                        Button { editing = row } label: { stockRow(row) }.tint(.primary)
                    } else { stockRow(row) }
                }
                if filtered.isEmpty { Text(all.isEmpty ? "No materials yet" : "No matching materials").foregroundStyle(.secondary) }
            } footer: {
                if store.shop.canWrite { Text("Tap a material to adjust stock, unit cost or reorder level.") }
            }
        }
        .searchable(text: $search, prompt: "Material, SKU or supplier")
        .navigationTitle("Inventory")
        .toolbar {
            if store.shop.canWrite { Button("Add material", systemImage: "plus") { adding = true } }
        }
        .sheet(isPresented: $adding) { StockForm() }
        .sheet(item: $editing) { StockForm(row: $0) }
    }

    private func stockRow(_ row: ShopRow) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(row["name"]).font(.headline)
            Text([row["sku"], row["category"], row["supplier"]].filter { !$0.isEmpty }.joined(separator: " · "))
                .font(.subheadline).foregroundStyle(.secondary)
            Text("\(row.number("in_stock").plain) \(row["unit"]) on hand · \(row.number("cost_per_unit").dollars) per \(row["unit"])")
            if lowStock(row) {
                Label("Reorder at \(row.number("reorder_at").plain) \(row["unit"])", systemImage: "exclamationmark.triangle")
                    .foregroundStyle(Color.honey)
            }
        }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
    }
}

private struct StockForm: View {
    @Environment(Workspace.self) private var store
    let row: ShopRow?
    @State private var name: String
    @State private var category: String
    @State private var sku: String
    @State private var supplier: String
    @State private var unit: String
    @State private var cost: String
    @State private var count: String
    @State private var threshold: String

    init(row: ShopRow? = nil) {
        self.row = row
        _name = State(initialValue: row?["name"] ?? "")
        _category = State(initialValue: row?["category"] ?? "Sheet Goods")
        _sku = State(initialValue: row?["sku"] ?? "")
        _supplier = State(initialValue: row?["supplier"] ?? "")
        _unit = State(initialValue: row?["unit"] ?? "ea")
        _cost = State(initialValue: row?.number("cost_per_unit").plain ?? "0")
        _count = State(initialValue: row?.number("in_stock").plain ?? "0")
        _threshold = State(initialValue: row?.number("reorder_at").plain ?? "0")
    }

    var body: some View {
        let valid = !name.trimmedSupply.isEmpty && !unit.trimmedSupply.isEmpty
            && [cost, count, threshold].allSatisfy { $0.supplyNumber() != nil }
        SupplyForm(title: row == nil ? "Add material" : "Adjust material", valid: valid, save: save) {
            Section("Material") {
                TextField("Name", text: $name)
                Picker("Category", selection: $category) { ForEach(stockTypes, id: \.self) { Text($0) } }
                TextField("SKU", text: $sku).autocorrectionDisabled()
                TextField("Supplier", text: $supplier)
                LabeledContent("Unit") { TextField("ea, sheet, ft…", text: $unit).multilineTextAlignment(.trailing) }
            }
            Section {
                amountField("Cost per unit ($)", $cost)
                amountField("On hand", $count)
                amountField("Reorder at", $threshold)
            } footer: {
                Text("Enter the full stock count, up to two decimal places. Stock at or below the reorder level is flagged.")
            }
        }
    }

    private func save() async throws {
        guard let price = cost.supplyNumber(), let stock = count.supplyNumber(), let level = threshold.supplyNumber() else { return }
        let fields: [String: Any] = ["name": name.trimmedSupply, "category": category, "sku": sku.trimmedSupply,
            "supplier": supplier.trimmedSupply, "unit": unit.trimmedSupply, "cost_per_unit": price, "in_stock": stock, "reorder_at": level]
        if let row {
            let changes = fields.filter { key, value in
                if let number = value as? Decimal { return row.number(key) != number }
                return row[key] != value as? String
            }
            guard !changes.isEmpty else { return }
            var matching: [String: Any] = [:]
            for key in changes.keys { matching[key] = row.fields[key] ?? NSNull() }
            try await store.update("materials", row.id, changes, matching: matching)
        } else { try await store.insert("materials", fields) }
    }
}

private let purchaseStates = ["Draft", "Sent", "Confirmed", "Received", "Closed"]

struct PurchaseView: View {
    @Environment(Workspace.self) private var store
    let jobID: String?
    @State private var adding = false
    @State private var search = ""

    var body: some View {
        let orders = store.rows("purchase_orders").filter { order in
            (jobID == nil || order["project_id"] == jobID)
                && (search.isEmpty || [order["supplier"], order["po_number"], order["status"]].contains { $0.localizedCaseInsensitiveContains(search) })
        }
        List {
            ForEach(orders) { order in
                NavigationLink { PurchaseDetail(id: order.id) } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(order["supplier"]).font(.headline)
                        Text("\(order["po_number"]) · \(order["status"]) · \(order.number("total").dollars)")
                        if let project = store.job(order["project_id"]) { Text(project["name"]).foregroundStyle(.secondary) }
                        if !order["expected_date"].isEmpty { Text("Expected \(Day.label(order["expected_date"]))").font(.caption) }
                    }
                }
            }
            if orders.isEmpty { Text(search.isEmpty ? "No purchase orders yet" : "No matching orders").foregroundStyle(.secondary) }
        }
        .navigationTitle("Purchase orders")
        .searchable(text: $search, prompt: "Supplier, number or status")
        .toolbar {
            if store.shop.canWrite { Button("Add purchase order", systemImage: "plus") { adding = true } }
        }
        .sheet(isPresented: $adding) { PurchaseForm(jobID: jobID ?? "") }
    }
}

private struct PurchaseDetail: View {
    @Environment(Workspace.self) private var store
    let id: String
    var body: some View {
        List {
            if let order = store.rows("purchase_orders").first(where: { $0.id == id }) {
                Section(order["supplier"]) {
                    LabeledContent("Order", value: order["po_number"])
                    LabeledContent("For", value: store.job(order["project_id"])?["name"] ?? (order["project_id"].isEmpty ? "Stock" : "Project"))
                    LabeledContent("Expected", value: Day.label(order["expected_date"]))
                    if store.shop.canWrite {
                        Menu {
                            ForEach(purchaseStates, id: \.self) { state in
                                Button(state) {
                                    Task {
                                        do {
                                            try await store.update("purchase_orders", id, ["status": state], matching: ["status": order["status"]])
                                        } catch { store.error = error.localizedDescription }
                                    }
                                }.disabled(state == order["status"])
                            }
                        } label: { LabeledContent("Status", value: order["status"]) }.disabled(store.busy)
                    } else { LabeledContent("Status", value: order["status"]) }
                }
                Section {
                    let lines = order.array("items")
                    ForEach(lines.indices, id: \.self) { index in
                        let item = lines[index]
                        let qty = item.number("qty"), cost = item.number("cost")
                        VStack(alignment: .leading) {
                            Text(item["name"]).font(.headline)
                            Text("\(qty.plain) × \(cost.dollars) = \((qty * cost).roundedSupply(2).dollars)")
                        }
                    }
                    if lines.isEmpty { Text("No line items recorded").foregroundStyle(.secondary) }
                    LabeledContent("Total", value: order.number("total").dollars).bold()
                } footer: { Text("Status changes don’t contact suppliers or adjust inventory. Update stock when materials arrive.") }
            } else { Text("Order unavailable") }
        }.navigationTitle("Purchase order")
    }
}

private struct PurchaseForm: View {
    @Environment(Workspace.self) private var store
    @State var jobID: String
    @State private var number = "PO-" + String(UUID().uuidString.prefix(8))
    @State private var supplier = ""
    @State private var hasDate = false
    @State private var date = Day.tomorrow
    @State private var lines = [PurchaseLine()]

    private var total: Decimal { lines.compactMap(\.amount).reduce(0, +) }
    private var duplicate: Bool {
        store.rows("purchase_orders").contains { $0["po_number"].caseInsensitiveCompare(number.trimmedSupply) == .orderedSame }
    }

    var body: some View {
        let valid = !supplier.trimmedSupply.isEmpty && !number.trimmedSupply.isEmpty && !duplicate
            && !lines.isEmpty && lines.allSatisfy { $0.fields != nil } && total < 10_000_000_000
        SupplyForm(title: "New purchase order", valid: valid, save: save) {
            Section("Draft") {
                TextField("PO number", text: $number).autocorrectionDisabled()
                if duplicate { Text("Order number already in use").foregroundStyle(.red) }
                TextField("Supplier", text: $supplier)
                Picker("For", selection: $jobID) {
                    Text("Stock").tag("")
                    ForEach(store.jobs) { Text($0["name"]).tag($0.id) }
                }
                Toggle("Expected delivery", isOn: $hasDate)
                if hasDate { DatePicker("Expected", selection: $date, displayedComponents: .date) }
            }
            ForEach($lines) { $line in
                Section {
                    TextField("Item and unit", text: $line.name)
                    amountField("Quantity", $line.qty)
                    amountField("Unit cost ($)", $line.cost)
                    if let amount = line.amount { LabeledContent("Subtotal", value: amount.dollars) }
                    if lines.count > 1 {
                        Button("Remove line", role: .destructive) { lines.removeAll { $0.id == line.id } }
                    }
                }
            }
            Section {
                Button("Add line", systemImage: "plus") { lines.append(PurchaseLine()) }
                if !store.rows("materials").isEmpty {
                    Menu("Choose from inventory") {
                        ForEach(store.rows("materials")) { row in
                            Button(row["name"]) {
                                let item = PurchaseLine(name: "\(row["name"]) (\(row["unit"]))", cost: row.number("cost_per_unit").plain)
                                if let last = lines.last, last.name.isEmpty && last.cost.isEmpty && last.qty == "1" {
                                    lines[lines.count - 1] = item
                                } else { lines.append(item) }
                                if supplier.isEmpty { supplier = row["supplier"] }
                            }
                        }
                    }
                }
                LabeledContent("Total", value: lines.allSatisfy({ $0.amount != nil }) ? total.dollars : "—").bold()
            } footer: { Text("Use positive quantities and costs of zero or more, up to two decimal places. Saving creates a draft in your shop.") }
        }
    }

    private func save() async throws {
        var fields: [String: Any] = ["po_number": number.trimmedSupply, "supplier": supplier.trimmedSupply,
                                    "status": "Draft", "items": lines.compactMap(\.fields), "total": total]
        if !jobID.isEmpty { fields["project_id"] = jobID }
        if hasDate { fields["expected_date"] = Day.key(date) }
        try await store.insert("purchase_orders", fields)
    }
}

// Standard fractional tape marks, through 1/64 inch. Never round an entered dimension.
private func cutDescription(_ row: ShopRow) -> (part: String, size: String) {
    cutDescription(row["part"], ["length", "width", "thickness"].map { row.number($0) })
}

struct CutView: View {
    @Environment(Workspace.self) private var store
    let jobID: String
    @State private var adding = false
    @State private var pendingOnly = false

    var body: some View {
        let rows = store.rows("cut_list_items").filter { $0["project_id"] == jobID }
        let finished = rows.filter { $0.flag("done") }.reduce(Decimal.zero) { $0 + $1.number("qty") }
        let pieces = rows.reduce(Decimal.zero) { $0 + $1.number("qty") }
        List {
            Section(store.job(jobID)?["name"] ?? "Job") {
                LabeledContent("Pieces cut", value: "\(finished.plain) of \(pieces.plain)")
                Toggle("Remaining only", isOn: $pendingOnly)
            }
            Section("Length × width × thickness") {
                ForEach(rows.filter { !pendingOnly || !$0.flag("done") }) { row in
                    Button { toggle(row) } label: {
                        HStack(spacing: 12) {
                            Image(systemName: row.flag("done") ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(Color.shopAccent).font(.title2)
                            VStack(alignment: .leading, spacing: 4) {
                                Text("\(row.number("qty").plain) × \(cutDescription(row).part)").font(.headline)
                                Text(row["material"]).foregroundStyle(.secondary)
                                Text(cutDescription(row).size).monospacedDigit()
                            }
                        }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                    }.buttonStyle(.plain).disabled(store.busy || !store.shop.canWrite)
                        .accessibilityValue(row.flag("done") ? "Cut" : "Remaining")
                }
                if rows.isEmpty { Text("No parts yet").foregroundStyle(.secondary) }
                else if pendingOnly && finished == pieces { Text("All pieces cut") }
            }
        }
        .navigationTitle("Cut list")
        .toolbar {
            if !rows.isEmpty { ShareLink(item: export(rows)) { Label("Share full cut list", systemImage: "square.and.arrow.up") } }
            if store.shop.canWrite { Button("Add part", systemImage: "plus") { adding = true } }
        }
        .sheet(isPresented: $adding) { CutForm(jobID: jobID) }
    }

    private func toggle(_ row: ShopRow) {
        Task {
            do {
                try await store.update("cut_list_items", row.id, ["done": !row.flag("done")],
                                       matching: ["project_id": jobID, "done": row.flag("done")])
            } catch { store.error = error.localizedDescription }
        }
    }

    private func export(_ rows: [ShopRow]) -> String {
        let job = store.job(jobID)?["name"] ?? "Job"
        let details = rows.map { row in
            let mark = row.flag("done") ? "[Cut]" : "[Open]"
            return "\(mark) \(row.number("qty").plain) × \(cutDescription(row).part) · \(row["material"]) · \(cutDescription(row).size)"
        }
        return (["\(job) • Cut list", "Length × width × thickness (inches)"] + details).joined(separator: "\n")
    }
}

private struct CutForm: View {
    @Environment(Workspace.self) private var store
    let jobID: String
    @State private var part = ""
    @State private var material = ""
    @State private var quantity = "1"
    @State private var length = ""
    @State private var width = ""
    @State private var thickness = ""

    private var fields: [String: Any]? {
        guard !part.trimmedSupply.isEmpty, !material.trimmedSupply.isEmpty,
              let qty = Int32(quantity.trimmedSupply), qty > 0,
              !part.contains(exactMarker), let size = CutSize(length, width, thickness) else { return nil }
        return ["project_id": jobID, "part": part.trimmedSupply + size.note, "material": material.trimmedSupply,
                "qty": Int(qty), "length": size.stored[0], "width": size.stored[1], "thickness": size.stored[2], "done": false]
    }

    var body: some View {
        SupplyForm(title: "Add part", valid: fields != nil, save: {
            if let fields { try await store.insert("cut_list_items", fields) }
        }) {
            Section("Part") {
                TextField("Part name", text: $part)
                TextField("Material", text: $material)
                if !store.rows("materials").isEmpty {
                    Menu("Choose from inventory") {
                        ForEach(store.rows("materials")) { row in Button(row["name"]) { material = row["name"] } }
                    }
                }
                LabeledContent("Pieces") {
                    TextField("Quantity", text: $quantity).keyboardType(.numberPad).multilineTextAlignment(.trailing)
                }
            }
            Section {
                measurement("Length", $length)
                measurement("Width", $width)
                measurement("Thickness", $thickness)
                if let size = CutSize(length, width, thickness) {
                    Text(size.label).bold()
                    if !size.note.isEmpty {
                        Text("The web table rounds these sizes. Saving adds the exact dimensions to the part name. Cut from that note, never the rounded columns.")
                            .foregroundStyle(Color.honey)
                    }
                } else if !length.isEmpty && !width.isEmpty && !thickness.isEmpty {
                    Text("Check each dimension. Use positive inches and standard tape fractions.").foregroundStyle(.red)
                }
            } header: { Text("Inches") }
              footer: { Text("Enter inches like 24, 12.5, 3/4 or 12 3/8. Fractions use halves through 64ths.") }
        }
    }

    private func measurement(_ label: String, _ binding: Binding<String>) -> some View {
        LabeledContent(label) {
            TextField(label, text: binding).keyboardType(.numbersAndPunctuation).multilineTextAlignment(.trailing)
                .autocorrectionDisabled()
        }
    }
}
#endif
