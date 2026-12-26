import Foundation

struct Shop: Identifiable, Equatable {
    let id: String
    let name: String
    let canWrite: Bool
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
