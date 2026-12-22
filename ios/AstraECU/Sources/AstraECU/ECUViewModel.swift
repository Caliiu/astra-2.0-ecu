// AstraECU — Modelos e ViewModel (BLE)
// Separado de ContentView para facilitar testes virtuais e xtool.

import SwiftUI
import CoreBluetooth

// MARK: - Estado da ECU
struct ECUState {
    var rpm: Int = 0
    var throttle: Int = 0          // %
    var speed: Int = 0             // km/h
    var coolant: Int = 0           // °C
    var ethanol: Int = 0           // %
    var popsEnabled = false
    var flatshiftEnabled = false
    var hardshiftEnabled = false
    var pedalDelayMs: Int = 0      // 0...500

    // Pops & Bangs (detalhes)
    var popsIntensity: PopsIntensity = .medium
    var popsMinRPM: Int = 2500     // 1500...6000
    var popsMaxTPS: Int = 5        // 0...20 %
    var popsFuelExtra: Int = 60    // 0...100 %
    var popsIgnitionRetard: Int = 15 // 0...30 graus

    // Flatshift (detalhes)
    var flatshiftMinRPM: Int = 4000      // 2000...7000
    var flatshiftMinTPS: Int = 85        // 50...100 %
    var flatshiftFuelHold: Int = 100     // 0...100 % (manter combustível)
    var flatshiftDuration: Int = 500     // 100...2000 ms

    // Hardshift (detalhes)
    var hardshiftMinRPM: Int = 4500      // 2000...7000
    var hardshiftMinTPS: Int = 90        // 50...100 %
    var hardshiftCutMs: Int = 100        // 30...300 ms (corte de ignição)
    var hardshiftFuelExtra: Int = 40     // 0...100 %

    // Hardcut (limitador seco de competição)
    var hardcutEnabled = false
    var hardcutRPM: Int = 6000            // 4000...8000
    var hardcutMode: HardcutMode = .dry   // seco (só ignição) ou combustível+ignição
    var hardcutCutMs: Int = 100           // 30...300 ms
}

enum PopsIntensity: Int, CaseIterable {
    case weak = 0, medium = 1, strong = 2
    var label: String {
        switch self {
        case .weak: return "Fraco"
        case .medium: return "Médio"
        case .strong: return "Forte"
        }
    }
}

enum HardcutMode: Int, CaseIterable {
    case dry = 0, fuel = 1
    var label: String {
        switch self {
        case .dry: return "Seco (só ignição)"
        case .fuel: return "Combustível + ignição"
        }
    }
}

// MARK: - ViewModel (BLE)
@MainActor
final class ECUViewModel: NSObject, ObservableObject, CBCentralManagerDelegate, CBPeripheralDelegate {
    @Published var state = ECUState()
    @Published var isConnected = false
    @Published var statusText = "Procurando ECU..."
    @Published var logs: [LogEntry] = []

    private var central: CBCentralManager!
    private var peripheral: CBPeripheral?
    private var telemetryChar: CBCharacteristic?
    private var controlChar: CBCharacteristic?
    private var logChar: CBCharacteristic?

    func start() {
        central = CBCentralManager(delegate: self, queue: .main)
    }

