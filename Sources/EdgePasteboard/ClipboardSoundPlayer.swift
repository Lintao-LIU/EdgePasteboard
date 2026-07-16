import AppKit

/// Plays short local system sounds without adding audio assets or background playback.
@MainActor
final class ClipboardSoundPlayer {
    var isEnabled = true

    private lazy var copySound = makeSound(named: "Tink", volume: 0.32)
    private lazy var pasteSound = makeSound(named: "Pop", volume: 0.38)
    private var activeSound: NSSound?

    func prepare() {
        _ = copySound
        _ = pasteSound
    }

    func playCopy() {
        play(copySound)
    }

    func playPaste() {
        play(pasteSound)
    }

    static var requiredSystemSoundsAreAvailable: Bool {
        NSSound(named: NSSound.Name("Tink")) != nil
            && NSSound(named: NSSound.Name("Pop")) != nil
    }

    private func makeSound(named name: String, volume: Float) -> NSSound? {
        let sound = NSSound(named: NSSound.Name(name))
        sound?.volume = volume
        return sound
    }

    private func play(_ sound: NSSound?) {
        guard isEnabled, let sound else { return }
        activeSound?.stop()
        sound.currentTime = 0
        activeSound = sound
        sound.play()
    }
}
