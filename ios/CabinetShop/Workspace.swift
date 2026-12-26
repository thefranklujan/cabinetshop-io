import SwiftUI

@MainActor @Observable final class Workspace {
    static let practice = Shop(id: "local", name: "Practice shop", canWrite: true)
    private let key: String
    private var remote: Remote?
    private(set) var shop = practice
    private(set) var shops: [Shop] = []
    private(set) var data = Snapshot()
    private(set) var busy = false
    var error: String?
    var local: Bool { remote == nil }

    init(key: String = "practice.v1") { self.key = key; loadPractice() }
    private func loadPractice() {
        data = UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(Snapshot.self, from: $0) } ?? .sample
        if data.tables == nil { data.upgradePractice() }
    }
    func logout() {
        guard !busy else { return }
        remote = nil
        shops = []
        shop = Self.practice
        error = nil
        loadPractice()
    }

    func login(_ email: String, _ password: String) async throws {
        guard !busy else { throw CancellationError() }
        busy = true
        defer { busy = false }
        let api = try await Remote.login(email: email, password: password)
        let memberships = try await api.shops()
        guard let first = memberships.first else {
            throw NSError(domain: "CabinetShop", code: 1, userInfo: [NSLocalizedDescriptionKey: "No active shop found. Check your account on CabinetShop.io."])
        }
        let snapshot = try await api.load(first)
        data = snapshot
        shops = memberships
        remote = api
        shop = first
    }

    func refresh(_ selection: Shop? = nil) async {
        guard !busy, let api = remote else { return }
        busy = true
        defer { busy = false }
        do {
            let current = try await api.shops()
            guard let target = current.first(where: { $0.id == (selection ?? shop).id }) else {
                data = Snapshot()
                shops = current
                throw NSError(domain: "CabinetShop", code: 2, userInfo: [NSLocalizedDescriptionKey: "This shop is no longer available. Sign out or choose another shop."])
            }
            data = try await api.load(target)
            shops = current
            shop = target
        } catch { self.error = error.localizedDescription }
    }

    enum Change { case add(Draft), finish(String), schedule(String, String) }

    func save(_ change: Change) async throws {
        guard !busy, shop.canWrite else { throw CancellationError() }
        busy = true
        defer { busy = false }
        if let api = remote {
            switch change {
            case .add(let draft): try await api.add(draft, shop: shop)
            case .finish(let id): try await api.finish(id, shop: shop)
            case .schedule(let id, let day): try await api.schedule(project: id, date: day, shop: shop)
            }
            // A confirmed write must not be submitted again if the read fails.
            do { data = try await api.load(shop) }
            catch { data = Snapshot(); self.error = "Saved. Pull down to reload your shop." }
            return
        }
        var next = data
        switch change {
        case .add(let draft):
            let client = draft.clientID ?? UUID().uuidString
            if draft.clientID == nil {
                next.addRow("clients", ["id":client,"name":draft.name,"phone":draft.phone,"email":draft.email,"type":"Homeowner"])
            }
            let id = UUID().uuidString
            next.addRow("projects", ["id":id,"name":draft.project,"client_id":client,"description":draft.notes,
                                     "sales_status":"new","stage":"Quote","priority":"Normal"])
            if !draft.date.isEmpty { next.callback(id, draft.date, draft.title) }
        case .finish(let id):
            try next.patch("tasks", id, ["status":"done"], matching:[:])
        case .schedule(let project, let date):
            next.callback(project, date, "Call back")
        }
        try persist(next)
    }

    var userID: String { remote?.userID ?? "practice" }
    func rows(_ name: String) -> [ShopRow] { data.tables?[name] ?? [] }
    var jobs: [ShopRow] { rows("projects").filter(\.booked) }
    func job(_ id: String) -> ShopRow? { rows("projects").first { $0.id == id } }

    private func persist(_ snapshot: Snapshot) throws {
        var next = snapshot
        next.indexRows()
        UserDefaults.standard.set(try JSONEncoder().encode(next), forKey:key)
        data = next
    }

    func insert(_ name: String, _ values: [String:Any]) async throws {
        try await write(name, nil, values, [:])
    }
    func update(_ name: String, _ id: String, _ values: [String:Any], matching: [String:Any] = [:]) async throws {
        try await write(name, id, values, matching)
    }

    private func reload(_ api: Remote) async {
        do { data = try await api.load(shop) }
        catch { data = Snapshot(); self.error = "Saved. Pull down to reload your shop." }
    }

    private func write(_ name: String, _ id: String?, _ values: [String:Any], _ matching: [String:Any]) async throws {
        guard !busy, shop.canWrite, shop.tier.tables.contains(name) else { throw Remote.Failure("Refresh and check your access.") }
        busy = true
        defer { busy = false }
        if let api = remote {
            try await api.write(shop, name, id, values, matching: matching)
            await reload(api)
        } else {
            var next = data
            if let id { try next.patch(name, id, values, matching: matching) }
            else { next.addRow(name, values) }
            try persist(next)
        }
    }

    func sale(_ project: ShopRow, amount: Decimal?, win: Bool) async throws {
        guard !busy, shop.canWrite, let current = job(project.id), current.open,
              current.amount == project.amount, current["sales_status"] == project["sales_status"], win || amount != nil else { throw Remote.Failure("Refresh this inquiry first.") }
        busy = true
        defer { busy = false }
        let gates = win && shop.tier == .full && !rows("gates").contains { $0["project_id"] == project.id }
            ? productionGates(jobID:project.id) : []
        if let api = remote {
            let latest = try await api.load(shop)
            data = latest
            guard let fresh = job(project.id), fresh.open, fresh.amount == project.amount,
                  fresh["sales_status"] == project["sales_status"] else {
                throw Remote.Failure("Someone updated this inquiry. Reopen it to review the changes.")
            }
            if !gates.isEmpty && !rows("gates").contains(where: { $0["project_id"] == project.id }) {
                try await api.seedGates(shop, rows:gates)
            }
            do { try await api.sale(shop, id:project.id, amount:win && amount == fresh.amount ? nil : amount, win:win) }
            catch { await refreshAfterFailure(api); throw error }
            await reload(api)
        } else {
            var next = data
            let value: Any = (amount ?? current.amount) as Any? ?? NSNull()
            var fields: [String:Any] = ["contract_total":value,"sales_status":win ? "won" : "estimate_sent"]
            if win {
                fields["won_at"] = Date().ISO8601Format()
                fields["won_amount"] = value
                if current["stage"] == "Quote" { fields["stage"] = "Design" }
                for gate in gates { next.addRow("gates",gate) }
            } else if current["estimate_sent_at"].isEmpty { fields["estimate_sent_at"] = Day.key() }
            try next.patch("projects", project.id, fields, matching:[:])
            let detail: [String:Any] = win ? ["amount":value] : ["from":current.amount as Any? ?? NSNull(),"to":value]
            next.addRow("activity", ["project_id":project.id,"verb":win ? "sale_won" : current.amount == nil ? "estimate_logged" : "estimate_revised","detail":detail])
            try persist(next)
        }
    }

    private func refreshAfterFailure(_ api: Remote) async {
        if let latest = try? await api.load(shop) { data = latest }
    }
}

