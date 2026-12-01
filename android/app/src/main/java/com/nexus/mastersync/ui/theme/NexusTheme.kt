package com.nexus.mastersync.ui.theme

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Shapes
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp

/**
 * Functional monochrome, the same system as NexusPalette in the macOS app.
 * Roughly 95% of the interface is ink, paper and neutral greys; color appears only when it states something:
 * [connected] green for a live link, [secondary] blue for data moving, [warn] amber for attention, [danger] red for errors.
 *
 * `accent` is the ink for text and icons that must stand out; `fill` is the solid of primary buttons and switches
 * (black on the light theme, white on the dark one), with `accentInk` drawn on top of it.
 * `panel` is the quiet secondary surface; `surface` is the opaque one for sheets, dialogs and fields.
 */
@Immutable
data class NexusColors(
    val canvas: Color, val surface: Color, val panel: Color, val control: Color, val border: Color,
    val ink: Color, val muted: Color, val accent: Color, val fill: Color, val accentInk: Color,
    val accentSurface: Color, val connected: Color, val secondary: Color, val secondarySurface: Color,
    val warn: Color, val danger: Color, val dangerInk: Color,
    val dark: Boolean
)

val LightNexusColors = NexusColors(
    canvas = Color(0xFFFFFFFF), surface = Color(0xFFF5F5F5), panel = Color(0xFFF5F5F5), control = Color(0x0F111111),
    border = Color(0x1F111111), ink = Color(0xFF111111), muted = Color(0xFF5C5C5C), accent = Color(0xFF111111),
    fill = Color(0xFF111111), accentInk = Color(0xFFFFFFFF), accentSurface = Color(0x14111111),
    connected = Color(0xFF0B7A3B), secondary = Color(0xFF1D5FD1), secondarySurface = Color(0x1A1D5FD1),
    warn = Color(0xFF8A5A00), danger = Color(0xFFB3261E), dangerInk = Color(0xFFFFFFFF), dark = false
)

val DarkNexusColors = NexusColors(
    canvas = Color(0xFF000000), surface = Color(0xFF151515), panel = Color(0xFF151515), control = Color(0x1AFFFFFF),
    border = Color(0x2EFFFFFF), ink = Color(0xFFFFFFFF), muted = Color(0xFFA6A6A6), accent = Color(0xFFFFFFFF),
    fill = Color(0xFFFFFFFF), accentInk = Color(0xFF000000), accentSurface = Color(0x1FFFFFFF),
    connected = Color(0xFF4ADE80), secondary = Color(0xFF6EA8FF), secondarySurface = Color(0x2E6EA8FF),
    warn = Color(0xFFFBBF24), danger = Color(0xFFFF6B63), dangerInk = Color(0xFF000000), dark = true
)

val LocalNexusColors = staticCompositionLocalOf { LightNexusColors }

/** Few radii, used everywhere: fields and chips, panels, sheets and dialogs. */
val NexusShapes = Shapes(
    extraSmall = RoundedCornerShape(8.dp), small = RoundedCornerShape(12.dp), medium = RoundedCornerShape(16.dp),
    large = RoundedCornerShape(24.dp), extraLarge = RoundedCornerShape(32.dp)
)

@Composable
fun NexusTheme(dark: Boolean, content: @Composable () -> Unit) {
    val colors = if (dark) DarkNexusColors else LightNexusColors
    // Static scheme on purpose: no dynamic color. Every role maps onto the monochrome palette, so any stock
    // Material component that slips into a screen still reads as masterSync.
    val scheme = with(colors) {
        val base = if (dark) darkColorScheme() else lightColorScheme()
        base.copy(
            primary = fill, onPrimary = accentInk, primaryContainer = accentSurface, onPrimaryContainer = ink,
            secondary = muted, onSecondary = canvas, secondaryContainer = control, onSecondaryContainer = ink,
            tertiary = this.secondary, onTertiary = canvas,
            background = canvas, onBackground = ink, surface = canvas, onSurface = ink,
            surfaceVariant = surface, onSurfaceVariant = muted, outline = border, outlineVariant = border,
            error = danger, onError = dangerInk, surfaceTint = Color.Transparent,
            surfaceContainerLowest = canvas, surfaceContainerLow = surface, surfaceContainer = surface,
            surfaceContainerHigh = surface, surfaceContainerHighest = surface, scrim = Color(0xFF000000)
        )
    }
    CompositionLocalProvider(LocalNexusColors provides colors) {
        MaterialTheme(colorScheme = scheme, typography = NexusTypography, shapes = NexusShapes, content = content)
    }
}

/** Flat paper (white) or ink (black). The old color glows are gone: the sculpture is the only thing with a light of its own. */
@Composable
fun NexusBackdrop(modifier: Modifier = Modifier) {
    Box(modifier.fillMaxSize().background(LocalNexusColors.current.canvas))
}
