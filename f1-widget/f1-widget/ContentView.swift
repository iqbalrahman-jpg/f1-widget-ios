import SwiftUI
import WidgetKit

struct ContentView: View {
    var body: some View {
        NavigationStack {
            List {
                Section("Lock Screen Widgets") {
                    Label("Driver result · Circular", systemImage: "person.crop.circle")
                    Label("Next race · Circular", systemImage: "flag.checkered")
                    Label("Combined overview · Rectangular", systemImage: "rectangle")
                }

                Section("Setup") {
                    Text("Season overview is connected. Driver selection and the circular widgets come next.")
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("F1 Widget")
            .onAppear {
                WidgetCenter.shared.reloadTimelines(ofKind: "combined-widget")
                WidgetCenter.shared.reloadTimelines(ofKind: "driver-result-widget")
            }
        }
    }
}

#Preview {
    ContentView()
}
