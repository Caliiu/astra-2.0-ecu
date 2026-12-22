// HardshiftView — Configurações de Hardshift
// Corte curto de ignição/combustível na troca de marcha (mais agressivo).

import SwiftUI

struct HardshiftView: View {
    @ObservedObject var vm: ECUViewModel

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                // Cabeçalho
                HStack(spacing: 12) {
                    Image(systemName: "bolt.fill")
                        .font(.title2)
                        .foregroundStyle(.red)
                        .frame(width: 44, height: 44)
                        .background(Color.red.opacity(0.15))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Hardshift")
                            .font(.headline)
                        Text("Corte curto de ignição/combustível na troca")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Toggle("", isOn: Binding(
                        get: { vm.state.hardshiftEnabled },
                        set: { vm.setHardshift($0) }
                    ))
                    .labelsHidden()
                }
                .padding()
                .background(Color(.secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 12))

                // RPM mínimo
                SliderRow(
                    title: "RPM mínimo",
                    value: vm.state.hardshiftMinRPM,
                    range: 2000...7000,
                    step: 100,
                    unit: "RPM",
                    onChange: { vm.setHardshiftMinRPM($0) }
                )

                // TPS mínimo
                SliderRow(
                    title: "TPS mínimo",
                    value: vm.state.hardshiftMinTPS,
                    range: 50...100,
                    step: 1,
                    unit: "%",
                    onChange: { vm.setHardshiftMinTPS($0) }
                )

                // Duração do corte de ignição
                SliderRow(
                    title: "Duração do corte",
                    value: vm.state.hardshiftCutMs,
                    range: 30...300,
                    step: 5,
                    unit: "ms",
                    onChange: { vm.setHardshiftCutMs($0) }
                )

                // Combustível extra
                SliderRow(
                    title: "Combustível extra",
                    value: vm.state.hardshiftFuelExtra,
                    range: 0...100,
                    step: 5,
                    unit: "%",
                    onChange: { vm.setHardshiftFuelExtra($0) }
                )

                Text("Ativa quando TPS ≥ limite e RPM ≥ mínimo. O ESP32 corta a ignição por X ms e injeta combustível extra para a próxima marcha.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal)
            }
            .padding()
        }
        .navigationTitle("Hardshift")
    }
}

#Preview {
    NavigationStack {
        HardshiftView(vm: ECUViewModel())
    }
}
