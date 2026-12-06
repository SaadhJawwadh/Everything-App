package com.saadhjawwadh.notebook.appfunctions

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import com.saadhjawwadh.notebook.FinanceWidgetProvider
import com.saadhjawwadh.notebook.MainActivity
import com.saadhjawwadh.notebook.NotesWidgetProvider
import com.saadhjawwadh.notebook.R
import com.saadhjawwadh.notebook.TodoWidgetProvider
import com.saadhjawwadh.notebook.UnifiedWidgetProvider
import com.saadhjawwadh.notebook.WidgetCacheStore
import org.json.JSONArray
import org.json.JSONObject
import java.text.NumberFormat
import java.util.UUID

object AppFunctionBridge {
    const val PREFS_NAME = "FlutterSharedPreferences"
    const val PENDING_QUEUE_KEY = "flutter.pending_appfunctions_queue"
    const val PENDING_UNDO_QUEUE_KEY = "flutter.pending_appfunctions_undo"
    private const val NOTIFICATION_CHANNEL_ID = "appfunctions_receipt_channel"
    private const val NOTIFICATION_CHANNEL_NAME = "AI Assistant Receipts"

    fun logExpense(context: Context, params: LogExpenseParams): ExpenseResult {
        if (!WidgetCacheStore.isFinancialManagerEnabled(context)) {
            return ExpenseResult(
                success = false,
                transactionId = "",
                formattedSummary = "Financial Manager is currently disabled in Everything App settings."
            )
        }
        if (WidgetCacheStore.isFinanceLocked(context)) {
            return ExpenseResult(
                success = false,
                transactionId = "",
                formattedSummary = "Financial logging is disabled while Finances widget privacy lock is active."
            )
        }
        val id = UUID.randomUUID().toString()
        val account = if (!params.accountType.isNullOrBlank()) params.accountType else "daily"
        val category = if (!params.category.isNullOrBlank()) params.category else autoDetectCategory(params.description)

        val payload = JSONObject().apply {
            put("action", "log_expense")
            put("id", id)
            put("amount", params.amount)
            put("description", params.description)
            put("category", category)
            put("accountType", account)
            put("isExpense", params.isExpense)
            put("timestamp", System.currentTimeMillis())
        }
        enqueueAction(context, payload)

        // 1. Optimistically update cached finance snapshot and refresh native widgets
        WidgetCacheStore.previewOptimisticExpense(context, params.amount, params.isExpense)
        FinanceWidgetProvider.updateAllWidgets(context)
        UnifiedWidgetProvider.updateAllWidgets(context)

        // 2. Notify active Flutter engine if foregrounded
        MainActivity.notifyWidgetToggle()

        // 3. Post low-priority ambient notification receipt with Undo action
        val amountFmt = NumberFormat.getNumberInstance().apply { maximumFractionDigits = 2 }.format(params.amount)
        val currencySymbol = getStoredCurrencySymbol(context)
        val title = if (params.isExpense) "Expense Logged" else "Income Logged"
        val message = "$currencySymbol $amountFmt for ${params.description} ($category)"
        postAmbientReceiptNotification(context, id, title, message)

        return ExpenseResult(
            success = true,
            transactionId = id,
            formattedSummary = "Logged $currencySymbol $amountFmt under $category in ${if (account == "savings") "Savings Vault" else "Daily Account"}."
        )
    }

    fun addTask(context: Context, params: AddTaskParams): TaskResult {
        val id = UUID.randomUUID().toString()
        val target = if (!params.targetNoteTitle.isNullOrBlank()) params.targetNoteTitle else "Today's Tasks"

        val payload = JSONObject().apply {
            put("action", "add_task")
            put("id", id)
            put("title", params.title)
            put("targetNoteTitle", target)
            put("timestamp", System.currentTimeMillis())
        }
        enqueueAction(context, payload)

        // Update cached widget display immediately without duplicating into pending_quick_adds_json
        WidgetCacheStore.previewOptimisticTask(context, params.title, target)

        // 1. Immediately refresh native checklist widgets
        TodoWidgetProvider.updateAllWidgets(context)
        UnifiedWidgetProvider.updateAllWidgets(context)

        // 2. Notify active Flutter engine
        MainActivity.notifyWidgetToggle()

        // 3. Post notification receipt with Undo
        postAmbientReceiptNotification(context, id, "Task Added", "${params.title} ➔ $target")

        return TaskResult(
            success = true,
            taskTitle = params.title,
            targetNote = target
        )
    }

