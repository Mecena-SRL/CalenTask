import Foundation
import Testing
@testable import CalenTask

/// #20 — la regola avanzata sopravvive alla serializzazione su `TodoTask`.
struct RecurrenceRulePersistenceTests {

    @Test @MainActor func ruleRoundTripsThroughData() {
        let task = TodoTask(workspaceID: UUID(), title: "Riunione", createdByID: UUID())
        let rule = RecurrenceRule(frequency: .weekly, interval: 2, weekdays: [2, 4], count: 10)
        task.recurrenceRule = rule
        #expect(task.recurrenceRuleData != nil)
        #expect(task.recurrenceRule == rule)
        task.recurrenceRule = nil
        #expect(task.recurrenceRuleData == nil)
    }
}
