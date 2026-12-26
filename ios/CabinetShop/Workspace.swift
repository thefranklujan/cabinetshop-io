import SwiftUI

@MainActor @Observable final class Workspace {
    static let practice = Shop(id: "local", name: "Practice shop", canWrite: true)
    private let key = "practice.v1"
    private var remote: Remote?
    private(set) var shop = practice
    private(set) var shops: [Shop] = []
    private(set) var data = Snapshot()
    private(set) var busy = false
    var error: String?
    var local: Bool { remote == nil }

    init() { loadPractice() }
    private func loadPractice() {
        data = UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(Snapshot.self, from: $0) } ?? .sample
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
        switch change {
        case .add(let draft):
            let contactID = draft.clientID ?? UUID().uuidString
            if draft.clientID == nil {
                data.contacts.append(Contact(id: contactID, name: draft.name, phone: draft.phone, email: draft.email))
            }
            let id = UUID().uuidString
            data.inquiries.append(Inquiry(id: id, clientID: contactID, name: draft.project, notes: draft.notes))
            data.callbacks.append(Callback(id: UUID().uuidString, projectID: id, date: draft.date, title: draft.title))
        case .finish(let id):
            data.callbacks.removeAll { $0.id == id }
        case .schedule(let project, let date):
            data.callbacks.append(Callback(id: UUID().uuidString, projectID: project, date: date, title: "Call back"))
        }
        UserDefaults.standard.set(try JSONEncoder().encode(data), forKey: key)
    }
}
