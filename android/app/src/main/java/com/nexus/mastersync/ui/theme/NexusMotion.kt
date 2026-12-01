package com.nexus.mastersync.ui.theme

import android.provider.Settings
import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.animation.core.tween
import androidx.compose.foundation.interaction.InteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalContext

/** One easing family for the whole app: exponential ease-out from an already visible default. */
object NexusMotion {
    val Out = CubicBezierEasing(0.16f, 1f, 0.3f, 1f)
    val InOut = CubicBezierEasing(0.65f, 0f, 0.35f, 1f)
    const val Quick = 140
    const val Short = 240
    const val Medium = 420
    const val Long = 700

    fun <T> out(ms: Int = Short) = tween<T>(ms, easing = Out)
}

/** True when the system "Remove animations" setting (or its duration scale of zero) is on. Motion then becomes a cut. */
@Composable
fun rememberReducedMotion(): Boolean {
    val context = LocalContext.current
    return remember(context) {
        val resolver = context.contentResolver
        Settings.Global.getFloat(resolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f) == 0f ||
            Settings.Global.getFloat(resolver, Settings.Global.TRANSITION_ANIMATION_SCALE, 1f) == 0f
    }
}

/** A tactile press: the control gives a few percent under the finger and springs back. Does nothing with reduced motion. */
@Composable
fun Modifier.pressScale(source: InteractionSource, pressedScale: Float = 0.97f): Modifier {
    val pressed by source.collectIsPressedAsState()
    val reduced = rememberReducedMotion()
    val scale by animateFloatAsState(if (pressed && !reduced) pressedScale else 1f,
        NexusMotion.out(NexusMotion.Quick), label = "press")
    return graphicsLayer { scaleX = scale; scaleY = scale }
}
