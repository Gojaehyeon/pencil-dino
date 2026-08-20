import AVFoundation

/// 레트로 스타일 효과음을 코드로 합성해 재생. 외부 오디오 파일 불필요.
final class SoundPlayer {
    enum Effect {
        case jump
        case die
        case milestone
    }

    static let shared = SoundPlayer()

    private let engine = AVAudioEngine()
    private let node = AVAudioPlayerNode()
    private var buffers: [Effect: AVAudioPCMBuffer] = [:]

    private init() {
        let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
        try? AVAudioSession.sharedInstance().setCategory(.ambient)

        // (주파수 Hz, 길이 s) 시퀀스. 0Hz는 쉼표.
        buffers[.jump] = Self.tone(format: format, notes: [(523, 0.05), (784, 0.07)])
        buffers[.milestone] = Self.tone(
            format: format, notes: [(988, 0.06), (0, 0.03), (1319, 0.09)]
        )
        buffers[.die] = Self.tone(format: format, notes: [(196, 0.12), (147, 0.2)])

        try? engine.start()
        node.play()
    }

    func play(_ effect: Effect) {
        guard let buffer = buffers[effect] else { return }
        node.scheduleBuffer(buffer, at: nil, options: .interrupts, completionHandler: nil)
    }

    private static func tone(
        format: AVAudioFormat, notes: [(Double, Double)]
    ) -> AVAudioPCMBuffer {
        let sampleRate = format.sampleRate
        let totalDuration = notes.reduce(0) { $0 + $1.1 }
        let frameCount = AVAudioFrameCount(sampleRate * totalDuration)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount)!
        buffer.frameLength = frameCount

        let samples = buffer.floatChannelData![0]
        var cursor = 0
        for (frequency, duration) in notes {
            let count = Int(sampleRate * duration)
            for i in 0..<count where cursor + i < Int(frameCount) {
                let t = Double(i) / sampleRate
                // 클릭 방지용 짧은 페이드아웃 포함 사각파
                let remaining = Double(count - i) / sampleRate
                let envelope = Float(min(1, remaining / 0.02)) * 0.22
                let value: Float = frequency == 0
                    ? 0
                    : (sin(2 * .pi * frequency * t) > 0 ? envelope : -envelope)
                samples[cursor + i] = value
            }
            cursor += count
        }
        return buffer
    }
}
