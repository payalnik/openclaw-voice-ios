import SwiftUI

struct ContentView: View {
    @EnvironmentObject var appState: AppState
    @StateObject private var audioController = AudioController()
    @StateObject private var webSocketManager = WebSocketManager()

    var body: some View {
        ZStack {
            // Full-screen background color based on state
            appState.connectionState.backgroundColor
                .ignoresSafeArea()

            VStack(spacing: 0) {
                // Status text at top
                Text(appState.connectionState.statusText)
                    .font(.system(size: 32, weight: .bold, design: .monospaced))
                    .foregroundColor(.white)
                    .padding(.top, 60)

                Spacer()

                // Audio level indicator
                if appState.connectionState == .listening || appState.connectionState == .recording {
                    AudioLevelView(level: appState.audioLevel)
                        .frame(height: 100)
                        .padding(.horizontal, 40)
                }

                Spacer()

                // Giant record button (fallback for manual activation)
                Button(action: {
                    handleManualRecord()
                }) {
                    Circle()
                        .fill(appState.connectionState == .recording ? Color.white.opacity(0.3) : Color.white.opacity(0.1))
                        .frame(width: 300, height: 300)
                        .overlay(
                            Image(systemName: appState.connectionState == .recording ? "stop.fill" : "mic.fill")
                                .font(.system(size: 100))
                                .foregroundColor(.white)
                        )
                }
                .disabled(appState.connectionState == .disconnected || appState.connectionState == .agentSpeaking)

                Spacer()

                // Error message if any
                if let error = appState.lastError {
                    Text(error)
                        .font(.system(size: 16, design: .monospaced))
                        .foregroundColor(.yellow)
                        .padding()
                        .background(Color.black.opacity(0.5))
                        .cornerRadius(8)
                        .padding(.bottom, 20)
                }

                // Settings button (small, corner)
                HStack {
                    Spacer()
                    Button(action: {
                        appState.showSettings = true
                    }) {
                        Image(systemName: "gear")
                            .font(.system(size: 24))
                            .foregroundColor(.white.opacity(0.5))
                            .padding()
                    }
                }
                .padding(.bottom, 20)
            }
        }
        .sheet(isPresented: $appState.showSettings) {
            SettingsView()
                .environmentObject(appState)
        }
        .onAppear {
            setupControllers()
        }
        .onChange(of: appState.isConfigured) { configured in
            if configured {
                connectToServer()
            }
        }
    }

    private func setupControllers() {
        // Connect audio controller to app state
        audioController.appState = appState
        audioController.onAudioData = { data in
            webSocketManager.sendAudioData(data)
        }
        audioController.onRecordingStarted = {
            webSocketManager.sendAudioStart()
        }
        audioController.onRecordingEnded = {
            webSocketManager.sendAudioEnd()
        }

        // Connect WebSocket manager to app state and audio controller
        webSocketManager.appState = appState
        webSocketManager.onAudioReceived = { data in
            audioController.playAudio(data)
        }
        webSocketManager.onPlaybackStarted = {
            audioController.muteInput()
        }
        webSocketManager.onPlaybackEnded = {
            audioController.unmuteInput()
        }

        // Start connection if configured
        if appState.isConfigured {
            connectToServer()
        }
    }

    private func connectToServer() {
        let urlString = "ws://\(appState.serverHost):\(appState.serverPort)?token=\(appState.authToken)"
        webSocketManager.connect(urlString: urlString)
        audioController.startListening()
    }

    private func handleManualRecord() {
        if appState.connectionState == .recording {
            audioController.stopRecording()
        } else if appState.connectionState == .listening || appState.connectionState == .idle || appState.connectionState == .connected {
            audioController.startRecording(manual: true)
        }
    }
}

struct AudioLevelView: View {
    var level: Float

    var body: some View {
        GeometryReader { geometry in
            HStack(spacing: 4) {
                ForEach(0..<20, id: \.self) { index in
                    Rectangle()
                        .fill(barColor(for: index))
                        .frame(width: (geometry.size.width - 76) / 20)
                        .scaleEffect(y: barScale(for: index), anchor: .bottom)
                        .animation(.easeOut(duration: 0.1), value: level)
                }
            }
        }
    }

    private func barScale(for index: Int) -> CGFloat {
        let threshold = Float(index) / 20.0
        if level > threshold {
            return 1.0
        } else {
            return 0.1
        }
    }

    private func barColor(for index: Int) -> Color {
        if index < 12 {
            return .green
        } else if index < 16 {
            return .yellow
        } else {
            return .red
        }
    }
}

#Preview {
    ContentView()
        .environmentObject(AppState())
}
