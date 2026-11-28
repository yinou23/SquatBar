import AppKit

struct SoundPlayer {
    func play(named name: String, times: Int = 1, volume: Float = 0.3) {
        let count = max(1, times)
        for i in 0..<count {
            let delay = Double(i) * 0.28
            if delay == 0 {
                playOnce(named: name, volume: volume)
            } else {
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                    playOnce(named: name, volume: volume)
                }
            }
        }
    }

    private func playOnce(named name: String, volume: Float) {
        guard let sound = NSSound(named: NSSound.Name(name)) else { return }
        sound.volume = volume
        sound.play()
    }
}
