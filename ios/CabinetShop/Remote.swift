import Foundation

/// One in-memory login. Supabase checks the caller's membership on every request.
/// Filter to the selected shop as a user may have access to more than one shop.
final class Remote {
    struct Failure: LocalizedError {
        let message: String
        var errorDescription: String? { message }
        init(_ message: String) { self.message = message }
    }

    private struct Login: Decodable {
        struct User: Decodable { let id: String }
        let access_token: String
        let user: User
    }

    private struct Endpoint {
        let origin: String
        let key: String

        static func configured() throws -> Endpoint {
            #if LOCAL_TEST || (DEBUG && targetEnvironment(simulator))
            let env = ProcessInfo.processInfo.environment
            if env["NEXT_PUBLIC_SUPABASE_URL"] != nil || env["NEXT_PUBLIC_SUPABASE_ANON_KEY"] != nil {
                guard let url = env["NEXT_PUBLIC_SUPABASE_URL"],
                      ["http://127.0.0.1:57421", "http://localhost:57421"].contains(url),
                      let key = env["NEXT_PUBLIC_SUPABASE_ANON_KEY"], !key.isEmpty else {
                    throw Failure("Check the local simulator connection settings.")
                }
                return Endpoint(origin: url, key: key)
            }
            #endif
            #if LOCAL_TEST
            throw Failure("The integration check requires the local Supabase gateway.")
            #else
            // Same public anonymous client key used by cabinetshop.io. Never a service key.
            return Endpoint(origin: "https://ibarpcoigmpnicljeyzu.supabase.co",
                            key: "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImliYXJwY29pZ21wbmljbGpleXp1Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzU2NjMzMjAsImV4cCI6MjA5MTIzOTMyMH0.Eg-iWdIeEefbtEgOXSpBSK6laG4YMMpczA71DUPmngU")
            #endif
        }

        func fetch<T: Decodable>(_ path: String, token: String? = nil, method: String = "GET",
                                 body: Any? = nil) async throws -> T {
            guard let url = URL(string: origin + path) else { throw URLError(.badURL) }
            var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
            request.httpMethod = method
            request.setValue(key, forHTTPHeaderField: "apikey")
            if let token { request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization") }
            if let body {
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                request.setValue("return=representation", forHTTPHeaderField: "Prefer")
                request.httpBody = try JSONSerialization.data(withJSONObject: body)
            }
            let (data, response) = try await Remote.session.data(for: request)
            switch (response as? HTTPURLResponse)?.statusCode ?? 0 {
            case 200..<300:
                if T.self == [ShopRow].self, let records = try JSONSerialization.jsonObject(with:data) as? [[String:Any]],
                   let typed = records.map(ShopRow.init) as? T { return typed }
                return try JSONDecoder().decode(T.self, from: data)
            case 429: throw Failure("Too many attempts. Wait a moment and try again.")
            case 400...403 where token == nil:
                throw Failure("Check your email and password and confirm your email before signing in.")
            case 401: throw Failure("Your session has expired. Sign out and sign back in.")
            case 403: throw Failure("You don’t have access to this action. Refresh your shop.")
            default: throw Failure("Couldn’t confirm the request. Refresh your shop before trying again.")
            }
        }
    }

    private static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = nil
        configuration.httpCookieStorage = nil
        configuration.urlCredentialStorage = nil
        return URLSession(configuration: configuration)
    }()

    private let endpoint: Endpoint
    private let credentials: Login
    private init(_ endpoint: Endpoint, _ credentials: Login) {
        self.endpoint = endpoint
        self.credentials = credentials
    }

    static func login(email: String, password: String) async throws -> Remote {
        let endpoint = try Endpoint.configured()
        let login: Login = try await endpoint.fetch("/auth/v1/token?grant_type=password", method: "POST",
            body: ["email": email.trimmingCharacters(in: .whitespacesAndNewlines), "password": password])
        return Remote(endpoint, login)
    }

    private func rows<T: Decodable>(_ query: String) async throws -> [T] {
        var result = [T]()
        while true {
            try Task.checkCancellation()
            let batch: [T] = try await endpoint.fetch("/rest/v1/" + query + "&limit=250&offset=\(result.count)",
                                                      token: credentials.access_token)
            result.append(contentsOf: batch)
            if batch.count < 250 { return result }
        }
    }

    func shops() async throws -> [Shop] {
        struct Membership: Decodable {
            struct Workspace: Decodable { let id, name, plan: String; let paid_through: String? }
            let role: String
            let workspaces: Workspace?
        }
        let memberships: [Membership] = try await rows(
            "workspace_members?select=role,workspaces(id,name,plan,paid_through)&user_id=eq.\(credentials.user.id)&order=joined_at,workspace_id")
        return memberships.compactMap { member in
            guard let shop = member.workspaces else { return nil }
            return Shop(id: shop.id, name: shop.name, canWrite: ["owner", "admin", "member"].contains(member.role), tier: Tier(plan: shop.plan, paidThrough: shop.paid_through))
        }
    }

