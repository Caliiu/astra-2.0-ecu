// LogsModel — Categorias e entradas de log do sistema
// Espelha o design da tela de Logs: chips de filtro + entradas com
// timestamp, ponto colorido e ícone por categoria.

import SwiftUI

enum LogCategory: String, CaseIterable, Identifiable {
    case all = "all"
    case pops = "pops"
    case flatshift = "flatshift"
    case hardshift = "hardshift"
    case hardcut = "hardcut"
    case pedal = "pedal"
    case dtc = "dtc"
    case system = "system"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return "Todos"
        case .pops: return "Pops"
        case .flatshift: return "Flatshift"
        case .hardshift: return "Hardshift"
        case .hardcut: return "Hardcut"
        case .pedal: return "Pedal"
        case .dtc: return "DTC"
        case .system: return "Sistema"
        }
    }

    var icon: String {
        switch self {
        case .all: return "list.bullet"
        case .pops: return "flame.fill"
        case .flatshift: return "gauge.with.needle"
        case .hardshift: return "bolt.fill"
        case .hardcut: return "flag.checkered"
        case .pedal: return "slider.horizontal.3"
        case .dtc: return "wrench.and.screwdriver"
        case .system: return "gearshape.fill"
        }
    }

    var color: Color {
        switch self {
        case .all: return .gray
        case .pops: return .orange
        case .flatshift: return .blue
        case .hardshift: return .red
        case .hardcut: return .red
        case .pedal: return .purple
        case .dtc: return .yellow
        case .system: return .green
        }
    }
}

struct LogEntry: Identifiable {
    let id = UUID()
    let date: Date
    let category: LogCategory
    let message: String

    var timeString: String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return f.string(from: date)
    }
}
