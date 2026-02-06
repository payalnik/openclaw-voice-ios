import SwiftUI
import Combine

enum ConnectionState {
    case disconnected
    case connecting
    case connected
    case idle
    case listening
    case recording
    case agentSpeaking

    var backgroundColor: Color {
        switch self {
        case .disconnected, .connecting:
            return .red
        case .connected, .idle, .listening:
            return .black
        case .recording:
            return .green
        case .agentSpeaking:
            return .blue
        }
    }

    var statusText: String {
        switch self {
        case .disconnected:
            return "DISCONNECTED"
        case .connecting:
            return "CONNECTING..."
        case .connected:
            return "CONNECTED"
        case .idle:
            return "IDLE"
        case .listening:
            return "LISTENING FOR KEYWORD..."
        case .recording:
            return "RECORDING"
        case .agentSpeaking:
            return "AGENT SPEAKING"
        }
    }
}

class AppState: ObservableObject {
    @Published var connectionState: ConnectionState = .disconnected
    @Published var isConfigured: Bool = false
    @Published var showSettings: Bool = false
    @Published var lastError: String?
    @Published var audioLevel: Float = 0.0

    // Credentials stored in UserDefaults/Keychain
    @Published var serverHost: String {
        didSet { UserDefaults.standard.set(serverHost, forKey: "serverHost") }
    }
    @Published var serverPort: Int {
        didSet { UserDefaults.standard.set(serverPort, forKey: "serverPort") }
    }
    @Published var authToken: String {
        didSet { saveToKeychain(key: "authToken", value: authToken) }
    }
    @Published var sshUsername: String {
        didSet { UserDefaults.standard.set(sshUsername, forKey: "sshUsername") }
    }
    @Published var sshPassword: String {
        didSet { saveToKeychain(key: "sshPassword", value: sshPassword) }
    }

    // Audio settings
    @Published var vadThreshold: Float {
        didSet { UserDefaults.standard.set(vadThreshold, forKey: "vadThreshold") }
    }
    @Published var silenceTimeout: Double {
        didSet { UserDefaults.standard.set(silenceTimeout, forKey: "silenceTimeout") }
    }
    @Published var activationTimeout: Double {
        didSet { UserDefaults.standard.set(activationTimeout, forKey: "activationTimeout") }
    }

    init() {
        self.serverHost = UserDefaults.standard.string(forKey: "serverHost") ?? ""
        self.serverPort = UserDefaults.standard.integer(forKey: "serverPort")
        if self.serverPort == 0 { self.serverPort = 18789 }
        self.authToken = loadFromKeychain(key: "authToken") ?? ""
        self.sshUsername = UserDefaults.standard.string(forKey: "sshUsername") ?? ""
        self.sshPassword = loadFromKeychain(key: "sshPassword") ?? ""
        self.vadThreshold = UserDefaults.standard.float(forKey: "vadThreshold")
        if self.vadThreshold == 0 { self.vadThreshold = 0.02 }
        self.silenceTimeout = UserDefaults.standard.double(forKey: "silenceTimeout")
        if self.silenceTimeout == 0 { self.silenceTimeout = 1.5 }
        self.activationTimeout = UserDefaults.standard.double(forKey: "activationTimeout")
        if self.activationTimeout == 0 { self.activationTimeout = 0.5 }

        self.isConfigured = !serverHost.isEmpty && !authToken.isEmpty
        if !isConfigured {
            self.showSettings = true
        }
    }

    private func saveToKeychain(key: String, value: String) {
        let data = value.data(using: .utf8)!
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecValueData as String: data
        ]
        SecItemDelete(query as CFDictionary)
        SecItemAdd(query as CFDictionary, nil)
    }

    private func loadFromKeychain(key: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }
}
