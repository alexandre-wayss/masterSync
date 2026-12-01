package com.nexus.mastersync.ui

import com.nexus.mastersync.ui.onboarding.OnboardingPage
import com.nexus.mastersync.ui.onboarding.Onboarding
import com.nexus.mastersync.ui.onboarding.keepTail
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class OnboardingTest {
    @Test fun pagesRunWelcomePrivacyMacPairFeatures() {
        assertEquals(listOf(OnboardingPage.Welcome, OnboardingPage.Privacy, OnboardingPage.Mac, OnboardingPage.Pair,
            OnboardingPage.Features), OnboardingPage.entries.toList())
        assertEquals(OnboardingPage.Privacy, OnboardingPage.Welcome.next)
        assertNull(OnboardingPage.Features.next)
        assertNull(OnboardingPage.Welcome.previous)
        assertEquals(OnboardingPage.Pair, OnboardingPage.Features.previous)
        assertTrue(OnboardingPage.Features.isLast)
        assertEquals("1 de 5", OnboardingPage.Welcome.position)
        assertEquals("5 de 5", OnboardingPage.Features.position)
    }

    @Test fun showsOnlyOnFirstRunWithoutAPairedMac() {
        assertTrue(Onboarding.shouldShow(done = false, hasPairedMac = false))
        assertFalse(Onboarding.shouldShow(done = true, hasPairedMac = false))
        assertFalse(Onboarding.shouldShow(done = false, hasPairedMac = true))
    }

    @Test fun pairPageAdvancesByItselfWhenAMacConnects() {
        assertTrue(Onboarding.canContinue(OnboardingPage.Pair, connected = true))
        assertFalse(Onboarding.canContinue(OnboardingPage.Pair, connected = false))
        assertTrue(Onboarding.canContinue(OnboardingPage.Welcome, connected = false))
    }

    @Test fun everyPageHasCopy() {
        OnboardingPage.entries.forEach {
            assertTrue(it.title.isNotBlank()); assertTrue(it.body.isNotBlank())
        }
    }

    @Test fun aTitleNeverStrandsItsLastWord() {
        assertEquals("Um app em cada ponta do\u00A0fio.", "Um app em cada ponta do fio.".keepTail())
        assertEquals("Sozinho", "Sozinho".keepTail())
        assertEquals("duas palavras", "duas palavras".keepTail())
    }
}
