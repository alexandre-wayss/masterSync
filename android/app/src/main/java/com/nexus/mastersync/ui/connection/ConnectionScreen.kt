package com.nexus.mastersync.ui.connection

import android.os.Build
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.nexus.mastersync.BuildConfig
import com.nexus.mastersync.NexusController
import com.nexus.mastersync.R
import com.nexus.mastersync.protocol.MacPeer
import com.nexus.mastersync.ui.NexusActions
import com.nexus.mastersync.ui.components.ButtonKind
import com.nexus.mastersync.ui.components.ChipTone
import com.nexus.mastersync.ui.components.DialogAction
import com.nexus.mastersync.ui.components.EmptyState
import com.nexus.mastersync.ui.components.GroupHeading
import com.nexus.mastersync.ui.components.Muted
import com.nexus.mastersync.ui.components.NexusButton
import com.nexus.mastersync.ui.components.NexusDialog
import com.nexus.mastersync.ui.components.NexusSegmented
import com.nexus.mastersync.ui.components.StateDot
import com.nexus.mastersync.ui.components.ThreadProgress
import com.nexus.mastersync.ui.components.ToggleRow
import com.nexus.mastersync.ui.sculpture.SculptureAnimation
import com.nexus.mastersync.ui.sculpture.SculptureState
import com.nexus.mastersync.ui.sculpture.sculptureStateOf
import com.nexus.mastersync.ui.theme.LocalNexusColors

/** What a Mac in the list is doing, in words. Pure, so it is tested without a screen. */
internal fun peerState(peer: MacPeer, connectedId: String?): String = when {
    peer.pending -> "Aguardando confirmação no Mac"
    peer.id == connectedId -> "Conectado"
    else -> "Desconectado"
}

/**
 * Devices and settings. First the link between this phone and the Mac, drawn as what it is, two ends and the line
 * between them (not the sculpture again); then the Macs this phone trusts, each with what can be done about it;
 * then the few preferences that belong to the app itself.
 */
@Composable
fun ConnectionScreen(nexus: NexusController, background: Boolean, actions: NexusActions,
                     animation: SculptureAnimation, onAnimation: (SculptureAnimation) -> Unit, onReplayIntro: () -> Unit) {
    val status by nexus.client.status.collectAsStateWithLifecycle()
    val options by nexus.options.collectAsStateWithLifecycle()
    var forget by remember { mutableStateOf<MacPeer?>(null) }
    val connectedId = status.connected?.id
    Column(Modifier.fillMaxWidth().padding(bottom = 24.dp)) {
        DeviceLink(status.connected?.name, sculptureStateOf(status.connected != null, status.title), status.title, status.info)

        GroupHeading("Macs autorizados")
        if (status.peers.isEmpty()) {
            EmptyState("Nenhum Mac pareado", "No Mac, abra Dispositivos e gere o QR. Depois leia o código aqui.",
                action = "Ler QR do Mac", onAction = actions.readQr)
        } else {
            status.peers.forEach { peer -> PeerRow(peer, connectedId, { nexus.client.select(peer.id) }, { forget = peer }) }
            NexusButton("Parear outro Mac", actions.readQr, Modifier.padding(top = 10.dp), ButtonKind.Secondary,
                icon = R.drawable.ic_qr)
        }

        GroupHeading("Conexão")
        ToggleRow("Manter conectado em segundo plano", background, { actions.toggleBackground() },
            subtitle = "Recebe do Mac com outro app aberto. O Android mostra uma notificação.")

        GroupHeading("Aparência")
        Text("Tema", Modifier.padding(bottom = 8.dp), style = MaterialTheme.typography.bodyLarge)
        NexusSegmented(listOf("system" to "Automático", "light" to "Claro", "dark" to "Escuro"), options.theme,
            { nexus.update(options.copy(theme = it)) })
        Text("Animação da escultura", Modifier.padding(top = 20.dp, bottom = 8.dp), style = MaterialTheme.typography.bodyLarge)
        NexusSegmented(SculptureAnimation.entries.map { it to it.label }, animation, onAnimation)
        Muted("Suave gasta menos bateria. Desativada deixa a escultura parada. Com a economia de bateria ligada, Completa vira Suave; com as animações do sistema desligadas, ela fica parada.",
            Modifier.padding(top = 8.dp))

        GroupHeading("Sobre")
        // The text button carries 12 dp of its own padding; pull it back so it lines up with the headings.
        NexusButton("Rever introdução", onReplayIntro, Modifier.offset(x = (-12).dp), kind = ButtonKind.Tertiary)
        Muted("masterSync ${BuildConfig.VERSION_NAME}")
    }
    forget?.let { peer ->
        NexusDialog("Esquecer ${peer.name}?", { forget = null },
            DialogAction("Esquecer", ButtonKind.Destructive) { nexus.forget(peer.id); forget = null },
            DialogAction("Cancelar", ButtonKind.Tertiary) { forget = null }) {
            Text("Para conectar novamente, você precisará ler outro QR. Você pode revogar este celular na lista de dispositivos do Mac.")
        }
    }
}

