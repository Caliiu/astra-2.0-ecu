// DashboardView — gauges do Astra 2.0 Flex (RPM, velocidade, TPS, temp, etanol)

import SwiftUI

struct DashboardView: View {
    @ObservedObject var vm: ECUViewModel

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                // Status de conexão
                HStack {
                    Circle()
                        .fill(vm.isConnected ? Color.green : Color.orange)
                        .frame(width: 10, height: 10)
                    Text(vm.isConnected ? "Conectado — \(vm.statusText)" : vm.statusText)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                .padding(.horizontal)

                // Gauge principal: RPM
                RPMGauge(rpm: vm.state.rpm, maxRPM: 7000)

                // Grid de gauges secundários
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
                    MiniGauge(title: "Velocidade", value: "\(vm.state.speed)", unit: "km/h",
                              fraction: Double(vm.state.speed) / 220, color: .blue)
                    MiniGauge(title: "TPS (pedal)", value: "\(vm.state.throttle)%", unit: "",
                              fraction: Double(vm.state.throttle) / 100, color: .orange)
                    MiniGauge(title: "Arrefecimento", value: "\(vm.state.coolant)", unit: "°C",
                              fraction: Double(max(0, vm.state.coolant)) / 120, color: .red)
                    MiniGauge(title: "Etanol", value: "\(vm.state.ethanol)%", unit: "",
                              fraction: Double(vm.state.ethanol) / 100, color: .green)
                }
                .padding(.horizontal)
            }
            .padding(.vertical)
        }
        .navigationTitle("Dashboard")
    }
}

// MARK: - Gauge principal de RPM
struct RPMGauge: View {
    let rpm: Int
    let maxRPM: Int

    private var fraction: Double { min(1.0, Double(rpm) / Double(maxRPM)) }
    private var color: Color {
        if rpm > 5500 { return .red }
        if rpm > 3500 { return .orange }
        return .green
    }

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                Circle()
                    .stroke(Color.gray.opacity(0.2), lineWidth: 14)
                Circle()
                    .trim(from: 0, to: fraction)
                    .stroke(color, style: StrokeStyle(lineWidth: 14, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.spring(response: 0.3, dampingFraction: 0.8), value: fraction)
                VStack {
                    Text("\(rpm)")
                        .font(.system(size: 44, weight: .bold, design: .rounded))
                    Text("RPM")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 220, height: 220)

            Text("Marcha lenta: ~800 RPM")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - Mini gauge (barra + valor)
struct MiniGauge: View {
    let title: String
    let value: String
    let unit: String
    let fraction: Double
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value).font(.title2.bold())
                Text(unit).font(.caption).foregroundStyle(.secondary)
            }
            ProgressView(value: min(1, max(0, fraction)), total: 1)
                .tint(color)
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

#Preview {
    NavigationStack {
        DashboardView(vm: ECUViewModel())
    }
}
