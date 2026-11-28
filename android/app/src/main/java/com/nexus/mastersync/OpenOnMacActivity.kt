package com.nexus.mastersync

import android.app.Activity
import android.content.Intent
import android.os.Bundle
import android.widget.Toast
import com.nexus.mastersync.services.SharedLink

/** "Abrir no Mac" in the share sheet: sends the shared link to the Mac and closes without showing the app. */
class OpenOnMacActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val url = SharedLink.extract(intent.getStringExtra(Intent.EXTRA_TEXT))
        val message = when {
            url == null -> "Nenhum link para abrir"
            (application as NexusApplication).nexus.openOnMac(url) -> "Enviado ao Mac"
            else -> "Abra o masterSync e conecte ao Mac"
        }
        Toast.makeText(applicationContext, message, Toast.LENGTH_SHORT).show()
        finish()
    }
}
