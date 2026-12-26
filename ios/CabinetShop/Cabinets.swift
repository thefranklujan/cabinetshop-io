import SwiftUI

// Cabinet and punch items also appear as ordinary optional checks on the web.
struct CabinetRegister: View {
    @Environment(Workspace.self) private var store
    let jobID: String
    @State private var punch = false
    @State private var room = ""
    @State private var tag = ""
    @State private var notes = ""

    private var items: [ShopRow] {
        store.rows("checklist_items").filter {
            $0["project_id"] == jobID && $0["item_key"].hasPrefix(punch ? "punch_" : "cabinet_")
        }.sorted { $0["label"].localizedStandardCompare($1["label"]) == .orderedAscending }
    }
    private var label: String {
        [punch ? "Punch" : "Cabinet",room,tag,notes].map { $0.trimmingCharacters(in:.whitespacesAndNewlines) }
            .filter { !$0.isEmpty }.joined(separator:" · ")
    }
    private var canAdd: Bool {
        !store.busy && !room.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty &&
        !(punch ? notes : tag).trimmingCharacters(in:.whitespacesAndNewlines).isEmpty &&
        !items.contains { $0["label"].caseInsensitiveCompare(label) == .orderedSame }
    }
    var body: some View {
        List {
            Picker("List",selection:$punch) {
                Text("Cabinets").tag(false)
                Text("Punch list").tag(true)
            }.pickerStyle(.segmented).onChange(of:punch) { _,_ in notes = ""; tag = "" }
            if store.shop.canWrite {
                Section {
                    TextField("Room or wall",text:$room)
                    TextField(punch ? "Cabinet ID (optional)" : "Cabinet ID, e.g. B12",text:$tag)
                    TextField(punch ? "What needs fixing?" : "W × H × D, units, door style, notes",text:$notes,axis:.vertical)
                    Button(punch ? "Add punch item" : "Add cabinet") {
                        let fields: [String:Any] = ["project_id":jobID,"label":label,"status":"pending",
                            "item_key":(punch ? "punch_" : "cabinet_") + UUID().uuidString.lowercased(),"required_for_release":false]
                        Task {
                            do { try await store.insert("checklist_items",fields); tag = ""; notes = "" }
                            catch { store.error = error.localizedDescription }
                        }
                    }.disabled(!canAdd)
                }
            }
            Section("\(items.filter { $0["status"] == "pending" }.count) remaining") {
                ForEach(items) { row in
                    let done = row["status"] == "done"
                    Button {
                        Task {
                            do {
                                let changes: [String:Any] = ["status":done ? "pending" : "done",
                                    "done_at":done ? NSNull() as Any : Date().ISO8601Format(),
                                    "done_by":done ? NSNull() as Any : store.userID]
                                try await store.update("checklist_items",row.id,changes,matching:["status":row["status"]])
                            } catch { store.error = error.localizedDescription }
                        }
                    } label: {
                        Label(row["label"],systemImage:done ? "checkmark.circle.fill" : row["status"] == "n_a" ? "minus.circle" : "circle")
                            .strikethrough(done)
                    }.disabled(store.busy || !store.shop.canWrite)
                }
                if !items.isEmpty {
                    ShareLink(item: ([store.job(jobID)?["name"] ?? "Job"] + items.map {
                        "[" + $0["status"] + "] " + $0["label"]
                    }).joined(separator:"\n"))
                }
            }
        }.navigationTitle("Cabinets & punch list").refreshable { await store.refresh() }
    }
}
