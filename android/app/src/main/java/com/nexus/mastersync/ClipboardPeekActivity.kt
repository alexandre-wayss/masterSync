package com.nexus.mastersync

import android.app.Activity
import android.os.Bundle

/**
 * An invisible window that exists for a moment after a copy made in another app: with focus, Android lets masterSync read
 * the clipboard and send it to the Mac. It closes as soon as it has read.
 */
class ClipboardPeekActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        overridePendingTransitionCompat()
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (!hasFocus) return
        (application as NexusApplication).nexus.peekClipboard()
        finish()
        overridePendingTransitionCompat()
    }

    @Suppress("DEPRECATION")
    private fun overridePendingTransitionCompat() = overridePendingTransition(0, 0)
}
