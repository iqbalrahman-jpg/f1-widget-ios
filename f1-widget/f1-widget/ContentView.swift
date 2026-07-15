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
                    Text("Season overview, driver result, and next-race countdown are connected.")
                        .foregroundStyle(.secondary)
                }

                Section("Credits") {
                    Link(
                        "Circuit artwork by ROY Jules · CC BY 4.0",
                        destination: URL(string: "https://github.com/julesr0y/f1-circuits-svg")!
                    )
                }
            }
            .navigationTitle("F1 Widget")
            .onAppear {
                WidgetCenter.shared.reloadTimelines(ofKind: "combined-widget")
                WidgetCenter.shared.reloadTimelines(ofKind: "driver-result-widget")
                WidgetCenter.shared.reloadTimelines(ofKind: "next-race-widget")
            }
        }
    }
}

#Preview {
    ContentView()
}
