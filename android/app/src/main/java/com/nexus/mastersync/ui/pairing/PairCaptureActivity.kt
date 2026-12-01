package com.nexus.mastersync.ui.pairing

import android.view.View
import androidx.core.view.ViewCompat
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import com.journeyapps.barcodescanner.CaptureActivity
import com.journeyapps.barcodescanner.DecoratedBarcodeView
import com.nexus.mastersync.R

/**
 * The QR scanner screen, drawn for masterSync: black, one white frame, short instructions. It is still the
 * library's CaptureActivity, so decoding, the camera and the result contract are exactly what they were; only the
 * layout changed. Closing it hands back no code, and the app stays where it was.
 */
class PairCaptureActivity : CaptureActivity() {
    override fun initializeContent(): DecoratedBarcodeView {
        setContentView(R.layout.pair_capture)
        val root = findViewById<View>(R.id.pair_root)
        WindowCompat.getInsetsController(window, root).apply {
            isAppearanceLightStatusBars = false
            isAppearanceLightNavigationBars = false
        }
        val top = root.findViewById<View>(R.id.pair_header)
        val baseTop = top.paddingTop
        val close = root.findViewById<View>(R.id.pair_close)
        val closeTop = (close.layoutParams as android.widget.FrameLayout.LayoutParams).topMargin
        ViewCompat.setOnApplyWindowInsetsListener(root) { _, insets ->
            val bars = insets.getInsets(WindowInsetsCompat.Type.systemBars() or WindowInsetsCompat.Type.displayCutout())
            top.setPadding(top.paddingLeft, baseTop + bars.top, top.paddingRight, top.paddingBottom)
            root.setPadding(0, 0, 0, bars.bottom)
            (close.layoutParams as android.widget.FrameLayout.LayoutParams).let {
                it.topMargin = closeTop + bars.top
                close.layoutParams = it
            }
            insets
        }
        close.setOnClickListener { finish() }
        return findViewById(R.id.zxing_barcode_scanner)
    }
}
