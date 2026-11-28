package com.nexus.mastersync.services

/** Finds the web link in text shared from another app (Chrome sends "title\nlink"). */
object SharedLink {
    private const val MAX_BYTES = 2048
    private val link = Regex("(?i)\\bhttps?://\\S+")
    // Browsers share links unescaped ([, |, _ in hosts), so only the host's presence is checked here; the Mac checks strictly.
    private val host = Regex("(?i)^https?://(?:[^/?#@\\s]*@)?[^/?#:@\\s]+")
    private const val TRAILING = ".,;:!?>\"'"
    private val closers = mapOf(')' to '(', ']' to '[', '}' to '{')

    /** The first http/https link in [text], without trailing punctuation, or null when there is none. */
    fun extract(text: String?): String? {
        val found = trimTrailing(link.find(text ?: return null)?.value ?: return null)
        if (found.toByteArray(Charsets.UTF_8).size > MAX_BYTES) return null
        return found.takeIf { host.containsMatchIn(it) }
    }

    /** Drops sentence punctuation, and a closing bracket only when it has no partner inside the link (keeps Wikipedia's "_(planeta)"). */
    private fun trimTrailing(value: String): String {
        var end = value.length
        while (end > 0) {
            val last = value[end - 1]
            val opener = closers[last]
            val unbalanced = opener != null &&
                value.subSequence(0, end).count { it == last } > value.subSequence(0, end).count { it == opener }
            if (last in TRAILING || unbalanced) end-- else break
        }
        return value.substring(0, end)
    }

    /** Text shared with the regular "masterSync" target, ready to go into the Conversa draft, or null when blank. */
    fun draft(text: String?): String? = text?.trim()?.takeIf { it.isNotEmpty() }?.take(MAX_BYTES)
}
