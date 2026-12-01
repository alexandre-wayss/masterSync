package com.nexus.mastersync.ui.components

import androidx.annotation.DrawableRes
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsFocusedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import com.nexus.mastersync.ui.theme.LocalNexusColors
import com.nexus.mastersync.ui.theme.NexusMotion
import com.nexus.mastersync.ui.theme.pressScale
import com.nexus.mastersync.ui.theme.rememberReducedMotion

val PanelShape = RoundedCornerShape(20.dp)

// ───────────────────────────── Buttons ─────────────────────────────

/** Primary is solid ink (black on light, white on dark). Secondary is a hairline outline. Tertiary is text only. Destructive is solid red. */
enum class ButtonKind { Primary, Secondary, Tertiary, Destructive }

@Composable
fun NexusButton(text: String, onClick: () -> Unit, modifier: Modifier = Modifier, kind: ButtonKind = ButtonKind.Primary,
                enabled: Boolean = true, @DrawableRes icon: Int? = null) {
    val c = LocalNexusColors.current
    val source = remember { MutableInteractionSource() }
    val (container, content) = when (kind) {
        ButtonKind.Primary -> c.fill to c.accentInk
        ButtonKind.Secondary -> Color.Transparent to c.ink
        ButtonKind.Tertiary -> Color.Transparent to c.ink
        ButtonKind.Destructive -> c.danger to c.dangerInk
    }
    val dim = if (enabled) 1f else 0.38f
    Surface(onClick = onClick, enabled = enabled, interactionSource = source, shape = CircleShape,
        color = container.copy(alpha = container.alpha * dim), contentColor = content.copy(alpha = dim),
        border = if (kind == ButtonKind.Secondary) BorderStroke(1.dp, c.border.copy(alpha = c.border.alpha * dim)) else null,
        modifier = modifier.defaultMinSize(minHeight = 48.dp).pressScale(source)) {
        Row(Modifier.padding(horizontal = if (kind == ButtonKind.Tertiary) 12.dp else 22.dp, vertical = 10.dp),
            horizontalArrangement = Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally),
            verticalAlignment = Alignment.CenterVertically) {
            if (icon != null) Icon(painterResource(icon), contentDescription = null, Modifier.size(20.dp))
            Text(text, style = MaterialTheme.typography.labelLarge, maxLines = 1, overflow = TextOverflow.Ellipsis)
        }
    }
}

/** Kept for the existing screens; [prominent] and [selected] are the primary button, anything else is secondary. */
@Composable
fun Pill(text: String, onClick: () -> Unit, modifier: Modifier = Modifier, prominent: Boolean = false,
         enabled: Boolean = true, selected: Boolean = false) {
    NexusButton(text, onClick, modifier, if (prominent || selected) ButtonKind.Primary else ButtonKind.Secondary, enabled)
}

// ───────────────────────────── Surfaces ─────────────────────────────

@Composable
fun NexusPanel(modifier: Modifier = Modifier, highlighted: Boolean = false, onClick: (() -> Unit)? = null,
               content: @Composable ColumnScope.() -> Unit) {
    val c = LocalNexusColors.current
    val border = if (highlighted) BorderStroke(1.5.dp, c.ink) else null
    val body: @Composable () -> Unit = {
        Column(Modifier.fillMaxWidth().padding(18.dp), verticalArrangement = Arrangement.spacedBy(10.dp), content = content)
    }
    if (onClick != null) {
        val source = remember { MutableInteractionSource() }
        Surface(onClick = onClick, interactionSource = source, modifier = modifier.fillMaxWidth().pressScale(source, 0.985f),
            shape = PanelShape, color = c.panel, contentColor = c.ink, border = border, content = body)
    } else {
        Surface(modifier = modifier.fillMaxWidth(), shape = PanelShape, color = c.panel, contentColor = c.ink,
            border = border, content = body)
    }
}

// ───────────────────────────── State ─────────────────────────────

/** What a state means. Color is never the only signal: every tone also has its own mark and its own word. */
enum class ChipTone { Ok, Transfer, Warn, Error, Off }

