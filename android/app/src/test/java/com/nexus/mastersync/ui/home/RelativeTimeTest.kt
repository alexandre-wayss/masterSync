package com.nexus.mastersync.ui.home

import org.junit.Assert.assertEquals
import org.junit.Test

class RelativeTimeTest {
    private val now = 1_700_000_000_000L

    @Test fun oldRecordsWithoutATimeShowNothing() = assertEquals("", relativeTime(0L, now))

    @Test fun saysHowLongAgoInTheLargestSensibleUnit() {
        assertEquals(" · agora", relativeTime(now - 20_000, now))
        assertEquals(" · há 5 min", relativeTime(now - 5 * 60_000, now))
        assertEquals(" · há 3 h", relativeTime(now - 3 * 3_600_000L, now))
        assertEquals(" · há 2 d", relativeTime(now - 2 * 86_400_000L, now))
    }

    @Test fun aClockSetBackwardsNeverShowsNegativeTime() = assertEquals(" · agora", relativeTime(now + 60_000, now))
}
