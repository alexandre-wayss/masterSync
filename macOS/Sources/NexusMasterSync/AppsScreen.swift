import AppKit
import NexusCore
import SwiftUI

/// The phone-control session, whose lifecycle is independent of the Android app on screen.
struct AppsSession {
    let title: String
    let state: String
    var confirmed = false
}

struct AppsScreenData {
    var phoneName: String
    var apps: [AndroidApp]
    /// nil while the phone has not sent its list yet.
    var listLoaded: Bool
    var pins: [String]
    var icons: [String: NSImage]
    var active: Bool
    var launcherAvailable: Bool
    var canLaunch: Bool
    var needsWirelessSetup: Bool
    var session: AppsSession?
}

struct AppsScreenActions {
    var open: (AndroidApp) -> Void = { _ in }
    var togglePin: (String) -> Void = { _ in }
    var refresh: () -> Void = {}
    var setupWireless: () -> Void = {}
    var focusSession: () -> Void = {}
    var closeSession: () -> Void = {}
    var requestIcons: ([String]) -> Void = { _ in }
}

/// An app's icon from the phone, or its initial on a color when the icon was not sent.
struct AppIcon: View {
    let app: AndroidApp
    let icon: NSImage?
    var size: CGFloat = 40
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let palette = NexusPalette(scheme: scheme)
        Group {
            if let icon {
                Image(nsImage: icon).resizable().interpolation(.high).scaledToFit().padding(size * 0.1)
            } else {
                Text(String(Wire.visible(app.label, limit: 70).prefix(1)).uppercased())
                    .font(.system(size: size * 0.42, weight: .bold)).foregroundStyle(.white)
            }
        }
        .frame(width: size, height: size)
        .background(icon == nil ? NexusPalette.hueColor(NexusPalette.stableHue(app.id)) : palette.panel2,
                    in: RoundedRectangle(cornerRadius: size * 0.3, style: .continuous))
        .accessibilityHidden(true)
    }
}

struct AppsScreen: View {
    let data: AppsScreenData
    let actions: AppsScreenActions
    @State private var query = ""
    @State private var selectedIndex = 0
    @State private var focusRequest = 0
    @State private var resultsWidth: CGFloat = 0
    @State private var showIntegration = false
    @State private var queuedIcons: Set<String> = []
    @State private var iconRequest: Task<Void, Never>?
    @AppStorage("apps-launcher-grid") private var showGrid = false
    @AppStorage("apps-launcher-compact") private var compact = false
    @AppStorage(NexusModel.shortcutsKey) private var shortcutsOn = true
    @Environment(\.colorScheme) private var scheme
    @Environment(\.nexusFlatBackdrop) private var snapshot

    private var palette: NexusPalette { NexusPalette(scheme: scheme) }
    private var pinned: [AndroidApp] { AppsCatalog.pinned(data.apps, ids: data.pins) }
    private var tileWidth: CGFloat { compact ? 88 : 112 }
    private let tileSpacing: CGFloat = 8

