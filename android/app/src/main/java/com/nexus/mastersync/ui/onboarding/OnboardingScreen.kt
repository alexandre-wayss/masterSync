package com.nexus.mastersync.ui.onboarding

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.EnterTransition
import androidx.compose.animation.ExitTransition
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.slideOutHorizontally
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.requiredSize
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import com.nexus.mastersync.NexusController
import com.nexus.mastersync.protocol.LocalClient
import com.nexus.mastersync.ui.NexusActions
import com.nexus.mastersync.ui.components.ButtonKind
import com.nexus.mastersync.ui.components.ChipTone
import com.nexus.mastersync.ui.components.Muted
import com.nexus.mastersync.ui.components.NexusButton
import com.nexus.mastersync.ui.components.StateDot
import com.nexus.mastersync.ui.components.ThreadProgress
import com.nexus.mastersync.ui.components.ToggleRow
import com.nexus.mastersync.ui.features.Feature
import com.nexus.mastersync.ui.features.FeatureId
import com.nexus.mastersync.ui.features.FeatureStatus
import com.nexus.mastersync.ui.sculpture.SculptureAnimation
import com.nexus.mastersync.ui.sculpture.SculptureState
import com.nexus.mastersync.ui.sculpture.SculptureView
import com.nexus.mastersync.ui.sculpture.sculptureStateOf
import com.nexus.mastersync.ui.sheet.setFeatureEnabled
import com.nexus.mastersync.ui.theme.LocalNexusColors
import com.nexus.mastersync.ui.theme.NexusBackdrop
import com.nexus.mastersync.ui.theme.NexusMotion
import com.nexus.mastersync.ui.theme.rememberReducedMotion

/**
 * First run, in five pages. One sculpture stays on screen and changes with the story (joined, then apart while you
 * open the Mac, then following the real pairing); the text changes under it. Nothing here is mandatory beyond
 * pairing a Mac, and "Pular" is always one tap away.
 */
@Composable
fun OnboardingScreen(
    page: OnboardingPage,
    setPage: (OnboardingPage) -> Unit,
    status: LocalClient.Status,
    features: List<Feature>,
    options: NexusController.Options,
    nexus: NexusController,
    actions: NexusActions,
    openFeature: (FeatureId) -> Unit,
    animation: SculptureAnimation,
    onFinish: () -> Unit
) {
    val c = LocalNexusColors.current
    val reduced = rememberReducedMotion()
    val connected = status.connected != null
    // Once the Mac is really connected, the pairing page is done: move on by itself.
    LaunchedEffect(connected, page) {
        if (connected && page == OnboardingPage.Pair) setPage(OnboardingPage.Features)
    }
    val sculpture = when (page) {
        OnboardingPage.Welcome, OnboardingPage.Privacy -> SculptureState.Connected
        OnboardingPage.Mac -> SculptureState.Disconnected
        OnboardingPage.Pair -> sculptureStateOf(connected, status.title)
        OnboardingPage.Features -> if (connected) SculptureState.Connected else SculptureState.Disconnected
    }
    // This screen sits outside the Scaffold, so nothing above it sets the text color: without this, plain text is
    // black on the black theme.
    CompositionLocalProvider(LocalContentColor provides c.ink) { Box(Modifier.fillMaxSize(), contentAlignment = Alignment.TopCenter) {
        NexusBackdrop()
        Column(Modifier.widthIn(max = 560.dp).fillMaxSize().safeDrawingPadding().padding(horizontal = 22.dp, vertical = 12.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                StoryThread(page)
                Spacer(Modifier.weight(1f))
                Muted(page.position)
                if (!page.isLast) NexusButton("Pular", onFinish, kind = ButtonKind.Tertiary)
            }
            BoxWithConstraints(Modifier.fillMaxWidth().weight(1f)) {
                val art = minOf(maxWidth * 0.92f, maxHeight * 0.36f)
                Column(Modifier.fillMaxSize()) {
                    Box(Modifier.fillMaxWidth().height(art), contentAlignment = Alignment.Center) {
                        SculptureView(sculpture, Modifier.requiredSize(art * 1.25f), animation,
                            description = if (sculpture == SculptureState.Connected) "Escultura masterSync: duas peças alinhadas"
                            else "Escultura masterSync: duas peças afastadas")
                    }
                    AnimatedContent(page, Modifier.weight(1f), transitionSpec = {
                        if (reduced) EnterTransition.None togetherWith ExitTransition.None
                        else {
                            val dir = if (targetState.ordinal > initialState.ordinal) 1 else -1
                            (fadeIn(tween(280)) + slideInHorizontally(NexusMotion.out(NexusMotion.Medium)) { dir * it / 10 }) togetherWith
                                (fadeOut(tween(140)) + slideOutHorizontally(NexusMotion.out(NexusMotion.Short)) { -dir * it / 10 })
                        }
                    }, label = "page") { shown ->
                        Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(top = 8.dp),
                            verticalArrangement = Arrangement.spacedBy(12.dp)) {
                            Text(shown.title.keepTail(), color = c.ink, style = MaterialTheme.typography.displaySmall)
                            Text(shown.body, color = c.muted, style = MaterialTheme.typography.bodyLarge)
                            PageExtra(shown, status, features, connected, nexus, options, actions, openFeature)
                        }
                    }
                }
            }
            Row(Modifier.fillMaxWidth().padding(top = 12.dp), verticalAlignment = Alignment.CenterVertically) {
                page.previous?.let { NexusButton("Voltar", { setPage(it) }, kind = ButtonKind.Tertiary) }
                Spacer(Modifier.weight(1f))
                if (page == OnboardingPage.Pair && !connected) {
                    NexusButton("Fazer depois", { setPage(OnboardingPage.Features) }, kind = ButtonKind.Tertiary)
                } else {
                    NexusButton(if (page.isLast) "Começar a usar" else if (page == OnboardingPage.Welcome) "Começar" else "Continuar",
                        { page.next?.let(setPage) ?: onFinish() }, enabled = Onboarding.canContinue(page, connected))
                }
            }
        }
    } }
}

