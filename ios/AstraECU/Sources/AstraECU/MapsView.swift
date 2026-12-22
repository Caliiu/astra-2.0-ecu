// MapsView — Lista de mapas de calibração (presets + customizados)
// Toque em um mapa para abrir o editor de tabelas.

import SwiftUI

struct MapsView: View {
    @State private var customMaps: [TuningMap] = MapStore.loadAll()
    @State private var selectedMap: TuningMap?
    @State private var showNewMap = false
    @State private var newMapName = ""

    private var presets: [TuningMap] { MapPresets.all }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                // Presets
                SectionHeader(title: "Mapas prontos", subtitle: "Toque para editar e salvar como customizado")
                ForEach(presets, id: \.id) { map in
                    MapCard(map: map, isCustom: false) {
                        selectedMap = map
                    }
                }

                // Customizados
                SectionHeader(title: "Meus mapas", subtitle: "Salvos neste dispositivo")
                if customMaps.isEmpty {
                    Text("Nenhum mapa customizado ainda.\nEdite um preset e salve como novo.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color(.secondarySystemBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                } else {
                    ForEach(customMaps, id: \.id) { map in
                        MapCard(map: map, isCustom: true) {
                            selectedMap = map
                        }
                    }
                }

                // Novo mapa
                Button(action: { showNewMap = true }) {
                    HStack {
                        Image(systemName: "plus.circle.fill")
                        Text("Novo mapa em branco")
                            .fontWeight(.semibold)
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.blue.opacity(0.12))
                    .foregroundStyle(.blue)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .buttonStyle(.plain)
            }
            .padding()
        }
        .navigationTitle("Mapas")
        .sheet(isPresented: $showNewMap) {
            NewMapSheet(name: $newMapName) { name in
                var map = TuningMap.makeEmpty(name: name, isPreset: false)
                customMaps.append(map)
                MapStore.saveAll(customMaps)
                selectedMap = map
            }
        }
        .sheet(item: $selectedMap) { map in
            NavigationStack {
                MapEditorView(map: map) { updated in
                    if updated.isPreset {
                        // Salva cópia customizada a partir do preset
                        var copy = updated
                        copy.isPreset = false
                        customMaps.append(copy)
                        MapStore.saveAll(customMaps)
                    } else {
                        if let idx = customMaps.firstIndex(where: { $0.id == updated.id }) {
                            customMaps[idx] = updated
                            MapStore.saveAll(customMaps)
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Card de mapa
struct MapCard: View {
    let map: TuningMap
    let isCustom: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                Image(systemName: isCustom ? "pencil.circle.fill" : "star.circle.fill")
                    .font(.title2)
                    .foregroundStyle(isCustom ? .purple : .orange)
                    .frame(width: 44, height: 44)
                    .background((isCustom ? Color.purple : Color.orange).opacity(0.15))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                VStack(alignment: .leading, spacing: 2) {
                    Text(map.name)
                        .font(.headline)
                    Text(isCustom ? "Customizado" : "Preset de fábrica")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .foregroundStyle(.secondary)
            }
            .padding()
            .background(Color(.secondarySystemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Cabeçalho de seção
struct SectionHeader: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.headline)
            Text(subtitle).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Novo mapa
struct NewMapSheet: View {
    @Binding var name: String
    let onCreate: (String) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                TextField("Nome do mapa", text: $name)
                    .textFieldStyle(.roundedBorder)
                Text("O mapa começa zerado (todas as células em 0). Você pode editar as tabelas depois.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .navigationTitle("Novo mapa")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Criar") {
                        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else { return }
                        onCreate(trimmed)
                        name = ""
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}

#Preview {
    NavigationStack {
        MapsView()
    }
}
