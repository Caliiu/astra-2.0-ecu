// HardcutView — Limitador seco de competição
// Escolha o RPM do corte de ignição e o modo (seco / combustível+ignição).

import SwiftUI

struct HardcutView: View {
    @ObservedObject var vm: ECUViewModel

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                // Cabeçalho de competição
                VStack(spacing: 8) {
                    HStack(spacing: 10) {
                        Image(systemName: "flag.checkered")
                            .font(.title2)
                            .foregroundStyle(.red)
                        Text("HARD CUT")
                            .font(.title2.bold())
                            .foregroundStyle(.red)
                        Spacer()
                        Toggle("", isOn: Binding(
                            get: { vm.state.hardcutEnabled },
                            set: { vm.setHardcut($0) }
                        ))
                        .labelsHidden()
                    }
                    Text("Limitador seco de competição — corte de ignição no RPM escolhido.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding()
                .background(Color(.secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 12))

                // RPM do corte (gauge grande)
                VStack(spacing: 8) {
                    Text("RPM DO CORTE")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)
                    Text("\(vm.state.hardcutRPM)")
                        .font(.system(size: 56, weight: .bold, design: .rounded))
                        .foregroundStyle(.red)
                    Text("rpm")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Slider(value: Binding(
                        get: { Double(vm.state.hardcutRPM) },
                        set: { vm.setHardcutRPM(Int($0)) }
                    ), in: 4000...8000, step: 100)
                    HStack {
                        Text("4000").font(.caption).foregroundStyle(.secondary)
                        Spacer()
                        Text("8000").font(.caption).foregroundStyle(.secondary)
                    }
                }
                .padding()
                .background(Color(.secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 12))

                // Modo de corte
                VStack(alignment: .leading, spacing: 8) {
                    Text("Modo de corte")
                        .font(.headline)
                    Picker("Modo de corte", selection: Binding(
                        get: { vm.state.hardcutMode },
                        set: { vm.setHardcutMode($0) }
                    )) {
                        ForEach(HardcutMode.allCases, id: \.self) { mode in
                            Text(mode.label).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    Text("Seco = só ignição (limpa o motor). Combustível + ignição = corte mais suave.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding()
                .background(Color(.secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 12))

                // Duração do corte
                SliderRow(
                    title: "Duração do corte",
                    value: vm.state.hardcutCutMs,
                    range: 30...300,
                    step: 5,
                    unit: "ms",
                    onChange: { vm.setHardcutCutMs($0) }
                )

                Text("O ESP32 monitora o RPM via CAN e corta a ignição quando atinge o limite escolhido. Abaixo do limite, o motor volta ao normal.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal)
            }
            .padding()
        }
        .navigationTitle("Hardcut")
    }
}

#Preview {
    NavigationStack {
        HardcutView(vm: ECUViewModel())
    }
}