@Composable
private fun toneColor(tone: ChipTone): Color {
    val c = LocalNexusColors.current
    return when (tone) {
        ChipTone.Ok -> c.connected
        ChipTone.Transfer -> c.secondary
        ChipTone.Warn -> c.warn
        ChipTone.Error -> c.danger
        ChipTone.Off -> c.muted
    }
}

/** The small mark in front of a state: solid for something live, hollow for something off. */
@Composable
fun StateDot(tone: ChipTone, modifier: Modifier = Modifier, size: Dp = 8.dp) {
    val color = toneColor(tone)
    Box(modifier.size(size).clip(CircleShape).let {
        if (tone == ChipTone.Off) it.border(1.5.dp, color, CircleShape) else it.background(color)
    })
}

@Composable
fun StatusChip(text: String, tone: ChipTone) {
    val c = LocalNexusColors.current
    Surface(shape = CircleShape, color = c.control, contentColor = c.ink) {
        Row(Modifier.padding(start = 10.dp, end = 12.dp, top = 6.dp, bottom = 6.dp),
            verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(7.dp)) {
            StateDot(tone)
            Text(text, style = MaterialTheme.typography.labelMedium, maxLines = 1)
        }
    }
}

// ───────────────────────────── Controls ─────────────────────────────

/** Monochrome switch: ink track and paper thumb when on; hairline track and a small grey thumb when off. */
@Composable
fun NexusSwitch(checked: Boolean, onChange: ((Boolean) -> Unit)?, modifier: Modifier = Modifier, enabled: Boolean = true) {
    val c = LocalNexusColors.current
    val haptic = LocalHapticFeedback.current
    val reduced = rememberReducedMotion()
    val progress by animateFloatAsState(if (checked) 1f else 0f,
        if (reduced) tween(0) else spring(dampingRatio = 0.7f, stiffness = 520f), label = "switch")
    val track by animateColorAsState(if (checked) c.fill else c.control, tween(if (reduced) 0 else NexusMotion.Short), label = "track")
    val thumb by animateColorAsState(if (checked) c.accentInk else c.muted, tween(if (reduced) 0 else NexusMotion.Short), label = "thumb")
    val thumbSize by animateDpAsState(if (checked) 24.dp else 16.dp, tween(if (reduced) 0 else NexusMotion.Short), label = "size")
    val alpha = if (enabled) 1f else 0.38f
    Box(modifier.size(width = 60.dp, height = 48.dp).let {
        if (onChange != null) it.toggleable(checked, enabled, Role.Switch) {
            haptic.performHapticFeedback(if (it) HapticFeedbackType.ToggleOn else HapticFeedbackType.ToggleOff)
            onChange(it)
        } else it
    }, contentAlignment = Alignment.Center) {
        Box(Modifier.size(width = 52.dp, height = 32.dp).graphicsLayer { this.alpha = alpha }
            .clip(CircleShape).background(track)
            .border(1.5.dp, if (checked) Color.Transparent else c.border, CircleShape)) {
            // Thumb centre runs from 16 dp (off) to 36 dp (on); it grows from 16 to 24 dp as the switch turns on.
            Box(Modifier.align(Alignment.CenterStart).offset(x = 16.dp + 20.dp * progress - thumbSize / 2)
                .size(thumbSize).clip(CircleShape).background(thumb))
        }
    }
}

@Composable
fun ToggleRow(title: String, checked: Boolean, onChange: (Boolean) -> Unit, subtitle: String? = null,
              enabled: Boolean = true) {
    Row(Modifier.fillMaxWidth().defaultMinSize(minHeight = 56.dp).semantics(mergeDescendants = true) {
        stateDescription = if (checked) "Ligado" else "Desligado"
    }, verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
        Column(Modifier.weight(1f).padding(vertical = 6.dp)) {
            Text(title, style = MaterialTheme.typography.bodyLarge)
            if (subtitle != null) Muted(subtitle)
        }
        NexusSwitch(checked, onChange, enabled = enabled)
    }
}

