package com.nexus.mastersync.ui

import android.app.Activity
import android.net.Uri
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.consumeWindowInsets
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.selection.SelectionContainer
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.NavigationBarItemDefaults
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.core.view.WindowCompat
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.nexus.mastersync.BuildConfig
import com.nexus.mastersync.NexusController
import com.nexus.mastersync.R
import com.nexus.mastersync.services.ScanLibrary
import com.nexus.mastersync.ui.components.Banner
import com.nexus.mastersync.ui.connection.ConnectionScreen
import com.nexus.mastersync.ui.conversation.ConversationScreen
import com.nexus.mastersync.ui.features.FeatureId
import com.nexus.mastersync.ui.features.buildFeatures
import com.nexus.mastersync.ui.features.rememberSystemAccess
import com.nexus.mastersync.ui.home.HomeActivity
import com.nexus.mastersync.ui.resources.ResourcesScreen
import com.nexus.mastersync.ui.home.HomeScreen
import com.nexus.mastersync.ui.home.QuickActions
import androidx.compose.foundation.Image
import com.nexus.mastersync.ui.sheet.FeatureSheet
import com.nexus.mastersync.ui.onboarding.Onboarding
import com.nexus.mastersync.ui.onboarding.OnboardingPage
import com.nexus.mastersync.ui.onboarding.OnboardingScreen
import com.nexus.mastersync.ui.components.ButtonKind
import com.nexus.mastersync.ui.components.DialogAction
import com.nexus.mastersync.ui.components.NavItem
import com.nexus.mastersync.ui.components.NexusButton
import com.nexus.mastersync.ui.components.NexusDialog
import com.nexus.mastersync.ui.components.NexusNavBar
import com.nexus.mastersync.ui.components.NexusNavRail
import com.nexus.mastersync.ui.components.Pill
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.fillMaxWidth
import com.nexus.mastersync.ui.sculpture.SculptureAnimation
import com.nexus.mastersync.ui.sculpture.SculptureView
import com.nexus.mastersync.ui.sculpture.sculptureStateOf
import com.nexus.mastersync.ui.theme.LocalNexusColors
import com.nexus.mastersync.ui.theme.NexusBackdrop
import com.nexus.mastersync.ui.theme.NexusTheme

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun NexusScreen(
    nexus: NexusController,
    actions: NexusActions,
    tab: Tab,
    navigate: (Tab) -> Unit,
    openFeature: FeatureId?,
    setOpenFeature: (FeatureId?) -> Unit,
    shared: Uri?,
    clearShared: () -> Unit,
    sharedText: String?,
    clearSharedText: () -> Unit,
    documents: List<ScanLibrary.Document>,
    scannerBusy: Boolean,
    recognized: String?
) {
    val options by nexus.options.collectAsStateWithLifecycle()
    val status by nexus.client.status.collectAsStateWithLifecycle()
    val permission by nexus.permissions.collectAsStateWithLifecycle()
    val message by nexus.feedback.collectAsStateWithLifecycle()
    val background by nexus.background.collectAsStateWithLifecycle()
    val scanRequest by nexus.pendingScan.collectAsStateWithLifecycle()
    val photoRequest by nexus.pendingPhoto.collectAsStateWithLifecycle()
    val screenRequest by nexus.pendingMirror.collectAsStateWithLifecycle()
    val mirroring by nexus.mirroring.collectAsStateWithLifecycle()
    val access = rememberSystemAccess()
    val transfers by nexus.transfers.progress.collectAsStateWithLifecycle()
    val features = buildFeatures(options, permission, status.connected != null, background, access,
        BuildConfig.NOTIFICATION_RELAY)
    val context = LocalContext.current
    val appearance = remember { context.getSharedPreferences("appearance", android.content.Context.MODE_PRIVATE) }
    var sculptureAnimation by remember {
        mutableStateOf(SculptureAnimation.from(appearance.getString(SculptureAnimation.PREFERENCE, null)))
    }
    val onboardingPrefs = remember { context.getSharedPreferences("onboarding", android.content.Context.MODE_PRIVATE) }
    var onboarding by rememberSaveable {
        mutableStateOf<OnboardingPage?>(
            if (Onboarding.shouldShow(onboardingPrefs.getBoolean("done", false), status.peers.isNotEmpty())) OnboardingPage.Welcome else null)
    }
    val wide = LocalConfiguration.current.screenWidthDp >= 600
    val dark = options.theme == "dark" || options.theme == "system" && isSystemInDarkTheme()

    val view = LocalView.current
    SideEffect {
        (view.context as? Activity)?.window?.let { window ->
            if (android.os.Build.VERSION.SDK_INT >= 29) window.isNavigationBarContrastEnforced = false
            WindowCompat.getInsetsController(window, view).apply {
                isAppearanceLightStatusBars = !dark
                isAppearanceLightNavigationBars = !dark
            }
        }
    }
    BackHandler(tab != Tab.Home) { navigate(Tab.Home) }

    NexusTheme(dark) {
        val c = LocalNexusColors.current
        Box(Modifier.fillMaxSize()) {
            NexusBackdrop()
            Row(Modifier.fillMaxSize()) {
            if (wide) NexusNavRail(Tab.entries.map { item ->
                        NavItem(item.label, when (item) {
                            Tab.Home -> R.drawable.ic_tab_home
                            Tab.Resources -> R.drawable.ic_tab_resources
                            Tab.Conversation -> R.drawable.ic_tab_chat
                            Tab.Connection -> R.drawable.ic_tab_connection
                        })
                    }, Tab.entries.indexOf(tab), onSelect = { navigate(Tab.entries[it]) })
            Scaffold(
                modifier = Modifier.weight(1f),
                containerColor = Color.Transparent,
                contentColor = c.ink,
                topBar = {
                    if (tab != Tab.Home) TopAppBar(colors = TopAppBarDefaults.topAppBarColors(containerColor = Color.Transparent,
                        titleContentColor = c.ink), title = {
                        Text(tab.label, style = MaterialTheme.typography.headlineMedium)
                    })
                },
                bottomBar = {
                    if (!wide) NexusNavBar(Tab.entries.map { item ->
                        NavItem(item.label, when (item) {
                            Tab.Home -> R.drawable.ic_tab_home
                            Tab.Resources -> R.drawable.ic_tab_resources
                            Tab.Conversation -> R.drawable.ic_tab_chat
                            Tab.Connection -> R.drawable.ic_tab_connection
                        })
                    }, Tab.entries.indexOf(tab), onSelect = { navigate(Tab.entries[it]) })
                }
            ) { insets ->
                Box(Modifier.padding(insets).consumeWindowInsets(insets).fillMaxSize(), contentAlignment = Alignment.TopCenter) {
                Column(Modifier.widthIn(max = 640.dp).fillMaxSize(), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    if (mirroring) Banner("Sua tela está sendo compartilhada com o Mac.", "Parar", Modifier.padding(horizontal = 20.dp),
                        onAction = nexus::stopMirror)
                    if (message.isNotBlank()) Banner(message, "Fechar", Modifier.padding(horizontal = 20.dp)) { nexus.note("") }
                    when (tab) {
                        Tab.Home -> Scrolling {
                            val sent by nexus.transfers.sent.collectAsStateWithLifecycle()
                            HomeScreen(status, background, features,
                                edition = if (BuildConfig.NOTIFICATION_RELAY) "Completa" else "Direta",
                                animation = sculptureAnimation,
                                activity = HomeActivity(transfers.firstOrNull(), sent.lastOrNull { it.time > 0L }),
                                onOpenFeature = setOpenFeature, onOpenResources = { navigate(Tab.Resources) },
                                onOpenSettings = { navigate(Tab.Connection) },
                                onOpenConnection = { navigate(Tab.Connection) }, onReadQr = actions.readQr,
                                quick = QuickActions(sendFile = actions.chooseFile, openConversation = { navigate(Tab.Conversation) },
                                    scan = actions.scan))
                        }
                        Tab.Resources -> Box(Modifier.padding(horizontal = 20.dp)) {
                            Scrolling { ResourcesScreen(features, options, background, nexus, actions, setOpenFeature) }
                        }
                        Tab.Conversation -> Box(Modifier.weight(1f).imePadding().padding(horizontal = 20.dp)) {
                            ConversationScreen(nexus, actions, shared, clearShared, sharedText, clearSharedText,
                                onOpenFeature = { navigate(Tab.Home); setOpenFeature(it) },
                                onOpenConnection = { navigate(Tab.Connection) })
                        }
                        Tab.Connection -> Box(Modifier.padding(horizontal = 20.dp)) {
                            Scrolling {
                                ConnectionScreen(nexus, background, actions, sculptureAnimation,
                                    onAnimation = {
                                        sculptureAnimation = it
                                        appearance.edit().putString(SculptureAnimation.PREFERENCE, it.key).apply()
                                    },
                                    onReplayIntro = { onboarding = OnboardingPage.Welcome })
                            }
                        }
                    }
                }
                }
            }
            }
        }

        features.firstOrNull { it.id == openFeature }?.let { feature ->
            FeatureSheet(feature, nexus, actions, documents, scannerBusy) { setOpenFeature(null) }
        }

        onboarding?.let { page ->
            OnboardingScreen(page, { onboarding = it }, status, features, options, nexus, actions, setOpenFeature,
                sculptureAnimation) {
                onboardingPrefs.edit().putBoolean("done", true).apply()
                onboarding = null
            }
        }

        if (screenRequest != null) {
            NexusDialog("Compartilhar sua tela?", { nexus.decideMirror(false) },
                DialogAction("Continuar", onClick = actions.approveScreen),
                DialogAction("Recusar", ButtonKind.Tertiary) { nexus.decideMirror(false) }) {
                Text("O Mac pareado poderá ver o conteúdo que você selecionar no próximo diálogo do Android. Você pode parar a qualquer momento pela notificação.")
            }
        }
        if (photoRequest != null && screenRequest == null && scanRequest == null) {
            NexusDialog("Tirar foto para o Mac?", { nexus.decidePhoto(false) },
                DialogAction("Abrir câmera", enabled = !scannerBusy, onClick = actions.approvePhoto),
                DialogAction("Recusar", ButtonKind.Tertiary) { nexus.decidePhoto(false) }) {
                Text("Confirme a foto na câmera do Android para enviar a imagem ao Mac pareado.")
            }
        }
        if (scanRequest != null) {
            NexusDialog("Fotografar para o Mac?", { nexus.decideScan(false) },
                DialogAction("Abrir câmera", enabled = !scannerBusy) { actions.acceptScan(false) },
                DialogAction("Recusar", ButtonKind.Tertiary) { nexus.decideScan(false) }) {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text("O Mac solicitou uma digitalização. Confirme a foto na câmera para enviar a imagem e o PDF.")
                    NexusButton("Recortar ou digitalizar várias páginas", { actions.acceptScan(true) },
                        kind = ButtonKind.Secondary, enabled = !scannerBusy)
                }
            }
        }
        if (recognized != null) {
            NexusDialog("Texto reconhecido", actions.dismissOcr, DialogAction("Fechar", onClick = actions.dismissOcr)) {
                LazyColumn(Modifier.height(240.dp)) {
                    item { SelectionContainer { Text(recognized) } }
                }
            }
        }
    }
}

@Composable
private fun Scrolling(content: @Composable () -> Unit) {
    Box(Modifier.verticalScroll(rememberScrollState()).padding(bottom = 16.dp)) { content() }
}
