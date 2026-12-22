// ClusterView — Painel digital estilo cluster de instrumento
// RPM com zona vermelha, velocidade, marcha, combustível/etanol, status.

import SwiftUI

struct ClusterView: View {
    @ObservedObject var vm: ECUViewModel

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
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

                // Cluster principal: RPM + Velocidade lado a lado
                HStack(alignment: .top, spacing: 12) {
                    RPMCluster(rpm: vm.state.rpm, maxRPM: 7000)
                        .frame(maxWidth: .infinity)

                    VStack(spacing: 12) {
                        SpeedCluster(speed: vm.state.speed, maxSpeed: 220)
                            .frame(maxWidth: .infinity)
                        GearCluster(rpm: vm.state.rpm, speed: vm.state.speed)
                            .frame(maxWidth: .infinity)
                    }
                    .frame(maxWidth: .infinity)
                }
                .padding(.horizontal)

                // Linha de indicadores secundários
                HStack(spacing: 12) {
                    MiniCluster(title: "TPS", value: "\(vm.state.throttle)%",
                                fraction: Double(vm.state.throttle) / 100, color: .orange)
                    MiniCluster(title: "Arrefecimento", value: "\(vm.state.coolant)°C",
                                fraction: Double(max(0, vm.state.coolant)) / 120, color: .red)
                    MiniCluster(title: "Etanol", value: "\(vm.state.ethanol)%",
                                fraction: Double(vm.state.ethanol) / 100, color: .green)
                }
                .padding(.horizontal)

                // Indicadores de recursos ativos
                HStack(spacing: 12) {
                    FeatureIndicator(title: "Pops", isOn: vm.state.popsEnabled, color: .orange)
                    FeatureIndicator(title: "Flatshift", isOn: vm.state.flatshiftEnabled, color: .blue)
                    FeatureIndicator(title: "Hardshift", isOn: vm.state.hardshiftEnabled, color: .red)
                }
                .padding(.horizontal)
            }
            .padding(.vertical)
        }
        .navigationTitle("Cluster")
    }
}

// MARK: - Gauge de RPM (com zona vermelha)
struct RPMCluster: View {
    let rpm: Int
    let maxRPM: Int

    private var fraction: Double { min(1.0, Double(rpm) / Double(maxRPM)) }
    private var color: Color {
        if rpm > 5500 { return .red }
        if rpm > 3500 { return .orange }
        return .green
    }

    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                Circle()
                    .stroke(Color.gray.opacity(0.2), lineWidth: 12)
                // Zona vermelha (últimos 20%)
                Circle()
                    .trim(from: 0.8, to: 1.0)
                    .stroke(Color.red.opacity(0.5), lineWidth: 12)
                    .rotationEffect(.degrees(-90))
                Circle()
                    .trim(from: 0, to: fraction)
                    .stroke(color, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.spring(response: 0.3, dampingFraction: 0.8), value: fraction)
                VStack {
                    Text("\(rpm)")
                        .font(.system(size: 40, weight: .bold, design: .rounded))
                    Text("RPM")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 200, height: 200)
            Text("Marcha lenta: ~800 RPM")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - Gauge de velocidade
struct SpeedCluster: View {
    let speed: Int
    let maxSpeed: Int

    private var fraction: Double { min(1.0, Double(speed) / Double(maxSpeed)) }

    var body: some View {
        VStack(spacing: 4) {
            ZStack {
                Circle()
                    .stroke(Color.gray.opacity(0.2), lineWidth: 10)
                Circle()
                    .trim(from: 0, to: fraction)
                    .stroke(Color.blue, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.spring(response: 0.3, dampingFraction: 0.8), value: fraction)
                VStack {
                    Text("\(speed)")
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                    Text("km/h")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 140, height: 140)
            Text("Velocidade")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - Indicador de marcha (estimado por RPM/velocidade)
struct GearCluster: View {
    let rpm: Int
    let speed: Int

    private var gear: String {
        if speed == 0 && rpm < 1000 { return "N" }
        if rpm > 5500 { return "6" }
        if rpm > 4000 { return "5" }
        if rpm > 3000 { return "4" }
        if rpm > 2000 { return "3" }
        if rpm > 1200 { return "2" }
        return "1"
    }

    var body: some View {
        VStack(spacing: 4) {
            ZStack {
                Circle()
                    .stroke(Color.gray.opacity(0.2), lineWidth: 8)
                Circle()
                    .stroke(Color.purple, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .trim(from: 0, to: 0.15)
                    .rotationEffect(.degrees(-90))
                Text(gear)
                    .font(.system(size: 36, weight: .bold, design: .rounded))
            }
            .frame(width: 100, height: 100)
            Text("Marcha")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - Indicador secundário (barra)
struct MiniCluster: View {
    let title: String
    let value: String
    let fraction: Double
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.headline)
            ProgressView(value: min(1, max(0, fraction)), total: 1)
                .tint(color)
        }
        .padding()
        .frame(maxWidth: .infinity)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

// MARK: - Indicador de recurso ativo
struct FeatureIndicator: View {
    let title: String
    let isOn: Bool
    let color: Color

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(isOn ? color : Color.gray.opacity(0.3))
                .frame(width: 10, height: 10)
            Text(title)
                .font(.subheadline.bold())
                .foregroundStyle(isOn ? color : .secondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(isOn ? color.opacity(0.12) : Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }
}

#Preview {
    NavigationStack {
        ClusterView(vm: ECUViewModel())
    }
}
