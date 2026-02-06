Role: You are a Senior iOS Engineer and Systems Architect specializing in real-time audio applications and WebSocket protocols.

Objective: Create a complete, single-view SwiftUI application for iPad that functions as an "Always-On Voice Terminal" for the OpenClaw (formerly Moltbot/Clawdbot) AI agent ecosystem.

Context: The device has a broken screen, so the UI must be minimal and high-contrast. The app will run in "Guided Access" mode (Kiosk). The backend is a self-hosted OpenClaw Gateway running on a local server.

Technical Specifications & Requirements:

Networking (WebSockets):

Use the native URLSessionWebSocketTask or a lightweight library like StarScream.

Connect to a configurable endpoint: ws://:18789.

Authenticate using the standard OpenClaw mechanism: Append ?token= to the connection URL.

Connection will go through an SSH tunnel, so first time ask for token, username, password and server name, and then save the credentials.

Implement robust auto-reconnection logic. If the socket drops (e.g., Wi-Fi flicker), retry every 5 seconds indefinitely. 

Audio Session Management (Crucial):

Configure the AVAudioSession category to .playAndRecord.

Set the mode to .voiceChat or .measurement to optimize for speech.

IMPORTANT: Explicitly override the output port to .speaker to prevent audio from routing to the earpiece/receiver. Use system volume level setting.

Voice Input Strategy (The "Ear"):

Implement a "Voice Activity Detector" (VAD) logic. Monitor input amplitude.

State 1 (Listening): When input amplitude exceeds a threshold (tunable via code) for 0.5 seconds, start recording. 

Use an on-device voice recognition model to listen to the keyword, it's 'Припойчик'. 

Once you hear it, Provide a subtle auditory cue (e.g., a soft "listening" beep).

State 2 (Recording): Stream audio data starting with the keyword. 

State 3 (Silence): When amplitude drops below threshold for 1.5 seconds, stop recording and finalize the message.

Protocol & Data Format:

The OpenClaw Gateway expects audio messages to be sent as binary blobs or base64-encoded JSON payloads depending on the version. Assume the standard clawdis protocol:

Send a JSON text frame for metadata: {"type": "audio_start", "format": "opus", "sampleRate": 16000}.

Stream audio chunks as binary frames.

Send a JSON text frame to finish: {"type": "audio_end"}.

Alternative: If the specific protocol version is ambiguous, implement a simple REST fallback that POSTs the .m4a file to http://:18789/api/upload and triggers the agent via WebSocket.

Audio Output Strategy (The "Mouth"):

Listen for incoming binary messages on the WebSocket. These will be audio chunks (TTS response) from the agent (likely ElevenLabs generated).

Queue these chunks and play them sequentially using AVAudioPlayer or AVQueuePlayer.

Ensure the microphone is muted (or VAD is disabled) while the agent is speaking to prevent the agent from hearing itself (echo loop).

User Interface (Broken Glass Friendly):

The entire screen should be one giant "Record" button (as a fallback).

Background color indicates state:

Red: Disconnected.

Black: Idle/Listening (saves battery on OLED, though iPad is LCD it reduces glare).

Green: Active Recording.

Blue: Agent Speaking.

Use UIApplication.shared.isIdleTimerDisabled = true to prevent the device from sleeping.

Output Deliverable: Please provide the complete ContentView.swift and AudioController.swift code. 
Provide instructions to build and deploy this app to the user's device, along with scripts.
