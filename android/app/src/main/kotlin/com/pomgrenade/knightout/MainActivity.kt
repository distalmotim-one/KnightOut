package com.pomgrenade.knightout

import android.os.Build
import android.os.Bundle
import android.view.Display
import androidx.core.view.WindowCompat
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        // Edge-to-edge is enforced on Android 15+ (targetSdk 35+); opt in explicitly
        // so older versions behave identically. Must run before super.onCreate().
        WindowCompat.setDecorFitsSystemWindows(window, false)
        super.onCreate(savedInstanceState)
        requestHighestRefreshRate()
    }

    /**
     * Asks for the display's fastest mode at the current resolution (e.g. 120 Hz),
     * which many devices otherwise keep at 60 Hz for apps. The board's animations
     * are budgeted for 120 FPS (see CLAUDE.md).
     */
    private fun requestHighestRefreshRate() {
        val display: Display = (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            display
        } else {
            @Suppress("DEPRECATION")
            windowManager.defaultDisplay
        }) ?: return
        val current = display.mode
        val fastest = display.supportedModes
            .filter {
                it.physicalWidth == current.physicalWidth &&
                    it.physicalHeight == current.physicalHeight
            }
            .maxByOrNull { it.refreshRate } ?: return
        window.attributes = window.attributes.also {
            it.preferredDisplayModeId = fastest.modeId
        }
    }
}