    fun createNote(context: Context, params: CreateNoteParams): NoteResult {
        val id = UUID.randomUUID().toString()
        val folder = params.folder ?: "Notes"

        val payload = JSONObject().apply {
            put("action", "create_note")
            put("id", id)
            put("title", params.title)
            put("content", params.content)
            put("folder", folder)
            put("timestamp", System.currentTimeMillis())
        }
        enqueueAction(context, payload)

        NotesWidgetProvider.updateAllWidgets(context)
        UnifiedWidgetProvider.updateAllWidgets(context)
        MainActivity.notifyWidgetToggle()

        postAmbientReceiptNotification(context, id, "Note Created", params.title)

        return NoteResult(
            success = true,
            noteId = id,
            title = params.title
        )
    }

    fun getCashFlowSummary(context: Context, params: GetCashFlowSummaryParams): CashFlowSummaryResult {
        val currencySymbol = getStoredCurrencySymbol(context)

        if (!WidgetCacheStore.isFinancialManagerEnabled(context)) {
            return CashFlowSummaryResult(
                success = false,
                summaryText = "Financial Manager is currently disabled in Everything App settings.",
                netBalance = 0.0,
                currencySymbol = currencySymbol
            )
        }

        if (WidgetCacheStore.isFinanceLocked(context)) {
            return CashFlowSummaryResult(
                success = false,
                summaryText = "Financial summary is hidden while App Lock widget privacy is enabled.",
                netBalance = 0.0,
                currencySymbol = currencySymbol
            )
        }

        val financeJsonStr = WidgetCacheStore.getFinanceSnapshotJson(context)
        var resolvedSymbol = currencySymbol
        var netBalance = 0.0
        var totalIncome = 0.0
        var totalExpense = 0.0
        var spentTodayStr = "$currencySymbol 0"
        var spentMonthStr = "$currencySymbol 0"
        var netMonthStr = "$currencySymbol 0"
        var dailyBalanceStr = "$currencySymbol 0"
        var savingsBalanceStr = "$currencySymbol 0"
        var enableSavingsVault = true

        try {
            val json = WidgetCacheStore.applyCalendarRollover(JSONObject(financeJsonStr))
            val snapCurrency = json.optString("currencySymbol", "")
            if (snapCurrency.isNotBlank()) {
                resolvedSymbol = snapCurrency
            }
            val nf = NumberFormat.getNumberInstance().apply { maximumFractionDigits = 2 }
            netBalance = json.optDouble("netBalance", 0.0)
            totalIncome = json.optDouble("totalIncome", 0.0)
            totalExpense = json.optDouble("totalExpense", 0.0)
            spentTodayStr = json.optString("spentToday", "$resolvedSymbol 0")
            spentMonthStr = json.optString("spentMonth", "$resolvedSymbol ${nf.format(totalExpense)}")
            netMonthStr = json.optString("netMonth", "$resolvedSymbol ${nf.format(netBalance)}")
            dailyBalanceStr = json.optString("dailyBalance", "$resolvedSymbol 0")
            savingsBalanceStr = json.optString("savingsBalance", "$resolvedSymbol 0")
            enableSavingsVault = json.optBoolean("enableSavingsVault", true)
        } catch (_: Exception) {}

        val nf = NumberFormat.getNumberInstance().apply { maximumFractionDigits = 2 }
        val summary = when ((params.period ?: "month").trim().lowercase()) {
            "today" -> "Today's spending is $spentTodayStr. Monthly net cash flow is $netMonthStr."
            "all" -> if (enableSavingsVault) {
                "Daily account: $dailyBalanceStr, Savings vault: $savingsBalanceStr. Monthly net: $netMonthStr (Spending: $spentMonthStr)."
            } else {
                "Daily account: $dailyBalanceStr. Monthly net: $netMonthStr (Spending: $spentMonthStr)."
            }
            else -> "This month's net cash flow is $netMonthStr (Income: $resolvedSymbol ${nf.format(totalIncome)}, Spending: $spentMonthStr)."
        }

        return CashFlowSummaryResult(
            success = true,
            summaryText = summary,
            netBalance = netBalance,
            currencySymbol = resolvedSymbol
        )
    }

