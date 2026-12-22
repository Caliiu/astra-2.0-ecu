// MapEditorView — Editor de tabelas de calibração (RPM x TPS)
// Duas tabelas: Combustível (0-100%) e Ignição (0-30° de retardo).

import SwiftUI

struct MapEditorView: View {
    @State private var map: TuningMap
    @State private var editingTable: MapTable = .fuel
    @State private var showSaveAlert = false
    @State private var saveMessage = ""

    init(map: TuningMap, onSave: @escaping (TuningMap) -> Void) {
        _map = State(initialValue: map)
        self.onSave = onSave
    }

    private let onSave: (TuningMap) -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                // Seletor de tabela
                Picker("Tabela", selection: $editingTable) {
                    Text("Combustível").tag(MapTable.fuel)
                    Text("Ignição").tag(MapTable.ignition)
                }
                .pickerStyle(.segmented)
                .padding(.top)

                Text(editingTable == .fuel
                     ? "Combustível extra (%) por RPM e TPS"
                     : "Retardo de ignição (°) por RPM e TPS")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                // Grade de células: linhas = RPM, colunas = TPS
                ForEach(0..<mapRPMBreakpoints.count, id: \.self) { rpmIdx in
                    VStack(alignment: .leading, spacing: 6) {
                        Text("\(mapRPMBreakpoints[rpmIdx]) RPM")
                            .font(.caption.bold())
                            .foregroundStyle(.secondary)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(0..<mapTPSBreakpoints.count, id: \.self) { tpsIdx in
                                    MapCell(
                                        tps: mapTPSBreakpoints[tpsIdx],
                                        value: cellValue(rpmIdx, tpsIdx),
                                        maxValue: editingTable == .fuel ? 100 : 30,
                                        onChange: { newValue in
                                            setCell(rpmIdx, tpsIdx, newValue)
                                        }
                                    )
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }

                // Salvar
                Button(action: save) {
                    HStack {
                        Image(systemName: "square.and.arrow.down")
                        Text(map.isPreset ? "Salvar como novo mapa" : "Salvar alterações")
                            .fontWeight(.semibold)
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.blue)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .buttonStyle(.plain)
            }
            .padding()
        }
        .navigationTitle(map.name)
        .navigationBarTitleDisplayMode(.inline)
        .alert("Mapa salvo", isPresented: $showSaveAlert) {
            Button("OK") {}
        } message: {
            Text(saveMessage)
        }
    }

    private func cellValue(_ rpmIdx: Int, _ tpsIdx: Int) -> Int {
        editingTable == .fuel ? map.fuel[rpmIdx][tpsIdx] : map.ignition[rpmIdx][tpsIdx]
    }

    private func setCell(_ rpmIdx: Int, _ tpsIdx: Int, _ value: Int) {
        if editingTable == .fuel {
            map.fuel[rpmIdx][tpsIdx] = value
        } else {
            map.ignition[rpmIdx][tpsIdx] = value
        }
    }

    private func save() {
        onSave(map)
        saveMessage = map.isPreset
            ? "Cópia salva como mapa customizado."
            : "Alterações salvas."
        showSaveAlert = true
    }
}

enum MapTable {
    case fuel, ignition
}

// MARK: - Célula editável (TPS + valor)
struct MapCell: View {
    let tps: Int
    let value: Int
    let maxValue: Int
    let onChange: (Int) -> Void

    var body: some View {
        VStack(spacing: 4) {
            Text("\(tps)%")
                .font(.caption2.bold())
                .foregroundStyle(.secondary)
            Stepper(value: Binding(
                get: { Double(value) },
                set: { onChange(Int($0)) }
            ), in: 0...Double(maxValue), step: 1) {
                Text("\(value)")
                    .font(.headline.monospacedDigit())
                    .frame(minWidth: 44)
            }
            .labelsHidden()
            ProgressView(value: Double(value), total: Double(maxValue))
                .frame(width: 56)
                .tint(value > 0 ? .orange : .gray)
        }
        .padding(8)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }
}

#Preview {
    NavigationStack {
        MapEditorView(map: MapPresets.popsAndBangs()) { _ in }
    }
}
