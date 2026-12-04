import Charts
import SwiftUI
import WidgetKit

private struct TodoRowModel: Identifiable {
    let id: String
    let noteId: String
    let lineIndex: Int
    let text: String
}

private struct EverythingSnapshotEntry: TimelineEntry {
    let date: Date
    let isMasked: Bool
    let isFinancesEnabled: Bool
    let spentToday: String
    let spentMonth: String
    let netMonth: String
    let netPositive: Bool
    let account1Name: String
    let account2Name: String
    let dailyBalance: String
    let savingsBalance: String
    let budgetPercent: Int
    let budgetLabel: String
    let topCategory: String
    let topCategoryAmount: String
    let forecastPace: String
    let sparklinePoints: [Double]
    let todoRows: [TodoRowModel]
    let pendingTodoCount: Int
    let activeNoteId: String
    let activeNoteTitle: String
}

private struct EverythingTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> EverythingSnapshotEntry {
        sampleEntry(isMasked: false)
    }

    func getSnapshot(in context: Context, completion: @escaping (EverythingSnapshotEntry) -> Void) {
        completion(loadEntry(selectedNoteId: nil))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<EverythingSnapshotEntry>) -> Void) {
        let entry = loadEntry(selectedNoteId: nil)
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date().addingTimeInterval(86400)
        let nextMidnight = Calendar.current.startOfDay(for: tomorrow)
        completion(Timeline(entries: [entry], policy: .after(nextMidnight)))
    }

    fileprivate func loadEntry(selectedNoteId: String?) -> EverythingSnapshotEntry {
        let masked = WidgetCacheStore.shouldMaskWidgetData
        let finEnabled = WidgetCacheStore.isFinancialManagerEnabled
        let snap = WidgetCacheStore.loadFinanceSnapshot() ?? [:]
        let notes = WidgetCacheStore.loadTodoNotes()

        var rows: [TodoRowModel] = []
        var totalPending = 0
        var activeTitle = "All Action Items"
        var activeId = "__all__"

        for note in notes {
            let nId = note["id"] as? String ?? ""
            let nTitle = note["title"] as? String ?? "Checklist"
            if let sel = selectedNoteId, sel != "__all__", sel != nId {
                continue
            }
            if selectedNoteId != nil && selectedNoteId != "__all__" {
                activeTitle = nTitle
                activeId = nId
            }
            totalPending += note["pendingCount"] as? Int ?? 0
            if let items = note["items"] as? [[String: Any]] {
                for item in items {
                    let lineIdx = item["lineIndex"] as? Int ?? 0
                    let text = item["text"] as? String ?? ""
                    if !text.isEmpty {
                        rows.append(TodoRowModel(
                            id: "\(nId)_\(lineIdx)",
                            noteId: nId,
                            lineIndex: lineIdx,
                            text: text
                        ))
                    }
                }
            }
        }

        let points = (snap["sparklinePoints"] as? [NSNumber])?.map { $0.doubleValue } ?? []

        return EverythingSnapshotEntry(
            date: Date(),
            isMasked: masked,
            isFinancesEnabled: finEnabled,
            spentToday: snap["spentToday"] as? String ?? "0",
            spentMonth: snap["spentMonth"] as? String ?? "0",
            netMonth: snap["netMonth"] as? String ?? "0",
            netPositive: snap["netPositive"] as? Bool ?? true,
            account1Name: snap["account1Name"] as? String ?? "Daily",
            account2Name: snap["account2Name"] as? String ?? "Savings",
            dailyBalance: snap["dailyBalance"] as? String ?? "0",
            savingsBalance: snap["savingsBalance"] as? String ?? "0",
            budgetPercent: snap["budgetPercent"] as? Int ?? 0,
            budgetLabel: snap["budgetLabel"] as? String ?? "",
            topCategory: snap["topCategory"] as? String ?? "",
            topCategoryAmount: snap["topCategoryAmount"] as? String ?? "",
            forecastPace: snap["forecastPace"] as? String ?? "on_track",
            sparklinePoints: points,
            todoRows: rows,
            pendingTodoCount: totalPending,
            activeNoteId: activeId,
            activeNoteTitle: activeTitle
        )
    }

    fileprivate func sampleEntry(isMasked: Bool) -> EverythingSnapshotEntry {
        EverythingSnapshotEntry(
            date: Date(),
            isMasked: isMasked,
            isFinancesEnabled: true,
            spentToday: "Rs. 1,450",
            spentMonth: "Rs. 28,400",
            netMonth: "+Rs. 42,000",
            netPositive: true,
            account1Name: "Daily",
            account2Name: "Savings",
            dailyBalance: "Rs. 32,000",
            savingsBalance: "Rs. 120,000",
            budgetPercent: 62,
            budgetLabel: "62% of budget",
            topCategory: "Food",
            topCategoryAmount: "Rs. 9,200",
            forecastPace: "on_track",
            sparklinePoints: [12, 18, 15, 22, 20, 28],
            todoRows: [
                TodoRowModel(id: "1", noteId: "sample", lineIndex: 0, text: "Review monthly budget"),
                TodoRowModel(id: "2", noteId: "sample", lineIndex: 1, text: "Backup encrypted vault"),
            ],
            pendingTodoCount: 2,
            activeNoteId: "__all__",
            activeNoteTitle: "All Action Items"
        )
    }
}