@Composable
private fun PageExtra(page: OnboardingPage, status: LocalClient.Status, features: List<Feature>, connected: Boolean,
                      nexus: NexusController, options: NexusController.Options, actions: NexusActions,
                      openFeature: (FeatureId) -> Unit) {
    val c = LocalNexusColors.current
    when (page) {
        // The features of the installed edition, not a fixed list: the Direct edition has no notifications or SMS.
        OnboardingPage.Welcome -> Muted("No fio: " + features.joinToString(" · ") { it.title })
        OnboardingPage.Privacy -> Column(Modifier.padding(top = 4.dp), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            listOf("Sem conta", "Sem nuvem", "Sem servidor no meio").forEach {
                Text(it, color = c.ink, style = MaterialTheme.typography.titleLarge)
            }
        }
        OnboardingPage.Mac -> Unit
        OnboardingPage.Pair -> Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
            if (connected) Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                StateDot(ChipTone.Ok)
                Text("Conectado a ${status.connected?.name}", style = MaterialTheme.typography.titleMedium)
            } else {
                NexusButton("Ler QR do Mac", actions.readQr)
                if (sculptureStateOf(false, status.title).isPairing) ThreadProgress(null, tone = ChipTone.Transfer)
                Muted(status.info)
            }
        }
        OnboardingPage.Features -> Column {
            features.forEach { feature ->
                FeatureChoice(feature, onToggle = { setFeatureEnabled(feature.id, it, nexus, options, actions) },
                    onResolve = { openFeature(feature.id) })
            }
        }
    }
}

@Composable
private fun FeatureChoice(feature: Feature, onToggle: (Boolean) -> Unit, onResolve: () -> Unit) {
    Column {
        ToggleRow(feature.title, feature.enabled, onToggle, subtitle = feature.summary)
        val pending = (feature.status as? FeatureStatus.Pending)?.requirement
        if (pending != null) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                StateDot(ChipTone.Warn)
                Text("Falta: ${pending.label}", Modifier.weight(1f, fill = false), style = MaterialTheme.typography.bodyMedium)
                NexusButton("Resolver", onResolve, kind = ButtonKind.Tertiary)
            }
        }
    }
}

/** The progress of the story as a short thread: a block for each page, lit up to the current one, which rides larger. */
@Composable
private fun StoryThread(page: OnboardingPage) {
    val c = LocalNexusColors.current
    val count = OnboardingPage.entries.size
    val progress by animateFloatAsState(page.ordinal.toFloat(), tween(if (rememberReducedMotion()) 0 else 360, easing = NexusMotion.Out),
        label = "story")
    Canvas(Modifier.width(112.dp).height(20.dp).semantics { contentDescription = "Passo ${page.position}" }) {
        val y = size.height / 2
        val step = (size.width - 12.dp.toPx()) / (count - 1)
        val x0 = 6.dp.toPx()
        drawLine(c.border, Offset(x0, y), Offset(x0 + step * (count - 1), y), 2.dp.toPx(), StrokeCap.Round)
        drawLine(c.ink, Offset(x0, y), Offset(x0 + step * progress, y), 2.dp.toPx(), StrokeCap.Round)
        for (i in 0 until count) {
            val lit = i <= progress + 0.01f
            val current = kotlin.math.abs(i - progress) < 0.5f
            val side = if (current) 11.dp.toPx() else 7.dp.toPx()
            val center = Offset(x0 + step * i, y)
            drawRoundRect(if (lit) c.ink else c.canvas, Offset(center.x - side / 2, center.y - side / 2), Size(side, side),
                CornerRadius(2.dp.toPx()))
            if (!lit) drawRoundRect(c.border, Offset(center.x - side / 2, center.y - side / 2), Size(side, side),
                CornerRadius(2.dp.toPx()), style = androidx.compose.ui.graphics.drawscope.Stroke(1.dp.toPx()))
        }
    }
}

/** Joins the last two words with a non-breaking space, so a title never leaves one word alone on its last line. */
internal fun String.keepTail(): String {
    val cut = lastIndexOf(' ').takeIf { it > 0 } ?: return this
    val before = lastIndexOf(' ', cut - 1)
    return if (before < 0) this else substring(0, cut) + "\u00A0" + substring(cut + 1)
}
