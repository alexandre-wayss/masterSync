package com.nexus.mastersync.ui.resources

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.unit.dp
import com.nexus.mastersync.NexusController
import com.nexus.mastersync.ui.NexusActions
import com.nexus.mastersync.ui.components.ButtonKind
import com.nexus.mastersync.ui.components.ChipTone
import com.nexus.mastersync.ui.components.GroupHeading
import com.nexus.mastersync.ui.components.Muted
import com.nexus.mastersync.ui.components.NexusButton
import com.nexus.mastersync.ui.components.NexusSwitch
import com.nexus.mastersync.ui.components.StateDot
import com.nexus.mastersync.ui.features.Feature
import com.nexus.mastersync.ui.features.FeatureId
import com.nexus.mastersync.ui.features.FeatureStatus
import com.nexus.mastersync.ui.features.StepAction
import com.nexus.mastersync.ui.features.StepState
import com.nexus.mastersync.ui.features.groupFeatures
import com.nexus.mastersync.ui.features.runStep
import com.nexus.mastersync.ui.home.iconRes
import com.nexus.mastersync.ui.sheet.setFeatureEnabled
import com.nexus.mastersync.ui.theme.LocalNexusColors

/**
 * Every feature of the installed edition, grouped by what it is for. Each row says what the feature does, whether it
 * is on, and, when something is missing, exactly one thing to do about it. Nothing here asks for a permission the
 * person did not turn a feature on for: a feature that is off is simply off. The switch is the individual opt-out,
 * and tapping the row opens the full sheet with its options.
 */
@Composable
fun ResourcesScreen(features: List<Feature>, options: NexusController.Options, background: Boolean,
                    nexus: NexusController, actions: NexusActions, onOpenFeature: (FeatureId) -> Unit) {
    val active = features.count { it.status == FeatureStatus.Active }
    Column(Modifier.fillMaxWidth().padding(bottom = 24.dp)) {
        Muted("$active de ${features.size} ligados. Cada recurso é opcional e pode ser desligado quando quiser.")
        groupFeatures(features).forEach { (group, items) ->
            GroupHeading(group.title)
            items.forEach { feature ->
                ResourceRow(feature, { onOpenFeature(feature.id) },
                    onToggle = { on -> setFeatureEnabled(feature.id, on, nexus, options, actions) },
                    onStep = { step -> runStep(step, nexus, options, actions) })
            }
        }
        GroupHeading("Conexão em segundo plano")
        BackgroundRow(background) { actions.toggleBackground() }
    }
}

@Composable
private fun ResourceRow(feature: Feature, onOpen: () -> Unit, onToggle: (Boolean) -> Unit,
                        onStep: (StepAction) -> Unit) {
    val c = LocalNexusColors.current
    val status = feature.status
    val awaitingMac = feature.enabled && feature.requirements.any { it.state == StepState.AwaitingMac }
    val tint = when (status) {
        FeatureStatus.Active -> c.ink
        FeatureStatus.Off -> c.muted
        is FeatureStatus.Pending -> c.warn
    }
    Column(Modifier.fillMaxWidth().clickable(onClick = onOpen).padding(vertical = 10.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
            Icon(painterResource(feature.id.iconRes()), contentDescription = null, tint = tint, modifier = Modifier.size(24.dp))
            Column(Modifier.weight(1f)) {
                Text(feature.title, style = MaterialTheme.typography.bodyLarge)
                Muted(feature.summary)
            }
            NexusSwitch(feature.enabled, onToggle,
                Modifier.semantics { contentDescription = "Ligar ${feature.title}" })
        }
        Row(Modifier.padding(start = 38.dp, top = 2.dp), verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            when (status) {
                FeatureStatus.Off -> {
                    StateDot(ChipTone.Off)
                    Text("Desligado", color = c.muted, style = MaterialTheme.typography.bodyMedium)
                }
                FeatureStatus.Active -> {
                    StateDot(ChipTone.Ok)
                    Text(if (awaitingMac) "Ligado. Funciona quando o Mac estiver conectado." else "Ativo",
                        style = MaterialTheme.typography.bodyMedium)
                }
                is FeatureStatus.Pending -> {
                    StateDot(ChipTone.Warn)
                    Text("Falta: ${status.requirement.label}", Modifier.weight(1f, fill = false),
                        style = MaterialTheme.typography.bodyMedium)
                }
            }
        }
        (status as? FeatureStatus.Pending)?.requirement?.let { need ->
            Row(Modifier.padding(start = 38.dp), verticalAlignment = Alignment.CenterVertically) {
                val step = need.action
                if (step != null) Column {
                    NexusButton(need.chip, { onStep(step) }, kind = ButtonKind.Secondary)
                    need.hint?.let { Muted(it) }
                } else need.hint?.let { Muted(it) }
            }
        }
    }
}

@Composable
private fun BackgroundRow(on: Boolean, onToggle: () -> Unit) {
    Row(Modifier.fillMaxWidth().defaultMinSize(minHeight = 64.dp).semantics(mergeDescendants = true) {
        stateDescription = if (on) "Ligado" else "Desligado"
    }, verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
        Column(Modifier.weight(1f)) {
            Text("Manter conectado", style = MaterialTheme.typography.bodyLarge)
            Muted("Recebe do Mac com outro app aberto. O Android mostra uma notificação.")
        }
        NexusSwitch(on, { onToggle() })
    }
}
