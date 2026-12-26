import SwiftUI

struct Editor: View {
    @Environment(Workspace.self) private var store
    @Environment(\.dismiss) private var dismiss
    var contact: Contact? = nil
    var inquiry: Inquiry? = nil
    @State private var draft = Draft()
    @State private var date = Day.tomorrow
    @State private var error = ""

    private var valid: Bool {
        inquiry != nil || ((contact != nil || !draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            && !draft.project.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
    }
    var body: some View {
        NavigationStack {
            Form {
                if let inquiry { Section("Inquiry") { Text(inquiry.name) } }
                else {
                    Section("Contact") {
                        if let contact { Text(contact.name) }
                        else {
                            TextField("Name", text: $draft.name).textContentType(.name)
                            TextField("Phone", text: $draft.phone).keyboardType(.phonePad)
                            TextField("Email", text: $draft.email).keyboardType(.emailAddress).textInputAutocapitalization(.never).autocorrectionDisabled()
                        }
                    }
                    Section("Cabinet work") {
                        TextField("Project", text: $draft.project)
                        TextField("Notes", text: $draft.notes, axis: .vertical)
                    }
                }
                Section {
                    DatePicker("Call back on", selection: $date, displayedComponents: .date)
                    if inquiry == nil { TextField("Next step", text: $draft.title) }
                } footer: { Text(store.local ? "Practice changes stay on this iPhone." : "Saving updates " + store.shop.name + ".") }
                if !error.isEmpty { Text(error).foregroundStyle(.red) }
            }
            .navigationTitle(inquiry == nil ? "New inquiry" : "Schedule callback")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.disabled(store.busy) }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        draft.clientID = contact?.id
                        draft.date = Day.key(date)
                        if draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { draft.title = "Call back" }
                        let change = inquiry.map { Workspace.Change.schedule($0.id, draft.date) } ?? .add(draft)
                        Task {
                            do { try await store.save(change); dismiss() }
                            catch { self.error = error.localizedDescription }
                        }
                    }.disabled(!valid || store.busy)
                }
            }.interactiveDismissDisabled(store.busy)
        }
    }
}

struct SettingsPage: View {
    @Environment(Workspace.self) private var store
    @Binding var sheet: Panel?
    var body: some View {
        Form {
            Section {
                Label(store.shop.name, systemImage: "cabinet.fill").font(.headline)
                if store.local {
                    Button("Sign in to your shop") { sheet = .login }
                    Link("Create a free shop", destination: URL(string: "https://cabinetshop.io/sign-up")!)
                } else {
                    Button("Sign out", role: .destructive) { store.logout() }.disabled(store.busy)
                }
            } footer: {
                Text(store.local ? "Sample data and practice edits stay on this iPhone. Signing in opens your separate online shop." : "Pull down to refresh. Sign in again after closing the app or when your session expires.")
            }
            Section("CabinetShop.io") {
                Link("Support", destination: URL(string: "https://cabinetshop.io/support")!)
                Link("Privacy", destination: URL(string: "https://cabinetshop.io/privacy")!)
            }
        }.navigationTitle("Settings")
    }
}

struct Login: View {
    @Environment(Workspace.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var email = ""
    @State private var password = ""
    @State private var error = ""
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Email", text: $email).textContentType(.username).keyboardType(.emailAddress).textInputAutocapitalization(.never).autocorrectionDisabled()
                    SecureField("Password", text: $password).textContentType(.password)
                } footer: { Text("Use your CabinetShop.io account. Practice records stay separate.") }
                if !error.isEmpty { Text(error).foregroundStyle(.red) }
                Button {
                    Task {
                        do { try await store.login(email, password); dismiss() }
                        catch { self.error = error.localizedDescription }
                    }
                } label: {
                    Text(store.busy ? "Signing in…" : "Sign in").frame(maxWidth: .infinity, minHeight: 44)
                }.disabled(email.isEmpty || password.isEmpty || store.busy)
            }.navigationTitle("Your shop")
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.disabled(store.busy) } }
                .interactiveDismissDisabled(store.busy)
        }
    }
}