    var body: some View {
        let filtered = AppsCatalog.filter(data.apps, query: query).sorted {
            let order = $0.label.localizedStandardCompare($1.label)
            return order == .orderedSame ? $0.id < $1.id : order == .orderedAscending
        }
        return VStack(alignment: .leading, spacing: 16) {
            toolbar
            ScrollViewReader { reader in
                searchField { command in
                    handleSearch(command, in: filtered, reader: reader)
                }
                if let notice { Text(notice).font(.callout).foregroundStyle(palette.muted) }
                if data.needsWirelessSetup && data.active {
                    Button("Configurar controle por Wi-Fi", action: actions.setupWireless)
                        .buttonStyle(NexusPillStyle(compact: true))
                }
                dock
                Divider()
                HStack {
                    Text(query.isEmpty ? "Todos os apps" : "Resultados").font(.headline)
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    Text(filtered.count == 1 ? "1 app" : "\(filtered.count) apps")
                        .font(.caption.monospacedDigit()).foregroundStyle(palette.muted)
                }
                WidthProbe(width: $resultsWidth)
                if filtered.isEmpty && data.listLoaded {
                    Text(query.isEmpty ? "Nenhum app disponível." : "Nenhum app corresponde à busca.")
                        .foregroundStyle(palette.muted).padding(.vertical, 18)
                } else if !filtered.isEmpty {
                    results(filtered)
                }
                Divider()
                footer
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 20)
        .frame(maxWidth: 820)
        .frame(maxWidth: .infinity, alignment: .top)
        .foregroundStyle(palette.ink)
        .background(palette.canvas)
        .onDisappear {
            iconRequest?.cancel()
            iconRequest = nil
            queuedIcons.removeAll()
        }

    }

    private var toolbar: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .bottom) { title; Spacer(minLength: 16); toolbarActions }
            VStack(alignment: .leading, spacing: 10) { title; toolbarActions }
        }
    }

    private var title: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(data.phoneName).font(.caption).foregroundStyle(palette.muted).lineLimit(1)
            Text("Apps").font(.system(size: 36, weight: .bold)).tracking(-1)
                .accessibilityAddTraits(.isHeader)
        }
    }

    private var toolbarActions: some View {
        HStack(spacing: 7) {
            Button { compact.toggle() } label: {
                Image(systemName: compact ? "rectangle.compress.vertical" : "rectangle.expand.vertical")
            }
            .accessibilityLabel(compact ? "Usar densidade padrão" : "Usar densidade compacta")
            .help(compact ? "Densidade padrão" : "Densidade compacta")
            Button { showGrid.toggle() } label: {
                Label(showGrid ? "Ver em lista" : "Ver em grade", systemImage: showGrid ? "list.bullet" : "square.grid.2x2")
            }
            Button { actions.refresh() } label: { Image(systemName: "arrow.clockwise") }
                .disabled(!data.launcherAvailable)
                .accessibilityLabel("Atualizar lista de apps").help("Atualizar lista de apps")
            Button { showIntegration.toggle() } label: { Image(systemName: "macwindow") }
                .accessibilityLabel("Integração com o Mac").help("Integração com o Mac")
                .popover(isPresented: $showIntegration) { integration }
        }
        .buttonStyle(.bordered)
    }

    private func searchField(handle: @escaping (AppsSearchCommand) -> Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").foregroundStyle(palette.muted).accessibilityHidden(true)
            if snapshot {
                Text("Buscar apps…").foregroundStyle(palette.muted).frame(maxWidth: .infinity, alignment: .leading)
            } else {
                AppsSearchField(query: $query, focusRequest: focusRequest, handle: handle)
                    .frame(height: 26)
            }
            Button { focusRequest += 1 } label: { key("⌘ F") }
                .buttonStyle(.plain).keyboardShortcut("f", modifiers: .command)
                .help("Focar busca").accessibilityLabel("Focar busca")
        }
        .padding(.horizontal, 13).frame(height: 54)
        .overlay { RoundedRectangle(cornerRadius: 9).strokeBorder(palette.track).allowsHitTesting(false) }
        .onChange(of: query) { selectedIndex = 0 }
    }

    private var notice: String? {
        if !data.active { return "Conecte o Android para carregar os apps." }
        if !data.launcherAvailable { return "Confira se o launcher está habilitado no masterSync do Android." }
        if !data.listLoaded { return "Aguardando a lista do Android…" }
        return nil
    }

    private var dock: some View {
        HStack(spacing: 15) {
            dockLabel.fixedSize()
            dockItems
            Spacer(minLength: 0)
        }
        .frame(height: 44, alignment: .leading)
    }

    private var dockLabel: some View {
        Text("Fixados").font(.headline)
            .help("Os cinco primeiros ficam disponíveis nas integrações de Apps do masterSync.")
            .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder private var dockItems: some View {
        if pinned.isEmpty {
            Text("Use o menu de contexto de um app para fixá-lo.")
                .font(.caption).foregroundStyle(palette.muted)
        } else {
            if snapshot {
                dockButtons
            } else {
                ScrollView(.horizontal) { dockButtons }
                    .scrollIndicators(.hidden).frame(height: 44)
            }
        }
    }

    private var dockButtons: some View {
        LazyHStack(spacing: 6) {
            ForEach(pinned) { app in
                appButton(app, label: Wire.visible(app.label, limit: 70)) {
                    launcherIcon(app, size: 36).padding(4)
                }
            }
        }
    }

    private func results(_ apps: [AndroidApp]) -> some View {
        let rows = Array(apps.enumerated())
        let content = Group {
            if showGrid {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: tileWidth), spacing: tileSpacing)], spacing: tileSpacing) {
                    ForEach(rows, id: \.element.id) { index, app in result(app, index: index) }
                }
            } else {
                LazyVStack(spacing: 2) {
                    ForEach(rows, id: \.element.id) { index, app in result(app, index: index) }
                }
            }
        }
        return SnapshotAwareScroll {
            content.padding(2)
        }
        .frame(maxHeight: 390)
        .onChange(of: apps.map(\.id)) { _, ids in
            selectedIndex = min(selectedIndex, max(0, ids.count - 1))
        }
    }

    private func result(_ app: AndroidApp, index: Int) -> some View {
        let label = Wire.visible(app.label, limit: 70)
        let selected = selectedIndex == index
        return appButton(app, label: label) {
            Group {
                if showGrid {
                    VStack(spacing: 6) {
                        launcherIcon(app, size: compact ? 43 : 55)
                        Text(label).font(.caption.weight(.medium)).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity).padding(8)
                } else {
                    HStack(spacing: 11) {
                        launcherIcon(app, size: compact ? 27 : 34)
                        Text(label).font(.callout.weight(.semibold)).lineLimit(1)
                        Spacer(minLength: 4)
                        Text(app.component.split(separator: "/").first.map(String.init) ?? "")
                            .font(.caption).foregroundStyle(palette.muted).lineLimit(1)
                            .truncationMode(.middle).layoutPriority(-1).accessibilityHidden(true)
                        if selected && data.canLaunch { key("↵").accessibilityHidden(true) }
                    }
                    .padding(.horizontal, 9).padding(.vertical, compact ? 3 : 5)
                }
            }
            .background(selected ? palette.secondary.opacity(scheme == .dark ? 0.23 : 0.14) : .clear,
                        in: RoundedRectangle(cornerRadius: 7))
            .contentShape(Rectangle())
        }
        .accessibilityAddTraits(selected ? .isSelected : [])
        .id(app.id)
    }

    private func appButton<Content: View>(_ app: AndroidApp, label: String, @ViewBuilder content: () -> Content) -> some View {
        // Keep the context menu available for pinning even when opening is unavailable.
        Button { if data.canLaunch { actions.open(app) } } label: { content() }
            .buttonStyle(LauncherButtonStyle())
            .opacity(data.canLaunch ? 1 : 0.7)
            .accessibilityLabel(label)
            .accessibilityHint(data.canLaunch ? "Abre no controle do celular" : "Abertura indisponível")
            .help(label)
            .contextMenu {
                Button("Abrir") { actions.open(app) }.disabled(!data.canLaunch)
                Button(data.pins.contains(app.id) ? "Desafixar" : "Fixar") { actions.togglePin(app.id) }
            }
            .onChange(of: data.launcherAvailable, initial: true) { queueIcon(app.id) }
    }

    private func launcherIcon(_ app: AndroidApp, size: CGFloat) -> some View {
        Group {
            if let icon = data.icons[app.id] {
                Image(nsImage: icon).resizable().interpolation(.high).scaledToFit()
            } else {
                Image(systemName: "square.grid.2x2")
                    .font(.system(size: size * 0.39, weight: .medium))
                    .foregroundStyle(palette.muted)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(palette.ink.opacity(0.07), in: RoundedRectangle(cornerRadius: size * 0.22))
            }
        }
        .frame(width: size, height: size).accessibilityHidden(true)
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let session = data.session {
                HStack(spacing: 8) {
                    if session.confirmed {
                        Circle().fill(palette.ink).frame(width: 5, height: 5).accessibilityHidden(true)
                    }
                    Button(session.title, action: actions.focusSession).buttonStyle(.plain)
                    Text(session.state).foregroundStyle(palette.muted).lineLimit(1)
                    Spacer(minLength: 4)
                    Button("Encerrar", action: actions.closeSession).buttonStyle(.plain)
                }
            }
            HStack(spacing: 6) {
                key("↑ ↓"); Text("Navegar")
                key("↵"); Text("Abrir")
                key("esc"); Text("Limpar")
            }
            .foregroundStyle(palette.muted).accessibilityHidden(true)
        }
        .font(.caption)
    }

    private var integration: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle("Criar apps do Mac para os fixados", isOn: $shortcutsOn)
            Text("Os atalhos abrem em janela própria e ficam disponíveis no Spotlight e no Launchpad. Para adicionar ao Dock, arraste um atalho da pasta MasterSync Apps em Aplicativos.")
            Text("O controle pode continuar com o celular bloqueado.")
        }
        .foregroundStyle(palette.ink)
        .padding(16).frame(width: 300)
    }

    private func key(_ label: String) -> some View {
        Text(label).font(.system(size: 11, design: .monospaced))
            .padding(.horizontal, 5).padding(.vertical, 3)
            .overlay { RoundedRectangle(cornerRadius: 4).strokeBorder(palette.track) }
    }

    private func handleSearch(_ command: AppsSearchCommand, in apps: [AndroidApp], reader: ScrollViewProxy) -> Bool {
        switch command {
        case .cancel:
            if !query.isEmpty { query = ""; return true }
            return false
        case .open:
            if data.canLaunch, apps.indices.contains(selectedIndex) { actions.open(apps[selectedIndex]) }
        case .move(let x, let y):
            guard !apps.isEmpty else { return true }
            if x != 0 && !showGrid { return false }
            let columns = showGrid ? max(1, Int((resultsWidth - 4 + tileSpacing) / (tileWidth + tileSpacing))) : 1
            selectedIndex = min(max(0, selectedIndex + x + y * columns), apps.count - 1)
            reader.scrollTo(apps[selectedIndex].id, anchor: nil)
        }
        return true
    }

    private func queueIcon(_ id: String) {
        guard data.launcherAvailable, data.icons[id] == nil else { return }
        queuedIcons.insert(id)
        guard iconRequest == nil else { return }
        iconRequest = Task { @MainActor in
            do { try await Task.sleep(for: .milliseconds(80)) } catch { return }
            let ids = queuedIcons.sorted()
            queuedIcons.removeAll()
            iconRequest = nil
            actions.requestIcons(ids)
        }
    }
}

