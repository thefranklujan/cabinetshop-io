#if LOCAL_TEST
// swiftc -D LOCAL_TEST -D PRODUCTION_TEST ios/CabinetShop/{Models,Remote,Workspace,Production}.swift ios/Tests/PracticeTests.swift -o /tmp/cabinet-practice
import Foundation

@main
struct PracticeTests {
    @MainActor static func main() async throws {
        precondition(Estimate.total([0,0,0,0,25]) == nil)
        precondition(Estimate.total([10,20,1,0,25]) == nil)
        precondition(Estimate.total([100,25,2,40,10]) == Decimal(22550)/100)
        precondition(Estimate.total([Decimal(1)/100,0,0,0,50]) == Decimal(2)/100)
        let key = "test." + UUID().uuidString
        defer { UserDefaults.standard.removeObject(forKey:key) }
        var original = Snapshot.sample
        original.callbacks.removeFirst()
        UserDefaults.standard.set(try JSONEncoder().encode(original), forKey:key)
        let store = Workspace(key:key)
        precondition(store.rows("projects").count == 6 && store.data.callbacks.count == 3)
        precondition(store.jobs.count == 1 && store.jobs.first?.amount == 24500)
        let draft = Draft(name:"Test", project:"Desk", date:Day.key())
        try await store.save(.add(draft))
        let desk = store.rows("projects").first { $0["name"] == "Desk" }!
        precondition(desk.open && desk.amount == nil)
        let callback = store.data.callbacks.first { $0.projectID == desk.id }!
        try await store.save(.finish(callback.id))
        try await store.sale(desk, amount:0, win:false)
        precondition(store.job(desk.id)?.amount == 0)
        let price = Decimal(991199) / 100
        try await store.sale(store.job(desk.id)!, amount:price, win:false)
        let quote = store.job(desk.id)!
        try await store.sale(quote, amount:price, win:true)
        do { try await store.sale(quote, amount:price, win:true); fatalError("Repeated win") }
        catch is Remote.Failure {}
        try await store.insert("purchase_orders",["items":[["name":"Hinges","cost":Decimal(475)/100,"qty":4]],"project_id":desk.id])
        let restored = Workspace(key:key)
        precondition(restored.jobs.count == 2 && restored.job(desk.id)?.amount == price)
        precondition(restored.rows("activity").count == 3 && restored.rows("gates").count == 18)
        precondition(restored.rows("purchase_orders")[0].array("items")[0].number("cost") == Decimal(475)/100)
        precondition(restored.data.callbacks.count == 3 && restored.data.contacts.count == 6)
        try await restored.insert("schedule_events",["project_id":desk.id,"type":"Install","date":Day.key()])
        let originalVisit = restored.rows("schedule_events")[0]
        try await restored.saveVisit(originalVisit,type:"Install",date:Day.key(),notes:"Recheck widths")
        do { try await restored.saveVisit(originalVisit,type:"Measure",date:Day.key(),notes:"Stale"); fatalError("Lost visit edit") }
        catch is Remote.Failure {}
        let edited = Workspace(key:key).rows("schedule_events")[0]
        precondition(edited["notes"] == "Recheck widths" && edited["type"] == "Install")
        try await restored.saveVisit(originalVisit,type:"Install",date:Day.key(Day.tomorrow),notes:"")
        precondition(restored.rows("schedule_events")[0]["notes"] == "Recheck widths")
        let stock = restored.rows("materials")[0]
        try await restored.update("materials",stock.id,["in_stock":2],matching:["in_stock":3])
        do { try await restored.update("materials",stock.id,["in_stock":1],matching:["in_stock":3]); fatalError("Stale edit") }
        catch is Remote.Failure {}
        precondition(Tier(plan:"max",paidThrough:"2001-01-01") == .free)
        precondition(Tier(plan:"pro",paidThrough:nil) == .free)
        for plan in ["starter","shop","scale"] { precondition(Tier(plan:plan,paidThrough:nil) == .full) }
        precondition(ShopRow(["stage":"Design"]).booked && ShopRow(["stage":"Quote"]).open)
        print("PASS practice upgrade, callback, zero vs unknown, estimates, single win, gates, costs, reload, stale edits and tiers")
    }
}
#endif
