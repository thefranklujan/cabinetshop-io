// cat ios/CabinetShop/Supply.swift ios/Tests/SupplyTests.swift | swift -D SUPPLY_TEST -
#if SUPPLY_TEST
private func verifySupply() {
    for invalid in ["", "0", "-1", "-1/2", "1/0", "3/3", "3/5", "1/128", "3 0/4", "1 ft", "12..5", "1.", "1.2.3", "1e4", "12--3/4"] {
        precondition(inches(invalid) == nil, "Accepted \(invalid)")
    }
    precondition(inches("12-3/8″") == Decimal(string: "12.375"))
    precondition(inches("3/4\"") == Decimal(string: "0.75"))
    precondition(inches("24,5") == Decimal(string: "24.5"))
    precondition(inches(".5") == Decimal(string: "0.5"))
    precondition(CutSize("1", "2", "3/4")?.note == "")
    precondition(CutSize("999999.999", "1", "1") == nil)
    precondition(CutSize("12", "1", "0.00001") == nil)
    for tick in 1...64 {
        let value = Decimal(tick) / 64
        precondition(inches(dimensionLabel(value)) == value)
        let size = CutSize(dimensionLabel(value), "12 3/8", "15/32")!
        let output = cutDescription("Panel" + size.note, size.stored)
        precondition(output.part == "Panel" && output.size == size.label)
        precondition(cutDescription("Panel" + size.note, [1, 1, 1]).size.contains("verify"))
    }
    let line = PurchaseLine(name: "Oak", qty: "2.5", cost: "3.33")
    precondition(line.amount == Decimal(string: "8.33"))
    precondition(line.fields?["qty"] as? Decimal == Decimal(string: "2.5"))
    for invalid in ["-1", "1x", "1.222", "2e3", "10000000000", ""] {
        precondition(PurchaseLine(name: "Oak", qty: "1", cost: invalid).fields == nil)
    }
    precondition(PurchaseLine(name: "Oak", qty: "0", cost: "1").fields == nil)
    precondition(PurchaseLine(name: "   ", qty: "1", cost: "1").fields == nil)
    print("PASS supply validation, money, fraction parsing and 64 exact dimension round trips")
}
verifySupply()
#endif
