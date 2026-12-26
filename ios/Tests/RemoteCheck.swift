#if !LOCAL_TEST
#error("Compile this check with -D LOCAL_TEST so there is no production endpoint.")
#endif
import Foundation

// From the repository root with the isolated local stack running:
// swiftc -D LOCAL_TEST ios/CabinetShop/{Models,Remote}.swift ios/Tests/RemoteCheck.swift -o /tmp/cabinetshop-check
// (set -a; source supabase/.temp/cabinetshop-local/app.env; /tmp/cabinetshop-check)
@main
struct RemoteCheck {
    static func main() async {
        do {
            try await run()
        } catch {
            print("FAIL", error.localizedDescription)
            exit(1)
        }
    }

    static func run() async throws {
        let env = ProcessInfo.processInfo.environment
        guard ["http://127.0.0.1:57421", "http://localhost:57421"].contains(env["NEXT_PUBLIC_SUPABASE_URL"] ?? ""),
              !(env["NEXT_PUBLIC_SUPABASE_ANON_KEY"] ?? "").isEmpty else {
            throw Remote.Failure("Local gateway URL and anonymous key required.")
        }

        let email = "ios-\(UUID().uuidString.lowercased())@example.com"
        let password = UUID().uuidString
        // Use the repo's existing local GoTrue and Mailpit helpers. Neither contacts the public service.
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = ["python3", "-I", "-c", """
        import os
        __file__ = 'supabase/.temp/cabinetshop-local/smoke.py'
        exec(open(__file__).read().split('run_id = secrets.token_hex(6)')[0])
        email = os.environ['LOCAL_CHECK_EMAIL']
        api('POST', '/auth/v1/signup', {'email': email, 'password': os.environ['LOCAL_CHECK_PASSWORD'],
                                        'data': {'shop_name': 'Local iPhone check'}})
        confirm_local_email(email)
        """]
        process.environment = ["PATH": env["PATH"] ?? "/usr/bin", "LOCAL_CHECK_EMAIL": email, "LOCAL_CHECK_PASSWORD": password]
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw Remote.Failure("Local fixture creation failed.") }

        let remote = try await Remote.login(email: email, password: password)
        let shops = try await remote.shops()
        guard shops.count == 1, let shop = shops.first, shop.name == "Local iPhone check", shop.canWrite else {
            throw Remote.Failure("Expected one writable shop.")
        }
        let empty = try await remote.load(shop)
        guard empty.contacts.isEmpty, empty.callbacks.isEmpty, empty.inquiries.isEmpty else {
            throw Remote.Failure("New shop must start empty.")
        }
        print("PASS local email confirmation, login, shop and empty data")

        let draft = Draft(name: "Test Owner", phone: "713-555-0188", email: "project@example.com",
                          project: "Vanity", notes: "Oak", date: Day.key(), title: "Confirm finish")
        try await remote.add(draft, shop: shop)
        let added = try await remote.load(shop)
        guard added.contacts.count == 1, let client = added.contacts.first, client.name == draft.name,
              client.phone == draft.phone, client.email == draft.email,
              added.inquiries.count == 1, let inquiry = added.inquiries.first, inquiry.open, inquiry.clientID == client.id,
              inquiry.name == draft.project, inquiry.notes == draft.notes,
              added.callbacks.count == 1, let call = added.callbacks.first, call.projectID == inquiry.id,
              call.title == draft.title, call.date == draft.date else { throw Remote.Failure("Inquiry did not round-trip.") }
        print("PASS create and reload contact, inquiry and callback")

        try await remote.finish(call.id, shop: shop)
        let done = try await remote.load(shop)
        guard done.callbacks.isEmpty, done.inquiries.first?.open == true else {
            throw Remote.Failure("Completion should leave an open inquiry.")
        }
        let tomorrow = Day.key(Day.tomorrow)
        try await remote.schedule(project: inquiry.id, date: tomorrow, shop: shop)
        try await remote.add(Draft(clientID: client.id, project: "Pantry"), shop: shop)
        let fresh = try await Remote.login(email: email, password: password)
        let saved = try await fresh.load(shop)
        guard saved.contacts.count == 1, saved.inquiries.count == 2, saved.callbacks.count == 1,
              let next = saved.callbacks.first, next.id != call.id, next.projectID == inquiry.id, next.date == tomorrow else {
            throw Remote.Failure("New session did not restore scheduled work.")
        }
        print("PASS completion, next day scheduling, existing contact, undated inquiry and new session reload")
    }
}
