// AstraECU — Root (TabView)
// Telas: Dashboard (gauges) | Controles (pops/flatshift/hardshift/pedal) | Diagnóstico

import SwiftUI

struct ContentView: View {
    @StateObject private var vm = ECUViewModel()

    var body: some View {
        TabView {
            NavigationStack {
                ClusterView(vm: vm)
            }
            .tabItem {
                Label("Cluster", systemImage: "gauge.with.dots")
            }

            NavigationStack {
                ControlsView(vm: vm)
            }
            .tabItem {
                Label("Controles", systemImage: "slider.horizontal.3")
            }

            NavigationStack {
                DiagnosticsView(vm: vm)
            }
            .tabItem {
                Label("Diagnóstico", systemImage: "wrench.and.screwdriver")
            }

            NavigationStack {
                MapsView()
            }
            .tabItem {
                Label("Mapas", systemImage: "tablecells")
            }

            NavigationStack {
                LogsView(vm: vm)
            }
            .tabItem {
                Label("Logs", systemImage: "list.bullet")
            }
        }
        .onAppear { vm.start() }
    }
}

#Preview {
    ContentView()
}
