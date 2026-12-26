import SwiftUI

struct Calls: View {
    @Environment(Workspace.self) private var store
    @Binding var sheet: Panel?
    let today: String
    @State private var filter = "All"

    private var groups: [(String, [Callback])] {
        let calls = store.data.callbacks.sorted { $0.date < $1.date }
        return [
            ("Overdue", calls.filter { !$0.date.isEmpty && $0.date < today }),
            ("Today", calls.filter { $0.date == today }),
            ("Upcoming", calls.filter { $0.date > today }),
            ("Undated", calls.filter { $0.date.isEmpty })
        ].filter { !$0.1.isEmpty || $0.0 != "Undated" }
    }
    private var pending: [Inquiry] {
        let ids = Set(store.data.callbacks.map(\.projectID))
        return store.data.inquiries.filter { $0.open && !ids.contains($0.id) }
    }
    var body: some View {
        let buckets = groups
        let visible = buckets.filter { filter == "All" || filter == $0.0 }.flatMap { $0.1 }
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                ShopHeader(sheet: $sheet, title: "Callbacks")
                ScrollView(.horizontal) {
                    HStack(spacing: 7) {
                        ForEach(["All"] + buckets.map { $0.0 }, id: \.self) { label in
                            Button { filter = label } label: {
                                Text(label).font(.subheadline.weight(.semibold))
                                    .padding(.horizontal, 14).frame(minHeight: 44)
                                    .foregroundStyle(filter == label ? Color(.systemBackground) : Color.primary)
                                    .background(filter == label ? Color.primary : Color(.secondarySystemGroupedBackground), in: Capsule())
                            }.accessibilityAddTraits(filter == label ? .isSelected : [])
                        }
                    }
                }.scrollIndicators(.hidden)
                if let first = visible.first {
                    CallCard(task: first, featured: true, today: today)
                } else {
                    ContentUnavailableView("No calls here", systemImage: "phone.badge.checkmark",
                        description: Text(store.shop.canWrite ? "Use + to add a new inquiry." : "Pull down to refresh."))
                }
                ForEach(buckets, id: \.0) { title, items in
                    let rest = items.filter { $0.id != visible.first?.id }
                    if !rest.isEmpty && (filter == "All" || filter == title) {
                        Text(title).font(.title3.bold())
                        ForEach(rest) { task in
                            CallCard(task: task, featured: false, today: today)
                        }
                    }
                }
                if filter == "All" && !pending.isEmpty {
                    Text("Needs a next step").font(.title3.bold())
                    ForEach(pending) { inquiry in
                        Button { sheet = .schedule(inquiry) } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(store.data.contacts.first { $0.id == inquiry.clientID }?.name ?? "No contact").font(.headline)
                                    Text(inquiry.name).font(.subheadline).foregroundStyle(.secondary)
                                }
                                Spacer()
                                if store.shop.canWrite { Image(systemName: "calendar.badge.plus").font(.title2).foregroundStyle(Color.shopAccent) }
                            }.padding().background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20))
                        }.buttonStyle(.plain).disabled(!store.shop.canWrite || store.busy)
                    }
                }
            }.padding()
        }.background(Color(.systemGroupedBackground)).refreshable { await store.refresh() }
    }
}

private struct CallCard: View {
    @Environment(Workspace.self) private var store
    @State private var showPracticeCall = false
    let task: Callback
    let featured: Bool
    let today: String

    var body: some View {
        let inquiry = store.data.inquiries.first { $0.id == task.projectID }
        let contact = store.data.contacts.first { $0.id == inquiry?.clientID }
        let overdue = !task.date.isEmpty && task.date < today
        let name = contact?.name ?? "No contact"
        VStack(alignment: .leading, spacing: 9) {
            if featured {
                HStack {
                    Label("Next call", systemImage: "phone.arrow.up.right.fill").font(.subheadline.bold())
                    Spacer()
                    Text(overdue ? "Overdue · " + Day.label(task.date) : Day.label(task.date)).font(.caption.bold())
                        .foregroundStyle(overdue ? Color.red : Color.secondary)
                }.padding(.bottom, 4)
            }
            HStack(alignment: .firstTextBaseline) {
                Text(name).font(featured ? .title.bold() : .headline)
                if !featured && task.date != today {
                    Spacer()
                    Text(Day.label(task.date)).font(.caption.bold())
                        .foregroundStyle(overdue ? Color.red : Color.secondary)
                }
            }
            NavigationLink { JobDetail(jobID:task.projectID) } label: {
                Label(inquiry?.name ?? "Inquiry", systemImage:"folder").font(.subheadline.weight(.medium))
            }
            Text(task.title).font(.subheadline).foregroundStyle(.secondary)
            if let notes = inquiry?.notes, !notes.isEmpty && notes != task.title {
                Text(notes).font(.footnote).foregroundStyle(.secondary)
            }
            HStack(spacing: 10) {
                if let phone = phoneURL(contact?.phone ?? "") {
                    if store.local {
                        Button { showPracticeCall = true } label: { callLabel("Practice call") }
                            .accessibilityLabel("Practice call to " + name)
                            .alert("Practice call to " + name, isPresented: $showPracticeCall) {
                                Button("OK") {}
                            } message: {
                                Text("No call was placed. Tap Done to finish the callback, then schedule another under Needs a next step.")
                            }
                    } else {
                        Link(destination: phone) { callLabel("Call") }.accessibilityLabel("Call " + name)
                    }
                }
                if store.shop.canWrite {
                    Button {
                        Task {
                            do { try await store.save(.finish(task.id)) }
                            catch { store.error = error.localizedDescription }
                        }
                    } label: {
                        Label("Done", systemImage: "checkmark").frame(maxWidth: .infinity, minHeight: 44)
                            .background(Color.primary.opacity(0.07), in: Capsule())
                    }.buttonStyle(.plain).accessibilityLabel("Mark " + name + " done").disabled(store.busy)
                }
            }.font(.subheadline.bold()).padding(.top, 5)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(featured ? 20 : 16)
        .background(featured ? Color.honey.opacity(0.17) : Color.clear)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 23))
    }

    private func callLabel(_ title: String) -> some View {
        Label(title, systemImage: "phone.fill")
            .frame(maxWidth: .infinity, minHeight: 44)
            .foregroundStyle(.black).background(Color.honey, in: Capsule())
    }
}
