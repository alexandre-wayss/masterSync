package com.nexus.mastersync.ui.components

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.unit.dp
import com.nexus.mastersync.ui.theme.LocalNexusColors
import com.nexus.mastersync.ui.theme.NexusMotion
import com.nexus.mastersync.ui.theme.rememberReducedMotion
import com.nexus.mastersync.ui.transfer.TransferBlocks

/**
 * "O fio" for a file in motion: one hairline between the phone and the Mac, with the file drawn as the small blocks
 * it really travels in. Each block lights as its bytes land and gives one small pulse; a packet rides the head of
 * the line in the direction of travel (phone to Mac is left to right). Everything is a function of the real offset:
 * no looping decoration. When [done] the line closes, a sweep crosses it once and a check mark settles at the
 * destination. With reduced motion the packet and sweep stand still.
 */
@Composable
fun TransferThread(offset: Long, size: Long, sending: Boolean, modifier: Modifier = Modifier, done: Boolean = false,
                   tone: ChipTone = ChipTone.Transfer) {
    val c = LocalNexusColors.current
    val reduced = rememberReducedMotion()
    val ink = if (done) c.ink else if (tone == ChipTone.Off) c.ink else c.secondary
    Column(modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(6.dp)) {
        BoxWithConstraints(Modifier.fillMaxWidth().height(22.dp)) {
            val cellStep = 13.dp
            val cells = TransferBlocks.cells(size, (maxWidth / cellStep).toInt().coerceIn(4, 40))
            val (whole, part) = if (done) cells to 0f else TransferBlocks.landed(offset, size, cells)
            val shownPart by animateFloatAsState(part, tween(if (reduced) 0 else 160, easing = LinearEasing), label = "part")

            // One small pulse each time another block lands.
            val pulse = remember { Animatable(0f) }
            var seen by remember { mutableIntStateOf(whole) }
            LaunchedEffect(whole) {
                if (whole > seen && !reduced) { pulse.snapTo(1f); pulse.animateTo(0f, NexusMotion.out(420)) }
                seen = whole
            }
            // The sweep that crosses a finished thread, once.
            val sweep = remember { Animatable(if (done) 1f else 0f) }
            LaunchedEffect(done) {
                if (done && !reduced) { sweep.snapTo(0f); sweep.animateTo(1f, tween(700, easing = NexusMotion.Out)) }
                else sweep.snapTo(if (done) 1f else 0f)
            }
            // The packet breathes while data is moving; at rest it stays put.
            val breath = if (!done && !reduced) {
                rememberInfiniteTransition(label = "packet").animateFloat(0.78f, 1f,
                    infiniteRepeatable(tween(900, easing = NexusMotion.InOut), RepeatMode.Reverse), label = "breath").value
            } else 1f

            Canvas(Modifier.fillMaxWidth().height(22.dp).semantics {
                stateDescription = if (done) "Concluído" else
                    "${if (sending) "Enviando" else "Recebendo"}, ${(if (size > 0) offset * 100 / size else 0)} por cento"
            }) {
                val w = this.size.width
                val y = this.size.height / 2
                val line = 2.dp.toPx()
                val step = w / cells
                val cell = minOf(8.dp.toPx(), step * 0.62f)
                fun cx(index: Int): Float {
                    val position = if (sending) index else cells - 1 - index
                    return step * position + step / 2
                }
                drawLine(c.border, Offset(0f, y), Offset(w, y), line, StrokeCap.Round)
                for (i in 0 until cells) {
                    val center = cx(i)
                    val topLeft = Offset(center - cell / 2, y - cell / 2)
                    val corner = CornerRadius(2.dp.toPx())
                    when {
                        i < whole -> {
                            val fresh = if (i == whole - 1) pulse.value else 0f
                            if (fresh > 0f) drawRoundRect(ink.copy(alpha = 0.22f * fresh), Offset(center - cell, y - cell),
                                Size(cell * 2, cell * 2), CornerRadius(cell))
                            drawRoundRect(ink, topLeft, Size(cell, cell), corner)
                        }
                        i == whole && shownPart > 0f -> {
                            drawRoundRect(c.border, topLeft, Size(cell, cell), corner, style = Stroke(1.dp.toPx()))
                            drawRoundRect(ink.copy(alpha = shownPart), topLeft, Size(cell, cell), corner)
                        }
                        else -> drawRoundRect(c.border, topLeft, Size(cell, cell), corner, style = Stroke(1.dp.toPx()))
                    }
                }
                if (!done && whole < cells) {
                    // The packet: a block slightly larger than the others, riding the head of the line.
                    val head = (whole + shownPart).coerceAtMost(cells.toFloat())
                    val headX = if (sending) step * head else w - step * head
                    val packet = cell * 1.5f
                    drawCircle(ink.copy(alpha = 0.16f * breath), packet * 1.1f, Offset(headX, y))
                    drawRoundRect(ink.copy(alpha = breath), Offset(headX - packet / 2, y - packet / 2), Size(packet, packet),
                        CornerRadius(3.dp.toPx()))
                }
                if (done && sweep.value in 0.01f..0.99f) {
                    val x = if (sending) w * sweep.value else w * (1 - sweep.value)
                    drawLine(ink.copy(alpha = 0.5f), Offset(x, y - cell), Offset(x, y + cell), 2.dp.toPx(), StrokeCap.Round)
                }
                if (done) {
                    // A check mark at the destination end.
                    val endX = if (sending) w - 9.dp.toPx() else 9.dp.toPx()
                    val k = 4.dp.toPx() * sweep.value.coerceIn(0f, 1f)
                    val path = Path().apply {
                        moveTo(endX - k, y); lineTo(endX - k * 0.25f, y + k * 0.8f); lineTo(endX + k, y - k * 0.8f)
                    }
                    drawCircle(c.canvas, 9.dp.toPx(), Offset(endX, y))
                    drawPath(path, ink, style = Stroke(2.dp.toPx(), cap = StrokeCap.Round, join = StrokeJoin.Round))
                }
            }
        }
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
            val start = if (sending) "Celular" else "Mac"
            val end = if (sending) "Mac" else "Celular"
            Text(start, color = c.muted, style = MaterialTheme.typography.labelSmall)
            Text(end, color = c.muted, style = MaterialTheme.typography.labelSmall)
        }
    }
}