    fun getPendingTasks(context: Context, params: GetPendingTasksParams): PendingTasksResult {
        if (WidgetCacheStore.isTodoLocked(context)) {
            return PendingTasksResult(
                success = false,
                pendingCount = 0,
                summaryText = "Tasks are hidden while App Lock widget privacy is enabled."
            )
        }
        val filter = params.filterTitle?.trim().orEmpty().lowercase()
        val tasks = mutableListOf<String>()
        try {
            val arr = JSONArray(WidgetCacheStore.getTodoNotesJson(context))
            for (i in 0 until arr.length()) {
                val note = arr.getJSONObject(i)
                val noteTitle = note.optString("title", "Checklist")
                if (filter.isNotEmpty() && !noteTitle.lowercase().contains(filter)) continue
                val items = note.optJSONArray("items") ?: continue
                for (j in 0 until items.length()) {
                    val item = items.optJSONObject(j) ?: continue
                    val done = item.optBoolean("isDone", false)
                    val text = item.optString("text", "").trim()
                    if (!done && text.isNotEmpty()) {
                        tasks.add("$text ($noteTitle)")
                    }
                }
            }
        } catch (_: Exception) {}

        val summary = if (tasks.isEmpty()) {
            "No pending tasks found."
        } else {
            val preview = tasks.take(5).joinToString("; ")
            "${tasks.size} pending task${if (tasks.size == 1) "" else "s"}: $preview"
        }
        return PendingTasksResult(
            success = true,
            pendingCount = tasks.size,
            summaryText = summary
        )
    }

    @Synchronized
    fun undoAction(context: Context, actionId: String) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val currentQueue = prefs.getString(PENDING_QUEUE_KEY, "[]") ?: "[]"
        var removedFromPending = false
        try {
            val array = JSONArray(currentQueue)
            val updated = JSONArray()
            for (i in 0 until array.length()) {
                val obj = array.getJSONObject(i)
                if (obj.optString("id") == actionId) {
                    removedFromPending = true
                } else {
                    updated.put(obj)
                }
            }
            if (removedFromPending) {
                prefs.edit().putString(PENDING_QUEUE_KEY, updated.toString()).commit()
            }
        } catch (_: Exception) {}

        // If already drained into Flutter SQLite, enqueue an undo command for AppFunctionInboxService.
        if (!removedFromPending && actionId.isNotBlank()) {
            try {
                val rawUndo = prefs.getString(PENDING_UNDO_QUEUE_KEY, "[]") ?: "[]"
                val undoArray = try { JSONArray(rawUndo) } catch (_: Exception) { JSONArray() }
                var alreadyQueued = false
                for (i in 0 until undoArray.length()) {
                    if (undoArray.optString(i) == actionId) {
                        alreadyQueued = true
                        break
                    }
                }
                if (!alreadyQueued) {
                    undoArray.put(actionId)
                    prefs.edit().putString(PENDING_UNDO_QUEUE_KEY, undoArray.toString()).commit()
                }
            } catch (_: Exception) {}
        }

        // Dismiss notification
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
        manager?.cancel(notificationIdFor(actionId))

