import AppKit
import NexusCore
import SwiftUI

/// The flat controls used by Clipboard, Devices and Settings.
struct UtilityButtonStyle: ButtonStyle {
    enum Kind { case primary, secondary, tertiary, destructive }
    var kind: Kind = .secondary
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        let palette = NexusPalette(scheme: scheme)
        let primary = kind == .primary
        let ink = kind == .destructive ? UtilityColor.error(scheme) : palette.ink
        configuration.label
            .font(.callout.weight(.medium))
            .foregroundStyle(primary ? palette.canvas : ink)
            .padding(.horizontal, 11).padding(.vertical, 7)
            .background(primary ? palette.ink : configuration.isPressed ? palette.ink.opacity(0.08) : .clear,
                        in: RoundedRectangle(cornerRadius: 7))
            .overlay {
                if kind == .secondary {
                    RoundedRectangle(cornerRadius: 7).strokeBorder(palette.track)
                }
            }
            .opacity(enabled ? (configuration.isPressed && primary ? 0.78 : 1) : 0.46)
            .contentShape(Rectangle())
    }
}

enum UtilityColor {
    static func warning(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.94, green: 0.74, blue: 0.4) : Color(red: 0.49, green: 0.3, blue: 0.03)
    }

    static func error(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 1, green: 0.57, blue: 0.59) : Color(red: 0.61, green: 0.1, blue: 0.13)
    }
}

struct UtilityToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        // Keep the native switch, including keyboard, label and VoiceOver behavior.
        Toggle(isOn: configuration.$isOn) { configuration.label }
            .toggleStyle(.switch)
            .tint(.primary)
    }
}

struct UtilityHeading: View {
    let title: String
    let detail: String
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.system(size: 34, weight: .bold)).tracking(-1)
                .accessibilityAddTraits(.isHeader)
            Text(detail).font(.callout).foregroundStyle(NexusPalette(scheme: scheme).muted)
        }
    }
}

