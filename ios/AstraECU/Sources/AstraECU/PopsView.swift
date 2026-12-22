// PopsView — Configurações de Pops & Bangs
// Tela inspirada no mockup: Ativado, Intensidade, RPM mínimo,
// TPS máximo, Combustível extra e Retardo de ignição.

import SwiftUI

struct PopsView: View {
    @ObservedObject var vm: ECUViewModel

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                // Cabeçalho
                HStack(spacing: 12) {
                    Image(systemName: "flame.fill")
                        .font(.title2)
                        .foregroundStyle(.orange)
                        .frame(width: 44, height: 44)
                        .background(Color.orange.opacity(0.15))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Pops & Bangs")
                            .font(.headline)
                        Text("Esguicho de combustível + retardo de ignição no overrun")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Toggle("", isOn: Binding(
                        get: { vm.state.popsEnabled },
                        set: { vm.setPops($0) }
                    ))
                    .labelsHidden()
                }
                .padding()
                .background(Color(.secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 12))

                // Intensidade
                VStack(alignment: .leading, spacing: 8) {
                    Text("Intensidade")
                        .font(.headline)
                    Picker("Intensidade", selection: Binding(
                        get: { vm.state.popsIntensity },
                        set: { vm.setPopsIntensity($0) }
                    )) {
                        ForEach(PopsIntensity.allCases, id: \.self) { intensity in
                            Text(intensity.label).tag(intensity)
                        }
                    }
                    .pickerStyle(.segmented)
                    Text("Fraco = pops discretos · Médio = equilibrado · Forte = estampidos grandes")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding()
                .background(Color(.secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 12))

                // RPM mínimo
                SliderRow(
                    title: "RPM mínimo",
                    value: vm.state.popsMinRPM,
                    range: 1500...6000,
                    step: 100,
                    unit: "RPM",
                    onChange: { vm.setPopsMinRPM($0) }
                )

                // TPS máximo
                SliderRow(
                    title: "TPS máximo",
                    value: vm.state.popsMaxTPS,
                    range: 0...20,
                    step: 1,
                    unit: "%",
                    onChange: { vm.setPopsMaxTPS($0) }
                )

                // Combustível extra
                SliderRow(
                    title: "Combustível extra",
                    value: vm.state.popsFuelExtra,
                    range: 0...100,
                    step: 5,
                    unit: "%",
                    onChange: { vm.setPopsFuelExtra($0) }
                )

                // Retardo de ignição
                SliderRow(
                    title: "Retardo de ignição",
                    value: vm.state.popsIgnitionRetard,
                    range: 0...30,
                    step: 1,
                    unit: "°",
                    onChange: { vm.setPopsIgnitionRetard($0) }
                )

                Text("Os valores são enviados ao ESP32 via BLE e aplicados na próxima condição de pops (TPS ≤ limite e RPM ≥ mínimo).")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal)
            }
            .padding()
        }
        .navigationTitle("Pops & Bangs")
    }
}

// MARK: - Linha de slider reutilizável
struct SliderRow: View {
    let title: String
    let value: Int
    let range: ClosedRange<Int>
    let step: Int
    let unit: String
    let onChange: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title).font(.headline)
                Spacer()
                Text("\(value)\(unit)")
                    .font(.headline.monospacedDigit())
                    .foregroundStyle(.orange)
            }
            Slider(value: Binding(
                get: { Double(value) },
                set: { onChange(Int($0)) }
            ), in: Double(range.lowerBound)...Double(range.upperBound), step: Double(step))
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

#Preview {
    NavigationStack {
        PopsView(vm: ECUViewModel())
    }
}
