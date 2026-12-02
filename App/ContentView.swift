import SwiftUI

@main
struct FeliratForditasApp: App {
    var body: some Scene {
        WindowGroup { ContentView() }
    }
}

struct ContentView: View {
    @State private var config = PS5Config.load()
    @StateObject private var stream = StreamModel()
    @State private var showSettings = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                VideoView(view: stream.display)
                    .aspectRatio(16 / 9, contentMode: .fit)
                    .background(Color.black)
                    .overlay(alignment: .center) {
                        if stream.framesDecoded == 0 {
                            Text(config.isPaired ? "Nincs kép" : "Előbb párosítsd a PS5-öt (fogaskerék)")
                                .foregroundStyle(.white)
                        }
                    }

                Text(stream.status).font(.headline)
                Text("Képkockák: \(stream.framesReceived) érkezett, \(stream.framesDecoded) megjelenítve")
                    .font(.caption).foregroundStyle(.secondary)

                Button {
                    stream.connected ? stream.stop() : stream.start(config: config)
                } label: {
                    Text(stream.connected ? "Leállítás" : "Kapcsolódás")
                        .font(.title3.bold()).frame(maxWidth: .infinity, minHeight: 50)
                }
                .buttonStyle(.borderedProminent)
                .tint(stream.connected ? .red : .green)
                .disabled(!config.isPaired)

                Text("Következő lépés: feliratfelismerés és magyar fordítás.")
                    .font(.footnote).foregroundStyle(.secondary)
                Spacer()
            }
            .padding()
            .navigationTitle("Feliratfordító")
            .toolbar {
                Button { showSettings = true } label: { Image(systemName: "gearshape") }
            }
            .sheet(isPresented: $showSettings) {
                SettingsView(config: $config)
            }
        }
    }
}
