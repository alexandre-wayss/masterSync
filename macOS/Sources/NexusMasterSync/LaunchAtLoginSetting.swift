import AppKit
import ServiceManagement
import SwiftUI

struct LaunchAtLoginSetting: View {
    @Environment(\.colorScheme) private var scheme
    @State private var status: SMAppService.Status = .notRegistered
    @State private var feedback: String?

    // A pending registration still counts as a request the user can cancel.
    private var isRegistered: Bool { status == .enabled || status == .requiresApproval }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Toggle("Iniciar com o Mac", isOn: Binding(get: { isRegistered }, set: setRegistered))

            if status == .requiresApproval {
                detail("Autorize o masterSync nos Itens de Início do macOS.")
                Button("Abrir Itens de Início") { SMAppService.openSystemSettingsLoginItems() }
                    .buttonStyle(UtilityButtonStyle())
            } else {
                detail("Abre o masterSync quando você entra na sua conta do Mac.")
            }

            if let feedback { detail(feedback).accessibilityAddTraits(.updatesFrequently) }
        }
        .onAppear(perform: refreshStatus)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            refreshStatus()
        }
    }

    private func detail(_ text: String) -> some View {
        Text(text).font(.caption).foregroundStyle(NexusPalette(scheme: scheme).muted)
    }

    private func refreshStatus() {
        let current = SMAppService.mainApp.status
        if status != current { feedback = nil }
        status = current
    }

    private func setRegistered(_ enabled: Bool) {
        let service = SMAppService.mainApp
        refreshStatus()
        feedback = nil
        guard enabled != isRegistered else { return }

        do {
            if enabled { try service.register() } else { try service.unregister() }
            refreshStatus()
        } catch {
            refreshStatus()
            // macOS may report an error alongside a registration pending approval.
            if enabled != isRegistered {
                feedback = enabled ? "O macOS não conseguiu ativar o início automático."
                    : "O macOS não conseguiu remover o masterSync dos Itens de Início."
            }
        }
    }
}
