package com.saadhjawwadh.notebook.voice

import android.Manifest
import android.annotation.SuppressLint
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.graphics.PixelFormat
import android.os.Build
import android.os.IBinder
import android.provider.Settings
import android.view.Gravity
import android.view.HapticFeedbackConstants
import android.view.LayoutInflater
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.view.inputmethod.InputMethodManager
import android.widget.ImageButton
import android.widget.ProgressBar
import android.widget.TextView
import android.widget.Toast
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import com.saadhjawwadh.notebook.MainActivity
import com.saadhjawwadh.notebook.R
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.abs

/**
 * Optional Wispr Flow-style draggable floating offline voice bubble.
 *
 * Uses `SYSTEM_ALERT_WINDOW` + `FOREGROUND_SERVICE_MICROPHONE` (Play-Store-safe;
 * zero `AccessibilityService`). Dictate anywhere, copy in 1 tap, switch to
 * Everything Voice Keyboard, or save directly into a new Note.
 */
class FloatingVoiceBubbleService : Service(), NativeVoiceSessionController.Listener {

    companion object {
        const val ACTION_START = "com.saadhjawwadh.notebook.VOICE_BUBBLE_START"
        const val ACTION_STOP = "com.saadhjawwadh.notebook.VOICE_BUBBLE_STOP"
        private const val CHANNEL_ID = "everything_voice_overlay"
        private const val NOTIFICATION_ID = 0x5601

        val isRunning = AtomicBoolean(false)

        fun start(context: Context): Boolean {
            if (!Settings.canDrawOverlays(context)) return false
            if (ContextCompat.checkSelfPermission(context, Manifest.permission.RECORD_AUDIO) !=
                PackageManager.PERMISSION_GRANTED
            ) {
                return false
            }
            val intent = Intent(context, FloatingVoiceBubbleService::class.java).apply {
                action = ACTION_START
            }
            ContextCompat.startForegroundService(context, intent)
            return true
        }

        fun stop(context: Context) {
            val intent = Intent(context, FloatingVoiceBubbleService::class.java).apply {
                action = ACTION_STOP
            }
            context.startService(intent)
        }
    }

    private var windowManager: WindowManager? = null
    private var bubbleView: View? = null
    private var bubbleParams: WindowManager.LayoutParams? = null
    private var panelView: View? = null
    private var controller: NativeVoiceSessionController? = null

