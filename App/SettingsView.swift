import SwiftUI

struct SettingsView: View {
    @Binding var config: PS5Config
    @Environment(\.dismiss) private var dismiss
    @State private var showLogin = false
    @State private var pin = ""
    @State private var message = ""
    @State private var busy = false

    var body: some View {
        NavigationStack {
            Form {
                Section("PS5") {
                    TextField("PS5 IP-címe (pl. 192.168.0.47)", text: $config.ip)
                        .keyboardType(.numbersAndPunctuation)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                    Picker("Képminőség", selection: $config.resolution) {
                        Text("360p").tag(1); Text("540p").tag(2); Text("720p").tag(3); Text("1080p").tag(4)
                    }
                }
                Section("Párosítás (egyszer kell)") {
                    Text(config.isPaired ? "Párosítva ✓" : "Még nincs párosítva")
                    Button(config.accountID.isEmpty ? "1. Bejelentkezés a PSN-be" : "1. Bejelentkezés ✓ (újra)") {
                        showLogin = true
                    }
                    TextField("2. A PS5-ön látható 8 jegyű kód", text: $pin)
                        .keyboardType(.numberPad)
                    Text("PS5: Beállítások › Rendszer › Távoli lejátszás › Eszköz csatlakoztatása")
                        .font(.caption).foregroundStyle(.secondary)
                    Button(busy ? "Párosítás…" : "3. Párosítás") { pair() }
                        .disabled(busy || config.accountID.isEmpty || config.ip.isEmpty || pin.count != 8)
                    if !message.isEmpty { Text(message).font(.footnote) }
                }
                Section {
                    Text("A bejelentkezés a Sony oldalán történik. Az app csak a fiókazonosítót és a párosítás kulcsait tárolja a telefonon, belépési tokent nem.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Beállítások")
            .toolbar { Button("Kész") { config.save(); dismiss() } }
            .sheet(isPresented: $showLogin) {
                NavigationStack {
                    PSNLoginView { code in
                        showLogin = false
                        message = "Fiókazonosító lekérése…"
                        Task {
                            do {
                                config.accountID = try await PSNAuth.accountID(code: code)
                                config.save()
                                message = "Bejelentkezés kész ✓ Most írd be a PS5-ön látható kódot."
                            } catch {
                                message = "Hiba: \(error.localizedDescription)"
                            }
                        }
                    }
                    .navigationTitle("PSN bejelentkezés")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar { Button("Mégse") { showLogin = false } }
                }
            }
        }
    }

    private func pair() {
        guard let p = UInt32(pin) else { return }
        busy = true
        message = "Párosítás…"
        let c = config
        Task.detached {
            do {
                let r = try RemotePlay.register(ip: c.ip, accountID: c.accountID, pin: p)
                await MainActor.run {
                    config.registKey = r.key.hex
                    config.morning = r.morning.hex
                    config.save()
                    message = "Párosítva ✓"
                    busy = false
                }
            } catch {
                await MainActor.run { message = error.localizedDescription; busy = false }
            }
        }
    }
}
