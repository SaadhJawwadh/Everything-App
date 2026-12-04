import AppIntents
import Foundation
import WidgetKit

@available(iOS 16.0, *)
struct ChecklistNoteEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Checklist Note"
    static var defaultQuery = ChecklistNoteQuery()

    let id: String
    let title: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(title)")
    }
}

@available(iOS 16.0, *)
struct ChecklistNoteQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [ChecklistNoteEntity] {
        allEntities().filter { identifiers.contains($0.id) }
    }

    func suggestedEntities() async throws -> [ChecklistNoteEntity] {
        allEntities()
    }

    private func allEntities() -> [ChecklistNoteEntity] {
        var list = [ChecklistNoteEntity(id: "__all__", title: "All Action Items")]
        for note in WidgetCacheStore.loadTodoNotes() {
            if let id = note["id"] as? String {
                let title = (note["title"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? "Checklist"
                list.append(ChecklistNoteEntity(id: id, title: title))
            }
        }
        return list
    }
}

@available(iOS 17.0, *)
struct SelectChecklistNoteIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Select Checklist"
    static var description = IntentDescription("Choose which checklist note to display.")

    @Parameter(title: "Checklist")
    var note: ChecklistNoteEntity?
}

@available(iOS 17.0, *)
struct ToggleTodoItemIntent: AppIntent {
    static var title: LocalizedStringResource = "Toggle Checklist Item"

    @Parameter(title: "Note ID")
    var noteId: String

    @Parameter(title: "Line Index")
    var lineIndex: Int

    @Parameter(title: "Item Text")
    var text: String

    init() {
        self.noteId = ""
        self.lineIndex = 0
        self.text = ""
    }

    init(noteId: String, lineIndex: Int, text: String) {
        self.noteId = noteId
        self.lineIndex = lineIndex
        self.text = text
    }

    func perform() async throws -> some IntentResult {
        WidgetCacheStore.toggleTodoItemOptimistically(
            noteId: noteId,
            lineIndex: lineIndex,
            text: text
        )
        WidgetCenter.shared.reloadTimelines(ofKind: "TodoChecklistWidget")
        WidgetCenter.shared.reloadTimelines(ofKind: "UnifiedDashboardWidget")
        return .result()
    }
}

@available(iOS 16.0, *)
enum AccountAppEnum: String, AppEnum {
    case daily
    case savings

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Account"
    static var caseDisplayRepresentations: [AccountAppEnum: DisplayRepresentation] = [
        .daily: "Daily Operating",
        .savings: "Savings Vault",
    ]
}

@available(iOS 16.0, *)
struct LogTransactionIntent: AppIntent {
    static var title: LocalizedStringResource = "Log Transaction"
    static var description = IntentDescription("Record an expense or income in Everything App.")

    @Parameter(title: "Amount")
    var amount: Double

    @Parameter(title: "Description")
    var descriptionText: String

    @Parameter(title: "Category")
    var category: String?

    @Parameter(title: "Is Expense", default: true)
    var isExpense: Bool

    @Parameter(title: "Account", default: .daily)
    var accountType: AccountAppEnum

    func perform() async throws -> some IntentResult & ProvidesDialog {
        WidgetCacheStore.enqueueAppFunction([
            "id": UUID().uuidString,
            "action": "log_expense",
            "amount": amount,
            "description": descriptionText,
            "category": category ?? "Uncategorized",
            "isExpense": isExpense,
            "accountType": accountType.rawValue,
            "timestamp": Int(Date().timeIntervalSince1970 * 1000),
        ])
        WidgetCenter.shared.reloadTimelines(ofKind: "FinancePulseWidget")
        WidgetCenter.shared.reloadTimelines(ofKind: "UnifiedDashboardWidget")
        return .result(dialog: "Logged \(descriptionText) for \(amount).")
    }
}

@available(iOS 16.0, *)
struct LogApplePayTransactionIntent: AppIntent {
    static var title: LocalizedStringResource = "Log Apple Pay Transaction"
    static var description = IntentDescription("Automatically capture Wallet / Apple Pay transactions from Shortcuts Automation.")

    @Parameter(title: "Amount")
    var amount: Double

    @Parameter(title: "Merchant")
    var merchant: String

