package com.nexus.mastersync.ui.onboarding

/**
 * The five short pages of the first-run flow. The story is told by the sculpture and the thread: the two ends
 * joined, nothing between them, then how to join them, then what to let through.
 */
enum class OnboardingPage(val title: String, val body: String) {
    Welcome("Um app em cada ponta do fio.",
        "Seu celular e seu Mac conversam direto pela sua rede Wi‑Fi, como se fossem um só."),
    Privacy("O fio não sai de casa.",
        "Sem conta, sem nuvem e sem servidor no meio. A conexão é cifrada, e a identidade do Mac fica fixada pelo QR que você vai ler."),
    Mac("Abra o masterSync no Mac",
        "Instale e abra o masterSync no Mac e deixe os dois aparelhos na mesma rede Wi‑Fi. No Mac, vá em Dispositivos, toque em Ativar rede local e depois em Gerar QR."),
    Pair("Leia o QR do Mac",
        "Toque em Ler QR e aponte a câmera para o código na tela do Mac. Depois confira o nome do celular no Mac e toque em Autorizar."),
    Features("O que você quer deixar passar?",
        "Ligue só o que precisar. Cada recurso pede as permissões dele, e você muda tudo depois na aba Recursos.");

    val next: OnboardingPage? get() = entries.getOrNull(ordinal + 1)
    val previous: OnboardingPage? get() = entries.getOrNull(ordinal - 1)
    val isLast: Boolean get() = next == null
    val position: String get() = "${ordinal + 1} de ${entries.size}"
}

object Onboarding {
    /** Only a first run with no Mac paired yet. Anyone who already uses the app never sees it again. */
    fun shouldShow(done: Boolean, hasPairedMac: Boolean): Boolean = !done && !hasPairedMac

    /** The pairing page only moves on once a Mac is really connected; the others are free to continue. */
    fun canContinue(page: OnboardingPage, connected: Boolean): Boolean = page != OnboardingPage.Pair || connected
}