/** A row of exclusive choices with an ink pill that slides to the selected one (for example Completa, Suave, Desativada). */
@Composable
fun <T> NexusSegmented(options: List<Pair<T, String>>, selected: T, onSelect: (T) -> Unit, modifier: Modifier = Modifier) {
    val c = LocalNexusColors.current
    val reduced = rememberReducedMotion()
    val index = options.indexOfFirst { it.first == selected }.coerceAtLeast(0)
    BoxWithConstraints(modifier.fillMaxWidth().height(52.dp).clip(CircleShape).background(c.control).padding(4.dp)) {
        val segment = maxWidth / options.size
        val x by animateDpAsState(segment * index, if (reduced) tween(0) else spring(dampingRatio = 0.82f, stiffness = 420f),
            label = "segment")
        Box(Modifier.offset(x = x).width(segment).fillMaxHeight().clip(CircleShape).background(c.fill))
        Row(Modifier.fillMaxWidth().selectableGroup()) {
            options.forEach { (value, label) ->
                val isSelected = value == selected
                val color by animateColorAsState(if (isSelected) c.accentInk else c.ink, tween(if (reduced) 0 else NexusMotion.Short),
                    label = "label")
                Box(Modifier.weight(1f).fillMaxHeight().clip(CircleShape)
                    .selectable(isSelected, role = Role.RadioButton, onClick = { onSelect(value) }),
                    contentAlignment = Alignment.Center) {
                    Text(label, color = color, style = MaterialTheme.typography.labelMedium, maxLines = 1,
                        overflow = TextOverflow.Ellipsis)
                }
            }
        }
    }
}

/** Label above, hairline field below that turns to ink when focused. The error line names the problem. */
@Composable
fun NexusTextField(value: String, onValueChange: (String) -> Unit, label: String, modifier: Modifier = Modifier,
                   placeholder: String? = null, error: String? = null, enabled: Boolean = true, singleLine: Boolean = true,
                   keyboardOptions: KeyboardOptions = KeyboardOptions.Default, keyboardActions: KeyboardActions = KeyboardActions.Default,
                   visualTransformation: VisualTransformation = VisualTransformation.None) {
    val c = LocalNexusColors.current
    val source = remember { MutableInteractionSource() }
    val focused by source.collectIsFocusedAsState()
    val stroke by animateColorAsState(when {
        error != null -> c.danger
        focused -> c.ink
        else -> c.border
    }, tween(NexusMotion.Short), label = "field")
    Column(modifier, verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Text(label, style = MaterialTheme.typography.labelMedium, color = c.muted)
        BasicTextField(value, onValueChange, Modifier.fillMaxWidth(), enabled = enabled, singleLine = singleLine,
            interactionSource = source, keyboardOptions = keyboardOptions, keyboardActions = keyboardActions,
            visualTransformation = visualTransformation, cursorBrush = SolidColor(c.ink),
            textStyle = MaterialTheme.typography.bodyLarge.copy(color = c.ink),
            decorationBox = { inner ->
                Box(Modifier.fillMaxWidth().defaultMinSize(minHeight = 52.dp)
                    .clip(RoundedCornerShape(14.dp)).background(c.control)
                    .border(if (focused || error != null) 1.5.dp else 1.dp, stroke, RoundedCornerShape(14.dp))
                    .padding(horizontal = 16.dp, vertical = 12.dp), contentAlignment = Alignment.CenterStart) {
                    if (value.isEmpty() && placeholder != null) Text(placeholder, style = MaterialTheme.typography.bodyLarge, color = c.muted)
                    inner()
                }
            })
        if (error != null) Text(error, style = MaterialTheme.typography.bodySmall, color = c.danger)
    }
}

// ───────────────────────────── Feedback ─────────────────────────────

@Composable
fun Banner(text: String, action: String?, modifier: Modifier = Modifier, onAction: () -> Unit) =
    NexusAlert(text, action, ChipTone.Off, onAction, modifier)

