import AVFoundation
import Speech
import Combine

class AudioController: NSObject, ObservableObject {
    // MARK: - Properties
    weak var appState: AppState?

    // Callbacks
    var onAudioData: ((Data) -> Void)?
    var onRecordingStarted: (() -> Void)?
    var onRecordingEnded: (() -> Void)?

    // Audio Engine
    private var audioEngine: AVAudioEngine?
    private var inputNode: AVAudioInputNode?

    // Audio Player for playback
    private var audioPlayer: AVAudioPlayer?
    private var audioQueue: [Data] = []
    private var isPlaying = false

    // VAD State
    private var isListening = false
    private var isRecording = false
    private var isMuted = false
    private var voiceActivityStartTime: Date?
    private var silenceStartTime: Date?
    private var audioBuffer: [Data] = []

    // Keyword Detection
    private var speechRecognizer: SFSpeechRecognizer?
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private let keyword = "припойчик"

    // Audio Format
    private let sampleRate: Double = 16000
    private var audioConverter: AVAudioConverter?
    private var outputFormat: AVAudioFormat?

    // Beep sounds
    private var listeningBeepPlayer: AVAudioPlayer?
    private var stopBeepPlayer: AVAudioPlayer?

    // MARK: - Initialization
    override init() {
        super.init()
        setupSpeechRecognizer()
        generateBeepSounds()
    }