    // MARK: CBCentralManagerDelegate
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        if central.state == .poweredOn {
            central.scanForPeripherals(withServices: nil)
        }
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any], rssi RSSI: NSNumber) {
        if peripheral.name == "AstraECU" {
            self.peripheral = peripheral
            peripheral.delegate = self
            central.stopScan()
            central.connect(peripheral)
        }
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        isConnected = true
        statusText = "Conectado"
        addLog(.system, "Conexão BLE estabelecida")
        peripheral.discoverServices(nil)
    }

    // MARK: CBPeripheralDelegate
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard let services = peripheral.services else { return }
        for service in services {
            peripheral.discoverCharacteristics(nil, for: service)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard let chars = service.characteristics else { return }
        for c in chars {
            if c.uuid.uuidString.hasPrefix("4A4B4C44-0001") { telemetryChar = c; peripheral.setNotifyValue(true, for: c) }
            if c.uuid.uuidString.hasPrefix("4A4B4C44-0002") { controlChar = c }
            if c.uuid.uuidString.hasPrefix("4A4B4C44-0003") { logChar = c; peripheral.setNotifyValue(true, for: c) }
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard let data = characteristic.value else { return }
        if characteristic === logChar {
            handleLogEvent(data)
            return
        }
        // Formato: [rpm_lo, rpm_hi, throttle, speed, coolant, ethanol]
        guard data.count >= 6 else { return }
        let b = [UInt8](data)
        state.rpm = Int(b[0]) | (Int(b[1]) << 8)
        state.throttle = Int(b[2])
        state.speed = Int(b[3])
        state.coolant = Int(b[4]) - 40
        state.ethanol = Int(b[5])
    }

    // Formato do log: [categoria, len, msg...] — 0 sistema, 1 pops,
    // 2 flatshift, 3 hardshift, 4 hardcut, 5 pedal, 6 dtc
    private func handleLogEvent(_ data: Data) {
        guard data.count >= 2 else { return }
        let b = [UInt8](data)
        let category: LogCategory
        switch b[0] {
        case 1: category = .pops
        case 2: category = .flatshift
        case 3: category = .hardshift
        case 4: category = .hardcut
        case 5: category = .pedal
        case 6: category = .dtc
        default: category = .system
        }
        let len = min(Int(b[1]), data.count - 2)
        guard len > 0 else { return }
        let message = String(bytes: b[2..<(2 + len)], encoding: .utf8) ?? ""
        addLog(category, message)
    }

    // MARK: Logs
    func addLog(_ category: LogCategory, _ message: String) {
        logs.insert(LogEntry(date: Date(), category: category, message: message), at: 0)
        if logs.count > 200 { logs.removeLast() }
    }

    func clearLogs() {
        logs.removeAll()
    }

    // MARK: Controles (escrever no ESP32)
    func setPops(_ on: Bool) {
        state.popsEnabled = on
        writeControl([0x01, on ? 1 : 0])
        addLog(.pops, on ? "Pops ativado" : "Pops desativado")
    }
    func setFlatshift(_ on: Bool) {
        state.flatshiftEnabled = on
        writeControl([0x02, on ? 1 : 0])
        addLog(.flatshift, on ? "Flatshift ativado" : "Flatshift desativado")
    }
    func setHardshift(_ on: Bool) {
        state.hardshiftEnabled = on
        writeControl([0x03, on ? 1 : 0])
        addLog(.hardshift, on ? "Hardshift ativado" : "Hardshift desativado")
    }
    func setPedalDelay(_ ms: Int) {
        state.pedalDelayMs = ms
        writeControl([0x04, UInt8(ms & 0xFF), UInt8((ms >> 8) & 0xFF)])
        addLog(.pedal, "Pedal delay aplicado: \(ms) ms")
    }

    // MARK: Pops & Bangs (detalhes)
    func setPopsIntensity(_ intensity: PopsIntensity) {
        state.popsIntensity = intensity
        writeControl([0x05, UInt8(intensity.rawValue)])
    }
    func setPopsMinRPM(_ rpm: Int) {
        state.popsMinRPM = rpm
        writeControl([0x06, UInt8(rpm & 0xFF), UInt8((rpm >> 8) & 0xFF)])
    }
    func setPopsMaxTPS(_ tps: Int) {
        state.popsMaxTPS = tps
        writeControl([0x07, UInt8(tps)])
    }
    func setPopsFuelExtra(_ pct: Int) {
        state.popsFuelExtra = pct
        writeControl([0x08, UInt8(pct)])
    }
    func setPopsIgnitionRetard(_ degrees: Int) {
        state.popsIgnitionRetard = degrees
        writeControl([0x09, UInt8(degrees)])
    }

    // MARK: Flatshift (detalhes)
    func setFlatshiftMinRPM(_ rpm: Int) {
        state.flatshiftMinRPM = rpm
        writeControl([0x0A, UInt8(rpm & 0xFF), UInt8((rpm >> 8) & 0xFF)])
    }
    func setFlatshiftMinTPS(_ tps: Int) {
        state.flatshiftMinTPS = tps
        writeControl([0x0B, UInt8(tps)])
    }
    func setFlatshiftFuelHold(_ pct: Int) {
        state.flatshiftFuelHold = pct
        writeControl([0x0C, UInt8(pct)])
    }
    func setFlatshiftDuration(_ ms: Int) {
        state.flatshiftDuration = ms
        writeControl([0x0D, UInt8(ms & 0xFF), UInt8((ms >> 8) & 0xFF)])
    }

    // MARK: Hardshift (detalhes)
    func setHardshiftMinRPM(_ rpm: Int) {
        state.hardshiftMinRPM = rpm
        writeControl([0x0E, UInt8(rpm & 0xFF), UInt8((rpm >> 8) & 0xFF)])
    }
    func setHardshiftMinTPS(_ tps: Int) {
        state.hardshiftMinTPS = tps
        writeControl([0x0F, UInt8(tps)])
    }
    func setHardshiftCutMs(_ ms: Int) {
        state.hardshiftCutMs = ms
        writeControl([0x10, UInt8(ms)])
    }
    func setHardshiftFuelExtra(_ pct: Int) {
        state.hardshiftFuelExtra = pct
        writeControl([0x11, UInt8(pct)])
    }

    // MARK: Hardcut (limitador seco de competição)
    func setHardcut(_ on: Bool) {
        state.hardcutEnabled = on
        writeControl([0x12, on ? 1 : 0])
        addLog(.hardcut, on ? "Hardcut ativado" : "Hardcut desativado")
    }
    func setHardcutRPM(_ rpm: Int) {
        state.hardcutRPM = rpm
        writeControl([0x13, UInt8(rpm & 0xFF), UInt8((rpm >> 8) & 0xFF)])
    }
    func setHardcutMode(_ mode: HardcutMode) {
        state.hardcutMode = mode
        writeControl([0x14, UInt8(mode.rawValue)])
    }
    func setHardcutCutMs(_ ms: Int) {
        state.hardcutCutMs = ms
        writeControl([0x15, UInt8(ms)])
    }

    private func writeControl(_ bytes: [UInt8]) {
        guard let p = peripheral, let c = controlChar else { return }
        p.writeValue(Data(bytes), for: c, type: .withResponse)
    }
}