    var userID: String { credentials.user.id }

    func load(_ shop: Shop) async throws -> Snapshot {
        var tables = [String:[ShopRow]]()
        try await withThrowingTaskGroup(of: (String,[ShopRow]).self) { group in
            for name in shop.tier.tables {
                group.addTask {
                    let records: [ShopRow] = try await self.rows("\(name)?workspace_id=eq.\(shop.id)&order=id")
                    return (name, records)
                }
            }
            for try await (key, value) in group { tables[key] = value }
        }
        if shop.tier != .free {
            let members: [ShopRow] = try await endpoint.fetch("/rest/v1/rpc/workspace_member_emails",
                token: credentials.access_token, method: "POST", body: ["ws":shop.id])
            tables["members"] = members
        }
        var snapshot = Snapshot(tables: tables)
        snapshot.indexRows()
        return snapshot
    }

    func write(_ shop: Shop, _ table: String, _ id: String?, _ values: [String:Any], matching: [String:Any] = [:]) async throws {
        guard shop.canWrite, shop.tier.tables.contains(table) else { throw Failure("This action is unavailable.") }
        var path = "/rest/v1/" + table + "?select=id"
        var body = values
        body.removeValue(forKey: "workspace_id")
        body.removeValue(forKey: "id")
        if let id {
            path += "&id=eq.\(id)&workspace_id=eq.\(shop.id)"
            for (column, value) in matching {
                let encoded = String(describing:value).addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""
                path += "&" + column + "=" + (value is NSNull ? "is.null" : "eq." + encoded)
            }
        } else { body["workspace_id"] = shop.id }
        let receipt: [ShopRow] = try await endpoint.fetch(path, token: credentials.access_token,
            method: id == nil ? "POST" : "PATCH", body: body)
        guard receipt.count == 1 else { throw Failure("This record changed. Refresh and try again.") }
    }

    func sale(_ shop: Shop, project: ShopRow, action: String, amount: Decimal? = nil,
              reason: String? = nil, gates: [[String:Any]] = [], details: [String:Any] = [:]) async throws {
        guard shop.canWrite, project["workspace_id"] == shop.id else { throw Failure("Check your shop access.") }
        guard UUID(uuidString:project["sale_revision"]) != nil else {
            throw Failure("This shop needs the editing update. Refresh before saving.")
        }
        let body: [String:Any] = [
            "p_workspace":shop.id, "p_project":project.id, "p_revision":project["sale_revision"],
            "p_action":action, "p_amount":amount as Any? ?? NSNull(), "p_sent":Day.key(),
            "p_reason":reason as Any? ?? NSNull(), "p_gates":gates, "p_details":details
        ]
        let saved: UUID? = try await endpoint.fetch("/rest/v1/rpc/save_sale_checked",
            token:credentials.access_token, method:"POST", body:body)
        guard saved != nil else { throw Failure("Someone updated this inquiry or your access changed. Review it before saving.") }
    }

    func add(_ draft: Draft, shop: Shop) async throws {
        guard shop.canWrite else { throw Failure("This shop is read-only.") }
        let payload: [String: Any] = [
            "p_workspace": shop.id, "p_client_id": (draft.clientID as Any?) ?? NSNull(),
            "p_client_name": draft.name, "p_client_email": draft.email, "p_client_phone": draft.phone,
            "p_client_type": "Homeowner", "p_inquiry_name": draft.project, "p_request": draft.notes,
            "p_callback_date": draft.date.isEmpty ? NSNull() as Any : draft.date, "p_callback_title": draft.title
        ]
        let _: UUID = try await endpoint.fetch("/rest/v1/rpc/create_inquiry", token: credentials.access_token,
                                               method: "POST", body: payload)
    }

    private func writeTask(_ shop: Shop, method: String, filter: String = "", body: [String: Any]) async throws {
        struct Receipt: Decodable { let id: String }
        guard shop.canWrite else { throw Failure("This shop is read-only.") }
        let receipt: [Receipt] = try await endpoint.fetch("/rest/v1/tasks?select=id" + filter,
            token: credentials.access_token, method: method, body: body)
        guard receipt.count == 1 else { throw Failure("The callback changed. Refresh your shop.") }
    }

    func finish(_ id: String, shop: Shop) async throws {
        try await writeTask(shop, method: "PATCH",
            filter: "&workspace_id=eq.\(shop.id)&id=eq.\(id)&kind=eq.callback&status=in.(open,in_progress)",
            body: ["status": "done", "done_at": ISO8601DateFormatter().string(from: Date())])
    }

    func schedule(project: String, date: String, shop: Shop) async throws {
        try await writeTask(shop, method: "POST", body: [
            "workspace_id": shop.id, "project_id": project, "kind": "callback", "title": "Call back",
            "due_date": date, "owner_user_id": credentials.user.id
        ])
    }
}
