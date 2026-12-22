// LogsView — Tela de eventos do sistema (fundo escuro, chips de filtro)
// Espelha o mockup: cabeçalho "Logs", chips Todos/Pops/Flatshift/Hardshift/
// Hardcut/Pedal/DTC/Sistema, lista com timestamp, ponto colorido e ícone.

import SwiftUI

struct LogsView: View {
    @ObservedObject var vm: ECUViewModel
    @State private var filter: LogCategory = .all

    private var visibleLogs: [LogEntry] {
        filter == .all ? vm.logs : vm.logs.filter { $0.category == filter }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Cabeçalho
                VStack(alignment: .leading, spacing: 4) {
                    Text("Logs")
                        .font(.largeTitle.bold())
                        .foregroundStyle(.white)
                    Text("Eventos do sistema em tempo real")
                        .font(.subheadline)
                        .foregroundStyle(.gray)
                }
                .padding(.top, 8)

                // Chips de filtro
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(LogCategory.allCases) { cat in
                            LogFilterChip(
                                category: cat,
                                isSelected: filter == cat,
                                onTap: { filter = cat }
                            )
                        }
                    }
                }

                if visibleLogs.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "tray.and.arrow.down")
                            .font(.largeTitle)
                            .foregroundStyle(.gray)
                        Text("Nenhum evento ainda")
                            .font(.headline)
                            .foregroundStyle(.gray)
                        Text("Ajuste os controles para gerar eventos.")
                            .font(.caption)
                            .foregroundStyle(.gray)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 48)
                } else {
                    VStack(spacing: 0) {
                        ForEach(visibleLogs) { entry in
                            LogEntryRow(entry: entry)
                            Divider()
                                .background(Color.white.opacity(0.08))
                        }
                    }
                    .background(Color.white.opacity(0.03))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }
            .padding()
        }
        .scrollContentBackground(.hidden)
        .background(Color.black)
        .navigationTitle("")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    vm.clearLogs()
                } label: {
                    Image(systemName: "trash")
                        .foregroundStyle(.gray)
                }
                .disabled(vm.logs.isEmpty)
            }
        }
    }
}

struct LogFilterChip: View {
    let category: LogCategory
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            Text(category.title)
                .font(.subheadline.weight(isSelected ? .bold : .regular))
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(isSelected ? category.color : Color.white.opacity(0.08))
                .foregroundStyle(isSelected ? .white : .gray)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

struct LogEntryRow: View {
    let entry: LogEntry

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Circle()
                .fill(entry.category.color)
                .frame(width: 8, height: 8)
                .padding(.top, 6)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.message)
                    .font(.subheadline)
                    .foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
                Text(entry.timeString)
                    .font(.caption)
                    .foregroundStyle(.gray)
            }
            Spacer()
            Image(systemName: entry.category.icon)
                .font(.caption)
                .foregroundStyle(entry.category.color)
                .padding(.top, 4)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }
}

#Preview {
    NavigationStack {
        LogsView(vm: ECUViewModel())
    }
}
