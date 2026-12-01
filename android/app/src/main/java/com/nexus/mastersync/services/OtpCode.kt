package com.nexus.mastersync.services

import java.text.Normalizer

/** Finds a verification code in a notification's text. The Mac uses the same rule. */
object OtpCode {
    private const val CONTEXT =
        """\b(?:codigos? de (?:verificacao|autenticacao|confirmacao de (?:login|acesso)|seguranca|acesso|login)|(?:verification|security|authentication|login|one[- ]time) code|confirmacao de login,\s*codigo|token de (?:seguranca|acesso|autenticacao)|senha (?:temporaria|de acesso)|one[- ]time pass(?:word|code)|otp)\b"""
    private const val NUMBER =
        """(?<![\p{L}0-9.,])([0-9]{3,4}[ -][0-9]{3,4}|[0-9]{4,8})(?![\p{L}0-9%]|[.,][0-9]|[-/][0-9])"""
    private val patterns = listOf(
        """\b(?:seu codigo e|your code is)\s*[:=]?\s*""" + NUMBER +
            """(?!\s+(?:d[ao] (?:pedido|compra|entrega)|de (?:rastreio|desconto)|for (?:your |the )?(?:order|purchase|delivery))\b)""",
        CONTEXT + """\s*(?:(?:e|is)\b\s*)?[:=]?\s*""" + NUMBER,
        NUMBER + """\s+(?:(?:e|is)\s+(?:(?:o|a|seu|sua|your)\s+)*|como\s+(?:(?:seu|sua)\s+)?)""" + CONTEXT,
        """^\s*(?:codigo|code|pin|otp)\s*[:=]\s*""" + NUMBER + """\s*[.!]?\s*$"""
    ).map(::Regex)
    private val marks = Regex("\\p{Mn}+")

    fun find(text: String): String? {
        val source = Normalizer.normalize(text, Normalizer.Form.NFD).replace(marks, "").lowercase()
        // Repeated copies agree; two different numbers are too ambiguous to copy automatically.
        return patterns.asSequence().flatMap { it.findAll(source) }
            .map { it.groupValues[1].filter(Char::isDigit) }
            .distinct().take(2).toList().singleOrNull()
    }
}
