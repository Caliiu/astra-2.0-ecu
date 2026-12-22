// ControlsView — Pops & Bangs, Flatshift, Hardshift, Pedal Delay

import SwiftUI

struct ControlsView: View {
    @ObservedObject var vm: ECUViewModel

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                // Pops & Bangs (abre tela de detalhes)
                NavigationLink {
                    PopsView(vm: vm)
                } label: {
                    FeatureCard(
                        title: "Pops & Bangs",
                        subtitle: "Intensidade, RPM, TPS, combustível e retardo de ignição",
                        icon: "flame.fill",
                        color: .orange,
                        isOn: vm.state.popsEnabled,
                        onToggle: { vm.setPops($0) }
                    )
                }
                .buttonStyle(.plain)

                // Flatshift (abre tela de detalhes)
                NavigationLink {
                    FlatshiftView(vm: vm)
                } label: {
                    FeatureCard(
                        title: "Flatshift",
                        subtitle: "RPM, TPS, combustível e duração do flatshift",
                        icon: "gauge.with.needle",
                        color: .blue,
                        isOn: vm.state.flatshiftEnabled,
                        onToggle: { vm.setFlatshift($0) }
                    )
                }
                .buttonStyle(.plain)

                // Hardshift (abre tela de detalhes)
                NavigationLink {
                    HardshiftView(vm: vm)
                } label: {
                    FeatureCard(
                        title: "Hardshift",
                        subtitle: "RPM, TPS, corte de ignição e combustível extra",
                        icon: "bolt.fill",
                        color: .red,
                        isOn: vm.state.hardshiftEnabled,
                        onToggle: { vm.setHardshift($0) }
                    )
                }
                .buttonStyle(.plain)

                // Hardcut (limitador seco de competição)
                NavigationLink {
                    HardcutView(vm: vm)
                } label: {
                    FeatureCard(
                        title: "Hardcut",
                        subtitle: "Limitador seco de competição — RPM do corte de ignição",
                        icon: "flag.checkered",
                        color: .red,
                        isOn: vm.state.hardcutEnabled,
                        onToggle: { vm.setHardcut($0) }
                    )
                }
                .buttonStyle(.plain)

                // Pedal delay
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Image(systemName: "slider.horizontal.3")
                            .foregroundStyle(.purple)
                        Text("Pedal Delay")
                            .font(.headline)
                        Spacer()
                        Text("\(vm.state.pedalDelayMs) ms")
                            .font(.headline.monospacedDigit())
                            .foregroundStyle(.purple)
                    }
                    Slider(value: Binding(
                        get: { Double(vm.state.pedalDelayMs) },
                        set: { vm.setPedalDelay(Int($0)) }
                    ), in: 0...500, step: 10)
                    Text("Suaviza a resposta do acelerador eletrônico (0 = imediato, 500 = máximo atraso).")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding()
                .background(Color(.secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            .padding()
        }
        .navigationTitle("Controles")
    }
}

// MARK: - Card de recurso (toggle)
struct FeatureCard: View {
    let title: String
    let subtitle: String
    let icon: String
    let color: Color
    let isOn: Bool
    let onToggle: (Bool) -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(isOn ? color : .gray)
                .frame(width: 44, height: 44)
                .background((isOn ? color : Color.gray).opacity(0.15))
                .clipShape(RoundedRectangle(cornerRadius: 10))

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            Toggle("", isOn: Binding(get: { isOn }, set: onToggle))
                .labelsHidden()
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(isOn ? color : Color.clear, lineWidth: 2)
        )
    }
}

#Preview {
    NavigationStack {
        ControlsView(vm: ECUViewModel())
    }
}
