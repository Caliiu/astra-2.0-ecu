// MapsModel — Mapas de calibração (tabelas RPM x TPS)
// Presets prontos + mapas customizados salvos em UserDefaults (JSON).

import Foundation

// MARK: - Eixos dos mapas
// Linhas = RPM (breakpoints), Colunas = TPS % (breakpoints)
let mapRPMBreakpoints: [Int] = [800, 1500, 2500, 3500, 4500, 5500, 6500, 7500]
let mapTPSBreakpoints: [Int] = [0, 10, 25, 50, 75, 90, 100]

// MARK: - Um mapa de calibração
struct TuningMap: Codable, Identifiable, Equatable {
    var id: UUID
    var name: String
    var isPreset: Bool
    var fuel: [[Int]]       // [rpmRow][tpsCol] — % de combustível extra (0-100)
    var ignition: [[Int]]   // [rpmRow][tpsCol] — retardo de ignição em graus (0-30)

    static func makeEmpty(name: String, isPreset: Bool = false) -> TuningMap {
        TuningMap(
            id: UUID(),
            name: name,
            isPreset: isPreset,
            fuel: Array(repeating: Array(repeating: 0, count: mapTPSBreakpoints.count),
                         count: mapRPMBreakpoints.count),
            ignition: Array(repeating: Array(repeating: 0, count: mapTPSBreakpoints.count),
                            count: mapRPMBreakpoints.count)
        )
    }
}

// MARK: - Presets prontos (baseados no dump Bosch ME7.9.6)
enum MapPresets {
    static var all: [TuningMap] {
        [
            original(),
            popsAndBangs(),
            flatshift(),
            hardcut(),
            streetDaily(),
        ]
    }

    static func original() -> TuningMap {
        var m = TuningMap.makeEmpty(name: "Original (ME7.9.6)", isPreset: true)
        // Marcha lenta / baixa carga: sem extra; alta carga: pouco extra
        for r in 0..<mapRPMBreakpoints.count {
            for c in 0..<mapTPSBreakpoints.count {
                m.fuel[r][c] = mapTPSBreakpoints[c] >= 90 ? 10 : 0
                m.ignition[r][c] = 0
            }
        }
        return m
    }

    static func popsAndBangs() -> TuningMap {
        var m = TuningMap.makeEmpty(name: "Pops & Bangs", isPreset: true)
        for r in 0..<mapRPMBreakpoints.count {
            for c in 0..<mapTPSBreakpoints.count {
                // TPS baixo + RPM alto = estampido
                if mapTPSBreakpoints[c] <= 10 && mapRPMBreakpoints[r] >= 2500 {
                    m.fuel[r][c] = 60
                    m.ignition[r][c] = 15
                } else if mapTPSBreakpoints[c] <= 10 {
                    m.fuel[r][c] = 20
                    m.ignition[r][c] = 5
                }
            }
        }
        return m
    }

    static func flatshift() -> TuningMap {
        var m = TuningMap.makeEmpty(name: "Flatshift", isPreset: true)
        for r in 0..<mapRPMBreakpoints.count {
            for c in 0..<mapTPSBreakpoints.count {
                if mapTPSBreakpoints[c] >= 75 && mapRPMBreakpoints[r] >= 3500 {
                    m.fuel[r][c] = 100
                    m.ignition[r][c] = 0
                }
            }
        }
        return m
    }

    static func hardcut() -> TuningMap {
        var m = TuningMap.makeEmpty(name: "Hardcut", isPreset: true)
        for r in 0..<mapRPMBreakpoints.count {
            for c in 0..<mapTPSBreakpoints.count {
                if mapRPMBreakpoints[r] >= 6000 {
                    m.fuel[r][c] = 100
                    m.ignition[r][c] = 30
                }
            }
        }
        return m
    }

    static func streetDaily() -> TuningMap {
        var m = TuningMap.makeEmpty(name: "Street / Daily", isPreset: true)
        for r in 0..<mapRPMBreakpoints.count {
            for c in 0..<mapTPSBreakpoints.count {
                if mapTPSBreakpoints[c] >= 50 && mapRPMBreakpoints[r] >= 2500 {
                    m.fuel[r][c] = 30
                    m.ignition[r][c] = 5
                }
            }
        }
        return m
    }
}

// MARK: - Persistência (UserDefaults + JSON)
struct MapStore {
    private static let key = "astra_ecu_tuning_maps"

    static func loadAll() -> [TuningMap] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let maps = try? JSONDecoder().decode([TuningMap].self, from: data)
        else { return [] }
        return maps
    }

    static func saveAll(_ maps: [TuningMap]) {
        if let data = try? JSONEncoder().encode(maps) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    static func loadActive() -> TuningMap? {
        loadAll().first { $0.isPreset == false }
    }
}
