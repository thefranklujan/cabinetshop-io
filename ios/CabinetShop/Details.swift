import SwiftUI

// Retain the original row while editing. A reload must never convert someone else's changes into our patch.
private struct DetailDraft {
    let original: ShopRow
    var changes = [String: String]()

    subscript(_ key: String) -> String {
        get { changes[key] ?? original[key] }
        set { changes[key] = newValue }
    }

    static let contact = ["name", "type", "phone", "email", "address", "notes"]
    static func project(_ tier: Tier) -> [String] {
        var keys = ["name", "client_id", "description"]
        if tier != .free { keys += ["lead_source", "decision_date"] }
        if tier == .full {
            keys += ["job_number", "start_date", "due_date", "priority", "wood_species",
                     "finish", "hardware", "square_feet", "cabinet_count"]
        }
        return keys
    }

    func clean(_ key: String) -> String { self[key].trimmingCharacters(in: .whitespacesAndNewlines) }

    func problem(_ keys: [String]) -> String? {
        if clean("name").isEmpty { return "Enter a name." }
        for key in ["cabinet_count", "square_feet"] where keys.contains(key) && changes[key] != nil {
            let text = clean(key)
            if text.isEmpty { continue }
            if !text.allSatisfy({ $0.isASCII && $0.isNumber }) || Int32(text) == nil {
                return key == "cabinet_count" ? "Enter the cabinet count as a whole number from 0 to 2,147,483,647."
                    : "Enter square feet as a whole number from 0 to 2,147,483,647."
            }
        }
        if keys.contains("start_date"), changes["start_date"] != nil || changes["due_date"] != nil,
           !self["start_date"].isEmpty, !self["due_date"].isEmpty, self["due_date"] < self["start_date"] {
            return "The due date must be on or after the start date."
        }
        if keys.contains("email"), changes["email"] != nil, !clean("email").isEmpty,
           clean("email").range(of: #"^[^@\s]+@[^@\s]+$"#, options: .regularExpression) == nil {
            return "Check the email address."
        }
        return nil
    }

    func patch(_ keys: [String]) -> [String: Any] {
        var fields = [String: Any]()
        for key in keys where changes[key] != nil && self[key] != original[key] {
            let text = clean(key)
            if text == original[key] { continue }
            if text.isEmpty { fields[key] = NSNull() }
            else if key == "cabinet_count" || key == "square_feet" { fields[key] = Int(text) }
            else { fields[key] = text }
        }
        return fields
    }
}

private struct DetailDate: View {
    let label: String
    @Binding var key: String

    private var date: Date {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.date(from: key) ?? Date()
    }

    var body: some View {
        Toggle(label, isOn: Binding(get: { !key.isEmpty }, set: { key = $0 ? Day.key() : "" }))
        if !key.isEmpty {
            DatePicker(label, selection: Binding(get: { date }, set: { key = Day.key($0) }), displayedComponents: .date)
                .datePickerStyle(.compact)
        }
    }
}

private struct DetailSave: ViewModifier {
    @Environment(Workspace.self) private var store
    @Environment(\.dismiss) private var dismiss
    let draft: DetailDraft
    let table: String
    let keys: [String]
    @State private var saving = false
    @State private var failure: String?

    func body(content: Content) -> some View {
        let problem = draft.problem(keys)
        let patch = draft.patch(keys)
        let writable = store.shop.canWrite && !saving && !store.busy
        content
            .disabled(!writable)
            .scrollDismissesKeyboard(.interactively)
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) {
                if let problem {
                    Text(problem).font(.footnote).foregroundStyle(.red).padding().frame(maxWidth: .infinity)
                        .background(.regularMaterial)
                }
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        Task { await save(patch) }
                    }.disabled(!writable || patch.isEmpty || problem != nil)
                }
            }
            .alert("Couldn’t save", isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {
                Button("OK", role: .cancel) {}
            } message: { Text(failure ?? "") }
    }

    private func save(_ patch: [String: Any]) async {
        guard !saving, let current = store.rows(table).first(where: { $0.id == draft.original.id }),
              patch.keys.allSatisfy({ current[$0] == draft.original[$0] }) else {
            failure = "The record changed. Reopen it to see the latest details."
            return
        }
        if let id = patch["client_id"] as? String, !store.rows("clients").contains(where: { $0.id == id }) {
            failure = "Choose a contact from this shop."
            return
        }
        saving = true
        defer { saving = false }
        do {
            // Keep personal contact information and measurement notes out of URL query parameters.
            var matching = [String: Any]()
            for key in ["client_id", "decision_date", "start_date", "due_date", "priority", "cabinet_count", "square_feet"]
                where patch[key] != nil {
                matching[key] = current.fields[key] ?? NSNull()
            }
            try await store.update(table, draft.original.id, patch, matching: matching)
            dismiss()
        } catch { failure = error.localizedDescription }
    }
}

