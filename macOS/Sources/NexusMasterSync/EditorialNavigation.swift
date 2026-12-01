import SwiftUI

enum EditorialAccent {
    case blue, violet, green, coral, amber

    func color(in scheme: ColorScheme) -> Color {
        let rgb: UInt32 = switch (self, scheme == .dark) {
        case (.blue, false): 0x2559A4
        case (.blue, true): 0x8BB8FA
        case (.violet, false): 0x7242A8
        case (.violet, true): 0xC1A1ED
        case (.green, false): 0x14734B
        case (.green, true): 0x78C59F
        case (.coral, false): 0xAC3F38
        case (.coral, true): 0xF19688
        case (.amber, false): 0x8A5317
        case (.amber, true): 0xEDB56B
        }
        return Color(red: Double((rgb >> 16) & 255) / 255,
                     green: Double((rgb >> 8) & 255) / 255, blue: Double(rgb & 255) / 255)
    }

    static func section(_ section: Section) -> Self {
        switch section {
        case .notifications: .coral
        case .sms, .devices: .green
        case .conversation, .gallery, .apps: .violet
        case .files, .clipboard: .amber
        default: .blue
        }
    }
}

struct EditorialNavigation: View {
    @ObservedObject var model: NexusModel
    @Environment(\.colorScheme) private var scheme

    // The compact layout keeps all working sections visible, in reading order.
    private let leading: [Section] = [.overview, .notifications, .sms, .conversation, .gallery, .files]
    private let trailing: [Section] = [.apps, .remote, .clipboard, .devices, .settings]

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                ForEach(leading + trailing, content: tab)
                future
            }
            .fixedSize(horizontal: true, vertical: false)
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 12) { ForEach(leading, content: tab) }
                HStack(spacing: 12) {
                    ForEach(trailing, content: tab)
                    future
                }
            }
        }
        .padding(.horizontal, 22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .bottom) { Divider() }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Seções do masterSync")
    }

    private var future: some View {
        Menu {
            ForEach([Section.calls, .webcam]) { section in
                Button(section.title) { model.section = section }
            }
        } label: {
            Image(systemName: "ellipsis.circle")
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .accessibilityLabel("Em breve")
        .help("Chamadas e Webcam")
    }

    private func tab(_ section: Section) -> some View {
        let selected = model.section == section
        let count: Int = switch section {
        case .notifications: model.notifications.notices.filter { $0.peer == model.selected?.id }.count
        case .sms: model.sms.unreadTotal
        default: 0
        }
        let title = section == .gallery ? "Galeria" : section.title
        return Button { model.section = section } label: {
            HStack(spacing: 5) {
                Image(systemName: section == .overview ? "house" : section.icon)
                    .foregroundStyle(EditorialAccent.section(section).color(in: scheme))
                Text(title).fontWeight(selected ? .bold : .medium)
                if count > 0 {
                    Text(count > 99 ? "99+" : "\(count)")
                        .font(.system(size: 9, weight: .semibold)).monospacedDigit()
                        .padding(.horizontal, 4).padding(.vertical, 2)
                        .background(NexusPalette(scheme: scheme).panel2, in: Capsule())
                }
            }
            .font(.system(size: 11.5))
            .lineLimit(1)
            .padding(.horizontal, 2)
            .frame(minHeight: 33)
            .contentShape(Rectangle())
            .overlay(alignment: .bottom) {
                if selected { Rectangle().fill(NexusPalette(scheme: scheme).ink).frame(height: 2) }
            }
        }
        .buttonStyle(EditorialTabStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityLabel(count > 0 ? "\(title), \(count) pendentes" : title)
    }
}

struct EditorialTabStyle: ButtonStyle {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isFocused) private var focused

    func makeBody(configuration: Configuration) -> some View {
        let palette = NexusPalette(scheme: scheme)
        configuration.label
            .background(configuration.isPressed ? palette.panel2 : .clear)
            .overlay {
                if focused { RoundedRectangle(cornerRadius: 4).strokeBorder(palette.ink, lineWidth: 2) }
            }
    }
}
