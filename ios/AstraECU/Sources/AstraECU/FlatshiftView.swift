// FlatshiftView — Configurações de Flatshift
// Mantém o combustível na troca de marcha (sem soltar o pedal).

import SwiftUI

struct FlatshiftView: View {
    @ObservedObject var vm: ECUViewModel

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                // Cabeçalho
                HStack(spacing: 12) {
                    Image(systemName: "gauge.with.needle")
                        .font(.title2)
                        .foregroundStyle(.blue)
                        .frame(width: 44, height: 44)
                        .background(Color.blue.opacity(0.15))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Flatshift")
                            .font(.headline)
                        Text("Mantém o combustível na troca de marcha")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Toggle("", isOn: Binding(
                        get: { vm.state.flatshiftEnabled },
                        set: { vm.setFlatshift($0) }
                    ))
                    .labelsHidden()
                }
                .padding()
                .background(Color(.secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 12))

                // RPM mínimo
                SliderRow(
                    title: "RPM mínimo",
                    value: vm.state.flatshiftMinRPM,
                    range: 2000...7000,
                    step: 100,
                    unit: "RPM",
                    onChange: { vm.setFlatshiftMinRPM($0) }
                )

                // TPS mínimo
                SliderRow(
                    title: "TPS mínimo",
                    value: vm.state.flatshiftMinTPS,
                    range: 50...100,
                    step: 1,
                    unit: "%",
                    onChange: { vm.setFlatshiftMinTPS($0) }
                )

                // Manter combustível
                SliderRow(
                    title: "Manter combustível",
                    value: vm.state.flatshiftFuelHold,
                    range: 0...100,
                    step: 5,
                    unit: "%",
                    onChange: { vm.setFlatshiftFuelHold($0) }
                )

                // Duração do flatshift
                SliderRow(
                    title: "Duração do flatshift",
                    value: vm.state.flatshiftDuration,
                    range: 100...2000,
                    step: 50,
                    unit: "ms",
                    onChange: { vm.setFlatshiftDuration($0) }
                )

                Text("Ativa quando TPS ≥ limite e RPM ≥ mínimo. O ESP32 mantém a injeção durante a troca, sem soltar o pedal.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal)
            }
            .padding()
        }
        .navigationTitle("Flatshift")
    }
}

#Preview {
    NavigationStack {
        FlatshiftView(vm: ECUViewModel())
    }
}