struct ProjectEditor: View {
    @Environment(Workspace.self) private var store
    @State private var draft: DetailDraft

    init(project: ShopRow) { _draft = State(initialValue: DetailDraft(original: project)) }

    var body: some View {
        let tier = store.shop.tier
        let clients = store.rows("clients").sorted { $0["name"].localizedCaseInsensitiveCompare($1["name"]) == .orderedAscending }
        Form {
            Section("Project") {
                TextField("Name", text: $draft["name"])
                Picker("Contact", selection: $draft["client_id"]) {
                    Text("No contact").tag("")
                    if !draft["client_id"].isEmpty && !clients.contains(where: { $0.id == draft["client_id"] }) {
                        Text("Unavailable contact").tag(draft["client_id"])
                    }
                    ForEach(clients) { client in Text(client["name"]).tag(client.id) }
                }
                if tier != .free {
                    LabeledContent("Lead source") {
                        TextField("Website, referral…", text: $draft["lead_source"], axis: .vertical).multilineTextAlignment(.trailing)
                    }
                    DetailDate(label: "Decision date", key: $draft["decision_date"])
                }
            }
            if tier == .full {
                Section("Schedule") {
                    LabeledContent("Job number") {
                        TextField("Optional", text: $draft["job_number"], axis: .vertical).multilineTextAlignment(.trailing).autocorrectionDisabled()
                    }
                    Picker("Priority", selection: Binding(get: { draft["priority"].isEmpty ? "Normal" : draft["priority"] },
                                                         set: { draft["priority"] = $0 })) {
                        ForEach(["Low", "Normal", "High", "Rush"], id: \.self) { Text($0) }
                    }
                    DetailDate(label: "Start date", key: $draft["start_date"])
                    DetailDate(label: "Due date", key: $draft["due_date"])
                }
                Section("Specifications") {
                    LabeledContent("Wood species") {
                        TextField("White oak", text: $draft["wood_species"], axis: .vertical).multilineTextAlignment(.trailing)
                    }
                    LabeledContent("Finish") {
                        TextField("Color and sheen", text: $draft["finish"], axis: .vertical).multilineTextAlignment(.trailing)
                    }
                    LabeledContent("Hardware") {
                        TextField("Hinges, slides and pulls", text: $draft["hardware"], axis: .vertical).multilineTextAlignment(.trailing)
                    }
                    LabeledContent("Cabinet count") {
                        TextField("Optional", text: $draft["cabinet_count"]).keyboardType(.numberPad).multilineTextAlignment(.trailing)
                    }
                    LabeledContent("Square feet") {
                        TextField("Optional", text: $draft["square_feet"]).keyboardType(.numberPad).multilineTextAlignment(.trailing)
                    }
                }
            }
            Section(tier == .full ? "Measurements and notes" : "Request and notes") {
                TextField(tier == .full ? "Room, dimensions, units and site conditions" : "What did the customer ask for?",
                          text: $draft["description"], axis: .vertical).lineLimit(4...16)
            }
        }
        .navigationTitle(draft.original.booked ? "Job details" : "Inquiry details")
        .modifier(DetailSave(draft: draft, table: "projects", keys: DetailDraft.project(tier)))
    }
}

struct ContactEditor: View {
    @State private var draft: DetailDraft

    init(client: ShopRow) { _draft = State(initialValue: DetailDraft(original: client)) }

    var body: some View {
        Form {
            Section("Contact") {
                TextField("Name", text: $draft["name"]).textContentType(.name)
                Picker("Type", selection: Binding(get: { draft["type"].isEmpty ? "Homeowner" : draft["type"] },
                                                 set: { draft["type"] = $0 })) {
                    let types = ["Homeowner", "Designer", "GC", "Builder"]
                    if !draft["type"].isEmpty && !types.contains(draft["type"]) {
                        Text(draft["type"]).tag(draft["type"])
                    }
                    ForEach(types, id: \.self) { Text($0) }
                }
                TextField("Phone", text: $draft["phone"]).textContentType(.telephoneNumber).keyboardType(.phonePad)
                TextField("Email", text: $draft["email"]).textContentType(.emailAddress)
                    .keyboardType(.emailAddress).textInputAutocapitalization(.never).autocorrectionDisabled()
            }
            Section("Address") {
                TextField("Street, city, state and ZIP", text: $draft["address"], axis: .vertical)
                    .textContentType(.fullStreetAddress).lineLimit(2...5)
            }
            Section("Contact notes") {
                TextField("Preferences or access instructions", text: $draft["notes"], axis: .vertical).lineLimit(3...10)
            }
        }
        .navigationTitle("Contact details")
        .modifier(DetailSave(draft: draft, table: "clients", keys: DetailDraft.contact))
    }
}
