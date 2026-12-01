package com.nexus.mastersync.ui

import com.nexus.mastersync.NexusController.Options
import com.nexus.mastersync.NexusController.Permissions
import com.nexus.mastersync.ui.features.FeatureGroup
import com.nexus.mastersync.ui.features.FeatureId
import com.nexus.mastersync.ui.features.SystemAccess
import com.nexus.mastersync.ui.features.buildFeatures
import com.nexus.mastersync.ui.features.groupFeatures
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Test

class ResourceGroupsTest {
    private val options = Options()
    private val perms = Permissions()
    private val access = SystemAccess(camera = false, mediaFull = false, mediaPartial = false,
        appNotifications = false, notificationListener = false)

    private fun groups(relay: Boolean) = groupFeatures(buildFeatures(options, perms, false, false, access, relay))

    @Test fun everyFeatureLandsInExactlyOneGroup() {
        val all = buildFeatures(options, perms, false, false, access, true)
        assertEquals(all.map { it.id }.sorted(), groups(true).flatMap { it.second }.map { it.id }.sorted())
    }

    @Test fun theFullEditionHasAllFourPurposes() =
        assertEquals(listOf(FeatureGroup.Messages, FeatureGroup.Files, FeatureGroup.Clipboard, FeatureGroup.Remote),
            groups(true).map { it.first })

    @Test fun theDirectEditionNeverShowsMessagesNorAnEmptyGroup() {
        val direct = groups(false)
        assertFalse(direct.any { it.first == FeatureGroup.Messages })
        assertFalse(direct.any { it.second.isEmpty() })
        assertEquals(listOf(FeatureGroup.Files, FeatureGroup.Clipboard, FeatureGroup.Remote), direct.map { it.first })
    }

    @Test fun purposesMatchWhatTheFeaturesDo() {
        assertEquals(FeatureGroup.Messages, FeatureGroup.of(FeatureId.Sms))
        assertEquals(FeatureGroup.Files, FeatureGroup.of(FeatureId.Scan))
        assertEquals(FeatureGroup.Remote, FeatureGroup.of(FeatureId.FindPhone))
        assertEquals(FeatureGroup.Remote, FeatureGroup.of(FeatureId.Mirror))
    }
}