struct ClipboardHistoryView: View {
    @ObservedObject var clipboard: ClipboardSync
    @State private var query = ""
    @State private var origin = Origin.all
    @State private var selection: String?
    @State private var revealed: String?
    @State private var copyStatus: Bool?
    @FocusState private var searchFocused: Bool
    @FocusState private var focusedItem: String?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.calendar) private var calendar
    @Environment(\.nexusFlatBackdrop) private var snapshot

    private enum Origin: String, CaseIterable {
        case all = "Todas as origens", mac = "Mac", android = "Android", unknown = "Origem desconhecida"
    }

    private var palette: NexusPalette { NexusPalette(scheme: scheme) }
    private var visible: [ClipboardItem] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return clipboard.items.filter {
            (origin == .all || origin == source($0)) && (term.isEmpty || $0.text.localizedStandardContains(term))
        }.sorted {
            ($0.pinned ? 0 : 1, -$0.date.timeIntervalSince1970, $0.id) <
            ($1.pinned ? 0 : 1, -$1.date.timeIntervalSince1970, $1.id)
        }
    }

    var body: some View {
        let items = visible
        let current = items.first { $0.id == selection } ?? items.first
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(palette.muted).accessibilityHidden(true)
                    if snapshot {
                        Text("Buscar no histórico…").foregroundStyle(palette.muted)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        TextField("Buscar no histórico…", text: $query).textFieldStyle(.plain)
                            .focused($searchFocused)
                            .onSubmit {
                                // Search submission selects a result; revealing remains a separate action.
                                if let id = items.first?.id { select(id); focusedItem = id }
                            }
                    }
                }
                .padding(8)
                .overlay { RoundedRectangle(cornerRadius: 7).strokeBorder(palette.track).allowsHitTesting(false) }
                Picker("Origem", selection: $origin) {
                    ForEach(Origin.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .labelsHidden().fixedSize()
                Button { searchFocused = true } label: { Image(systemName: "magnifyingglass") }
                    .buttonStyle(UtilityButtonStyle(kind: .tertiary))
                    .keyboardShortcut("f", modifiers: .command)
                    .accessibilityLabel("Focar busca").help("Focar busca")
            }
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 16) {
                    history(items).frame(minWidth: 275)
                    Divider()
                    preview(current).frame(minWidth: 280)
                }
                VStack(alignment: .leading, spacing: 14) {
                    history(items)
                    Divider()
                    preview(current)
                }
            }
            .padding(14)
            .overlay { RoundedRectangle(cornerRadius: 9).strokeBorder(palette.line).allowsHitTesting(false) }
        }
        .onChange(of: query) { revealed = nil }
        .onChange(of: origin) { revealed = nil }
        .onChange(of: items.map(\.id)) { _, ids in
            if let selection, !ids.contains(selection) {
                self.selection = nil
                revealed = nil
            }
        }
        .onExitCommand { revealed = nil }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in
            revealed = nil
        }
    }

    private func source(_ item: ClipboardItem) -> Origin {
        switch item.source {
        case .mac: .mac
        case .android: .android
        case nil: .unknown
        }
    }

    private func select(_ id: String) {
        selection = id
        revealed = nil
        copyStatus = nil
    }

    private func history(_ items: [ClipboardItem]) -> some View {
        ScrollViewReader { reader in
            SnapshotAwareScroll {
                LazyVStack(alignment: .leading, spacing: 5) {
                    if items.isEmpty {
                        Text(clipboard.items.isEmpty ? "Nenhum item guardado." : "Nenhum item corresponde à busca.")
                            .foregroundStyle(palette.muted).padding(8)
                    }
                    let fixed = items.filter(\.pinned)
                    if !fixed.isEmpty {
                        sectionLabel("Fixados")
                        ForEach(fixed) { row($0, items: items) }
                    }
                    ForEach(LibraryDateGrouping.day.sections(for: items.filter { !$0.pinned }, calendar: calendar, date: { $0.date })) { group in
                        LibraryDateHeading(date: group.date, grouping: .day)
                            .padding(.horizontal, 8).padding(.top, 6)
                        ForEach(group.items) { row($0, items: items) }
                    }
                }
            }
            .onChange(of: selection) { _, id in
                if let id { reader.scrollTo(id, anchor: nil) }
            }
        }
        .frame(maxWidth: .infinity, minHeight: 140, maxHeight: snapshot ? 270 : 390, alignment: .topLeading)
        .clipped()
    }

    private func sectionLabel(_ title: String) -> some View {
        Text(title).font(.caption.weight(.semibold)).accessibilityAddTraits(.isHeader)
            .padding(.horizontal, 8).padding(.top, 6)
    }

    private func row(_ item: ClipboardItem, items: [ClipboardItem]) -> some View {
        let selected = (selection ?? items.first?.id) == item.id
        return Button { select(item.id) } label: {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Label("Texto · \(item.text.count) caracteres", systemImage: item.pinned ? "pin" : "text.alignleft")
                        .font(.callout.weight(.medium))
                    Text(source(item).rawValue).font(.caption).foregroundStyle(palette.muted)
                }
                Spacer()
                Text(item.date, style: .time).font(.caption.monospacedDigit()).foregroundStyle(palette.muted)
            }
            .padding(8)
            .background(selected ? palette.ink.opacity(0.1) : .clear, in: RoundedRectangle(cornerRadius: 6))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .id(item.id)
        .focused($focusedItem, equals: item.id)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .onKeyPress(.upArrow) { move(-1, from: item, in: items) }
        .onKeyPress(.downArrow) { move(1, from: item, in: items) }
        .onKeyPress(.return) {
            if selection != item.id { select(item.id) }
            revealed = item.id
            return .handled
        }
        .contextMenu {
            Button("Copiar") { clipboard.apply(item.text) }
            Button(item.pinned ? "Desafixar" : "Fixar") { clipboard.pin(item.id) }
            Button("Excluir", role: .destructive) { clipboard.delete(item.id) }
        }
    }

    private func move(_ step: Int, from item: ClipboardItem, in items: [ClipboardItem]) -> KeyPress.Result {
        let ordered = items.filter(\.pinned) + items.filter { !$0.pinned }
        guard let index = ordered.firstIndex(where: { $0.id == (selection ?? item.id) }) else { return .ignored }
        let next = min(max(0, index + step), ordered.count - 1)
        select(ordered[next].id)
        focusedItem = ordered[next].id
        return .handled
    }

    private func preview(_ item: ClipboardItem?) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Prévia").font(.headline).accessibilityAddTraits(.isHeader)
            if let item {
                Text("\(source(item).rawValue) · \(item.date.formatted(date: .abbreviated, time: .shortened))")
                    .font(.caption).foregroundStyle(palette.muted)
                if revealed == item.id {
                    SnapshotAwareScroll {
                        Text(item.text).textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxHeight: 220)
                    Button("Ocultar prévia") { revealed = nil }.buttonStyle(UtilityButtonStyle(kind: .tertiary))
                } else {
                    Text("Conteúdo oculto").font(.callout.weight(.semibold))
                    Button("Mostrar prévia") { revealed = item.id }
                        .buttonStyle(UtilityButtonStyle(kind: .primary))
                }
                HStack(spacing: 5) {
                    Button("Copiar") { copyStatus = clipboard.apply(item.text) }.buttonStyle(UtilityButtonStyle())
                    Button(item.pinned ? "Desafixar" : "Fixar") { clipboard.pin(item.id) }
                        .buttonStyle(UtilityButtonStyle())
                    Button("Excluir", role: .destructive) { clipboard.delete(item.id) }
                        .buttonStyle(UtilityButtonStyle(kind: .destructive))
                }
                if let copyStatus {
                    Label(copyStatus ? "Texto copiado" : "Não foi possível copiar",
                          systemImage: copyStatus ? "checkmark" : "exclamationmark.circle")
                        .font(.caption)
                        .foregroundStyle(copyStatus ? palette.muted : UtilityColor.error(scheme))
                        .accessibilityAddTraits(.updatesFrequently)
                }
            } else {
                Text("Selecione um item. O texto completo permanece oculto até você pedir para ver.")
                    .foregroundStyle(palette.muted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}
