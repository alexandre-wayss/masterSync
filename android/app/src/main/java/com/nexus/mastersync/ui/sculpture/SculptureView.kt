package com.nexus.mastersync.ui.sculpture

import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.boundsInWindow
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalLifecycleOwner
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.viewinterop.AndroidView
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import com.nexus.mastersync.ui.theme.LocalNexusColors
import com.nexus.mastersync.ui.theme.rememberReducedMotion
import kotlinx.coroutines.flow.MutableSharedFlow
import kotlinx.coroutines.flow.SharedFlow
import kotlinx.coroutines.flow.asSharedFlow

/** Real things that happen, told to the sculpture. Services emit here; the view only listens while it is on screen. */
object SculptureSignals {
    private val bus = MutableSharedFlow<SculptureEvent>(extraBufferCapacity = 8,
        onBufferOverflow = kotlinx.coroutines.channels.BufferOverflow.DROP_OLDEST)
    val events: SharedFlow<SculptureEvent> = bus.asSharedFlow()
    fun emit(event: SculptureEvent) { bus.tryEmit(event) }
}

/** The entrance plays once per process, so changing tabs never replays it. */
private object SculptureEntrance {
    private var seen = false
    fun consume(): Boolean { if (seen) return false; seen = true; return true }
}

@Volatile private var meshCache: SculptureMesh? = null

private fun loadMesh(context: android.content.Context): SculptureMesh? = meshCache ?: runCatching {
    SculptureMesh.parse(context.assets.open("escultura.mesh").use { it.readBytes() })
}.getOrNull()?.also { meshCache = it }

/**
 * The masterSync sculpture: two metal pieces that stand for the phone and the Mac. Apart when disconnected, drawing
 * closer while connecting, aligned when connected. [transferFraction] non-null means data is moving
 * ([sending] is phone to Mac). With Off, or "Remove animations" on in the system, it is one still frame. When it is
 * not visible (scrolled away, another tab, app in the background) the render thread sleeps.
 */
@Composable
fun SculptureView(
    state: SculptureState, modifier: Modifier = Modifier, animation: SculptureAnimation = SculptureAnimation.Full,
    transferFraction: Float? = null, sending: Boolean = true, reconnecting: Boolean = false, description: String? = null
) {
    val context = LocalContext.current
    val dark = LocalNexusColors.current.dark
    val effective = animation.respecting(rememberReducedMotion(), rememberPowerSave())
    val mesh = remember { loadMesh(context) } ?: return
    val lifecycle = LocalLifecycleOwner.current.lifecycle
    var resumed by remember { mutableStateOf(lifecycle.currentState.isAtLeast(Lifecycle.State.RESUMED)) }
    var onScreen by remember { mutableStateOf(true) }
    val view = remember { SculptureTextureView(context, mesh).also { it.setEntrance(SculptureEntrance.consume()) } }

    DisposableEffect(lifecycle) {
        val observer = LifecycleEventObserver { _, _ -> resumed = lifecycle.currentState.isAtLeast(Lifecycle.State.RESUMED) }
        lifecycle.addObserver(observer)
        onDispose { lifecycle.removeObserver(observer); view.setActive(false) }
    }
    LaunchedEffect(Unit) { SculptureSignals.events.collect { view.post(it) } }
    LaunchedEffect(state) { if (state == SculptureState.Error) view.post(SculptureEvent.Error) }
    LaunchedEffect(state == SculptureState.Connected) { if (state == SculptureState.Connected) view.post(SculptureEvent.Connected) }

    view.update(SculptureInput(dark, effective, state, transferFraction != null, transferFraction ?: 0f, sending, reconnecting))
    view.setActive(resumed && onScreen)

    AndroidView(
        factory = { view },
        modifier = modifier.aspectRatio(1f)
            .onGloballyPositioned { onScreen = it.boundsInWindow().let { b -> b.width > 0 && b.height > 0 && b.bottom > 0 } }
            .pointerInput(Unit) {
                // Soft tilt toward the finger while it is down. Observed, never consumed, so scrolling keeps working.
                awaitPointerEventScope {
                    while (true) {
                        val event = awaitPointerEvent(PointerEventPass.Initial)
                        val touch = event.changes.firstOrNull { it.pressed }
                        if (touch == null) view.setPointer(0f, 0f)
                        else {
                            val p: Offset = touch.position
                            view.setPointer((p.x / size.width * 2f - 1f), (p.y / size.height * 2f - 1f))
                        }
                    }
                }
            }
            .semantics { description?.let { contentDescription = it } }
    )
}

/** True while Android's battery saver is on; follows it live. */
@Composable
private fun rememberPowerSave(): Boolean {
    val context = LocalContext.current
    val manager = remember { context.getSystemService(android.os.PowerManager::class.java) }
    var on by remember { mutableStateOf(manager?.isPowerSaveMode == true) }
    DisposableEffect(context) {
        val receiver = object : android.content.BroadcastReceiver() {
            override fun onReceive(c: android.content.Context, intent: android.content.Intent) { on = manager?.isPowerSaveMode == true }
        }
        context.registerReceiver(receiver, android.content.IntentFilter(android.os.PowerManager.ACTION_POWER_SAVE_MODE_CHANGED))
        onDispose { context.unregisterReceiver(receiver) }
    }
    return on
}

/** Maps the connection status text of the existing client onto a sculpture state, without touching the protocol. */
fun sculptureStateOf(connected: Boolean, title: String): SculptureState = when {
    connected -> SculptureState.Connected
    title == "Pareando com o Mac" -> SculptureState.Pairing
    title == "Confirme no Mac" -> SculptureState.Confirming
    title in ERROR_TITLES -> SculptureState.Error
    else -> SculptureState.Disconnected
}

/** The client searching for a paired Mac again (automatic reconnection): the pieces circle slowly. */
fun isReconnecting(title: String, info: String) =
    title == "Procurando o Mac" || (title == "Mac desconectado" && info == "Tentando reconectar.")

private val ERROR_TITLES = setOf("Acesso recusado", "Identidade do Mac não confirmada",
    "Armazenamento protegido indisponível")
