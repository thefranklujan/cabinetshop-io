// From the repo root, run with
// cat ios/CabinetShop/Operations.swift ios/Tests/OperationsTests.swift | swift -D OPERATIONS_TEST -
#if OPERATIONS_TEST
import Foundation

let english = Locale(identifier: "en_US")
let german = Locale(identifier: "de_DE")
for invalid in ["0", "0.00", "-1", "12.345", "5x", "1e2", "1,234", "10000000000", "."] {
    precondition(OperationValues.amount(invalid, locale: english) == nil, invalid)
}
precondition(OperationValues.amount("9999999999.99", locale: english) == Decimal(999999999999) / 100)
precondition(OperationValues.amount(" 4.05 ", locale: english) == Decimal(405) / 100)
precondition(OperationValues.amount("4,05", locale: german) == Decimal(405) / 100)
let start = "2026-10-12T08:00:00-05:00"
let end = OperationValues.timestamp("2026-10-12T14:30:00.321000+00:00")!
precondition(OperationValues.hours(start: start, end: end) == Decimal(15) / 10)
precondition(OperationValues.hours(start: "bad", end: end) == nil)
precondition(OperationValues.hours(start: start, end: end.addingTimeInterval(-5500)) == nil)
precondition(OperationValues.hours(start: start, end: end.addingTimeInterval(36000000)) == nil)
precondition(OperationValues.hours(start: start, end: end.addingTimeInterval(19)) == Decimal(151) / 100)
print("Passed 17 invoice amount and shift time checks")
#endif