    // MARK: - Audio Session Setup
    func setupAudioSession() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .voiceChat, options: [.defaultToSpeaker, .allowBluetooth])
            try session.setActive(true)

            // Force output to speaker
            try session.overrideOutputAudioPort(.speaker)

            print("[AudioController] Audio session configured successfully")
        } catch {
            print("[AudioController] Failed to setup audio session: \(error)")
            DispatchQueue.main.async {
                self.appState?.lastError = "Audio session error: \(error.localizedDescription)"
            }
        }
    }

    // MARK: - Speech Recognition Setup
    private func setupSpeechRecognizer() {
        // Russian speech recognizer for "Припойчик"
        speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "ru-RU"))

        SFSpeechRecognizer.requestAuthorization { status in
            DispatchQueue.main.async {
                switch status {
                case .authorized:
                    print("[AudioController] Speech recognition authorized")
                case .denied, .restricted, .notDetermined:
                    print("[AudioController] Speech recognition not available: \(status)")
                    self.appState?.lastError = "Speech recognition not authorized"
                @unknown default:
                    break
                }
            }
        }
    }

    // MARK: - Generate Beep Sounds
    private func generateBeepSounds() {
        // Generate listening beep (higher pitch)
        listeningBeepPlayer = generateTone(frequency: 880, duration: 0.15)
        // Generate stop beep (lower pitch)
        stopBeepPlayer = generateTone(frequency: 440, duration: 0.1)
    }

    private func generateTone(frequency: Double, duration: Double) -> AVAudioPlayer? {
        let sampleRate = 44100.0
        let samples = Int(sampleRate * duration)
        var audioData = [Float](repeating: 0, count: samples)

        for i in 0..<samples {
            let t = Double(i) / sampleRate
            // Sine wave with envelope
            let envelope = min(1.0, min(t * 20, (duration - t) * 20))
            audioData[i] = Float(sin(2.0 * .pi * frequency * t) * envelope * 0.3)
        }

        // Convert to Data
        var data = Data()
        // WAV header
        let dataSize = samples * 2
        let fileSize = 36 + dataSize

        // RIFF header
        data.append(contentsOf: "RIFF".utf8)
        data.append(contentsOf: withUnsafeBytes(of: UInt32(fileSize).littleEndian) { Array($0) })
        data.append(contentsOf: "WAVE".utf8)

        // fmt chunk
        data.append(contentsOf: "fmt ".utf8)
        data.append(contentsOf: withUnsafeBytes(of: UInt32(16).littleEndian) { Array($0) })
        data.append(contentsOf: withUnsafeBytes(of: UInt16(1).littleEndian) { Array($0) }) // PCM
        data.append(contentsOf: withUnsafeBytes(of: UInt16(1).littleEndian) { Array($0) }) // Mono
        data.append(contentsOf: withUnsafeBytes(of: UInt32(44100).littleEndian) { Array($0) }) // Sample rate
        data.append(contentsOf: withUnsafeBytes(of: UInt32(44100 * 2).littleEndian) { Array($0) }) // Byte rate
        data.append(contentsOf: withUnsafeBytes(of: UInt16(2).littleEndian) { Array($0) }) // Block align
        data.append(contentsOf: withUnsafeBytes(of: UInt16(16).littleEndian) { Array($0) }) // Bits per sample

        // data chunk
        data.append(contentsOf: "data".utf8)
        data.append(contentsOf: withUnsafeBytes(of: UInt32(dataSize).littleEndian) { Array($0) })

        for sample in audioData {
            let intSample = Int16(max(-32768, min(32767, sample * 32767)))
            data.append(contentsOf: withUnsafeBytes(of: intSample.littleEndian) { Array($0) })
        }

        return try? AVAudioPlayer(data: data)
    }

    // MARK: - Start Listening (VAD + Keyword Detection)
    func startListening() {
        guard !isListening else { return }

        setupAudioSession()

        audioEngine = AVAudioEngine()
        guard let audioEngine = audioEngine else { return }

        inputNode = audioEngine.inputNode
        guard let inputNode = inputNode else { return }

        let inputFormat = inputNode.outputFormat(forBus: 0)

        // Setup output format for 16kHz mono
        outputFormat = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: sampleRate, channels: 1, interleaved: true)

        // Create converter
        if let outputFormat = outputFormat {
            audioConverter = AVAudioConverter(from: inputFormat, to: outputFormat)
        }

        // Start keyword recognition
        startKeywordRecognition()

        // Install tap for VAD and audio capture
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: inputFormat) { [weak self] buffer, time in
            self?.processAudioBuffer(buffer)
        }

        do {
            try audioEngine.start()
            isListening = true
            DispatchQueue.main.async {
                self.appState?.connectionState = .listening
            }
            print("[AudioController] Started listening")
        } catch {
            print("[AudioController] Failed to start audio engine: \(error)")
            DispatchQueue.main.async {
                self.appState?.lastError = "Failed to start audio: \(error.localizedDescription)"
            }
        }
    }

    func stopListening() {
        audioEngine?.stop()
        inputNode?.removeTap(onBus: 0)
        recognitionTask?.cancel()
        recognitionRequest = nil
        isListening = false
        isRecording = false
        print("[AudioController] Stopped listening")
    }

    // MARK: - Keyword Recognition
    private func startKeywordRecognition() {
        guard let speechRecognizer = speechRecognizer, speechRecognizer.isAvailable else {
            print("[AudioController] Speech recognizer not available")
            return
        }

        recognitionRequest = SFSpeechAudioBufferRecognitionRequest()
        guard let recognitionRequest = recognitionRequest else { return }

        recognitionRequest.shouldReportPartialResults = true
        recognitionRequest.requiresOnDeviceRecognition = true // On-device for privacy and speed

        recognitionTask = speechRecognizer.recognitionTask(with: recognitionRequest) { [weak self] result, error in
            guard let self = self else { return }

            if let result = result {
                let transcription = result.bestTranscription.formattedString.lowercased()
                print("[AudioController] Heard: \(transcription)")

                if transcription.contains(self.keyword) && !self.isRecording && !self.isMuted {
                    print("[AudioController] Keyword detected!")
                    DispatchQueue.main.async {
                        self.startRecording(manual: false)
                    }
                }
            }

            if error != nil {
                // Restart recognition on error
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    if self.isListening && !self.isRecording && !self.isMuted {
                        self.restartKeywordRecognition()
                    }
                }
            }
        }
    }

    private func restartKeywordRecognition() {
        recognitionTask?.cancel()
        recognitionRequest = nil
        startKeywordRecognition()
    }

    // MARK: - Audio Processing
    private func processAudioBuffer(_ buffer: AVAudioPCMBuffer) {
        guard !isMuted else { return }

        // Calculate RMS for VAD
        let rms = calculateRMS(buffer)
        DispatchQueue.main.async {
            self.appState?.audioLevel = rms
        }

        // Feed to speech recognizer for keyword detection
        if !isRecording {
            recognitionRequest?.append(buffer)
        }

        // If recording, convert and send audio data
        if isRecording {
            if let convertedData = convertToOutputFormat(buffer) {
                onAudioData?(convertedData)
                audioBuffer.append(convertedData)
            }

            // Check for silence to end recording
            let threshold = appState?.vadThreshold ?? 0.02
            let silenceTimeout = appState?.silenceTimeout ?? 1.5

            if rms < threshold {
                if silenceStartTime == nil {
                    silenceStartTime = Date()
                } else if let start = silenceStartTime, Date().timeIntervalSince(start) >= silenceTimeout {
                    stopRecording()
                }
            } else {
                silenceStartTime = nil
            }
        }
    }

    private func calculateRMS(_ buffer: AVAudioPCMBuffer) -> Float {
        guard let channelData = buffer.floatChannelData?[0] else { return 0 }
        let frameLength = Int(buffer.frameLength)

        var sum: Float = 0
        for i in 0..<frameLength {
            sum += channelData[i] * channelData[i]
        }

        return sqrt(sum / Float(frameLength))
    }

    private func convertToOutputFormat(_ buffer: AVAudioPCMBuffer) -> Data? {
        guard let converter = audioConverter, let outputFormat = outputFormat else { return nil }

        let ratio = sampleRate / buffer.format.sampleRate
        let outputFrameCapacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio)

        guard let outputBuffer = AVAudioPCMBuffer(pcmFormat: outputFormat, frameCapacity: outputFrameCapacity) else {
            return nil
        }

        var error: NSError?
        converter.convert(to: outputBuffer, error: &error) { inNumPackets, outStatus in
            outStatus.pointee = .haveData
            return buffer
        }

        if let error = error {
            print("[AudioController] Conversion error: \(error)")
            return nil
        }

        // Convert to Data
        let audioData = Data(bytes: outputBuffer.int16ChannelData![0], count: Int(outputBuffer.frameLength) * 2)
        return audioData
    }

    // MARK: - Recording Control
    func startRecording(manual: Bool) {
        guard !isRecording else { return }
        guard !isMuted else { return }

        isRecording = true
        audioBuffer.removeAll()
        silenceStartTime = nil

        // Play listening beep
        playBeep(listeningBeepPlayer)

        DispatchQueue.main.async {
            self.appState?.connectionState = .recording
        }

        // Notify WebSocket
        onRecordingStarted?()

        print("[AudioController] Started recording (manual: \(manual))")
    }

    func stopRecording() {
        guard isRecording else { return }

        isRecording = false
        silenceStartTime = nil

        // Play stop beep
        playBeep(stopBeepPlayer)

        DispatchQueue.main.async {
            self.appState?.connectionState = .listening
        }

        // Notify WebSocket
        onRecordingEnded?()

        // Restart keyword recognition
        if isListening && !isMuted {
            restartKeywordRecognition()
        }

        print("[AudioController] Stopped recording")
    }

    private func playBeep(_ player: AVAudioPlayer?) {
        player?.currentTime = 0
        player?.play()
    }

    // MARK: - Mute Control (for echo prevention)
    func muteInput() {
        isMuted = true
        recognitionTask?.cancel()
        if isRecording {
            stopRecording()
        }
        DispatchQueue.main.async {
            self.appState?.connectionState = .agentSpeaking
        }
        print("[AudioController] Input muted")
    }

    func unmuteInput() {
        isMuted = false
        if isListening {
            restartKeywordRecognition()
        }
        DispatchQueue.main.async {
            self.appState?.connectionState = .listening
        }
        print("[AudioController] Input unmuted")
    }

    // MARK: - Audio Playback
    func playAudio(_ data: Data) {
        audioQueue.append(data)
        if !isPlaying {
            playNextInQueue()
        }
    }

    private func playNextInQueue() {
        guard !audioQueue.isEmpty else {
            isPlaying = false
            return
        }

        isPlaying = true
        let data = audioQueue.removeFirst()

        do {
            audioPlayer = try AVAudioPlayer(data: data)
            audioPlayer?.delegate = self
            audioPlayer?.play()
        } catch {
            print("[AudioController] Failed to play audio: \(error)")
            playNextInQueue()
        }
    }
}

// MARK: - AVAudioPlayerDelegate
extension AudioController: AVAudioPlayerDelegate {
    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        playNextInQueue()
    }
}
