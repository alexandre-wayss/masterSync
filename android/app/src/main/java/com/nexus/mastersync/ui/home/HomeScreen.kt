package com.nexus.mastersync.ui.home

import androidx.annotation.DrawableRes
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.nexus.mastersync.R
import com.nexus.mastersync.protocol.LocalClient
import com.nexus.mastersync.ui.components.ChipTone
import com.nexus.mastersync.ui.components.Muted
import com.nexus.mastersync.ui.components.NexusPanel
import com.nexus.mastersync.ui.components.Pill
import com.nexus.mastersync.ui.components.StatusChip
import com.nexus.mastersync.ui.features.Feature
import com.nexus.mastersync.ui.features.FeatureId
import com.nexus.mastersync.ui.features.FeatureStatus
import com.nexus.mastersync.ui.theme.LocalNexusColors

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

/** Shortcuts on the Mac card of the home screen. */
class QuickActions(val sendFile: () -> Unit, val openConversation: () -> Unit, val scan: () -> Unit)

@Composable
fun HomeScreen(status: LocalClient.Status, background: Boolean, features: List<Feature>,
               onOpenFeature: (FeatureId) -> Unit, onOpenConnection: () -> Unit, onReadQr: () -> Unit,
               quick: QuickActions) {
    val c = LocalNexusColors.current
    Column(verticalArrangement = Arrangement.spacedBy(16.dp)) {
        MacCard(status, background, onOpenConnection, onReadQr, quick)
        NexusPanel {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text("Recursos para o Mac".uppercase(), Modifier.weight(1f).semantics { heading() }, color = c.muted,
                    fontSize = 12.sp, fontWeight = FontWeight.SemiBold, letterSpacing = 1.sp)
                Text("${features.count { it.status == FeatureStatus.Active }} de ${features.size} ativos",
                    color = c.muted, fontSize = 12.sp)
            }
            Column {
                features.forEach { feature -> FeatureRow(feature) { onOpenFeature(feature.id) } }
            }
        }
    }
}

@Composable
fun MacCard(status: LocalClient.Status, background: Boolean, onOpenConnection: (() -> Unit)?, onReadQr: () -> Unit,
            quick: QuickActions? = null) {
    val c = LocalNexusColors.current
    val mac = status.connected
    if (mac == null && status.peers.isEmpty()) {
        NexusPanel(highlighted = true) {
            Text("Conectar um Mac", style = MaterialTheme.typography.headlineSmall, fontWeight = FontWeight.Bold)
            Muted("No Mac, abra Dispositivos → Gerar QR e leia o código com o celular.")
            Pill("Ler QR", onReadQr, prominent = true)
        }
        return
    }
    NexusPanel(highlighted = true, onClick = onOpenConnection) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
            Box(Modifier.size(52.dp).background(c.panel, RoundedCornerShape(16.dp))
                .border(1.dp, c.border, RoundedCornerShape(16.dp)), contentAlignment = Alignment.Center) {
                Icon(painterResource(R.drawable.ic_laptop), contentDescription = null, tint = c.ink,
                    modifier = Modifier.size(26.dp))
            }
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    Box(Modifier.size(8.dp).background(if (mac != null) c.accent else c.muted, CircleShape))
                    Text(if (mac != null) "Conectado" else status.title, color = if (mac != null) c.accent else c.muted,
                        fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
                }
                Text(mac?.name ?: status.peers.first().name, style = MaterialTheme.typography.titleLarge,
                    fontWeight = FontWeight.SemiBold, maxLines = 1, overflow = TextOverflow.Ellipsis)
                Muted(when {
                    mac != null && background -> "Rede local · em segundo plano"
                    mac != null -> "Rede local"
                    else -> status.info
                })
            }
            if (onOpenConnection != null) {
                Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, contentDescription = "Abrir conexão", tint = c.muted)
            }
        }
        if (mac != null && quick != null) {
            Row(Modifier.padding(top = 4.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                QuickTile("Enviar arquivo", R.drawable.ic_feat_files, quick.sendFile, Modifier.weight(1f))
                QuickTile("Mensagem", R.drawable.ic_tab_chat, quick.openConversation, Modifier.weight(1f))
                QuickTile("Digitalizar", R.drawable.ic_feat_scan, quick.scan, Modifier.weight(1f))
            }
        }
    }
}

@Composable
private fun QuickTile(label: String, @DrawableRes icon: Int, onClick: () -> Unit, modifier: Modifier) {
    val c = LocalNexusColors.current
    Surface(onClick = onClick, modifier = modifier.height(64.dp), shape = RoundedCornerShape(16.dp), color = c.panel,
        contentColor = c.ink, border = BorderStroke(1.dp, c.border)) {
        Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center) {
            Icon(painterResource(icon), contentDescription = null, modifier = Modifier.size(20.dp))
            Text(label, fontSize = 12.sp, fontWeight = FontWeight.Medium, maxLines = 1, modifier = Modifier.padding(top = 5.dp))
        }
    }
}

@Composable
private fun FeatureRow(feature: Feature, onClick: () -> Unit) {
    val c = LocalNexusColors.current
    val (fg, bg) = when (feature.status) {
        FeatureStatus.Active -> c.accent to c.accentSurface
        FeatureStatus.Off -> c.muted to c.control
        is FeatureStatus.Pending -> c.secondary to c.secondarySurface
    }
    Row(Modifier.fillMaxWidth().clickable(onClick = onClick).padding(vertical = 8.dp),
        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
        Box(Modifier.size(34.dp).background(bg, RoundedCornerShape(11.dp)), contentAlignment = Alignment.Center) {
            Icon(painterResource(feature.id.iconRes()), contentDescription = null, tint = fg, modifier = Modifier.size(18.dp))
        }
        Text(feature.title, Modifier.weight(1f), style = MaterialTheme.typography.bodyLarge, fontWeight = FontWeight.Medium,
            maxLines = 1, overflow = TextOverflow.Ellipsis)
        when (val s = feature.status) {
            FeatureStatus.Active -> StatusChip("Ativo", ChipTone.Ok)
            FeatureStatus.Off -> StatusChip("Desligado", ChipTone.Off)
            is FeatureStatus.Pending -> StatusChip(s.requirement.chip, ChipTone.Warn)
        }
    }
}