/** An inline notice. [tone] adds a colored mark and a tinted edge only when the message states something. */
@Composable
fun NexusAlert(text: String, action: String?, tone: ChipTone, onAction: () -> Unit, modifier: Modifier = Modifier) {
    val c = LocalNexusColors.current
    val edge = if (tone == ChipTone.Off) c.border else toneColor(tone).copy(alpha = 0.55f)
    Surface(modifier, shape = RoundedCornerShape(16.dp), color = c.control, contentColor = c.ink, border = BorderStroke(1.dp, edge)) {
        Row(Modifier.fillMaxWidth().padding(start = 16.dp, top = 2.dp, bottom = 2.dp, end = 4.dp),
            verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            if (tone != ChipTone.Off) StateDot(tone)
            Text(text, Modifier.weight(1f).padding(vertical = 10.dp), style = MaterialTheme.typography.bodyMedium)
            if (action != null) NexusButton(action, onAction, kind = ButtonKind.Tertiary)
        }
    }
}

/**
 * The thread of the transfer: a hairline with a solid stretch and a small block of data riding its head.
 * [progress] null means unknown length: three blocks travel along the line. [forward] picks the direction
 * (phone to Mac is left to right). With reduced motion the blocks stand still.
 */
@Composable
fun ThreadProgress(progress: Float?, modifier: Modifier = Modifier, tone: ChipTone = ChipTone.Off, forward: Boolean = true) {
    val c = LocalNexusColors.current
    val reduced = rememberReducedMotion()
    val color = if (tone == ChipTone.Off) c.ink else toneColor(tone)
    val shown by animateFloatAsState((progress ?: 0f).coerceIn(0f, 1f), tween(if (reduced) 0 else NexusMotion.Medium, easing = NexusMotion.Out),
        label = "thread")
    val travel = if (progress == null && !reduced) {
        val t = rememberInfiniteTransition(label = "thread-run")
        t.animateFloat(0f, 1f, infiniteRepeatable(tween(1800, easing = androidx.compose.animation.core.LinearEasing), RepeatMode.Restart),
            label = "travel").value
    } else 0.5f
    Canvas(modifier.fillMaxWidth().height(12.dp).semantics {
        if (progress != null) stateDescription = "${(shown * 100).toInt()} por cento"
    }) {
        val y = size.height / 2
        val line = 2.dp.toPx()
        val block = 8.dp.toPx()
        drawLine(c.border, Offset(0f, y), Offset(size.width, y), line, StrokeCap.Round)
        if (progress != null) {
            val head = size.width * shown
            val from = if (forward) 0f else size.width
            val to = if (forward) head else size.width - head
            drawLine(color, Offset(from, y), Offset(to, y), line, StrokeCap.Round)
            if (shown in 0.001f..0.999f) drawRoundRect(color, Offset(to - block / 2, y - block / 2), Size(block, block),
                androidx.compose.ui.geometry.CornerRadius(2.dp.toPx()))
        } else {
            for (i in 0 until 3) {
                val f = ((travel + i / 3f) % 1f)
                val x = if (forward) f * size.width else size.width - f * size.width
                val fade = 1f - kotlin.math.abs(f - 0.5f) * 2f
                drawRoundRect(color.copy(alpha = 0.25f + 0.75f * fade), Offset(x - block / 2, y - block / 2), Size(block, block),
                    androidx.compose.ui.geometry.CornerRadius(2.dp.toPx()))
            }
        }
    }
}