private struct LauncherButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        LauncherButtonLabel(label: configuration.label, pressed: configuration.isPressed)
    }
}

private struct LauncherButtonLabel<Label: View>: View {
    let label: Label
    let pressed: Bool
    @State private var hovering = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        label
            .background(NexusPalette(scheme: scheme).ink.opacity(hovering ? 0.07 : 0),
                        in: RoundedRectangle(cornerRadius: 7))
            .opacity(pressed ? 0.7 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.13), value: hovering)
            .onHover { hovering = $0 }
    }
}

private enum AppsSearchCommand {
    case move(x: Int, y: Int), open, cancel
}

private struct AppsSearchField: NSViewRepresentable {
    @Binding var query: String
    let focusRequest: Int
    let handle: (AppsSearchCommand) -> Bool

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSTextField {
        let field = NSTextField(string: query)
        field.placeholderString = "Buscar apps…"
        field.setAccessibilityLabel("Buscar apps")
        field.font = .systemFont(ofSize: 17)
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.delegate = context.coordinator
        return field
    }

    func updateNSView(_ field: NSTextField, context: Context) {
        let coordinator = context.coordinator
        coordinator.parent = self
        if field.stringValue != query { field.stringValue = query }
        guard coordinator.focusRequest != focusRequest else { return }
        coordinator.focusRequest = focusRequest
        // SwiftUI may update the representable before attaching it to its window.
        DispatchQueue.main.async { [weak field] in
            guard let field, let window = field.window else { return }
            if window.makeFirstResponder(field), focusRequest > 0 { field.selectText(nil) }
        }
    }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: AppsSearchField
        var focusRequest: Int?
        init(_ parent: AppsSearchField) { self.parent = parent }

        func controlTextDidChange(_ notification: Notification) {
            guard let field = notification.object as? NSTextField else { return }
            parent.query = field.stringValue
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            // Leave composition and candidate selection to the input method.
            guard !textView.hasMarkedText() else { return false }
            switch selector {
            case #selector(NSResponder.moveUp(_:)): return parent.handle(.move(x: 0, y: -1))
            case #selector(NSResponder.moveDown(_:)): return parent.handle(.move(x: 0, y: 1))
            case #selector(NSResponder.moveLeft(_:)):
                guard textView.string.isEmpty else { return false }
                return parent.handle(.move(x: -1, y: 0))
            case #selector(NSResponder.moveRight(_:)):
                guard textView.string.isEmpty else { return false }
                return parent.handle(.move(x: 1, y: 0))
            case #selector(NSResponder.insertNewline(_:)): return parent.handle(.open)
            case #selector(NSResponder.cancelOperation(_:)):
                if parent.handle(.cancel) {
                    textView.string = ""
                } else {
                    control.window?.makeFirstResponder(nil)
                }
                return true
            default: return false
            }
        }
    }
}
