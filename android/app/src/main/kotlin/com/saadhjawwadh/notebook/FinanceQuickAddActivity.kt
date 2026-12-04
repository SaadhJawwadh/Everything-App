package com.saadhjawwadh.notebook

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.os.Build
import android.os.Bundle
import android.text.Editable
import android.text.TextWatcher
import android.view.HapticFeedbackConstants
import android.view.KeyEvent
import android.view.View
import android.view.WindowManager
import android.view.animation.AccelerateInterpolator
import android.view.animation.DecelerateInterpolator
import android.view.inputmethod.EditorInfo
import android.view.inputmethod.InputMethodManager
import android.widget.EditText
import android.widget.TextView
import androidx.core.content.ContextCompat
import androidx.core.view.ViewCompat
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import com.saadhjawwadh.notebook.appfunctions.AppFunctionBridge
import com.saadhjawwadh.notebook.appfunctions.LogExpenseParams

class FinanceQuickAddActivity : Activity() {

    private var isDismissing = false
    private var isExpense = true
    private lateinit var amountView: EditText
    private lateinit var descView: EditText
    private lateinit var expensePill: TextView
    private lateinit var incomePill: TextView
    private lateinit var saveButton: View

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        if (!WidgetCacheStore.isFinancialManagerEnabled(this)) {
            startActivity(Intent(this, MainActivity::class.java).apply {
                action = "com.saadhjawwadh.notebook.OPEN_FINANCE_SETTINGS"
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            })
            finishNow()
            return
        }

        if (WidgetCacheStore.isFinanceLocked(this)) {
            startActivity(Intent(this, MainActivity::class.java).apply {
                action = "com.saadhjawwadh.notebook.VIEW_LEDGER"
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            })
            finishNow()
            return
        }

