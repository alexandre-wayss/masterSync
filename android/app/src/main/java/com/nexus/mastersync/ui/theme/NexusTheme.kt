package com.nexus.mastersync.ui.theme

import android.provider.Settings
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.remember
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.dp

/**
 * Same tones as NexusPalette in the macOS app (NexusAppearance.swift): dark glass, teal accent, blue secondary.
 * `accent` is for text and icons; `fill` is for filled buttons and switches, with `accentInk` on top.
 * `panel` is the translucent glass of cards; `surface` is opaque (sheets, dialogs, text fields).
 */
@Immutable
data class NexusColors(
    val canvas: Color, val surface: Color, val panel: Color, val control: Color, val border: Color,
    val ink: Color, val muted: Color, val accent: Color, val fill: Color, val accentInk: Color,
    val accentSurface: Color, val connected: Color, val secondary: Color, val secondarySurface: Color,
    val dark: Boolean
)

val LightNexusColors = NexusColors(
    canvas = Color(0xFFF4F6F9), surface = Color(0xFFFFFFFF), panel = Color(0xA6FFFFFF), control = Color(0x0F141820),
    border = Color(0x17141820), ink = Color(0xFF14161B), muted = Color(0xFF5F6166), accent = Color(0xFF007950),
    fill = Color(0xFF0BC18D), accentInk = Color(0xFF06130D), accentSurface = Color(0x2E0BC18D),
    connected = Color(0xFF007950), secondary = Color(0xFF3461AC), secondarySurface = Color(0x1F3461AC), dark = false
)

val DarkNexusColors = NexusColors(
    canvas = Color(0xFF161820), surface = Color(0xFF1F2129), panel = Color(0x0FFFFFFF), control = Color(0x14FFFFFF),
    border = Color(0x17FFFFFF), ink = Color(0xFFF3F4F6), muted = Color(0xFFA3A5A9), accent = Color(0xFF5ED8A9),
    fill = Color(0xFF0BC18D), accentInk = Color(0xFF06130D), accentSurface = Color(0x2E0BC18D),
    connected = Color(0xFF5ED8A9), secondary = Color(0xFF9CC2FF), secondarySurface = Color(0x2E6BA4FF), dark = true
)

val LocalNexusColors = staticCompositionLocalOf { LightNexusColors }

@Composable
fun NexusTheme(dark: Boolean, content: @Composable () -> Unit) {
    val colors = if (dark) DarkNexusColors else LightNexusColors
    val scheme = with(colors) {
        val base = if (dark) darkColorScheme() else lightColorScheme()
        base.copy(
            primary = accent, onPrimary = accentInk, primaryContainer = accentSurface, onPrimaryContainer = ink,
            secondary = secondary, onSecondary = canvas, secondaryContainer = secondarySurface, onSecondaryContainer = ink,
            background = canvas, onBackground = ink, surface = surface, onSurface = ink,
            surfaceVariant = surface, onSurfaceVariant = muted, outline = border, outlineVariant = border,
            surfaceContainerLow = surface, surfaceContainer = surface, surfaceContainerHigh = surface,
            surfaceContainerHighest = surface
        )
    }
    CompositionLocalProvider(LocalNexusColors provides colors) {
        MaterialTheme(colorScheme = scheme, content = content)
    }
}

/**
 * Two soft color glows behind the glass, like NexusBackdrop on the Mac and the app icon:
 * teal at the lower left, blue at the upper right. Omitted when animations are turned off.
 */
@Composable
fun NexusBackdrop(modifier: Modifier = Modifier) {
    val colors = LocalNexusColors.current
    val context = LocalContext.current
    val reduced = remember(context) {
        Settings.Global.getFloat(context.contentResolver, Settings.Global.TRANSITION_ANIMATION_SCALE, 1f) == 0f
    }
    val radius = with(LocalDensity.current) { 340.dp.toPx() }
    BoxWithConstraints(modifier.fillMaxSize().background(colors.canvas)) {
        if (!reduced) {
            val w = constraints.maxWidth.toFloat()
            val h = constraints.maxHeight.toFloat()
            val strength = if (colors.dark) 0.30f else 0.22f
            Box(Modifier.fillMaxSize().background(Brush.radialGradient(
                listOf(Color(0xFF0BC18D).copy(alpha = strength), Color.Transparent),
                center = Offset(w * -0.08f, h * 0.80f), radius = radius)))
            Box(Modifier.fillMaxSize().background(Brush.radialGradient(
                listOf(Color(0xFF6BA4FF).copy(alpha = strength), Color.Transparent),
                center = Offset(w * 1.05f, h * 0.02f), radius = radius)))
        }
    }
}
