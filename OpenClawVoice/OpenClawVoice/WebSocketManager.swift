import Foundation
import Combine

class WebSocketManager: NSObject, ObservableObject {
    // MARK: - Properties
    weak var appState: AppState?

    // Callbacks
    var onAudioReceived: ((Data) -> Void)?
    var onPlaybackStarted: (() -> Void)?
    var onPlaybackEnded: (() -> Void)?

    // WebSocket
    private var webSocket: URLSessionWebSocketTask?
    private var urlSession: URLSession?
    private var serverURL: String = ""

    // Reconnection
    private var reconnectTimer: Timer?
    private let reconnectInterval: TimeInterval = 5.0
    private var isManuallyDisconnected = false

    // Audio streaming state
    private var isStreamingAudio = false
    private var audioChunksReceived = 0

    // MARK: - Connection
    func connect(urlString: String) {
        serverURL = urlString
        isManuallyDisconnected = false

        guard let url = URL(string: urlString) else {
            print("[WebSocket] Invalid URL: \(urlString)")
            DispatchQueue.main.async {
                self.appState?.lastError = "Invalid server URL"
            }
            return
        }

        DispatchQueue.main.async {
            self.appState?.connectionState = .connecting
        }

        let config = URLSessionConfiguration.default
        config.waitsForConnectivity = true
        urlSession = URLSession(configuration: config, delegate: self, delegateQueue: nil)

        webSocket = urlSession?.webSocketTask(with: url)
        webSocket?.resume()

        receiveMessage()
        print("[WebSocket] Connecting to \(urlString)")
    }

    func disconnect() {
        isManuallyDisconnected = true
        stopReconnectTimer()
        webSocket?.cancel(with: .goingAway, reason: nil)
        webSocket = nil

        DispatchQueue.main.async {
            self.appState?.connectionState = .disconnected
        }
        print("[WebSocket] Disconnected")
    }

    // MARK: - Message Handling
    private func receiveMessage() {
        webSocket?.receive { [weak self] result in
            guard let self = self else { return }

            switch result {
            case .success(let message):
                self.handleMessage(message)
                self.receiveMessage() // Continue receiving

            case .failure(let error):
                print("[WebSocket] Receive error: \(error)")
                self.handleDisconnection()
            }
        }
    }

    private func handleMessage(_ message: URLSessionWebSocketTask.Message) {
        switch message {
        case .string(let text):
            handleTextMessage(text)

        case .data(let data):
            handleBinaryMessage(data)

        @unknown default:
            break
        }
    }

    private func handleTextMessage(_ text: String) {
        print("[WebSocket] Received text: \(text)")

        guard let data = text.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let type = json["type"] as? String else {
            return
        }

        switch type {
        case "audio_start":
            // Agent is about to send audio
            audioChunksReceived = 0
            DispatchQueue.main.async {
                self.onPlaybackStarted?()
            }
            print("[WebSocket] Audio playback starting")

        case "audio_end":
            // Agent finished sending audio
            print("[WebSocket] Audio playback ended (\(audioChunksReceived) chunks)")
            DispatchQueue.main.async {
                self.onPlaybackEnded?()
            }

        case "error":
            if let errorMessage = json["message"] as? String {
                DispatchQueue.main.async {
                    self.appState?.lastError = errorMessage
                }
            }

        case "connected":
            print("[WebSocket] Server confirmed connection")

        default:
            print("[WebSocket] Unknown message type: \(type)")
        }
    }

    private func handleBinaryMessage(_ data: Data) {
        // Binary data is audio from the agent
        audioChunksReceived += 1
        onAudioReceived?(data)
    }

    // MARK: - Sending Messages
    func sendAudioStart() {
        let message: [String: Any] = [
            "type": "audio_start",
            "format": "pcm",
            "sampleRate": 16000,
            "channels": 1,
            "bitsPerSample": 16
        ]
        sendJSON(message)
        isStreamingAudio = true
        print("[WebSocket] Sent audio_start")
    }

    func sendAudioData(_ data: Data) {
        guard isStreamingAudio else { return }

        webSocket?.send(.data(data)) { error in
            if let error = error {
                print("[WebSocket] Failed to send audio data: \(error)")
            }
        }
    }

    func sendAudioEnd() {
        let message: [String: Any] = [
            "type": "audio_end"
        ]
        sendJSON(message)
        isStreamingAudio = false
        print("[WebSocket] Sent audio_end")
    }

    private func sendJSON(_ dict: [String: Any]) {
        guard let data = try? JSONSerialization.data(withJSONObject: dict),
              let text = String(data: data, encoding: .utf8) else {
            return
        }

        webSocket?.send(.string(text)) { error in
            if let error = error {
                print("[WebSocket] Failed to send message: \(error)")
            }
        }
    }

    // MARK: - Reconnection Logic
    private func handleDisconnection() {
        guard !isManuallyDisconnected else { return }

        DispatchQueue.main.async {
            self.appState?.connectionState = .disconnected
        }

        startReconnectTimer()
    }

    private func startReconnectTimer() {
        stopReconnectTimer()

        print("[WebSocket] Will attempt reconnection in \(reconnectInterval) seconds")

        DispatchQueue.main.async {
            self.reconnectTimer = Timer.scheduledTimer(withTimeInterval: self.reconnectInterval, repeats: true) { [weak self] _ in
                guard let self = self else { return }
                print("[WebSocket] Attempting reconnection...")
                self.connect(urlString: self.serverURL)
            }
        }
    }

    private func stopReconnectTimer() {
        reconnectTimer?.invalidate()
        reconnectTimer = nil
    }
}

// MARK: - URLSessionWebSocketDelegate
extension WebSocketManager: URLSessionWebSocketDelegate {
    func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask, didOpenWithProtocol protocol: String?) {
        print("[WebSocket] Connected successfully")
        stopReconnectTimer()

        DispatchQueue.main.async {
            self.appState?.connectionState = .connected
            self.appState?.lastError = nil

            // Transition to listening after short delay
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                if self.appState?.connectionState == .connected {
                    self.appState?.connectionState = .listening
                }
            }
        }
    }

    func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask, didCloseWith closeCode: URLSessionWebSocketTask.CloseCode, reason: Data?) {
        print("[WebSocket] Connection closed with code: \(closeCode)")
        handleDisconnection()
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let error = error {
            print("[WebSocket] Task completed with error: \(error)")
            DispatchQueue.main.async {
                self.appState?.lastError = error.localizedDescription
            }
            handleDisconnection()
        }
    }
}
