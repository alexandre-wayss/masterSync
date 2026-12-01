package com.nexus.mastersync.ui.home

import androidx.annotation.DrawableRes
import androidx.compose.animation.Crossfade
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.requiredSize
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.nexus.mastersync.R
import com.nexus.mastersync.protocol.LocalClient
import com.nexus.mastersync.services.TransferQueue
import com.nexus.mastersync.ui.components.ButtonKind
import com.nexus.mastersync.ui.components.ChipTone
import com.nexus.mastersync.ui.components.Muted
import com.nexus.mastersync.ui.components.NexusButton
import com.nexus.mastersync.ui.components.StateDot
import com.nexus.mastersync.ui.components.ThreadProgress
import com.nexus.mastersync.ui.components.TransferThread
import com.nexus.mastersync.ui.features.Feature
import com.nexus.mastersync.ui.features.FeatureId
import com.nexus.mastersync.ui.features.FeatureStatus
import com.nexus.mastersync.ui.sculpture.SculptureAnimation
import com.nexus.mastersync.ui.sculpture.SculptureEvent
import com.nexus.mastersync.ui.sculpture.SculptureSignals
import com.nexus.mastersync.ui.sculpture.SculptureState
import com.nexus.mastersync.ui.sculpture.SculptureView
import com.nexus.mastersync.ui.sculpture.isReconnecting
import com.nexus.mastersync.ui.sculpture.sculptureStateOf
import com.nexus.mastersync.ui.theme.LocalNexusColors
import com.nexus.mastersync.ui.theme.NexusMotion
import kotlinx.coroutines.delay

@DrawableRes
fun FeatureId.iconRes(): Int = when (this) {
    FeatureId.Clipboard -> R.drawable.ic_feat_clipboard
    FeatureId.Files -> R.drawable.ic_feat_files
    FeatureId.Gallery -> R.drawable.ic_feat_gallery
    FeatureId.Notifications -> R.drawable.ic_feat_bell
    FeatureId.Mirror -> R.drawable.ic_feat_mirror
    FeatureId.Scan -> R.drawable.ic_feat_scan
    FeatureId.FindPhone -> R.drawable.ic_feat_find
    FeatureId.Sms -> R.drawable.ic_feat_sms
}

/** Shortcuts of the home screen. */
class QuickActions(val sendFile: () -> Unit, val openConversation: () -> Unit, val scan: () -> Unit)

/** What the home screen shows about the transfers; both come from the real TransferQueue. */
class HomeActivity(val transfer: TransferQueue.Progress?, val lastSent: TransferQueue.Sent?)

/**
 * Living Connection. The sculpture is the first thing on screen and says the state of the connection by itself:
 * apart when there is no Mac, aligned when there is one. The state is then said in words, large, and everything
 * below is one thing at a time: what is moving now, the one permission that is missing, and the next action.
 */
