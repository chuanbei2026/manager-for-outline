import SwiftUI

/// The app's root: three tabs — the server list, a plain-language how-to, and a
/// cross-server usage dashboard.
struct RootTabView: View {
    var body: some View {
        TabView {
            ServerListView()
                .tabItem { Label("Servers", systemImage: "server.rack") }

            InstructionsView()
                .tabItem { Label("Instructions", systemImage: "list.bullet.rectangle") }

            DashboardView()
                .tabItem { Label("Dashboard", systemImage: "chart.bar.fill") }
        }
    }
}
