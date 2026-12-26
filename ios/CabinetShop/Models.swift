import Foundation

struct Shop: Identifiable, Equatable {
    let id: String
    let name: String
    let canWrite: Bool
    var tier: Tier = .full
}

struct Contact: Identifiable, Codable {
    let id: String
    let name: String
    let phone: String
    let email: String
}

struct Inquiry: Identifiable, Codable {
    let id: String
    let clientID: String
    let name: String
    let notes: String
    var open: Bool = true
}

struct Callback: Identifiable, Codable {
    let id: String
    let projectID: String
    let date: String
    let title: String
}

struct Snapshot: Codable {
    var tables: [String:[ShopRow]]?
    var contacts: [Contact] = []
    var inquiries: [Inquiry] = []
    var callbacks: [Callback] = []
}

struct Draft {
    var clientID: String?
    var name = ""
    var phone = ""
    var email = ""
    var project = ""
    var notes = ""
    var date = ""
    var title = "Call back"
}

enum Day {
    static func key(_ date: Date = Date()) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }
    static var tomorrow: Date { Calendar.current.date(byAdding: .day, value: 1, to: Date())! }
    static func label(_ key: String) -> String {
        if key.isEmpty { return "No date" }
        if key == self.key() { return "Today" }
        if key == self.key(tomorrow) { return "Tomorrow" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.date(from: key)?.formatted(date: .abbreviated, time: .omitted) ?? key
    }
}

extension Snapshot {
    static var sample: Snapshot {
        var sample = Snapshot()
        let rows = [
            ("Ana Reyes", "White oak kitchen", "Confirm island dimensions", -1),
            ("Ben Carter", "Mudroom built-ins", "Review the finish samples", 0),
            ("Jules Martin", "Walnut vanity", "Schedule a field measure", 0),
            ("West End Builders", "Pantry cabinets", "Discuss delivery access", 1),
            ("Rosa Vega", "Library shelving", "Waiting on drawings", 3)
        ]
        for (i, row) in rows.enumerated() {
            let id = String(i)
            sample.contacts.append(Contact(id: id, name: row.0, phone: "713-555-010" + id, email: "shop" + id + "@example.com"))
            sample.inquiries.append(Inquiry(id: id, clientID: id, name: row.1, notes: row.2))
            if i < 4 {
                let due = Calendar.current.date(byAdding: .day, value: row.3, to: Date())!
                sample.callbacks.append(Callback(id: id, projectID: id, date: Day.key(due), title: row.2))
            }
        }
        return sample
    }
}

enum Tier: String {
    case free, pro, full
    init(plan: String, paidThrough: String?) {
        let today = String(Date().ISO8601Format().prefix(10))
        switch plan {
        case "starter", "shop", "scale": self = .full
        case "pro", "max":
            self = (paidThrough ?? "") < today ? .free : plan == "max" ? .full : .pro
        default: self = .free
        }
    }
    var tables: [String] {
        var names = ["clients", "projects", "tasks"]
        if self != .free { names.append("activity") }
        if self == .full {
            names += ["materials","purchase_orders","cut_list_items","schedule_events","invoices",
                      "time_entries","messages","gates","checklist_items"]
        }
        return names
    }
}

struct ShopRow: Identifiable, Codable {
    let fields: [String:Any]
    init(_ fields: [String:Any]) { self.fields = fields }
    var id: String { self["id"] }
    subscript(_ key: String) -> String {
        fields[key] as? String ?? (fields[key] as? NSNumber)?.stringValue ?? ""
    }
    func number(_ key: String) -> Decimal { Decimal(string: self[key], locale: Locale(identifier:"en_US_POSIX")) ?? 0 }
    func flag(_ key: String) -> Bool { fields[key] as? Bool ?? false }
    func array(_ key: String) -> [ShopRow] { (fields[key] as? [[String:Any]] ?? []).map(ShopRow.init) }
    func object(_ key: String) -> ShopRow? { (fields[key] as? [String:Any]).map(ShopRow.init) }
    var booked: Bool { self["sales_status"] == "won" || (self["sales_status"].isEmpty && self["stage"] != "Quote") }
    var open: Bool { !booked && self["sales_status"] != "lost" }
    var amount: Decimal? {
        let key = booked && !self["won_amount"].isEmpty ? "won_amount" : "contract_total"
        return self[key].isEmpty ? nil : number(key)
    }
    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(JSONSerialization.data(withJSONObject: fields))
    }
    init(from decoder: Decoder) throws {
        let bytes = try decoder.singleValueContainer().decode(Data.self)
        guard let dict = try JSONSerialization.jsonObject(with: bytes) as? [String:Any] else { throw CocoaError(.coderInvalidValue) }
        fields = dict
    }
}

extension Snapshot {
    mutating func indexRows() {
        guard let tables else { return }
        contacts = (tables["clients"] ?? []).map { Contact(id:$0.id, name:$0["name"], phone:$0["phone"], email:$0["email"]) }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        inquiries = (tables["projects"] ?? []).map { Inquiry(id:$0.id, clientID:$0["client_id"], name:$0["name"], notes:$0["description"], open:$0.open) }
        callbacks = (tables["tasks"] ?? []).filter {
            $0["kind"] == "callback" && ["open","in_progress"].contains($0["status"]) && !$0["project_id"].isEmpty
        }.map { Callback(id:$0.id, projectID:$0["project_id"], date:$0["due_date"], title:$0["title"]) }.sorted { $0.date < $1.date }
    }
}

enum Estimate {
    // Materials, hardware, hours, hourly cost and markup percent.
    static func total(_ inputs: [Decimal]) -> Decimal? {
        guard inputs.count == 5, inputs.allSatisfy({ $0 >= 0 }),
              (inputs[2] == 0) == (inputs[3] == 0) else { return nil }
        let base = inputs[0] + inputs[1] + inputs[2] * inputs[3]
        guard base > 0 else { return nil }
        var value = base * (1 + inputs[4] / 100)
        var rounded = Decimal.zero
        NSDecimalRound(&rounded,&value,2,.plain)
        return rounded < 10000000000 ? rounded : nil
    }
}
