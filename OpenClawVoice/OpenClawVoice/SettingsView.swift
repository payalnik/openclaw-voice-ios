import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) var dismiss

    @State private var serverHost: String = ""
    @State private var serverPort: String = ""
    @State private var authToken: String = ""
    @State private var sshUsername: String = ""
    @State private var sshPassword: String = ""
    @State private var vadThreshold: Float = 0.02
    @State private var silenceTimeout: Double = 1.5
    @State private var activationTimeout: Double = 0.5

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Server Connection")) {
                    TextField("Server Host (IP or hostname)", text: $serverHost)
                        .textContentType(.URL)
                        .autocapitalization(.none)
                        .disableAutocorrection(true)

                    TextField("Port", text: $serverPort)
                        .keyboardType(.numberPad)

                    SecureField("Auth Token", text: $authToken)
                        .textContentType(.password)
                }

                Section(header: Text("SSH Tunnel Credentials")) {
                    TextField("SSH Username", text: $sshUsername)
                        .textContentType(.username)
                        .autocapitalization(.none)
                        .disableAutocorrection(true)

                    SecureField("SSH Password", text: $sshPassword)
                        .textContentType(.password)
                }

                Section(header: Text("Voice Activity Detection")) {
                    VStack(alignment: .leading) {
                        Text("Activation Threshold: \(String(format: "%.3f", vadThreshold))")
                        Slider(value: $vadThreshold, in: 0.005...0.1, step: 0.005)
                    }

                    VStack(alignment: .leading) {
                        Text("Silence Timeout: \(String(format: "%.1f", silenceTimeout))s")
                        Slider(value: $silenceTimeout, in: 0.5...5.0, step: 0.1)
                    }

                    VStack(alignment: .leading) {
                        Text("Activation Delay: \(String(format: "%.1f", activationTimeout))s")
                        Slider(value: $activationTimeout, in: 0.1...2.0, step: 0.1)
                    }
                }

                Section(header: Text("Keyword")) {
                    Text("Wake word: \"Припойчик\"")
                        .foregroundColor(.secondary)
                    Text("Say the wake word to start recording, or tap the large button.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Section {
                    Button("Save & Connect") {
                        saveSettings()
                    }
                    .disabled(serverHost.isEmpty || authToken.isEmpty)
                    .frame(maxWidth: .infinity)
                    .foregroundColor(.white)
                    .padding()
                    .background(serverHost.isEmpty || authToken.isEmpty ? Color.gray : Color.blue)
                    .cornerRadius(10)
                }
            }
            .navigationTitle("Settings")
            .navigationBarItems(
                leading: Button("Cancel") {
                    dismiss()
                },
                trailing: Button("Save") {
                    saveSettings()
                }
                .disabled(serverHost.isEmpty || authToken.isEmpty)
            )
            .onAppear {
                loadSettings()
            }
        }
    }

    private func loadSettings() {
        serverHost = appState.serverHost
        serverPort = String(appState.serverPort)
        authToken = appState.authToken
        sshUsername = appState.sshUsername
        sshPassword = appState.sshPassword
        vadThreshold = appState.vadThreshold
        silenceTimeout = appState.silenceTimeout
        activationTimeout = appState.activationTimeout
    }

    private func saveSettings() {
        appState.serverHost = serverHost
        appState.serverPort = Int(serverPort) ?? 18789
        appState.authToken = authToken
        appState.sshUsername = sshUsername
        appState.sshPassword = sshPassword
        appState.vadThreshold = vadThreshold
        appState.silenceTimeout = silenceTimeout
        appState.activationTimeout = activationTimeout

        appState.isConfigured = !serverHost.isEmpty && !authToken.isEmpty
        dismiss()
    }
}

#Preview {
    SettingsView()
        .environmentObject(AppState())
}
