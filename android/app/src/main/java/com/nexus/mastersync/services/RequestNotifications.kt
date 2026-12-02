package com.nexus.mastersync.services

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import com.nexus.mastersync.MainActivity
import com.nexus.mastersync.R

// These notifications belong to Nexus and never read alerts from other apps.
object RequestNotifications {
    fun notifyScreen(context: Context) {
        val manager = context.getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(NotificationChannel("screen-requests", "Solicitações de espelhamento", NotificationManager.IMPORTANCE_DEFAULT))
        val pending = PendingIntent.getActivity(context, 16, Intent(context, MainActivity::class.java)
            .putExtra("open-share", true), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        manager.notify(1004, Notification.Builder(context, "screen-requests")
            .setSmallIcon(R.drawable.ic_nexus).setContentTitle("O Mac solicitou compartilhar sua tela")
            .setContentText("Toque para aceitar ou recusar no masterSync.").setContentIntent(pending)
            .setAutoCancel(true).build())
    }

    fun notifyPhoto(context: Context) {
        val manager = context.getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(NotificationChannel("camera-request", "Pedidos de foto", NotificationManager.IMPORTANCE_DEFAULT))
        val pending = PendingIntent.getActivity(context, 17, Intent(context, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        manager.notify(1005, Notification.Builder(context, "camera-request")
            .setSmallIcon(R.drawable.ic_nexus).setContentTitle("O Mac solicitou uma foto")
            .setContentText("Toque para abrir o pedido no MasterSync.").setContentIntent(pending)
            .setAutoCancel(true).build())
    }

    fun notifyScan(context: Context) {
        val manager = context.getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(NotificationChannel("scan", "Solicitações de scanner", NotificationManager.IMPORTANCE_DEFAULT))
        val pending = PendingIntent.getActivity(context, 3, Intent(context, MainActivity::class.java)
            .putExtra("open-scan", true), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        manager.notify(1002, Notification.Builder(context, "scan")
            .setSmallIcon(R.drawable.ic_nexus).setContentTitle("O Mac solicitou uma digitalização")
            .setContentText("Toque para aceitar ou recusar no masterSync.").setContentIntent(pending)
            .setAutoCancel(true).build())
    }

    const val OPEN_FILES_EXTRA = "open-files"
    private const val FILE_CHANNEL = "received-files"
    private const val FILE_ID = 1007

    fun notifyFile(context: Context, received: TransferQueue.Received) {
        val manager = context.getSystemService(NotificationManager::class.java)
        if (!manager.areNotificationsEnabled()) return
        manager.createNotificationChannel(NotificationChannel(
            FILE_CHANNEL, "Arquivos recebidos", NotificationManager.IMPORTANCE_HIGH,
        ))

        // All file alerts open the same inbox, so they can share a PendingIntent.
        val intent = Intent(context, MainActivity::class.java).putExtra(OPEN_FILES_EXTRA, true)
        val pending = PendingIntent.getActivity(context, 19, intent, PendingIntent.FLAG_IMMUTABLE)
        val name = received.item.name
        val notification = Notification.Builder(context, FILE_CHANNEL)
            .setSmallIcon(R.drawable.ic_nexus)
            .setContentTitle("Arquivo recebido do Mac")
            .setContentText(name)
            .setStyle(Notification.BigTextStyle().bigText(name))
            .setContentIntent(pending)
            .setAutoCancel(true)
            .build()
        manager.notify("${received.peer}:${received.item.id}", FILE_ID, notification)
    }

    private const val CHAT_ID = 1006

    /** A new message arrived in the Conversa chat from the Mac; taps open the chat. */
    fun notifyChat(context: Context, from: String, text: String) {
        val manager = context.getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(NotificationChannel("chat", "Mensagens", NotificationManager.IMPORTANCE_HIGH))
        val pending = PendingIntent.getActivity(context, 18, Intent(context, MainActivity::class.java)
            .putExtra("open-share", true), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        manager.notify(CHAT_ID, Notification.Builder(context, "chat")
            .setSmallIcon(R.drawable.ic_nexus).setContentTitle(from).setContentText(text)
            .setStyle(Notification.BigTextStyle().bigText(text))
            .setCategory(Notification.CATEGORY_MESSAGE).setContentIntent(pending)
            .setAutoCancel(true).build())
    }

    fun clearChat(context: Context) {
        context.getSystemService(NotificationManager::class.java).cancel(CHAT_ID)
    }
}
