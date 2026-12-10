import AVFAudio
import Foundation
import Observation
import UIKit

@MainActor
@Observable
final class AudioHapticEngine {
    static let shared = AudioHapticEngine()

    var soundEffectsEnabled: Bool {
        didSet { UserDefaults.standard.set(soundEffectsEnabled, forKey: "soundEffectsEnabled") }
    }

    var hapticsEnabled: Bool {
        didSet { UserDefaults.standard.set(hapticsEnabled, forKey: "hapticsEnabled") }
    }

    private let lightImpact = UIImpactFeedbackGenerator(style: .light)
    private let mediumImpact = UIImpactFeedbackGenerator(style: .medium)
    private let selectionGenerator = UISelectionFeedbackGenerator()
    private let notificationGenerator = UINotificationFeedbackGenerator()

    private var audioEngine: AVAudioEngine?
    private var playerNode: AVAudioPlayerNode?
    private var completionBuffer: AVAudioPCMBuffer?
    private var focusBellBuffer: AVAudioPCMBuffer?

    private init() {
        self.soundEffectsEnabled = UserDefaults.standard.object(forKey: "soundEffectsEnabled") as? Bool ?? true
        self.hapticsEnabled = UserDefaults.standard.object(forKey: "hapticsEnabled") as? Bool ?? true
        prepareHaptics()
    }

    func prepareHaptics() {
        lightImpact.prepare()
        mediumImpact.prepare()
        selectionGenerator.prepare()
        notificationGenerator.prepare()
    }

    func playCompletionFeedback() {
        if hapticsEnabled {
            notificationGenerator.notificationOccurred(.success)
            notificationGenerator.prepare()
        }
        if soundEffectsEnabled {
            playBuffer(completionBuffer ?? makeChimeBuffer(frequencies: [783.99, 1046.50], duration: 0.22, isCompletion: true))
        }
    }

    func playSubtaskToggleFeedback() {
        if hapticsEnabled {
            lightImpact.impactOccurred(intensity: 0.7)
            lightImpact.prepare()
        }
        if soundEffectsEnabled {
            playBuffer(makeChimeBuffer(frequencies: [987.77], duration: 0.11, isCompletion: true))
        }
    }

    func playSelectionTick() {
        if hapticsEnabled {
            selectionGenerator.selectionChanged()
            selectionGenerator.prepare()
        }
    }

    func playPickupFeedback() {
        if hapticsEnabled {
            mediumImpact.impactOccurred(intensity: 0.85)
            mediumImpact.prepare()
        }
    }

    func playTrashHoverWarning() {
        if hapticsEnabled {
            notificationGenerator.notificationOccurred(.warning)
            notificationGenerator.prepare()
        }
    }

    func playFocusBell() {
        if hapticsEnabled {
            notificationGenerator.notificationOccurred(.success)
        }
        if soundEffectsEnabled {
            playBuffer(focusBellBuffer ?? makeChimeBuffer(frequencies: [523.25, 659.25, 783.99], duration: 0.45, isCompletion: false))
        }
    }

    private func setupAudioGraphIfNeeded() {
        guard audioEngine == nil else { return }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.ambient, options: [.mixWithOthers])
            try session.setActive(true)

            let engine = AVAudioEngine()
            let node = AVAudioPlayerNode()
            engine.attach(node)

            let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1)!
            engine.connect(node, to: engine.mainMixerNode, format: format)
            try engine.start()

            self.audioEngine = engine
            self.playerNode = node
            self.completionBuffer = makeChimeBuffer(frequencies: [783.99, 1046.50], duration: 0.22, isCompletion: true)
            self.focusBellBuffer = makeChimeBuffer(frequencies: [523.25, 659.25, 783.99], duration: 0.45, isCompletion: false)
        } catch {
            // Audio fails gracefully in restricted simulator/background contexts.
        }
    }

    private func playBuffer(_ buffer: AVAudioPCMBuffer?) {
        setupAudioGraphIfNeeded()
        guard let engine = audioEngine, let node = playerNode, let buffer else { return }
        if !engine.isRunning {
            try? engine.start()
        }
        node.scheduleBuffer(buffer, at: nil, options: .interrupts, completionHandler: nil)
        if !node.isPlaying {
            node.play()
        }
    }

    private func makeChimeBuffer(frequencies: [Double], duration: Double, isCompletion: Bool) -> AVAudioPCMBuffer? {
        let sampleRate = 44100.0
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1) else { return nil }
        let frameCount = AVAudioFrameCount(sampleRate * duration)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount),
              let channelData = buffer.floatChannelData?[0] else { return nil }

        buffer.frameLength = frameCount
        let noteStep = isCompletion ? 0.045 : 0.08
        for frame in 0..<Int(frameCount) {
            let t = Double(frame) / sampleRate
            var sample = 0.0
            for (idx, freq) in frequencies.enumerated() {
                let noteStart = Double(idx) * noteStep
                guard t >= noteStart else { continue }
                let localT = t - noteStart
                let attack = min(1.0, localT / 0.008)
                let decay = exp(-localT * (isCompletion ? 18.0 : 8.5))
                let fundamental = sin(2.0 * .pi * freq * localT)
                let overtone = 0.22 * sin(2.0 * .pi * freq * 2.0 * localT)
                sample += (fundamental + overtone) * attack * decay
            }
            channelData[frame] = Float(sample * 0.14)
        }
        return buffer
    }
}
