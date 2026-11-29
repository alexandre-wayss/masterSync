import SwiftUI

struct WirelessClipboardSetup: View {
    let device: ADBWirelessDevice?
    var guided = false
    var busy = false
    /// The easy route: connect with the cable, no code. Nil hides it.
    var overCable: (() -> Void)?
    let connect: (ADBWirelessDevice, ADBPairing?) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var needsPairing = true
    @State private var pairingAddress = ""
    @State private var pairingCode = ""
    @State private var connectionAddress = ""

    private var pairing: ADBPairing? { ADBPairing(address: pairingAddress, code: pairingCode) }
    private var endpoint: ADBEndpoint? { ADBEndpoint(connectionAddress) }
    private var valid: Bool {
        if !connectionAddress.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && endpoint == nil { return false }
        return needsPairing ? pairing != nil : endpoint != nil || device?.service != nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label(guided ? "4 de 4 · Depuração sem fio" : "Área de transferência por Wi-Fi", systemImage: "wifi").font(.title2.weight(.semibold))
            if let overCable {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Mais fácil: conectar pelo cabo").font(.headline)
                    Text("Conecte o celular ao Mac por cabo USB, toque em Permitir depuração USB no celular e clique no botão. Sem código nem porta. Depois pode tirar o cabo.")
                        .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    Button("Conectar pelo cabo") { overCable() }
                        .disabled(busy).buttonStyle(NexusPillStyle(prominent: true))
                }
                Divider()
                Text("Ou, sem cabo:").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
            }
            Text("No Android 11 ou superior, abra Opções do desenvolvedor → Depuração sem fio. Mantenha os dois aparelhos na mesma rede.")
                .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Toggle("Parear este Mac com um código", isOn: $needsPairing)
            if needsPairing {
                Text("No celular, toque em Parear dispositivo com código e mantenha a janela aberta enquanto conecta.")
                    .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                TextField("IP e porta de pareamento", text: $pairingAddress, prompt: Text("192.168.1.10:37123"))
                SecureField("Código de seis dígitos", text: $pairingCode)
            }
            Divider()
            TextField("IP e porta da conexão", text: $connectionAddress, prompt: Text("192.168.1.10:42119"))
            Text("Use o endereço da tela principal da Depuração sem fio. Deixe em branco para descoberta automática após o pareamento.")
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            HStack {
                Spacer()
                if !guided { Button("Cancelar", role: .cancel) { dismiss() } }
                Button(needsPairing ? "Parear e conectar" : "Testar conexão") {
                    let previous = needsPairing ? nil : device
                    connect(ADBWirelessDevice(address: endpoint?.address, service: previous?.service,
                                              deviceID: previous?.deviceID), needsPairing ? pairing : nil)
                    pairingCode = ""
                    if !guided { dismiss() }
                }.disabled(!valid || busy).buttonStyle(NexusPillStyle(prominent: true)).keyboardShortcut(.defaultAction)
            }
        }
        .textFieldStyle(.roundedBorder)
        .padding(guided ? 0 : 24)
        .frame(width: guided ? nil : 520)
        .onAppear {
            needsPairing = device == nil
            connectionAddress = device?.address ?? ""
        }
    }
}