struct QuickNotesWidget: Widget {
    let kind = "QuickNotesWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: EverythingTimelineProvider()) { entry in
            QuickNotesWidgetView(entry: entry)
        }
        .configurationDisplayName("Quick Notes")
        .description("Create notes, checklists, or search your private workspace.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

private struct QuickNotesWidgetView: View {
    let entry: EverythingSnapshotEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Notes", systemImage: "note.text")
                    .font(.caption.bold())
                Spacer()
                Text("\(entry.pendingTodoCount) tasks")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .privacySensitive()
            }
            Spacer()
            HStack(spacing: 8) {
                Link(destination: URL(string: "everythingapp://new_note")!) {
                    Label("Note", systemImage: "square.and.pencil")
                        .font(.caption.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(.tint.opacity(0.16), in: RoundedRectangle(cornerRadius: 12))
                }
                Link(destination: URL(string: "everythingapp://new_checklist_note")!) {
                    Label("List", systemImage: "checklist")
                        .font(.caption.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(.secondary.opacity(0.14), in: RoundedRectangle(cornerRadius: 12))
                }
            }
        }
        .padding(12)
        .widgetBackground()
    }
}

@available(iOS 17.0, *)
private struct TodoChecklistIntentTimelineProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> EverythingSnapshotEntry {
        EverythingTimelineProvider().sampleEntry(isMasked: false)
    }

    func snapshot(for configuration: SelectChecklistNoteIntent, in context: Context) async -> EverythingSnapshotEntry {
        EverythingTimelineProvider().loadEntry(selectedNoteId: configuration.note?.id)
    }

    func timeline(for configuration: SelectChecklistNoteIntent, in context: Context) async -> Timeline<EverythingSnapshotEntry> {
        let entry = EverythingTimelineProvider().loadEntry(selectedNoteId: configuration.note?.id)
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date().addingTimeInterval(86400)
        let nextMidnight = Calendar.current.startOfDay(for: tomorrow)
        return Timeline(entries: [entry], policy: .after(nextMidnight))
    }
}

struct TodoChecklistWidget: Widget {
    let kind = "TodoChecklistWidget"

    var body: some WidgetConfiguration {
        if #available(iOS 17.0, *) {
            AppIntentConfiguration(
                kind: kind,
                intent: SelectChecklistNoteIntent.self,
                provider: TodoChecklistIntentTimelineProvider()
            ) { entry in
                TodoChecklistWidgetView(entry: entry)
            }
            .configurationDisplayName("Tasks & Checklists")
            .description("Interactive checklist tasks synced with Everything App.")
            .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular, .accessoryInline])
        } else {
            StaticConfiguration(kind: kind, provider: EverythingTimelineProvider()) { entry in
                TodoChecklistWidgetView(entry: entry)
            }
            .configurationDisplayName("Tasks & Checklists")
            .description("Interactive checklist tasks synced with Everything App.")
            .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular, .accessoryInline])
        }
    }
}