        WindowCompat.setDecorFitsSystemWindows(window, false)
        window.statusBarColor = Color.TRANSPARENT
        window.navigationBarColor = Color.TRANSPARENT
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            window.isStatusBarContrastEnforced = false
            window.isNavigationBarContrastEnforced = false
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            window.attributes = window.attributes.apply {
                layoutInDisplayCutoutMode =
                    WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
            }
        }
        @Suppress("DEPRECATION")
        if (Build.VERSION.SDK_INT >= 34) {
            overrideActivityTransition(OVERRIDE_TRANSITION_OPEN, 0, 0)
            overrideActivityTransition(OVERRIDE_TRANSITION_CLOSE, 0, 0)
        } else {
            overridePendingTransition(0, 0)
        }

        if (WidgetCacheStore.isScreenshotShieldEnabled(this)) {
            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }

        setContentView(R.layout.activity_finance_quick_add)

        val scrim = findViewById<View>(R.id.finance_quick_add_scrim)
        val card = findViewById<View>(R.id.finance_quick_add_card)
        amountView = findViewById(R.id.finance_quick_add_amount)
        descView = findViewById(R.id.finance_quick_add_desc)
        expensePill = findViewById(R.id.finance_quick_type_expense)
        incomePill = findViewById(R.id.finance_quick_type_income)
        saveButton = findViewById(R.id.finance_quick_add_btn_save)

        if (scrim != null) {
            ViewCompat.setOnApplyWindowInsetsListener(scrim) { view, windowInsets ->
                val insets = windowInsets.getInsets(
                    WindowInsetsCompat.Type.systemBars() or
                        WindowInsetsCompat.Type.displayCutout() or
                        WindowInsetsCompat.Type.ime()
                )
                view.setPadding(insets.left, insets.top, insets.right, insets.bottom)
                WindowInsetsCompat.CONSUMED
            }
        }

        if (scrim != null && card != null) {
            val density = resources.displayMetrics.density
            val maxCardWidth = (440f * density).toInt()
            val screenWidth = resources.displayMetrics.widthPixels
            val marginPx = (32f * density).toInt()
            if (screenWidth - marginPx > maxCardWidth) {
                card.layoutParams = card.layoutParams.apply { width = maxCardWidth }
            }
            scrim.alpha = 0f
            card.alpha = 0f
            card.scaleX = 0.95f
            card.scaleY = 0.95f
            scrim.animate().alpha(1f).setDuration(180L).setInterpolator(DecelerateInterpolator()).start()
            card.animate().alpha(1f).scaleX(1f).scaleY(1f).setDuration(180L)
                .setInterpolator(DecelerateInterpolator()).start()
        }

        expensePill.setOnClickListener {
            isExpense = true
            renderTypeToggle()
        }
        incomePill.setOnClickListener {
            isExpense = false
            renderTypeToggle()
        }
        renderTypeToggle()

        scrim?.setOnClickListener {
            hideIme()
            dismissWithAnimation()
        }
        findViewById<View>(R.id.finance_quick_add_btn_cancel)?.setOnClickListener {
            hideIme()
            dismissWithAnimation()
        }
        saveButton.setOnClickListener { submitTransaction() }

        updateSaveState()
        amountView.addTextChangedListener(object : TextWatcher {
            override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) {}
            override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) {
                updateSaveState()
            }
            override fun afterTextChanged(s: Editable?) {}
        })

        descView.setOnEditorActionListener { _, actionId, event ->
            val isEnter = event != null &&
                event.keyCode == KeyEvent.KEYCODE_ENTER &&
                event.action == KeyEvent.ACTION_DOWN
            if (actionId == EditorInfo.IME_ACTION_DONE || isEnter) {
                submitTransaction()
                true
            } else {
                false
            }
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            onBackInvokedDispatcher.registerOnBackInvokedCallback(
                android.window.OnBackInvokedDispatcher.PRIORITY_DEFAULT
            ) {
                hideIme()
                dismissWithAnimation()
            }
        }

        amountView.requestFocus()
        WindowInsetsControllerCompat(window, amountView).show(WindowInsetsCompat.Type.ime())
        amountView.post {
            if (!isFinishing && !isDestroyed) {
                val imm = getSystemService(Context.INPUT_METHOD_SERVICE) as? InputMethodManager
                imm?.showSoftInput(amountView, InputMethodManager.SHOW_IMPLICIT)
            }
        }
    }

    private fun renderTypeToggle() {
        val activeBg = R.drawable.widget_cta_primary_shape
        val inactiveBg = R.drawable.widget_cta_secondary_shape
        val onPrimary = ContextCompat.getColor(this, R.color.widget_on_primary)
        val onSecondary = ContextCompat.getColor(this, R.color.widget_on_secondary_container)

        expensePill.setBackgroundResource(if (isExpense) activeBg else inactiveBg)
        expensePill.setTextColor(if (isExpense) onPrimary else onSecondary)
        incomePill.setBackgroundResource(if (!isExpense) activeBg else inactiveBg)
        incomePill.setTextColor(if (!isExpense) onPrimary else onSecondary)
    }

    private fun updateSaveState() {
        val parsed = amountView.text?.toString()?.trim()?.toDoubleOrNull() ?: 0.0
        val enabled = parsed > 0.0
        saveButton.isEnabled = enabled
        saveButton.alpha = if (enabled) 1.0f else 0.45f
    }

    private fun submitTransaction() {
        val amount = amountView.text?.toString()?.trim()?.toDoubleOrNull() ?: 0.0
        if (amount <= 0.0) return
        val desc = descView.text?.toString()?.trim().orEmpty()
            .ifEmpty { if (isExpense) "Quick Expense" else "Quick Income" }

        amountView.performHapticFeedback(HapticFeedbackConstants.KEYBOARD_TAP)
        AppFunctionBridge.logExpense(
            applicationContext,
            LogExpenseParams(
                amount = amount,
                description = desc,
                isExpense = isExpense
            )
        )
        hideIme()
        dismissWithAnimation()
    }

    private fun hideIme() {
        WindowInsetsControllerCompat(window, amountView).hide(WindowInsetsCompat.Type.ime())
        val imm = getSystemService(Context.INPUT_METHOD_SERVICE) as? InputMethodManager
        imm?.hideSoftInputFromWindow(amountView.windowToken, 0)
    }

    @Deprecated("Deprecated in Java")
    override fun onBackPressed() {
        hideIme()
        dismissWithAnimation()
    }

    private fun dismissWithAnimation() {
        if (isDismissing) return
        isDismissing = true
        val scrim = findViewById<View>(R.id.finance_quick_add_scrim)
        val card = findViewById<View>(R.id.finance_quick_add_card)
        if (scrim == null || card == null) {
            finishNow()
            return
        }
        scrim.animate().alpha(0f).setDuration(120L).setInterpolator(AccelerateInterpolator()).start()
        card.animate().alpha(0f).scaleX(0.96f).scaleY(0.96f).setDuration(120L)
            .setInterpolator(AccelerateInterpolator())
            .withEndAction { finishNow() }
            .start()
    }

    private fun finishNow() {
        finish()
        @Suppress("DEPRECATION")
        if (Build.VERSION.SDK_INT < 34) {
            overridePendingTransition(0, 0)
        }
    }
}
