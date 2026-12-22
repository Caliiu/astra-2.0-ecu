// DiagnosticsView — status do sistema, ECU e firmware

import SwiftUI

struct DiagnosticsView: View {
    @ObservedObject var vm: ECUViewModel

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                InfoRow(title: "Conexão BLE", value: vm.isConnected ? "Conectado" : "Desconectado",
                        color: vm.isConnected ? .green : .orange)
                InfoRow(title: "Status", value: vm.statusText, color: .secondary)
                InfoRow(title: "ECU", value: "Bosch ME7.9.6 — Astra 2.0 Flex 2007", color: .primary)
                InfoRow(title: "Firmware", value: "ESP32 (TWAI + NimBLE)", color: .primary)
                InfoRow(title: "CAN", value: "500 kbps — IDs 0x7E0 / 0x7E8", color: .primary)
                InfoRow(title: "Pedal", value: "\(vm.state.pedalDelayMs) ms de delay", color: .purple)

                Divider()

                Text("Diagnóstico virtual: rode `python3 virtual/test_virtual.py` para validar os cenários sem hardware.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.secondarySystemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            .padding()
        }
        .navigationTitle("Diagnóstico")
    }
}

struct InfoRow: View {
    let title: String
    let value: String
    let color: Color

    var body: some View {
        HStack {
            Text(title).font(.subheadline).foregroundStyle(.secondary)
            Spacer()
            Text(value).font(.subheadline.bold()).foregroundStyle(color)
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

#Preview {
    NavigationStack {
        DiagnosticsView(vm: ECUViewModel())
    }
}