private struct TodoChecklistWidgetView: View {
    @Environment(\.widgetFamily) var family
    let entry: EverythingSnapshotEntry

    var body: some View {
        if entry.isMasked {
            MaskedLockView(title: "Tasks Locked")
                .widgetBackground()
        } else if family == .accessoryInline {
            Text("\(entry.pendingTodoCount) tasks left")
                .widgetBackground()
        } else if family == .accessoryRectangular {
            VStack(alignment: .leading, spacing: 2) {
                if entry.todoRows.isEmpty {
                    Text("All tasks completed")
                        .font(.caption.bold())
                } else {
                    ForEach(entry.todoRows.prefix(2)) { row in
                        Text("• \(row.text)")
                            .font(.caption2)
                            .lineLimit(1)
                            .privacySensitive()
                    }
                }
            }
            .widgetBackground()
        } else {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(entry.activeNoteTitle)
                        .font(.caption.bold())
                        .lineLimit(1)
                    Spacer()
                    Link(destination: URL(string: "everythingapp://quick_add_todo?noteId=\(entry.activeNoteId)")!) {
                        Image(systemName: "plus.circle.fill")
                            .font(.subheadline)
                    }
                }
                if entry.todoRows.isEmpty {
                    Spacer()
                    Label("All tasks completed", systemImage: "checkmark.seal.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                    Spacer()
                } else {
                    let limit = family == .systemLarge ? 7 : 3
                    ForEach(entry.todoRows.prefix(limit)) { row in
                        if #available(iOS 17.0, *) {
                            Button(intent: ToggleTodoItemIntent(
                                noteId: row.noteId,
                                lineIndex: row.lineIndex,
                                text: row.text
                            )) {
                                HStack(spacing: 6) {
                                    Image(systemName: "circle")
                                        .font(.caption)
                                    Text(row.text)
                                        .font(.caption)
                                        .lineLimit(1)
                                        .privacySensitive()
                                    Spacer()
                                }
                            }
                            .buttonStyle(.plain)
                        } else {
                            HStack(spacing: 6) {
                                Image(systemName: "circle")
                                    .font(.caption)
                                Text(row.text)
                                    .font(.caption)
                                    .lineLimit(1)
                                    .privacySensitive()
                            }
                        }
                    }
                    Spacer(minLength: 0)
                }
            }
            .padding(12)
            .widgetBackground()
        }
    }
}

struct FinancePulseWidget: Widget {
    let kind = "FinancePulseWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: EverythingTimelineProvider()) { entry in
            FinancePulseWidgetView(entry: entry)
        }
        .configurationDisplayName("Finance Pulse")
        .description("Today's spend, monthly cash flow, and pace chart.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryCircular, .accessoryRectangular])
    }
}

private struct FinancePulseWidgetView: View {
    @Environment(\.widgetFamily) var family
    let entry: EverythingSnapshotEntry

