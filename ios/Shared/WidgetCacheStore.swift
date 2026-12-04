import Foundation

/// Shared App Group storage backing both the main Flutter runner and WidgetKit / AppIntents.
/// Mirrors Android's `WidgetCacheStore.kt` JSON schema 1:1.
final class WidgetCacheStore {
    static let appGroupId = "group.com.saadhjawwadh.notebook"

    static let keyFinanceSnapshot = "finance_snapshot_json"
    static let keyTodoNotes = "todo_notes_json"
    static let keyPendingToggles = "pending_toggles_json"
    static let keyPendingQuickAdds = "pending_quick_adds_json"
    static let keyPendingAppFunctions = "pending_appfunctions_queue"

    static let keyShowFinancialManager = "show_financial_manager"
    static let keyAppLockEnabled = "app_lock_enabled"
    static let keyLockFinances = "lock_finances"
    static let keyHideWidgetDataWhenLocked = "hide_widget_data_when_locked"
    static let keyLanguageCode = "language_code"
    static let keyFinanceUpdatedDay = "finance_updated_day"

    private static var defaults: UserDefaults {
        UserDefaults(suiteName: appGroupId) ?? .standard
    }

    static func saveFinanceSnapshot(_ jsonString: String) {
        let d = defaults
        d.set(jsonString, forKey: keyFinanceSnapshot)
        d.set(currentDayKey(), forKey: keyFinanceUpdatedDay)
    }

