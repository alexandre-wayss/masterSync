package com.nexus.mastersync.services

import java.net.URI

/** Finds the web link in text shared from another app (Chrome sends "title\nlink"). */
object SharedLink {
    private const val MAX_BYTES = 2048
    private val link = Regex("(?i)\\bhttps?://\\S+")
    private const val TRAILING = ".,;:!?)]}>\"'"

    /** The first http/https link in [text], without trailing punctuation, or null when there is none. */
    fun extract(text: String?): String? {
        val found = link.find(text ?: return null)?.value?.trimEnd { it in TRAILING } ?: return null
        if (found.toByteArray(Charsets.UTF_8).size > MAX_BYTES) return null
        val host = runCatching { URI(found).host }.getOrNull()
        return found.takeIf { !host.isNullOrEmpty() }
    }

    /** Text shared with the regular "masterSync" target, ready to go into the Conversa draft, or null when blank. */
    fun draft(text: String?): String? = text?.trim()?.takeIf { it.isNotEmpty() }?.take(MAX_BYTES)
}
