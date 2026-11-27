package com.nexus.mastersync.ui.features

/**
 * Why the SMS permission can fail to appear, and what to tell the person.
 * From Android 13 SMS is a "restricted" permission for apps installed outside a store: the system skips the dialog
 * until the person turns on "Permitir configurações restritas" in the app's info screen.
 */
object SmsPermissionHelp {
    /** The permission dialog answers in a blink only when Android never showed it. */
    fun dialogWasSkipped(elapsedMs: Long): Boolean = elapsedMs < 400

    const val hint = "Se o Android não mostrar o pedido: ⋮ → Permitir configurações restritas"

    fun instructions(sdk: Int): String =
        if (sdk >= 33) {
            "O Android bloqueou o pedido de SMS. Na tela que abriu: toque em ⋮ (canto superior) → Permitir configurações restritas, " +
                "depois em Permissões → SMS → Permitir."
        } else {
            "Na tela que abriu, toque em Permissões → SMS → Permitir."
        }
}
