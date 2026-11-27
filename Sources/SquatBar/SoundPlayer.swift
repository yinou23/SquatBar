import AppKit

struct SoundPlayer {
    func play(named name: String, volume: Float = 0.3) {
        guard let sound = NSSound(named: NSSound.Name(name)) else { return }
        sound.volume = volume
        sound.play()
    }
}