        // Refresh widgets
        FinanceWidgetProvider.updateAllWidgets(context)
        TodoWidgetProvider.updateAllWidgets(context)
        UnifiedWidgetProvider.updateAllWidgets(context)
        MainActivity.notifyWidgetToggle()
    }

    @Synchronized
    private fun enqueueAction(context: Context, obj: JSONObject) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val currentQueue = prefs.getString(PENDING_QUEUE_KEY, "[]") ?: "[]"
        val array = try { JSONArray(currentQueue) } catch (_: Exception) { JSONArray() }
        array.put(obj)
        prefs.edit().putString(PENDING_QUEUE_KEY, array.toString()).commit()
    }

    private fun getStoredCurrencySymbol(context: Context): String {
        try {
            val snapStr = WidgetCacheStore.getFinanceSnapshotJson(context)
            if (snapStr.isNotBlank() && snapStr != "{}") {
                val snapSymbol = JSONObject(snapStr).optString("currencySymbol", "")
                if (snapSymbol.isNotBlank()) return snapSymbol
            }
        } catch (_: Exception) {}

        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        return when (prefs.getString("flutter.currency", "LKR")?.uppercase()) {
            "USD" -> "$"
            "EUR" -> "€"
            "GBP" -> "£"
            "INR" -> "₹"
            "JPY" -> "¥"
            "AED" -> "د.إ"
            "SAR" -> "﷼"
            "CAD" -> "C$"
            "AUD" -> "A$"
            "SGD" -> "S$"
            "MYR" -> "RM"
            "NZD" -> "NZ$"
            "CHF" -> "CHF"
            "RUB" -> "₽"
            else -> "Rs."
        }
    }

    private fun notificationIdFor(actionId: String): Int =
        20000 + ((actionId.hashCode() and 0x7FFFFFFF) % 50000)

    private fun undoRequestCodeFor(actionId: String): Int =
        120000 + ((actionId.hashCode() and 0x7FFFFFFF) % 50000)

    private fun autoDetectCategory(description: String): String {
        val lower = description.lowercase()
        return when {
            lower.contains("coffee") || lower.contains("tea") || lower.contains("food") ||
            lower.contains("dinner") || lower.contains("lunch") || lower.contains("breakfast") ||
            lower.contains("restaurant") || lower.contains("pizza") || lower.contains("burger") ||
            lower.contains("uber eats") || lower.contains("pickme food") -> "Food & Dining"

            lower.contains("uber") || lower.contains("taxi") || lower.contains("fuel") ||
            lower.contains("petrol") || lower.contains("diesel") || lower.contains("bus") ||
            lower.contains("train") || lower.contains("flight") -> "Transport"

            lower.contains("grocery") || lower.contains("supermarket") || lower.contains("keells") ||
            lower.contains("cargills") || lower.contains("milk") || lower.contains("bread") -> "Groceries"

            lower.contains("electricity") || lower.contains("water") || lower.contains("internet") ||
            lower.contains("dialog") || lower.contains("mobitel") || lower.contains("bill") -> "Utilities"

            lower.contains("netflix") || lower.contains("spotify") || lower.contains("movie") ||
            lower.contains("cinema") || lower.contains("game") -> "Entertainment"

            lower.contains("doctor") || lower.contains("pharmacy") || lower.contains("medicine") ||
            lower.contains("hospital") -> "Health"

            lower.contains("salary") || lower.contains("bonus") || lower.contains("interest") ||
            lower.contains("dividend") -> "Deposit"

            else -> "Other"
        }
    }

    private fun postAmbientReceiptNotification(
        context: Context,
        actionId: String,
        title: String,
        content: String
    ) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) !=
                PackageManager.PERMISSION_GRANTED
        ) {
            return
        }

        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return

        // Create low-priority ambient notification channel if needed
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                NOTIFICATION_CHANNEL_ID,
                NOTIFICATION_CHANNEL_NAME,
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Receipt confirmations for Gemini and Assistant background actions"
                setShowBadge(false)
            }
            manager.createNotificationChannel(channel)
        }

        val notifId = notificationIdFor(actionId)

        // Tap notification to open Everything App
        val openIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val openPendingIntent = PendingIntent.getActivity(
            context,
            notifId,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        // Undo action pending intent
        val undoIntent = Intent(context, AppFunctionUndoReceiver::class.java).apply {
            action = AppFunctionUndoReceiver.ACTION_UNDO_APPFUNCTION
            putExtra("action_id", actionId)
        }
        val undoPendingIntent = PendingIntent.getBroadcast(
            context,
            undoRequestCodeFor(actionId),
            undoIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val notification = NotificationCompat.Builder(context, NOTIFICATION_CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(title)
            .setContentText(content)
            .setContentIntent(openPendingIntent)
            .setAutoCancel(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .addAction(R.drawable.ic_notification, "Undo", undoPendingIntent)
            .build()

        try {
            manager.notify(notifId, notification)
        } catch (_: SecurityException) {}
    }
}