    static func loadFinanceSnapshot() -> [String: Any]? {
        let d = defaults
        guard let raw = d.string(forKey: keyFinanceSnapshot),
              let data = raw.data(using: .utf8),
              var dict = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            return nil
        }
        // Midnight rollover check: zero out spentToday if snapshot is from a prior calendar day.
        if let savedDay = d.string(forKey: keyFinanceUpdatedDay), savedDay != currentDayKey() {
            dict["spentToday"] = "0"
        }
        return dict
    }

    static func saveTodoSnapshot(_ jsonString: String) {
        defaults.set(jsonString, forKey: keyTodoNotes)
    }

    static func loadTodoNotes() -> [[String: Any]] {
        guard let raw = defaults.string(forKey: keyTodoNotes),
              let data = raw.data(using: .utf8),
              let arr = (try? JSONSerialization.jsonObject(with: data)) as? [[String: Any]] else {
            return []
        }
        return arr
    }

    static func syncWidgetConfig(_ config: [String: Any]) {
        let d = defaults
        if let v = config["showFinancialManager"] as? Bool { d.set(v, forKey: keyShowFinancialManager) }
        if let v = config["appLockEnabled"] as? Bool { d.set(v, forKey: keyAppLockEnabled) }
        if let v = config["lockFinances"] as? Bool { d.set(v, forKey: keyLockFinances) }
        if let v = config["hideWidgetDataWhenLocked"] as? Bool { d.set(v, forKey: keyHideWidgetDataWhenLocked) }
        if let v = config["languageCode"] as? String { d.set(v, forKey: keyLanguageCode) }
    }

    static var isFinancialManagerEnabled: Bool {
        defaults.object(forKey: keyShowFinancialManager) as? Bool ?? true
    }

    static var shouldMaskWidgetData: Bool {
        let d = defaults
        let hide = d.bool(forKey: keyHideWidgetDataWhenLocked)
        let locked = d.bool(forKey: keyAppLockEnabled) || d.bool(forKey: keyLockFinances)
        return hide && locked
    }

    static func getPendingTodoToggles() -> String {
        defaults.string(forKey: keyPendingToggles) ?? "[]"
    }

    static func setPendingTodoToggles(_ jsonString: String) {
        defaults.set(jsonString, forKey: keyPendingToggles)
    }

    static func getPendingTodoQuickAdds() -> String {
        defaults.string(forKey: keyPendingQuickAdds) ?? "[]"
    }

    static func setPendingTodoQuickAdds(_ jsonString: String) {
        defaults.set(jsonString, forKey: keyPendingQuickAdds)
    }

    static func toggleTodoItemOptimistically(noteId: String, lineIndex: Int, text: String) {
        let d = defaults
        var notes = loadTodoNotes()
        for i in notes.indices {
            guard (notes[i]["id"] as? String) == noteId else { continue }
            var items = (notes[i]["items"] as? [[String: Any]]) ?? []
            let beforeCount = items.count
            items.removeAll { item in
                (item["lineIndex"] as? Int) == lineIndex
            }
            if items.count < beforeCount {
                let pending = max(0, (notes[i]["pendingCount"] as? Int ?? beforeCount) - 1)
                let checked = (notes[i]["checkedCount"] as? Int ?? 0) + 1
                notes[i]["items"] = items
                notes[i]["pendingCount"] = pending
                notes[i]["checkedCount"] = checked
            }
            break
        }
        if let updatedData = try? JSONSerialization.data(withJSONObject: notes),
           let updatedStr = String(data: updatedData, encoding: .utf8) {
            d.set(updatedStr, forKey: keyTodoNotes)
        }

        // Queue toggle for Flutter sync on resume
        var queue = (try? JSONSerialization.jsonObject(
            with: Data(getPendingTodoToggles().utf8)
        )) as? [[String: Any]] ?? []
        queue.append([
            "noteId": noteId,
            "lineIndex": lineIndex,
            "text": text,
            "isDone": true,
            "timestamp": Int(Date().timeIntervalSince1970 * 1000),
        ])
        if let qData = try? JSONSerialization.data(withJSONObject: queue),
           let qStr = String(data: qData, encoding: .utf8) {
            d.set(qStr, forKey: keyPendingToggles)
        }
    }

    static func enqueueQuickAdd(noteId: String?, title: String) {
        let d = defaults
        var queue = (try? JSONSerialization.jsonObject(
            with: Data(getPendingTodoQuickAdds().utf8)
        )) as? [[String: Any]] ?? []
        var entry: [String: Any] = [
            "text": title,
            "timestamp": Int(Date().timeIntervalSince1970 * 1000),
        ]
        if let noteId = noteId, !noteId.isEmpty {
            entry["noteId"] = noteId
        }
        queue.append(entry)
        if let data = try? JSONSerialization.data(withJSONObject: queue),
           let str = String(data: data, encoding: .utf8) {
            d.set(str, forKey: keyPendingQuickAdds)
        }
    }

    static func enqueueAppFunction(_ payload: [String: Any]) {
        let d = defaults
        var queue = (try? JSONSerialization.jsonObject(
            with: Data((d.string(forKey: keyPendingAppFunctions) ?? "[]").utf8)
        )) as? [[String: Any]] ?? []
        queue.append(payload)
        if let data = try? JSONSerialization.data(withJSONObject: queue),
           let str = String(data: data, encoding: .utf8) {
            d.set(str, forKey: keyPendingAppFunctions)
        }
    }

    static func mirrorAppFunctionsQueueToFlutterStandardDefaults() {
        let d = defaults
        guard let raw = d.string(forKey: keyPendingAppFunctions),
              !raw.isEmpty, raw != "[]",
              let incoming = (try? JSONSerialization.jsonObject(with: Data(raw.utf8))) as? [[String: Any]],
              !incoming.isEmpty else { return }

        let flutterKey = "flutter.\(keyPendingAppFunctions)"
        var existing: [[String: Any]] = []
        if let existingRaw = UserDefaults.standard.string(forKey: flutterKey),
           let existingArr = (try? JSONSerialization.jsonObject(with: Data(existingRaw.utf8))) as? [[String: Any]] {
            existing = existingArr
        }

        let existingIds = Set(existing.compactMap { $0["id"] as? String })
        for item in incoming {
            if let itemId = item["id"] as? String, existingIds.contains(itemId) {
                continue
            }
            existing.append(item)
        }

        if let data = try? JSONSerialization.data(withJSONObject: existing),
           let str = String(data: data, encoding: .utf8) {
            UserDefaults.standard.set(str, forKey: flutterKey)
        }
        // Clear App Group queue atomically after mirroring to prevent replay loops on resume.
        d.set("[]", forKey: keyPendingAppFunctions)
    }

    private static func currentDayKey() -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: Date())
    }
}