/** The two pieces of the sculpture, apart: nothing is connected here yet. Drawn, never an emoji or a stock glyph. */
@Composable
fun EmptyState(title: String, body: String, modifier: Modifier = Modifier, action: String? = null, onAction: () -> Unit = {}) {
    val c = LocalNexusColors.current
    val reduced = rememberReducedMotion()
    val gap = if (reduced) 0f else {
        val t = rememberInfiniteTransition(label = "empty")
        t.animateFloat(0f, 1f, infiniteRepeatable(tween(4200, easing = NexusMotion.InOut), RepeatMode.Reverse), label = "gap").value
    }
    Column(modifier.fillMaxWidth().padding(top = 12.dp, bottom = 8.dp),
        horizontalAlignment = Alignment.Start, verticalArrangement = Arrangement.spacedBy(10.dp)) {
        Canvas(Modifier.size(width = 72.dp, height = 56.dp)) {
            val w = 6.dp.toPx()
            val pull = gap * 5.dp.toPx()
            val stroke = Stroke(w, cap = StrokeCap.Round)
            drawArc(c.ink, 130f, 100f, false, Offset(w, w), Size(size.height * 1.2f - 2 * w, size.height - 2 * w), style = stroke)
            drawArc(c.muted, -50f, 100f, false, Offset(size.width - size.height * 1.2f + w + pull, w),
                Size(size.height * 1.2f - 2 * w, size.height - 2 * w), style = stroke)
        }
        Text(title, style = MaterialTheme.typography.headlineSmall)
        Muted(body)
        if (action != null) {
            Spacer(Modifier.height(6.dp))
            NexusButton(action, onAction, kind = ButtonKind.Secondary)
        }
    }
}

// ───────────────────────────── Overlays ─────────────────────────────

class DialogAction(val label: String, val kind: ButtonKind = ButtonKind.Primary, val enabled: Boolean = true,
                   val onClick: () -> Unit)

