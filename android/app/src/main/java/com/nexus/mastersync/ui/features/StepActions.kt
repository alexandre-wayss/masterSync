package com.nexus.mastersync.ui.features

import com.nexus.mastersync.NexusController
import com.nexus.mastersync.ui.NexusActions

/**
 * What each "fix this" button does. Shared by the feature sheet and the Resources tab, so both always do the same:
 * the Android permission dialogs and settings screens are the system's own, never replaced by ours.
 */
fun runStep(action: StepAction, nexus: NexusController, options: NexusController.Options, actions: NexusActions) =
    when (action) {
        StepAction.OpenAppSettings -> actions.openAppSettings()
        StepAction.OpenNotificationAccess -> actions.openNotificationAccess()
        StepAction.RequestGallery -> actions.requestGallery()
        StepAction.RequestSms -> actions.requestSms()
        StepAction.ToggleBackground -> actions.toggleBackground()
        StepAction.EnableFiles -> nexus.update(options.copy(files = true))
    }

/** The purposes a feature can serve. A group appears only when the installed edition has a feature in it. */
enum class FeatureGroup(val title: String) {
    Messages("Notificações e mensagens"), Files("Fotos e arquivos"), Clipboard("Área de transferência"),
    Remote("Controle remoto");

    companion object {
        fun of(id: FeatureId) = when (id) {
            FeatureId.Notifications, FeatureId.Sms -> Messages
            FeatureId.Gallery, FeatureId.Files, FeatureId.Scan -> Files
            FeatureId.Clipboard -> Clipboard
            FeatureId.Mirror, FeatureId.FindPhone -> Remote
        }
    }
}

/** The features of this edition grouped by purpose, in a fixed order, skipping groups with nothing in them. */
fun groupFeatures(features: List<Feature>): List<Pair<FeatureGroup, List<Feature>>> =
    FeatureGroup.entries.mapNotNull { group ->
        features.filter { FeatureGroup.of(it.id) == group }.takeIf { it.isNotEmpty() }?.let { group to it }
    }
