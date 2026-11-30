package com.nexus.mastersync.services

import java.security.MessageDigest

/**
 * Which chat a phone notification belongs to, so the Mac can hide the content of one conversation (a WhatsApp chat)
 * without hiding the whole app. The key is a hash: the chat's own id (often a phone number) never leaves the phone.
 */
object NoticeConversation {
    /**
     * The key for a notification of [source], or null when it is not a conversation: the app's conversation shortcut
     * first (stable across renames), else the conversation title, else the sender of a message notification.
     */
    fun key(source: String, shortcutId: String?, conversationTitle: String?, title: String?, message: Boolean): String? {
        val id = shortcutId?.takeIf { it.isNotBlank() }?.let { "s:$it" }
            ?: conversationTitle?.takeIf { it.isNotBlank() }?.let { "c:$it" }
            ?: title?.takeIf { message && it.isNotBlank() }?.let { "t:$it" }
            ?: return null
        val digest = MessageDigest.getInstance("SHA-256").digest("$source\u0001$id".toByteArray())
        return digest.take(12).joinToString("") { "%02x".format(it) }
    }

    /** The name shown for the conversation on the Mac (the group name, else the sender). */
    fun name(conversationTitle: String?, title: String?): String? =
        (conversationTitle?.takeIf { it.isNotBlank() } ?: title?.takeIf { it.isNotBlank() })?.take(80)
}