/** Interrupts only for a decision. Confirm is the solid button; dismiss is text. A destructive decision passes [ButtonKind.Destructive]. */
@Composable
fun NexusDialog(title: String, onDismiss: () -> Unit, confirm: DialogAction, dismiss: DialogAction? = null,
                content: @Composable () -> Unit = {}) {
    val c = LocalNexusColors.current
    Dialog(onDismissRequest = onDismiss) {
        Surface(shape = RoundedCornerShape(28.dp), color = c.surface, contentColor = c.ink, border = BorderStroke(1.dp, c.border)) {
            Column(Modifier.padding(start = 24.dp, end = 24.dp, top = 28.dp, bottom = 16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Text(title, style = MaterialTheme.typography.headlineSmall)
                ProvideMutedBody(content)
                Row(Modifier.fillMaxWidth().padding(top = 8.dp), horizontalArrangement = Arrangement.spacedBy(8.dp, Alignment.End),
                    verticalAlignment = Alignment.CenterVertically) {
                    if (dismiss != null) NexusButton(dismiss.label, dismiss.onClick, kind = ButtonKind.Tertiary, enabled = dismiss.enabled)
                    NexusButton(confirm.label, confirm.onClick, kind = confirm.kind, enabled = confirm.enabled)
                }
            }
        }
    }
}

@Composable
private fun ProvideMutedBody(content: @Composable () -> Unit) {
    androidx.compose.runtime.CompositionLocalProvider(
        androidx.compose.material3.LocalContentColor provides LocalNexusColors.current.muted) { content() }
}

/** The bottom sheet of the app: quiet surface, large top radius, a small ink handle, system insets respected. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun NexusSheet(onDismiss: () -> Unit, content: @Composable ColumnScope.() -> Unit) {
    val c = LocalNexusColors.current
    ModalBottomSheet(onDismissRequest = onDismiss, sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        containerColor = c.surface, contentColor = c.ink, shape = RoundedCornerShape(topStart = 28.dp, topEnd = 28.dp),
        tonalElevation = 0.dp,
        dragHandle = {
            Box(Modifier.padding(top = 12.dp, bottom = 8.dp).size(width = 36.dp, height = 4.dp).clip(CircleShape).background(c.border))
        }, content = content)
}

// ───────────────────────────── Structure ─────────────────────────────

@Composable
fun ScreenHeader(title: String, modifier: Modifier = Modifier, subtitle: String? = null) {
    Column(modifier.fillMaxWidth().padding(top = 8.dp, bottom = 12.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Text(title, style = MaterialTheme.typography.headlineLarge, modifier = Modifier.semantics { heading() })
        if (subtitle != null) Muted(subtitle)
    }
}

/** The title of a group of rows on a settings-like screen: large, with air above it and a little below. */
@Composable
fun GroupHeading(text: String) {
    Text(text, Modifier.padding(top = 28.dp, bottom = 4.dp).semantics { heading() },
        style = MaterialTheme.typography.titleLarge)
}

@Composable
fun SectionLabel(text: String) {
    Text(text, color = LocalNexusColors.current.muted, style = MaterialTheme.typography.titleSmall,
        modifier = Modifier.padding(start = 2.dp, top = 12.dp).semantics { heading() })
}

@Composable
fun Muted(text: String, modifier: Modifier = Modifier) {
    Text(text, modifier, color = LocalNexusColors.current.muted, style = MaterialTheme.typography.bodyMedium)
}

class NavItem(val label: String, @DrawableRes val icon: Int)

/** The same bar turned on its side for windows from 600 dp wide: tablets, unfolded phones, a phone on its side. */
@Composable
fun NexusNavRail(items: List<NavItem>, selected: Int, onSelect: (Int) -> Unit, modifier: Modifier = Modifier) {
    val c = LocalNexusColors.current
    val reduced = rememberReducedMotion()
    Column(modifier.width(92.dp).fillMaxHeight().background(c.canvas).statusBarsPadding().navigationBarsPadding()
        .padding(vertical = 12.dp).selectableGroup(), verticalArrangement = Arrangement.spacedBy(8.dp, Alignment.CenterVertically),
        horizontalAlignment = Alignment.CenterHorizontally) {
        items.forEachIndexed { i, item ->
            val on = i == selected
            val tint by animateColorAsState(if (on) c.ink else c.muted, tween(if (reduced) 0 else NexusMotion.Short), label = "rail")
            val bar by animateDpAsState(if (on) 20.dp else 0.dp, if (reduced) tween(0) else spring(0.8f, 500f), label = "rail-bar")
            val source = remember { MutableInteractionSource() }
            Row(Modifier.fillMaxWidth().defaultMinSize(minHeight = 64.dp)
                .selectable(on, interactionSource = source, indication = null, role = Role.Tab) { onSelect(i) }
                .pressScale(source, 0.94f), verticalAlignment = Alignment.CenterVertically) {
                Box(Modifier.size(width = 3.dp, height = bar).clip(CircleShape).background(c.ink))
                Column(Modifier.weight(1f), horizontalAlignment = Alignment.CenterHorizontally) {
                    Icon(painterResource(item.icon), contentDescription = null, tint = tint, modifier = Modifier.size(24.dp))
                    Text(item.label, style = MaterialTheme.typography.labelSmall, color = tint, maxLines = 1)
                }
            }
        }
    }
}

/** Bottom navigation: no container, no pill. The current destination is ink with a short bar that grows under its icon. */
@Composable
fun NexusNavBar(items: List<NavItem>, selected: Int, onSelect: (Int) -> Unit, modifier: Modifier = Modifier) {
    val c = LocalNexusColors.current
    val reduced = rememberReducedMotion()
    Row(modifier.fillMaxWidth().background(c.canvas.copy(alpha = 0.96f)).navigationBarsPadding()
        .height(64.dp).selectableGroup(), verticalAlignment = Alignment.CenterVertically) {
        items.forEachIndexed { i, item ->
            val on = i == selected
            val tint by animateColorAsState(if (on) c.ink else c.muted, tween(if (reduced) 0 else NexusMotion.Short), label = "tab")
            val bar by animateDpAsState(if (on) 20.dp else 0.dp, if (reduced) tween(0) else spring(0.8f, 500f), label = "bar")
            val source = remember { MutableInteractionSource() }
            Column(Modifier.weight(1f).fillMaxHeight()
                .selectable(on, interactionSource = source, indication = null, role = Role.Tab) { onSelect(i) }
                .pressScale(source, 0.94f),
                horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center) {
                Box(Modifier.padding(bottom = 4.dp).size(width = bar, height = 3.dp).clip(CircleShape).background(c.ink))
                Icon(painterResource(item.icon), contentDescription = null, tint = tint, modifier = Modifier.size(24.dp))
                Text(item.label, style = MaterialTheme.typography.labelSmall, color = tint, maxLines = 1)
            }
        }
    }
}
