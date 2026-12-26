import SwiftUI

@main
struct CabinetShopApp: App {
    @State private var workspace = Workspace()
    var body: some Scene {
        WindowGroup {
            ShopTabs()
                .id(workspace.shop.id + workspace.shop.tier.rawValue)
                .environment(workspace)
                .tint(.shopAccent)
        }
    }
}

extension Color {
    static let shopAccent = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 1, green: 0.75, blue: 0.3, alpha: 1)
            : UIColor(red: 0.57, green: 0.30, blue: 0.01, alpha: 1)
    })
    static let honey = Color(red: 1, green: 0.71, blue: 0.16)
}

struct ShopTabs: View {
    @Environment(Workspace.self) private var store
    @Environment(\.scenePhase) private var phase
    @State private var tab = 0
    @State private var sheet: Panel?
    @State private var now = Date()

    var body: some View {
        @Bindable var store = store
        TabView(selection: $tab) {
            NavigationStack { Calls(sheet: $sheet, today: Day.key(now)) }
                .tabItem { Label("Callbacks", systemImage: "phone.fill") }
                .badge(store.data.callbacks.filter { !$0.date.isEmpty && $0.date < Day.key(now) }.count)
                .tag(0)
            NavigationStack { Contacts(sheet: $sheet) }
                .tabItem { Label("Contacts", systemImage: "person.2.fill") }.tag(1)
            if store.shop.tier != .free {
                NavigationStack { JobsView(sheet: $sheet) }
                    .tabItem { Label("Jobs", systemImage:"briefcase.fill") }.tag(3)
            }
            if store.shop.tier == .full {
                NavigationStack { ShopFloor() }
                    .tabItem { Label("Shop", systemImage:"hammer.fill") }.tag(4)
            }
            NavigationStack { SettingsPage(sheet: $sheet) }
                .tabItem { Label("Settings", systemImage: "gearshape.fill") }.tag(2)
        }
        .sheet(item: $sheet) { item in
            switch item {
            case .login: Login()
            case .add(let contact): Editor(contact: contact)
            case .schedule(let inquiry): Editor(inquiry: inquiry)
            }
        }
        .alert("Shop update", isPresented: Binding(get: { store.error != nil }, set: { if !$0 { store.error = nil } })) {
            Button("OK") { store.error = nil }
        } message: { Text(store.error ?? "") }
        .onChange(of: phase) { _, phase in
            if phase == .active { now = Date(); Task { await store.refresh() } }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in now = Date() }
    }
}

enum Panel: Identifiable {
    case login, add(Contact?), schedule(Inquiry)
    var id: String {
        switch self {
        case .login: "login"
        case .add(let c): "add" + (c?.id ?? "")
        case .schedule(let item): "schedule" + item.id
        }
    }
}

struct ShopHeader: View {
    @Environment(Workspace.self) private var store
    @Binding var sheet: Panel?
    let title: String
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Menu {
                    if store.local { Button("Sign in to your shop") { sheet = .login } }
                    else {
                        ForEach(store.shops) { shop in
                            Button(shop.name) { Task { await store.refresh(shop) } }
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "cabinet.fill")
                        Text(store.shop.name).lineLimit(1)
                        Image(systemName: "chevron.down").font(.caption2.bold())
                    }.font(.subheadline.weight(.semibold)).frame(minHeight: 32)
                }
                Text(title).font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
            }
            Spacer()
            if store.busy { ProgressView() }
            if store.shop.canWrite {
                Button { sheet = .add(nil) } label: {
                    Image(systemName: "plus").font(.title3.bold()).foregroundStyle(.black)
                        .frame(width: 48, height: 48).background(Color.honey, in: Circle())
                }.accessibilityLabel("Add inquiry")
            }
        }
    }
}

struct Contacts: View {
    @Environment(Workspace.self) private var store
    @Binding var sheet: Panel?
    @State private var query = ""
    var body: some View {
        let contacts = store.data.contacts.filter {
            query.isEmpty || [$0.name, $0.phone, $0.email].contains { $0.localizedCaseInsensitiveContains(query) }
        }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        ScrollView {
            LazyVStack(spacing: 12) {
                ShopHeader(sheet: $sheet, title: "Contacts")
                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("Search contacts", text: $query)
                    if !query.isEmpty { Button("Clear") { query = "" } }
                }.padding(13).background(Color(.secondarySystemGroupedBackground), in: Capsule())
                if contacts.isEmpty { ContentUnavailableView("No contacts", systemImage: "person.2", description: Text(query.isEmpty ? "Add an inquiry to save your first contact." : "Try another name or number.")) }
                ForEach(contacts) { contact in
                    NavigationLink {
                        List {
                            Section {
                                if store.local {
                                    if !contact.phone.isEmpty { Text(verbatim: contact.phone) }
                                    if !contact.email.isEmpty { Text(verbatim: contact.email) }
                                } else {
                                    if let phone = phoneURL(contact.phone) { Link(contact.phone, destination: phone) }
                                    if let email = URL(string: "mailto:" + contact.email), !contact.email.isEmpty { Link(contact.email, destination: email) }
                                }
                                if store.shop.canWrite {
                                    Button("Add inquiry", systemImage: "plus") { sheet = .add(contact) }
                                }
                            }
                            if let client = store.rows("clients").first(where: { $0.id == contact.id }) {
                                Section {
                                    if !client["address"].isEmpty { Text(client["address"]).textSelection(.enabled) }
                                    if !client["notes"].isEmpty { Text(client["notes"]) }
                                    if store.shop.canWrite { NavigationLink("Edit contact") { ContactEditor(client:client) } }
                                }
                            }
                            Section("Inquiries and jobs") {
                                ForEach(store.data.inquiries.filter { $0.clientID == contact.id }) { inquiry in
                                    VStack(alignment: .leading, spacing: 6) {
                                        NavigationLink(inquiry.name) { JobDetail(jobID:inquiry.id) }.bold()
                                        if !inquiry.notes.isEmpty { Text(inquiry.notes).foregroundStyle(.secondary) }
                                        ForEach(store.data.callbacks.filter { $0.projectID == inquiry.id }) { task in
                                            Text(task.title + " · " + Day.label(task.date)).font(.subheadline)
                                        }
                                        if store.shop.canWrite && inquiry.open && !store.data.callbacks.contains(where: { $0.projectID == inquiry.id }) {
                                            Button("Schedule callback") { sheet = .schedule(inquiry) }.buttonStyle(.borderless)
                                        }
                                    }
                                }
                            }
                        }.navigationTitle(contact.name)
                    } label: {
                        HStack(spacing: 14) {
                            Text(String(contact.name.prefix(1)).uppercased()).font(.headline).frame(width: 42, height: 42).background(Color.honey.opacity(0.24), in: Circle())
                            VStack(alignment: .leading) {
                                Text(contact.name).font(.headline)
                                if !contact.phone.isEmpty || !contact.email.isEmpty {
                                    Text(contact.phone.isEmpty ? contact.email : contact.phone).font(.subheadline).foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                        }.padding().background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20))
                    }.buttonStyle(.plain)
                }
            }.padding()
        }.background(Color(.systemGroupedBackground)).refreshable { await store.refresh() }
    }
}

func phoneURL(_ number: String) -> URL? {
    let digits = number.filter { $0.isNumber }
    guard !digits.isEmpty else { return nil }
    return URL(string: "tel:" + (number.hasPrefix("+") ? "+" : "") + digits)
}