/** This phone, the Mac, and the line between them: solid when linked, moving blocks while pairing, broken when apart. */
@Composable
private fun DeviceLink(mac: String?, state: SculptureState, title: String, info: String) {
    val c = LocalNexusColors.current
    val phone = Build.MODEL.orEmpty().ifBlank { "Este celular" }
    val tone = when (state) {
        SculptureState.Connected -> ChipTone.Ok
        SculptureState.Error -> ChipTone.Error
        SculptureState.Pairing, SculptureState.Confirming -> ChipTone.Transfer
        SculptureState.Disconnected -> ChipTone.Off
    }
    Column(Modifier.fillMaxWidth().padding(top = 8.dp).semantics {
        stateDescription = if (state == SculptureState.Connected) "Conectado ao ${mac ?: "Mac"}" else title
    }) {
        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            Node(R.drawable.ic_feat_find, phone, "Este celular", Modifier.width(96.dp))
            Column(Modifier.weight(1f).padding(horizontal = 6.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                when (state) {
                    SculptureState.Pairing, SculptureState.Confirming -> ThreadProgress(null, tone = ChipTone.Transfer)
                    else -> Canvas(Modifier.fillMaxWidth().height(12.dp)) {
                        val y = size.height / 2
                        val solid = state == SculptureState.Connected
                        drawLine(if (solid) c.ink else c.border, Offset(0f, y), Offset(size.width, y), 2.dp.toPx(), StrokeCap.Round,
                            pathEffect = if (solid) null else PathEffect.dashPathEffect(floatArrayOf(6.dp.toPx(), 8.dp.toPx())))
                    }
                }
            }
            Node(R.drawable.ic_laptop, mac ?: "Nenhum Mac", "Mac", Modifier.width(96.dp))
        }
        Row(Modifier.padding(top = 14.dp), verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            StateDot(tone)
            Text(if (state == SculptureState.Connected) "Conectado pela rede local" else title,
                style = MaterialTheme.typography.bodyLarge)
        }
        if (state != SculptureState.Connected) Muted(info, Modifier.padding(top = 2.dp))
    }
}

@Composable
private fun Node(icon: Int, name: String, caption: String, modifier: Modifier) {
    val c = LocalNexusColors.current
    Column(modifier, horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Icon(painterResource(icon), contentDescription = null, tint = c.ink, modifier = Modifier.size(30.dp))
        Text(name, style = MaterialTheme.typography.titleSmall, maxLines = 2, overflow = TextOverflow.Ellipsis,
            textAlign = androidx.compose.ui.text.style.TextAlign.Center)
        Text(caption, color = c.muted, style = MaterialTheme.typography.labelSmall)
    }
}

@Composable
private fun PeerRow(peer: MacPeer, connectedId: String?, onConnect: () -> Unit, onForget: () -> Unit) {
    val c = LocalNexusColors.current
    val connected = peer.id == connectedId
    Column(Modifier.fillMaxWidth().padding(vertical = 12.dp)) {
        Text(peer.name, style = MaterialTheme.typography.bodyLarge)
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            StateDot(if (connected) ChipTone.Ok else if (peer.pending) ChipTone.Warn else ChipTone.Off)
            Text(peerState(peer, connectedId), color = c.muted, style = MaterialTheme.typography.bodyMedium)
        }
        if (!peer.pending) Muted("Identidade confirmada pelo QR", Modifier.padding(top = 2.dp))
        Row(Modifier.padding(top = 6.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            if (!connected && !peer.pending) NexusButton("Conectar", onConnect, kind = ButtonKind.Secondary)
            NexusButton("Esquecer", onForget, kind = ButtonKind.Tertiary)
        }
    }
}
