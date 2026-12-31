package com.saadhjawwadh.notebook.voice

import android.Manifest
import android.annotation.SuppressLint
import android.app.PendingIntent
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.provider.Settings
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService
import androidx.core.content.ContextCompat
import com.saadhjawwadh.notebook.MainActivity

/**
 * Android Quick Settings tile toggling the optional Floating Offline Voice Bubble.
 */
class VoiceQuickTileService : TileService() {

    override fun onStartListening() {
        super.onStartListening()
        refreshTile()
    }

    override fun onClick() {
        super.onClick()
        if (FloatingVoiceBubbleService.isRunning.get()) {
            FloatingVoiceBubbleService.stop(this)
            refreshTile(active = false)
            return
        }

        val ready = VoiceNativeStore.hasRequiredModels(this) &&
            Settings.canDrawOverlays(this) &&
            ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO) ==
            PackageManager.PERMISSION_GRANTED

        if (ready && FloatingVoiceBubbleService.start(this)) {
            refreshTile(active = true)
            return
        }

        val settingsIntent = Intent(this, MainActivity::class.java).apply {
            action = "com.saadhjawwadh.notebook.OPEN_VOICE_SETTINGS"
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        }
        launchAndCollapse(settingsIntent)
    }

    @SuppressLint("StartActivityAndCollapseDeprecated")
    private fun launchAndCollapse(intent: Intent) {
        if (Build.VERSION.SDK_INT >= 34) {
            val pi = PendingIntent.getActivity(
                this,
                42,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            startActivityAndCollapse(pi)
        } else {
            @Suppress("DEPRECATION")
            startActivityAndCollapse(intent)
        }
    }

    private fun refreshTile(active: Boolean = FloatingVoiceBubbleService.isRunning.get()) {
        val tile = qsTile ?: return
        tile.state = if (active) Tile.STATE_ACTIVE else Tile.STATE_INACTIVE
        tile.label = "Offline Voice"
        tile.updateTile()
    }
}