@Composable
fun HomeScreen(status: LocalClient.Status, background: Boolean, features: List<Feature>, edition: String,
               animation: SculptureAnimation, activity: HomeActivity, onOpenFeature: (FeatureId) -> Unit,
               onOpenResources: () -> Unit, onOpenSettings: () -> Unit, onOpenConnection: () -> Unit,
               onReadQr: () -> Unit, quick: QuickActions) {
    val c = LocalNexusColors.current
    val mac = status.connected
    val state = sculptureStateOf(mac != null, status.title)
    val pending = features.firstOrNull { it.status is FeatureStatus.Pending }
    val active = features.count { it.status == FeatureStatus.Active }
    val transfer = activity.transfer
    val reconnecting = isReconnecting(status.title, status.info)
    val finished = rememberFinishedTransfer(transfer)
    // A message the client set without changing the title, such as an invalid or expired QR code.
    val notice = status.info.takeIf { it != LocalClient.Status().info && state == SculptureState.Disconnected && mac == null }

    Column(Modifier.fillMaxWidth()) {
        BoxWithConstraints(Modifier.fillMaxWidth()) {
            val side = minOf(maxWidth, (LocalConfiguration.current.screenHeightDp * 0.55f).dp)
            val size = side * 1.02f
            val x by animateDpAsState(if (state == SculptureState.Connected) side * 0.0f else -side * 0.04f,
                NexusMotion.out(NexusMotion.Long), label = "sculpture-x")
            // The pieces start about 11% of their frame below its top edge; keep that clear of the header row,
            // which does not shrink with the window (a phone on its side).
            val lift = maxOf(side * 0.02f, 64.dp - side * 0.11f)
            Box(Modifier.fillMaxWidth().height(side * 0.84f + (lift - side * 0.02f))) {
                SculptureView(state, Modifier.requiredSize(size).offset(x = x, y = lift), animation,
                    transferFraction = transfer?.let { it.offset.toFloat() / it.size.coerceAtLeast(1L) },
                    sending = transfer?.sending ?: true, reconnecting = reconnecting,
                    description = if (mac != null) "Escultura masterSync: duas peças alinhadas, Mac conectado"
                    else "Escultura masterSync: duas peças afastadas, sem conexão")
                Row(Modifier.fillMaxWidth().padding(start = 20.dp, end = 8.dp, top = 12.dp),
                    verticalAlignment = Alignment.CenterVertically) {
                    Text("masterSync", style = MaterialTheme.typography.titleLarge)
                    Text(edition, Modifier.padding(start = 10.dp).border(1.dp, c.border, CircleShape)
                        .padding(horizontal = 9.dp, vertical = 2.dp), color = c.muted,
                        style = MaterialTheme.typography.labelSmall)
                    Spacer(Modifier.weight(1f))
                    IconButton(onClick = onOpenSettings, Modifier.size(48.dp)) {
                        Icon(painterResource(R.drawable.ic_settings), contentDescription = "Dispositivos e ajustes", tint = c.ink)
                    }
                }
            }
        }
        Column(Modifier.padding(horizontal = 20.dp), verticalArrangement = Arrangement.spacedBy(0.dp)) {
            Crossfade(state, animationSpec = NexusMotion.out(NexusMotion.Medium), label = "headline") { shown ->
                Column(Modifier.semantics(mergeDescendants = true) {}) {
                    FitText(when (shown) {
                        SculptureState.Connected -> "Conectado"
                        SculptureState.Pairing -> "Pareando"
                        SculptureState.Confirming -> "Confirme no Mac"
                        SculptureState.Error -> "Sem conexão"
                        SculptureState.Disconnected -> if (reconnecting) "Procurando" else "Desconectado"
                    }, MaterialTheme.typography.displayLarge.copy(fontSize = 52.sp, lineHeight = 54.sp), c.ink)
                    Text(when (shown) {
                        SculptureState.Connected -> "ao ${mac?.name ?: "Mac"}"
                        SculptureState.Pairing, SculptureState.Confirming -> status.info
                        SculptureState.Error -> status.title
                        SculptureState.Disconnected -> status.peers.firstOrNull()?.name ?: "nenhum Mac pareado"
                    }, Modifier.padding(top = 2.dp), color = c.muted, style = MaterialTheme.typography.headlineMedium,
                        maxLines = 2, overflow = TextOverflow.Ellipsis)
                }
            }
            when {
                state.isPairing -> {
                    // The real process: the client is dialing or waiting for consent. Blocks travel until it ends.
                    ThreadProgress(null, Modifier.padding(top = 22.dp), tone = ChipTone.Transfer)
                }
                state == SculptureState.Error -> Row(Modifier.padding(top = 14.dp), verticalAlignment = Alignment.Top,
                    horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    StateDot(ChipTone.Error, Modifier.padding(top = 8.dp))
                    Text(status.info, color = c.ink, style = MaterialTheme.typography.bodyLarge)
                }
                mac != null -> Row(Modifier.padding(top = 14.dp), verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    StateDot(ChipTone.Ok)
                    Text(if (background) "Rede local · em segundo plano · $active de ${features.size} recursos ligados"
                    else "Rede local · $active de ${features.size} recursos ligados",
                        color = c.muted, style = MaterialTheme.typography.bodyLarge)
                }
                status.peers.isNotEmpty() -> Text(status.info, Modifier.padding(top = 14.dp), color = c.muted,
                    style = MaterialTheme.typography.bodyLarge)
                notice != null -> Row(Modifier.padding(top = 14.dp), verticalAlignment = Alignment.Top,
                    horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    StateDot(ChipTone.Warn, Modifier.padding(top = 8.dp))
                    Text(notice, color = c.ink, style = MaterialTheme.typography.bodyLarge)
                }
                else -> Column(Modifier.padding(top = 16.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    Text("Direto pelo Wi‑Fi, sem conta e sem nuvem.", Modifier.padding(bottom = 8.dp), color = c.muted,
                        style = MaterialTheme.typography.bodyLarge)
                    PairingStep("1", "No Mac, abra Dispositivos e gere o QR")
                    PairingStep("2", "Leia o código com o celular")
                }
            }
            when {
                transfer != null -> Column(Modifier.padding(top = 22.dp), verticalArrangement = Arrangement.spacedBy(9.dp)) {
                    val fraction = transfer.offset.toFloat() / transfer.size.coerceAtLeast(1L)
                    Row {
                        Text(if (transfer.sending) "Enviando ${transfer.name}" else "Recebendo ${transfer.name}",
                            Modifier.weight(1f), style = MaterialTheme.typography.bodyMedium, maxLines = 1,
                            overflow = TextOverflow.Ellipsis)
                        Text("${(fraction * 100).toInt()}%", color = c.secondary, style = MaterialTheme.typography.labelLarge)
                    }
                    TransferThread(transfer.offset, transfer.size, transfer.sending)
                }
                finished != null -> Column(Modifier.padding(top = 22.dp), verticalArrangement = Arrangement.spacedBy(9.dp)) {
                    Text(if (finished.sending) "Enviado: ${finished.name}" else "Recebido: ${finished.name}",
                        style = MaterialTheme.typography.bodyMedium, maxLines = 1, overflow = TextOverflow.Ellipsis)
                    TransferThread(finished.size, finished.size, finished.sending, done = true)
                }
                mac != null -> activity.lastSent?.let { sent ->
                    Muted("Último envio: ${sent.name}${relativeTime(sent.time)}", Modifier.padding(top = 18.dp))
                }
            }
            if (pending != null) {
                val need = (pending.status as FeatureStatus.Pending).requirement
                Row(Modifier.padding(top = 14.dp), verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    StateDot(ChipTone.Warn)
                    Text("${pending.title}: ${need.label}", Modifier.weight(1f), style = MaterialTheme.typography.bodyMedium)
                    NexusButton(need.chip, { onOpenFeature(pending.id) }, kind = ButtonKind.Tertiary)
                }
            }
            Row(Modifier.padding(top = 22.dp), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                if (mac != null) {
                    NexusButton("Enviar arquivo", quick.sendFile, Modifier.weight(1f))
                    NexusButton("Mensagem", quick.openConversation, Modifier.weight(1f), ButtonKind.Secondary)
                } else {
                    NexusButton("Ler QR do Mac", onReadQr, Modifier.weight(1f), icon = R.drawable.ic_qr)
                    if (status.peers.isNotEmpty()) NexusButton("Meus Macs", onOpenConnection, kind = ButtonKind.Secondary)
                }
            }
            NexusButton("Ver recursos e permissões", onOpenResources, Modifier.padding(top = 6.dp, bottom = 24.dp),
                kind = ButtonKind.Tertiary)
        }
    }
}

/**
 * The last transfer, kept for a moment after it ends, but only when it really completed: the transfer queue tells
 * the sculpture so (TransferComplete), and a failed or cancelled transfer says nothing, so it never celebrates.
 */
@Composable
private fun rememberFinishedTransfer(current: TransferQueue.Progress?): TransferQueue.Progress? {
    var last by remember { mutableStateOf<TransferQueue.Progress?>(null) }
    var finished by remember { mutableStateOf<TransferQueue.Progress?>(null) }
    if (current != null) last = current
    LaunchedEffect(Unit) {
        SculptureSignals.events.collect { event ->
            if (event == SculptureEvent.TransferComplete) {
                finished = last?.also { last = null }
                if (finished != null) { delay(2800); finished = null }
            }
        }
    }
    return if (current == null) finished else null
}

@Composable
private fun PairingStep(number: String, text: String) {
    val c = LocalNexusColors.current
    Row(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.Top) {
        Text(number, Modifier.width(14.dp), color = c.muted, style = MaterialTheme.typography.titleLarge)
        Text(text, style = MaterialTheme.typography.bodyLarge, modifier = Modifier.padding(top = 1.dp))
    }
}

/** A single-line headline that shrinks, never clips, when the system font is large or the word is long. */
@Composable
private fun FitText(text: String, style: TextStyle, color: Color) {
    var scale by remember(text, style.fontSize) { mutableFloatStateOf(1f) }
    Text(text, color = color, maxLines = 1, softWrap = false,
        style = style.copy(fontSize = style.fontSize * scale, lineHeight = style.lineHeight * scale),
        onTextLayout = { if (it.hasVisualOverflow && scale > 0.5f) scale *= 0.92f })
}

/** "  ·  há 5 min" for a send with a known time; empty for older records that never stored one. */
internal fun relativeTime(time: Long, now: Long = System.currentTimeMillis()): String {
    if (time <= 0L) return ""
    val minutes = ((now - time) / 60_000L).coerceAtLeast(0L)
    return " · " + when {
        minutes < 1 -> "agora"
        minutes < 60 -> "há $minutes min"
        minutes < 24 * 60 -> "há ${minutes / 60} h"
        else -> "há ${minutes / (24 * 60)} d"
    }
}