    var body: some View {
        if !entry.isFinancesEnabled {
            Text("Finances disabled")
                .font(.caption)
                .foregroundStyle(.secondary)
                .widgetBackground()
        } else if entry.isMasked {
            MaskedLockView(title: "Finances Locked")
                .widgetBackground()
        } else if family == .accessoryCircular {
            Gauge(value: Double(min(max(entry.budgetPercent, 0), 100)), in: 0...100) {
                Text("Budget")
            } currentValueLabel: {
                Text("\(entry.budgetPercent)%")
                    .privacySensitive()
            }
            .gaugeStyle(.accessoryCircular)
            .widgetBackground()
        } else if family == .accessoryRectangular {
            VStack(alignment: .leading, spacing: 2) {
                Text("Today: \(entry.spentToday)")
                    .font(.caption.bold())
                    .privacySensitive()
                Text("Net: \(entry.netMonth)")
                    .font(.caption2)
                    .privacySensitive()
            }
            .widgetBackground()
        } else {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Spent Today")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(entry.spentToday)
                        .font(.title3.bold())
                        .privacySensitive()
                    Text("Net: \(entry.netMonth)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(entry.netPositive ? Color.green : Color.red)
                        .privacySensitive()
                    if family != .systemSmall {
                        Text("\(entry.account1Name): \(entry.dailyBalance)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .privacySensitive()
                    }
                    Spacer(minLength: 0)
                    Link(destination: URL(string: "everythingapp://add_transaction")!) {
                        Label("Expense", systemImage: "plus")
                            .font(.caption2.bold())
                    }
                }
                if family != .systemSmall && !entry.sparklinePoints.isEmpty {
                    Chart {
                        ForEach(Array(entry.sparklinePoints.enumerated()), id: \.offset) { idx, val in
                            LineMark(
                                x: .value("Day", idx),
                                y: .value("Spend", val)
                            )
                            AreaMark(
                                x: .value("Day", idx),
                                y: .value("Spend", val)
                            )
                            .opacity(0.2)
                        }
                    }
                    .chartXAxis(.hidden)
                    .chartYAxis(.hidden)
                    .frame(maxWidth: .infinity)
                    .privacySensitive()
                }
            }
            .padding(12)
            .widgetBackground()
        }
    }
}

struct UnifiedDashboardWidget: Widget {
    let kind = "UnifiedDashboardWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: EverythingTimelineProvider()) { entry in
            UnifiedDashboardWidgetView(entry: entry)
        }
        .configurationDisplayName("Everything Overview")
        .description("Combined cash flow and interactive tasks.")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

private struct UnifiedDashboardWidgetView: View {
    let entry: EverythingSnapshotEntry

    var body: some View {
        if entry.isMasked {
            MaskedLockView(title: "Workspace Locked")
                .widgetBackground()
        } else {
            HStack(spacing: 12) {
                if entry.isFinancesEnabled {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Today")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Text(entry.spentToday)
                            .font(.headline.bold())
                            .privacySensitive()
                        Text("Net: \(entry.netMonth)")
                            .font(.caption2)
                            .foregroundStyle(entry.netPositive ? Color.green : Color.red)
                            .privacySensitive()
                        Spacer()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Divider()
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("Tasks (\(entry.pendingTodoCount))")
                        .font(.caption2.bold())
                    ForEach(entry.todoRows.prefix(3)) { row in
                        if #available(iOS 17.0, *) {
                            Button(intent: ToggleTodoItemIntent(
                                noteId: row.noteId,
                                lineIndex: row.lineIndex,
                                text: row.text
                            )) {
                                HStack(spacing: 4) {
                                    Image(systemName: "circle")
                                        .font(.caption2)
                                    Text(row.text)
                                        .font(.caption2)
                                        .lineLimit(1)
                                        .privacySensitive()
                                }
                            }
                            .buttonStyle(.plain)
                        } else {
                            Text("• \(row.text)")
                                .font(.caption2)
                                .lineLimit(1)
                                .privacySensitive()
                        }
                    }
                    Spacer()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(12)
            .widgetBackground()
        }
    }
}

private struct MaskedLockView: View {
    let title: String
    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "lock.shield.fill")
                .font(.title2)
                .foregroundStyle(.secondary)
            Text(title)
                .font(.caption.bold())
            Text("Tap to unlock in Everything App")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private extension View {
    @ViewBuilder
    func widgetBackground() -> some View {
        if #available(iOS 17.0, *) {
            containerBackground(.fill.tertiary, for: .widget)
        } else {
            background(Color(.systemBackground))
        }
    }
}

@main
struct EverythingWidgetsBundle: WidgetBundle {
    var body: some Widget {
        QuickNotesWidget()
        TodoChecklistWidget()
        FinancePulseWidget()
        UnifiedDashboardWidget()
    }
}