    private var panelTranscript: TextView? = null
    private var panelLang: TextView? = null
    private var panelLevel: ProgressBar? = null
    private var recordingActions: View? = null
    private var resultActions: View? = null
    private var lastFinalText: String = ""

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        windowManager = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        controller = NativeVoiceSessionController(applicationContext).also {
            it.setListener(this)
        }
        createNotificationChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            stopSelf()
            return START_NOT_STICKY
        }

        if (!Settings.canDrawOverlays(this) ||
            ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            stopSelf()
            return START_NOT_STICKY
        }

        val notification = buildNotification()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE
            } else {
                0
            }
            startForeground(NOTIFICATION_ID, notification, type)
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }

        isRunning.set(true)
        VoiceNativeStore.setFloatingBubbleEnabled(this, true)
        showBubble()
        return START_STICKY
    }

    override fun onDestroy() {
        isRunning.set(false)
        VoiceNativeStore.setFloatingBubbleEnabled(this, false)
        hidePanel()
        hideBubble()
        controller?.release()
        controller = null
        super.onDestroy()
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Offline Voice Bubble",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Shown while the floating offline voice mic is active."
                setShowBadge(false)
            }
            val nm = getSystemService(NotificationManager::class.java)
            nm?.createNotificationChannel(channel)
        }
    }

    private fun buildNotification(): Notification {
        val stopIntent = Intent(this, FloatingVoiceBubbleService::class.java).apply {
            action = ACTION_STOP
        }
        val stopPi = PendingIntent.getService(
            this,
            0,
            stopIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val openIntent = Intent(this, MainActivity::class.java).apply {
            action = "com.saadhjawwadh.notebook.OPEN_VOICE_SETTINGS"
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        }
        val openPi = PendingIntent.getActivity(
            this,
            1,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle("Offline Voice Bubble Ready")
            .setContentText("Tap the floating mic anywhere to dictate privately.")
            .setContentIntent(openPi)
            .setOngoing(true)
            .addAction(R.drawable.ic_voice_close, "Close", stopPi)
            .build()
    }

    @SuppressLint("ClickableViewAccessibility")
    private fun showBubble() {
        if (bubbleView != null) return
        val wm = windowManager ?: return
        val density = resources.displayMetrics.density
        val sizePx = (56 * density).toInt()

        val view = LayoutInflater.from(this).inflate(R.layout.overlay_voice_bubble, null)
        val params = WindowManager.LayoutParams(
            sizePx,
            sizePx,
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.END
            x = (16 * density).toInt()
            y = (resources.displayMetrics.heightPixels * 0.42f).toInt()
        }

        var initialX = 0
        var initialY = 0
        var touchX = 0f
        var touchY = 0f
        var moved = false

        view.setOnTouchListener { v, event ->
            when (event.action) {
                MotionEvent.ACTION_DOWN -> {
                    initialX = params.x
                    initialY = params.y
                    touchX = event.rawX
                    touchY = event.rawY
                    moved = false
                    true
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = (touchX - event.rawX).toInt()
                    val dy = (event.rawY - touchY).toInt()
                    if (abs(dx) > 10 || abs(dy) > 10) {
                        moved = true
                    }
                    params.x = (initialX + dx).coerceAtLeast(0)
                    params.y = (initialY + dy).coerceIn(
                        (48 * density).toInt(),
                        (resources.displayMetrics.heightPixels - sizePx - (64 * density).toInt())
                    )
                    try {
                        wm.updateViewLayout(v, params)
                    } catch (_: Exception) {
                    }
                    true
                }
                MotionEvent.ACTION_UP -> {
                    if (!moved) {
                        v.performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY)
                        openPanelAndStart()
                    }
                    true
                }
                else -> false
            }
        }

        bubbleView = view
        bubbleParams = params
        try {
            wm.addView(view, params)
        } catch (_: Exception) {
            bubbleView = null
        }
    }

    private fun hideBubble() {
        val v = bubbleView ?: return
        bubbleView = null
        try {
            windowManager?.removeView(v)
        } catch (_: Exception) {
        }
    }

    private fun openPanelAndStart() {
        if (panelView != null) return
        val wm = windowManager ?: return
        bubbleView?.visibility = View.GONE

        val density = resources.displayMetrics.density
        val widthPx = minOf(
            (328 * density).toInt(),
            resources.displayMetrics.widthPixels - (32 * density).toInt()
        )
        val view = LayoutInflater.from(this).inflate(R.layout.overlay_voice_panel, null)
        panelTranscript = view.findViewById(R.id.overlay_panel_transcript)
        panelLang = view.findViewById(R.id.overlay_panel_lang)
        panelLevel = view.findViewById(R.id.overlay_panel_level)
        recordingActions = view.findViewById(R.id.overlay_recording_actions)
        resultActions = view.findViewById(R.id.overlay_result_actions)
        lastFinalText = ""

        panelLang?.text = VoiceNativeStore.formatLanguagePill(
            this,
            VoiceNativeStore.getActiveLanguage(this)
        )
        panelLang?.setOnClickListener {
            val next = VoiceNativeStore.cycleLanguage(this)
            panelLang?.text = VoiceNativeStore.formatLanguagePill(this, next)
            if (controller?.isActive() == true) {
                controller?.cancel()
                controller?.start(next)
            }
        }

        view.findViewById<ImageButton>(R.id.overlay_btn_close)?.setOnClickListener {
            controller?.cancel()
            hidePanel()
        }
        view.findViewById<View>(R.id.overlay_btn_cancel)?.setOnClickListener {
            controller?.cancel()
            hidePanel()
        }
        view.findViewById<View>(R.id.overlay_btn_done)?.setOnClickListener {
            controller?.stopAndFinalize()
        }

        view.findViewById<View>(R.id.overlay_btn_copy)?.setOnClickListener {
            val cm = getSystemService(Context.CLIPBOARD_SERVICE) as? ClipboardManager
            cm?.setPrimaryClip(ClipData.newPlainText("Offline Voice", lastFinalText))
            Toast.makeText(this, "Copied — tap paste in your app", Toast.LENGTH_SHORT).show()
            hidePanel()
        }
        view.findViewById<View>(R.id.overlay_btn_keyboard)?.setOnClickListener {
            hidePanel()
            val imm = getSystemService(Context.INPUT_METHOD_SERVICE) as? InputMethodManager
            imm?.showInputMethodPicker()
        }
        view.findViewById<View>(R.id.overlay_btn_save_note)?.setOnClickListener {
            val noteIntent = Intent(this, MainActivity::class.java).apply {
                action = "com.saadhjawwadh.notebook.VOICE_NEW_NOTE"
                putExtra("voice_note_text", lastFinalText)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            }
            startActivity(noteIntent)
            hidePanel()
        }

        val params = WindowManager.LayoutParams(
            widthPx,
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.CENTER_HORIZONTAL or Gravity.BOTTOM
            y = (110 * density).toInt()
        }

        panelView = view
        try {
            wm.addView(view, params)
        } catch (_: Exception) {
            panelView = null
            bubbleView?.visibility = View.VISIBLE
            return
        }

        controller?.start(VoiceNativeStore.getActiveLanguage(this))
    }

    private fun hidePanel() {
        val v = panelView ?: return
        panelView = null
        panelTranscript = null
        panelLang = null
        panelLevel = null
        recordingActions = null
        resultActions = null
        try {
            windowManager?.removeView(v)
        } catch (_: Exception) {
        }
        bubbleView?.visibility = View.VISIBLE
    }

    override fun onStateChanged(state: NativeVoiceSessionController.State) {
        when (state) {
            NativeVoiceSessionController.State.LOADING -> {
                panelTranscript?.text = "Loading offline voice model..."
            }
            NativeVoiceSessionController.State.LISTENING -> {
                recordingActions?.visibility = View.VISIBLE
                resultActions?.visibility = View.GONE
                panelTranscript?.setText(R.string.voice_ime_listening)
            }
            NativeVoiceSessionController.State.FINALIZING -> {
                panelTranscript?.text = "Polishing..."
                panelLevel?.progress = 0
            }
            else -> {
                panelLevel?.progress = 0
            }
        }
    }

    override fun onLanguageResolved(langCode: String) {
        panelLang?.text = VoiceNativeStore.formatLanguagePill(this, langCode)
    }

    override fun onAudioLevel(level: Float) {
        panelLevel?.progress = (level * 100f).toInt().coerceIn(0, 100)
    }

    override fun onPartialTranscript(text: String) {
        if (text.isNotBlank()) {
            panelTranscript?.text = text
        }
    }

    override fun onFinalTranscript(text: String) {
        if (text.isBlank()) {
            hidePanel()
            return
        }
        lastFinalText = text
        panelTranscript?.text = text
        recordingActions?.visibility = View.GONE
        resultActions?.visibility = View.VISIBLE
    }

    override fun onError(message: String) {
        panelTranscript?.text = message
        recordingActions?.visibility = View.VISIBLE
        resultActions?.visibility = View.GONE
    }
}