private extension Snapshot {
    mutating func addRow(_ table: String, _ values: [String:Any]) {
        let defaults: [String:Any] = ["id":UUID().uuidString, "created_at":Date().ISO8601Format()]
        tables?[table, default:[]].insert(ShopRow(defaults.merging(values) { _, new in new }), at:0)
    }
    mutating func patch(_ table: String, _ id: String, _ values: [String:Any], matching: [String:Any]) throws {
        guard let index = tables?[table]?.firstIndex(where: { $0.id == id }), let row = tables?[table]?[index],
              matching.allSatisfy({ key, value in
                  if value is NSNull { return row[key].isEmpty }
                  if let number = value as? NSNumber { return row.number(key) == number.decimalValue }
                  return row[key] == String(describing:value)
              }) else { throw Remote.Failure("This record changed. Refresh and try again.") }
        tables?[table]?[index] = ShopRow(row.fields.merging(values) { _, new in new })
    }
    mutating func callback(_ id: String, _ date: String, _ title: String) {
        addRow("tasks", ["project_id":id,"due_date":date,"title":title,"kind":"callback","status":"open"])
    }
    mutating func upgradePractice() {
        tables = [:]
        for client in contacts {
            addRow("clients", ["id":client.id,"name":client.name,"phone":client.phone,"email":client.email,"type":"Homeowner"])
        }
        for inquiry in inquiries {
            addRow("projects", ["id":inquiry.id,"client_id":inquiry.clientID,"name":inquiry.name,"description":inquiry.notes,
                                "stage":"Quote","sales_status":inquiry.open ? "new" : "lost","priority":"Normal"])
        }
        for task in callbacks {
            addRow("tasks", ["id":task.id,"project_id":task.projectID,"kind":"callback","status":"open","title":task.title,"due_date":task.date])
        }
        addRow("members", ["user_id":"practice","role":"owner","email":"owner@example.com"])
        addRow("projects", ["id":"demo","client_id":"3","job_number":"1042","name":"Maple kitchen","sales_status":"won","stage":"Design",
            "finish":"Clear satin","wood_species":"Maple","cabinet_count":18,"contract_total":24500,"won_amount":24500,
            "priority":"High","description":"Confirm panel sizes at the refrigerator wall.","due_date":Day.key(Date().addingTimeInterval(21 * 86400))])
        for gate in productionGates(jobID:"demo") { addRow("gates",gate) }
        addRow("materials", ["name":"Maple plywood","category":"Sheet Goods","unit":"sheet","in_stock":3,"reorder_at":5,"cost_per_unit":89])
        indexRows()
    }
}
