package com.nexus.mastersync.ui

import com.nexus.mastersync.ui.features.SmsPermissionHelp
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class SmsPermissionHelpTest {
    @Test fun aDialogThatReturnsAtOnceWasNeverShown() {
        assertTrue(SmsPermissionHelp.dialogWasSkipped(elapsedMs = 80))
        assertFalse(SmsPermissionHelp.dialogWasSkipped(elapsedMs = 2_500))
    }

    @Test fun newAndroidExplainsRestrictedSettings() {
        val text = SmsPermissionHelp.instructions(sdk = 34)
        assertTrue(text.contains("Permitir configurações restritas"))
        assertTrue(text.contains("SMS"))
    }

    @Test fun oldAndroidOnlyPointsToThePermissionsScreen() {
        val text = SmsPermissionHelp.instructions(sdk = 30)
        assertFalse(text.contains("restritas"))
        assertTrue(text.contains("SMS"))
    }

    @Test fun theHintShownInTheFeatureSheetMentionsTheWayOut() {
        assertTrue(SmsPermissionHelp.hint.contains("restritas"))
    }
}