    func perform() async throws -> some IntentResult & ProvidesDialog {
        WidgetCacheStore.enqueueAppFunction([
            "id": UUID().uuidString,
            "action": "log_expense",
            "amount": amount,
            "description": merchant,
            "category": "Shopping",
            "isExpense": true,
            "accountType": "daily",
            "source": "apple_pay_shortcut",
            "timestamp": Int(Date().timeIntervalSince1970 * 1000),
        ])
        WidgetCenter.shared.reloadTimelines(ofKind: "FinancePulseWidget")
        return .result(dialog: "Logged Apple Pay purchase at \(merchant).")
    }
}

@available(iOS 16.0, *)
struct ParseBankAlertTextIntent: AppIntent {
    static var title: LocalizedStringResource = "Parse Bank Alert"
    static var description = IntentDescription("Queue a bank alert SMS or notification text for automatic parsing in Everything App.")

    @Parameter(title: "Message Text")
    var messageText: String

    @Parameter(title: "Sender")
    var sender: String?

    func perform() async throws -> some IntentResult & ProvidesDialog {
        WidgetCacheStore.enqueueAppFunction([
            "id": UUID().uuidString,
            "action": "parse_bank_message",
            "rawBankMessage": messageText,
            "sender": sender ?? "BANK",
            "timestamp": Int(Date().timeIntervalSince1970 * 1000),
        ])
        return .result(dialog: "Queued bank alert for Everything App.")
    }
}

@available(iOS 16.0, *)
struct AddTaskIntent: AppIntent {
    static var title: LocalizedStringResource = "Add Task"
    static var description = IntentDescription("Add a quick checklist task to Everything App.")

    @Parameter(title: "Task Title")
    var taskTitle: String

    @Parameter(title: "Note ID")
    var noteId: String?

    func perform() async throws -> some IntentResult & ProvidesDialog {
        WidgetCacheStore.enqueueQuickAdd(noteId: noteId, title: taskTitle)
        WidgetCenter.shared.reloadTimelines(ofKind: "TodoChecklistWidget")
        WidgetCenter.shared.reloadTimelines(ofKind: "UnifiedDashboardWidget")
        return .result(dialog: "Added task: \(taskTitle).")
    }
}

@available(iOS 16.0, *)
struct CreateNoteIntent: AppIntent {
    static var title: LocalizedStringResource = "Create Note"
    static var description = IntentDescription("Create a new note in Everything App.")

    @Parameter(title: "Title")
    var noteTitle: String

    @Parameter(title: "Content")
    var content: String

    @Parameter(title: "Folder")
    var folder: String?

    func perform() async throws -> some IntentResult & ProvidesDialog {
        WidgetCacheStore.enqueueAppFunction([
            "id": UUID().uuidString,
            "action": "create_note",
            "title": noteTitle,
            "content": content,
            "folder": folder ?? "",
            "timestamp": Int(Date().timeIntervalSince1970 * 1000),
        ])
        return .result(dialog: "Saved note \(noteTitle).")
    }
}

@available(iOS 16.0, *)
struct GetCashFlowSummaryIntent: AppIntent {
    static var title: LocalizedStringResource = "Get Cash Flow Summary"
    static var description = IntentDescription("Speak today's spend and monthly net cash flow.")

    func perform() async throws -> some IntentResult & ProvidesDialog {
        if WidgetCacheStore.shouldMaskWidgetData {
            return .result(dialog: "Financial balances are hidden while Everything App is locked.")
        }
        guard let snap = WidgetCacheStore.loadFinanceSnapshot() else {
            return .result(dialog: "Open Everything App to sync your latest financial summary.")
        }
        let today = snap["spentToday"] as? String ?? "0"
        let net = snap["netMonth"] as? String ?? "0"
        return .result(dialog: "Spent today is \(today). Monthly net cash flow is \(net).")
    }
}

@available(iOS 16.0, *)
struct EverythingAppShortcutsProvider: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: LogTransactionIntent(),
            phrases: ["Log an expense in \(.applicationName)"],
            shortTitle: "Log Expense",
            systemImageName: "creditcard.fill"
        )
        AppShortcut(
            intent: AddTaskIntent(),
            phrases: ["Add a task in \(.applicationName)"],
            shortTitle: "Add Task",
            systemImageName: "checklist"
        )
        AppShortcut(
            intent: GetCashFlowSummaryIntent(),
            phrases: ["Check my cash flow in \(.applicationName)"],
            shortTitle: "Cash Flow Summary",
            systemImageName: "chart.line.uptrend.xyaxis"
        )
    }
}
