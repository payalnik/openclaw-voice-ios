# OpenClaw Voice Terminal

An "Always-On Voice Terminal" iPad app for the OpenClaw AI agent ecosystem. Designed for devices with broken screens - features a minimal, high-contrast UI with full-screen state indicators.

## Features

- **Voice Activity Detection (VAD)**: Automatically detects when you're speaking
- **Russian Keyword Wake Word**: Say "Припойчик" to start recording
- **WebSocket Streaming**: Real-time audio communication with OpenClaw Gateway
- **Auto-Reconnection**: Robust connection handling with automatic retry
- **Echo Prevention**: Mic automatically mutes during agent playback
- **Full-Screen State UI**: Color-coded background for easy status visibility
  - Red = Disconnected
  - Black = Idle/Listening
  - Green = Recording
  - Blue = Agent Speaking

## Requirements

- macOS with Xcode 15.0 or later
- iPad running iOS 16.0 or later
- Apple Developer Account (free tier works for personal devices)
- OpenClaw Gateway server (self-hosted)

## Project Structure

```
OpenClawVoice/
├── OpenClawVoice.xcodeproj/    # Xcode project
├── OpenClawVoice/
│   ├── OpenClawVoiceApp.swift  # App entry point
│   ├── ContentView.swift       # Main UI view
│   ├── AppState.swift          # Application state management
│   ├── AudioController.swift   # Audio recording/playback/VAD
│   ├── WebSocketManager.swift  # WebSocket communication
│   ├── SettingsView.swift      # Configuration screen
│   ├── Info.plist              # App configuration
│   ├── OpenClawVoice.entitlements
│   └── Assets.xcassets/        # App icons and colors
scripts/
├── build.sh                    # Build script
├── deploy.sh                   # Deploy to device script
└── setup-ssh-tunnel.sh         # SSH tunnel helper
```

## Build & Deploy Instructions

### 1. Prerequisites

Install Xcode from the Mac App Store:
```bash
# Verify Xcode is installed
xcode-select --install
xcodebuild -version
```

Optional: Install ios-deploy for command-line deployment:
```bash
brew install ios-deploy
```

### 2. Open the Project

```bash
cd openclaw-voice-ios
open OpenClawVoice/OpenClawVoice.xcodeproj
```

### 3. Configure Signing

1. In Xcode, go to **Signing & Capabilities**
2. Set your **Team** (sign in with your Apple ID if needed)
3. Change the **Bundle Identifier** if needed (e.g., `com.yourname.openclawvoice`)

### 4. Connect Your iPad

1. Connect iPad via USB cable
2. Trust the computer on your iPad when prompted
3. In Xcode, select your iPad from the device dropdown

### 5. Build and Run

Press **Cmd+R** in Xcode, or use the scripts:

```bash
# Build only
./scripts/build.sh

# Build and deploy
./scripts/deploy.sh
```

### 6. Set Up SSH Tunnel (if server is remote)

If your OpenClaw Gateway is on a remote server:

```bash
./scripts/setup-ssh-tunnel.sh user@your-server.com
```

This creates a tunnel from `localhost:18789` to your server.

### 7. Configure the App

On first launch, the Settings screen will appear:

1. **Server Host**: Enter IP address or hostname (e.g., `192.168.1.100` or `localhost` if using SSH tunnel)
2. **Port**: Default is `18789`
3. **Auth Token**: Your OpenClaw authentication token
4. **SSH Credentials**: Username and password (stored securely in Keychain)

### 8. Enable Guided Access (Kiosk Mode)

For the "always-on terminal" experience:

1. Go to **Settings > Accessibility > Guided Access**
2. Turn on **Guided Access**
3. Set a passcode
4. In the app, triple-click the Home/Side button to start Guided Access

## Usage

### Automatic Mode (Keyword Detection)
1. The app listens continuously for the wake word "Припойчик"
2. When detected, a beep plays and recording starts
3. Speak your message
4. After 1.5 seconds of silence, recording stops automatically
5. Audio is sent to OpenClaw Gateway
6. Agent response plays through the speaker

### Manual Mode (Button)
- Tap the large center button to start/stop recording
- Useful when keyword detection isn't working well

### Settings
- Tap the gear icon in the bottom-right corner
- Adjust VAD sensitivity if needed
- Change server connection details

## Troubleshooting

### "Disconnected" (Red Screen)
- Check your server is running
- Verify the IP/hostname and port
- Check the auth token is correct
- If using SSH tunnel, ensure it's running

### Keyword Not Detected
- Ensure speech recognition permission is granted
- Try speaking louder/clearer
- Adjust the VAD threshold in settings
- Use the manual button as fallback

### No Audio Output
- Check iPad volume (hardware buttons)
- Verify speaker is not muted
- Check OpenClaw Gateway is sending audio responses

### Echo/Feedback Loop
- The app automatically mutes input during playback
- If issues persist, move the iPad away from speakers

## Protocol Reference

### Outgoing Messages (to Gateway)

Start recording:
```json
{"type": "audio_start", "format": "pcm", "sampleRate": 16000, "channels": 1, "bitsPerSample": 16}
```

Audio data: Binary frames (16-bit PCM, 16kHz, mono)

End recording:
```json
{"type": "audio_end"}
```

### Incoming Messages (from Gateway)

Audio start notification:
```json
{"type": "audio_start"}
```

Audio data: Binary frames (playable audio)

Audio end notification:
```json
{"type": "audio_end"}
```

## License

MIT License - See LICENSE file for details.
