package com.nexus.mastersync.services

import android.Manifest
import android.app.PendingIntent
import android.net.Uri
import android.content.ContentResolver
import android.content.ContentUris
import android.content.Context
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.ImageDecoder
import android.database.ContentObserver
import android.os.Handler
import android.os.Looper
import android.os.Build
import android.os.Bundle
import android.os.UserManager
import android.provider.MediaStore
import android.util.Size
import com.nexus.mastersync.protocol.Wire
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import java.io.ByteArrayOutputStream
import kotlin.math.roundToInt

class RemoteGallery(
    private val context: Context,
    private val approved: (String) -> Boolean,
    private val send: (String, JSONObject) -> Boolean,
    private val transfers: TransferQueue
) {
    // Bound only while the Android activity is visible. The system request needs an activity result.
    var launchTrash: (suspend (PendingIntent) -> Boolean)? = null

    fun supportsTrash(): Boolean = Build.VERSION.SDK_INT >= 31

    fun canTrash(): Boolean = Build.VERSION.SDK_INT >= 31 && available() &&
        (if (Build.VERSION.SDK_INT >= 33) granted(Manifest.permission.READ_MEDIA_IMAGES)
         else granted(Manifest.permission.READ_EXTERNAL_STORAGE)) && MediaStore.canManageMedia(context)

    private val worker = CoroutineScope(Dispatchers.IO.limitedParallelism(1) + SupervisorJob())
    private val syncState = context.getSharedPreferences("gallery-sync-cursor", Context.MODE_PRIVATE)
    private val handler = Handler(Looper.getMainLooper())
    private var watching = false
    @Volatile private var automatic: Pair<String, Long>? = null
    private val scan = Runnable { automatic?.let { (peer, since) -> worker.launch { syncNew(peer, since) } } }
    private val observer = object : ContentObserver(handler) {
        override fun onChange(selfChange: Boolean) { scheduleSync() }
    }
    private val collection = MediaStore.Files.getContentUri("external")

    fun watch(peer: String?, since: Long) {
        val enabled = peer?.let { it to since }
        if (automatic == enabled) return
        automatic = enabled
        if (enabled == null) {
            handler.removeCallbacks(scan)
            if (watching) {
                context.contentResolver.unregisterContentObserver(observer)
                watching = false
            }
        } else {
            if (!watching) {
                context.contentResolver.registerContentObserver(collection, true, observer)
                watching = true
            }
            scheduleSync()
        }
    }

    private fun scheduleSync() {
        handler.removeCallbacks(scan)
        handler.postDelayed(scan, 500)
    }

    private fun syncNew(peer: String, since: Long) {
        if (!approved(peer) || !available() || automatic != (peer to since)) return
        val date = maxOf(since, syncState.getLong("$peer-date", since))
        val id = if (date == since) Long.MAX_VALUE else syncState.getLong("$peer-id", 0)
        runCatching {
            query("${GalleryQuery.MEDIA_ONLY} AND (date_added > ? OR (date_added = ? AND _id > ?))",
                arrayOf(date.toString(), date.toString(), id.toString()), 0, 20, sortOrder = "date_added ASC, _id ASC") { cursor ->
                while (cursor.moveToNext() && approved(peer) && automatic == (peer to since)) {
                    val item = entry(cursor)
                    val media = item.getLong("id")
                    transfers.offer(ContentUris.withAppendedId(collection, media), peer, item.getString("name"), item.getString("mime"))
                    syncState.edit().putLong("$peer-date", item.getLong("at")).putLong("$peer-id", media).apply()
                }
            }
        }
    }

    fun available(): Boolean = context.getSystemService(UserManager::class.java).isUserUnlocked && canReadMedia()

    private fun canReadMedia(): Boolean = if (Build.VERSION.SDK_INT >= 33) {
        granted(Manifest.permission.READ_MEDIA_IMAGES) || granted(Manifest.permission.READ_MEDIA_VIDEO) ||
            Build.VERSION.SDK_INT >= 34 && granted(Manifest.permission.READ_MEDIA_VISUAL_USER_SELECTED)
    } else granted(Manifest.permission.READ_EXTERNAL_STORAGE)

    fun receive(peer: String, message: JSONObject, filesEnabled: Boolean) = worker.launch {
        if (!approved(peer)) return@launch
        val id = message.optString("id")
        if (message.optString("type") == "galleryTrash") {
            if (!Wire.validID(id)) return@launch
            val result = try {
                trash(peer, message)
            } catch (cancelled: kotlinx.coroutines.CancellationException) {
                throw cancelled
            } catch (_: Exception) {
                trashStatus("O Android não conseguiu concluir a operação. Atualize a galeria antes de tentar novamente.")
            }
            if (approved(peer)) send(peer, result.put("id", id))
            return@launch
        }
        val transferId = message.optString("transferId").takeIf(Wire::validID)
        if (!available()) {
            send(peer, status(id, "Autorize o acesso à galeria no Android.", transferId))
            return@launch
        }
        val result = runCatching {
            when (message.optString("type")) {
                "galleryList" -> list(message)
                "galleryAlbums" -> albums()
                "galleryThumb" -> thumb(id)
                "galleryPreview" -> {
                    require(Wire.validID(id))
                    preview(message.optString("mediaId"))
                }
                "galleryFetch" -> {
                    if (!filesEnabled) {
                        send(peer, status(id, "Ative Arquivos nos dois dispositivos para abrir o original.", transferId))
                        return@launch
                    }
                    val row = row(id)
                    transfers.offer(ContentUris.withAppendedId(collection, row.getLong("id")), peer,
                        row.getString("name"), row.getString("mime"), transferId ?: Wire.id()) { problem ->
                        if (approved(peer)) send(peer, status(id, problem, transferId))
                    }
                    Wire.message("galleryQueued")
                        .put("message", "Preparando o arquivo original no Android…")
                }
                else -> return@launch
            }
        }.getOrElse {
            status(id, "O Android não conseguiu acessar o item selecionado.", transferId)
        }
        transferId?.let { result.put("transferId", it) }
        if (approved(peer) && available()) send(peer, result.put("id", id))
    }

    private suspend fun trash(peer: String, message: JSONObject): JSONObject {
        if (Build.VERSION.SDK_INT < 31 || !canTrash()) {
            return trashStatus("Autorize o gerenciamento de mídias no masterSync do Android.")
        }
        val requested = message.optJSONArray("mediaIds")
            ?.takeIf { it.length() in 1..100 } ?: return trashStatus("Selecione de 1 a 100 fotos.")
        val ids = (0 until requested.length()).map { index ->
            val value = requested.opt(index) as? String
            value?.toLongOrNull()?.takeIf { it > 0 && it.toString() == value }
                ?: return trashStatus("A seleção contém uma foto inválida.")
        }.distinct()
        val photos = ids.map { id ->
            // Resolve only image rows and use the actual volume. Paths and URIs never come from the Mac.
            photoUri(id) ?: return trashStatus("Uma das fotos não está disponível. Atualize a galeria.")
        }
        val response = withContext(Dispatchers.Main) {
            if (!approved(peer) || !canTrash()) return@withContext null
            val launch = launchTrash ?: return@withContext null
            launch(MediaStore.createTrashRequest(context.contentResolver, photos, true))
        }
        if (response == null) return trashStatus("Abra o masterSync no Android e tente novamente.")
        if (!response) return trashStatus("O Android não confirmou a operação. Atualize a galeria antes de tentar novamente.")
        val moved = JSONArray()
        ids.zip(photos).forEach { (id, uri) ->
            val verified = runCatching { isTrashed(uri) }.getOrDefault(false)
            if (verified) moved.put(id.toString())
        }
        return Wire.message("galleryTrashResult").put("mediaIds", moved).put("message",
            if (moved.length() == ids.size) "Fotos movidas para a lixeira do Android."
            else "Algumas fotos não foram confirmadas na lixeira. Atualize a galeria.")
    }

    private fun trashStatus(text: String): JSONObject =
        Wire.message("galleryTrashResult").put("mediaIds", JSONArray()).put("message", text)

    private fun photoUri(id: Long): Uri? {
        val args = Bundle().apply {
            putString(ContentResolver.QUERY_ARG_SQL_SELECTION, "_id = ? AND media_type = ?")
            putStringArray(ContentResolver.QUERY_ARG_SQL_SELECTION_ARGS,
                arrayOf(id.toString(), MediaStore.Files.FileColumns.MEDIA_TYPE_IMAGE.toString()))
        }
        val volume = context.contentResolver.query(collection, arrayOf(MediaStore.MediaColumns.VOLUME_NAME), args, null)
            ?.use { cursor ->
                if (!cursor.moveToFirst()) null
                else cursor.getString(0).takeUnless { cursor.moveToNext() }
            } ?: return null
        return ContentUris.withAppendedId(MediaStore.Images.Media.getContentUri(volume), id)
    }

    private fun isTrashed(uri: Uri): Boolean {
        val args = Bundle().apply { putInt(MediaStore.QUERY_ARG_MATCH_TRASHED, MediaStore.MATCH_ONLY) }
        return context.contentResolver.query(uri, arrayOf(MediaStore.MediaColumns.IS_TRASHED), args, null)
            ?.use { it.moveToFirst() && it.getInt(0) == 1 } == true
    }

    private fun status(id: String, text: String, transferId: String?) =
        Wire.message("galleryStatus").put("id", id).put("message", text).put("transferId", transferId)

    private fun list(message: JSONObject): JSONObject {
        val filter = GalleryQuery.from(message)
        val media = JSONArray()
        val reply = Wire.message("galleryPage").put("offset", filter.offset)
        query(filter.selection, filter.values, filter.offset, 25, filter.sortOrder) { cursor ->
            while (media.length() < 24 && cursor.moveToNext()) media.put(entry(cursor))
            reply.put("more", cursor.moveToNext())
        }
        return reply.put("media", media)
    }

    private fun albums(): JSONObject {
        val albums = linkedMapOf<String, String>()
        val fields = arrayOf("bucket_id", "bucket_display_name")
        val args = Bundle().apply { putString(ContentResolver.QUERY_ARG_SQL_SELECTION, GalleryQuery.MEDIA_ONLY) }
        context.contentResolver.query(collection, fields, args, null)?.use { cursor ->
            while (cursor.moveToNext() && albums.size < 128) {
                val id = cursor.getString(0) ?: continue
                val name = cursor.getString(1) ?: "Álbum"
                albums.putIfAbsent(id, name.take(100))
            }
        }
        return Wire.message("galleryAlbumList").put("albums", JSONArray().also { output ->
            albums.entries.sortedBy { it.value }.forEach { output.put(JSONObject().put("id", it.key).put("name", it.value)) }
        })
    }

    private fun thumb(id: String): JSONObject {
        val entry = row(id)
        val uri = ContentUris.withAppendedId(collection, entry.getLong("id"))
        val image = context.contentResolver.loadThumbnail(uri, Size(224, 160), null)
        try {
            val output = ByteArrayOutputStream()
            image.compress(Bitmap.CompressFormat.JPEG, 78, output)
            return Wire.message("galleryImage").put("data", Wire.encode(output.toByteArray()))
        } finally { image.recycle() }
    }

    private fun preview(id: String): JSONObject {
        val entry = row(id)
        require(entry.getString("mime").startsWith("image/"))
        val uri = ContentUris.withAppendedId(collection, entry.getLong("id"))
        val source = ImageDecoder.createSource(context.contentResolver, uri)
        val image = ImageDecoder.decodeBitmap(source) { decoder, info, _ ->
            val scale = (1440.0 / maxOf(info.size.width, info.size.height)).coerceAtMost(1.0)
            decoder.setTargetSize((info.size.width * scale).roundToInt().coerceAtLeast(1),
                (info.size.height * scale).roundToInt().coerceAtLeast(1))
            decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
        }
        try {
            val output = ByteArrayOutputStream()
            for (quality in listOf(84, 72, 55, 38, 25)) {
                output.reset()
                image.compress(Bitmap.CompressFormat.JPEG, quality, output)
                // JSON and Base64 must fit inside one encrypted protocol message.
                if (output.size() in 1..140 * 1024) {
                    return Wire.message("galleryPreviewImage").put("mediaId", id).put("data", Wire.encode(output.toByteArray()))
                }
            }
            error("Prévia maior que o limite.")
        } finally { image.recycle() }
    }

    private fun row(id: String): JSONObject {
        val number = id.toLongOrNull()?.takeIf { it > 0 } ?: error("Mídia inválida.")
        var found: JSONObject? = null
        query("${GalleryQuery.MEDIA_ONLY} AND _id = ?", arrayOf(number.toString()), 0, 1) { cursor ->
            if (cursor.moveToFirst()) found = entry(cursor)
        }
        return found ?: error("Mídia indisponível.")
    }

    private fun query(selection: String, values: Array<String>, offset: Int, limit: Int,
                      sortOrder: String = "date_added DESC, _id DESC",
                      read: (android.database.Cursor) -> Unit) {
        val args = Bundle().apply {
            putString(ContentResolver.QUERY_ARG_SQL_SELECTION, selection)
            putStringArray(ContentResolver.QUERY_ARG_SQL_SELECTION_ARGS, values)
            // One direction per column: QUERY_ARG_SORT_DIRECTION would apply only to the last column and leave the dates ascending.
            putString(ContentResolver.QUERY_ARG_SQL_SORT_ORDER, sortOrder)
            putInt(ContentResolver.QUERY_ARG_OFFSET, offset)
            putInt(ContentResolver.QUERY_ARG_LIMIT, limit)
        }
        context.contentResolver.query(collection, columns, args, null)?.use(read)
    }

    private fun entry(cursor: android.database.Cursor): JSONObject =
        JSONObject().put("id", cursor.getLong(0).toString())
            .put("name", cursor.getString(1)?.take(120) ?: "Mídia")
            .put("mime", cursor.getString(2)?.take(100) ?: "application/octet-stream")
            .put("album", cursor.getString(3)?.take(100) ?: "Álbum")
            .put("at", cursor.getLong(4)).put("size", cursor.getLong(5))

    private fun granted(permission: String) = context.checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED

    private companion object {
        val columns = arrayOf("_id", "_display_name", "mime_type", "bucket_display_name", "date_added", "_size")
    }
}
