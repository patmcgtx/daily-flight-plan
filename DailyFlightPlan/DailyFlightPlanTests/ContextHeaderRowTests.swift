//
//  ContextHeaderRowTests.swift
//  DailyFlightPlanTests
//

import Testing
@testable import DailyFlightPlan

struct ContextHeaderRowTests {

    @Test("summary lists names in order, joined by the filter mode", arguments: [
        (names: [String](), matchAll: false, expected: ""),
        (names: ["Health"], matchAll: false, expected: "Health"),
        (names: ["Work", "Home"], matchAll: false, expected: "Home, Work"),
        (names: ["Work", "Home"], matchAll: true, expected: "Home + Work"),
        (names: ["Health"], matchAll: true, expected: "Health"),
    ])
    func summaryJoinsNames(names: [String], matchAll: Bool, expected: String) {
        #expect(ContextHeaderRow.summary(names: names, matchAll: matchAll) == expected)
    }
}
