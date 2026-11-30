//
//  SoundManager.swift
//  Yeehaw Patty — Cowgirl vs. Cheeseburger
//
//  Audio hooks (AVFoundation) + haptics. Every sound is optional:
//  drop a .wav / .mp3 / .m4a / .caf with the matching name into the
//  Xcode project and it plays. Missing files fail silently.
//

import AVFoundation
import UIKit

// MARK: - Sound names

enum SoundEffect: String, CaseIterable {
    case revolver        = "sfx_revolver"
    case burgerSplat     = "sfx_burger_splat"
    case saladFail       = "sfx_salad_fail"
    case highNoonWhistle = "sfx_high_noon_whistle"
    case spatulaClang    = "sfx_spatula_clang"
    case feverStart      = "sfx_fever_start"
    case siren           = "sfx_siren"
    case clogPfft        = "sfx_clog_pfft"      // dry, sad sputter when you fire while clogged
    case bottleShake     = "sfx_bottle_shake"   // wet pffft-splat on every shake
    case unclogSplat     = "sfx_unclog_splat"   // the glorious release
    case ranchWipe       = "sfx_ranch_wipe"     // thumb squeegeeing ranch off the lens
    case machineSpark    = "sfx_machine_spark"  // broken ice cream machine sputtering
    case unplug          = "sfx_unplug"         // the machine powers down
    case speakerCrackle  = "sfx_speaker_crackle"
    case speakerSigh     = "sfx_speaker_sigh"   // "Suit yourself."
    case receiptPrint    = "sfx_receipt_print"  // the death receipt printing
}

// MARK: - SoundManager

@MainActor
final class SoundManager {
    static let shared = SoundManager()

    static let musicName = "bgm_western_loop"
    /// Optional: an aggressively fast, distorted banjo solo for FEVER-DREAM mode.
    /// If it's missing, the regular loop just plays faster.
    static let feverMusicName = "bgm_fever_banjo"

    private let supportedExtensions = ["wav", "mp3", "m4a", "caf", "aif", "aiff"]
    private let voicesPerEffect = 4

    private var pools: [SoundEffect: [AVAudioPlayer]] = [:]
    private var nextVoice: [SoundEffect: Int] = [:]
    private var missingEffects: Set<SoundEffect> = []

    private var music: AVAudioPlayer?
    private var musicMissing = false
    private var musicWanted = false

    private var feverMusic: AVAudioPlayer?
    private var feverMusicMissing = false
    private var isFeverMusic = false

    private let musicVolume: Float = 0.45
    private let duckedMusicVolume: Float = 0.15

    private var isEnabled: Bool { GameData.shared.soundEnabled }

    private init() {
        // .ambient: mixes with the player's own music and respects the silent switch.
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
        try? session.setActive(true)
    }

    // MARK: Effects

    func play(_ effect: SoundEffect, volume: Float = 1.0, rate: Float = 1.0) {
        guard isEnabled, let pool = pool(for: effect), !pool.isEmpty else { return }

        let index = nextVoice[effect, default: 0] % pool.count
        nextVoice[effect] = index + 1

        let player = pool[index]
        if player.isPlaying { player.stop() }
        player.currentTime = 0
        player.volume = volume
        player.rate = rate
        player.play()
    }

    /// Loads every effect up-front so the first gunshot doesn't hitch.
    func preload() {
        for effect in SoundEffect.allCases { _ = pool(for: effect) }
        _ = loadMusic()
    }

    private func pool(for effect: SoundEffect) -> [AVAudioPlayer]? {
        if let existing = pools[effect] { return existing }
        if missingEffects.contains(effect) { return nil }

        guard let url = url(named: effect.rawValue) else {
            missingEffects.insert(effect)
            return nil
        }

        var players: [AVAudioPlayer] = []
        for _ in 0..<voicesPerEffect {
            guard let player = try? AVAudioPlayer(contentsOf: url) else { continue }
            player.enableRate = true
            player.prepareToPlay()
            players.append(player)
        }

        if players.isEmpty {
            missingEffects.insert(effect)
            return nil
        }
        pools[effect] = players
        return players
    }

    // MARK: Music

    func startMusic() {
        musicWanted = true
        guard isEnabled, let player = loadMusic() else { return }
        player.volume = musicVolume
        if !player.isPlaying { player.play() }
    }

    func stopMusic() {
        musicWanted = false
        music?.pause()
    }

    func setMusicDucked(_ ducked: Bool) {
        music?.setVolume(ducked ? duckedMusicVolume : musicVolume, fadeDuration: 0.4)
    }

    /// Switches into (or out of) the FEVER-DREAM banjo frenzy.
    func setFeverMusic(_ on: Bool) {
        guard on != isFeverMusic else { return }
        isFeverMusic = on
        guard isEnabled, musicWanted else { return }

        if on {
            if let banjo = loadFeverMusic() {
                music?.pause()
                banjo.currentTime = 0
                banjo.volume = musicVolume
                banjo.play()
            } else {
                music?.rate = 1.45
            }
        } else {
            feverMusic?.stop()
            if let music {
                music.rate = 1.0
                if !music.isPlaying { music.play() }
            }
        }
    }

    private func loadFeverMusic() -> AVAudioPlayer? {
        if let feverMusic { return feverMusic }
        if feverMusicMissing { return nil }
        guard let url = url(named: Self.feverMusicName),
              let player = try? AVAudioPlayer(contentsOf: url) else {
            feverMusicMissing = true
            return nil
        }
        player.numberOfLoops = -1
        player.prepareToPlay()
        feverMusic = player
        return player
    }

    /// Called when the player toggles sound in the menu.
    func applySettings() {
        if isEnabled {
            if musicWanted { startMusic() }
        } else {
            music?.pause()
            feverMusic?.stop()
        }
    }

    private func loadMusic() -> AVAudioPlayer? {
        if let music { return music }
        if musicMissing { return nil }
        guard let url = url(named: Self.musicName),
              let player = try? AVAudioPlayer(contentsOf: url) else {
            musicMissing = true
            return nil
        }
        player.numberOfLoops = -1
        player.volume = musicVolume
        player.enableRate = true
        player.prepareToPlay()
        music = player
        return player
    }

    private func url(named name: String) -> URL? {
        for ext in supportedExtensions {
            if let url = Bundle.main.url(forResource: name, withExtension: ext) {
                return url
            }
        }
        return nil
    }
}

// MARK: - Haptics

@MainActor
final class Haptics {
    static let shared = Haptics()

    private let light = UIImpactFeedbackGenerator(style: .light)
    private let medium = UIImpactFeedbackGenerator(style: .medium)
    private let heavy = UIImpactFeedbackGenerator(style: .heavy)
    private let rigid = UIImpactFeedbackGenerator(style: .rigid)
    private let notification = UINotificationFeedbackGenerator()

    private var isEnabled: Bool { GameData.shared.hapticsEnabled }

    private init() {}

    func prepare() {
        [light, medium, heavy, rigid].forEach { $0.prepare() }
        notification.prepare()
    }

    /// Every trigger pull.
    func gunshot(_ weapon: Weapon) {
        guard isEnabled else { return }
        switch weapon {
        case .rustySixShooter: rigid.impactOccurred(intensity: 0.75)
        case .ketchupCannon:   heavy.impactOccurred(intensity: 1.0)
        case .mustardRepeater: light.impactOccurred(intensity: 0.9)
        case .goldenSpatula:   rigid.impactOccurred(intensity: 1.0)
        }
        rigid.prepare()
    }

    /// A burger (or part of one) explodes.
    func splat() {
        guard isEnabled else { return }
        medium.impactOccurred(intensity: 0.9)
        medium.prepare()
    }

    /// Each hit on the Manager's Special.
    func bossHit() {
        guard isEnabled else { return }
        heavy.impactOccurred(intensity: 1.0)
        heavy.prepare()
    }

    /// You shot the salad.
    func saladFail() {
        guard isEnabled else { return }
        notification.notificationOccurred(.error)
        notification.prepare()
    }

    /// A hat is lost / the boss approaches.
    func warning() {
        guard isEnabled else { return }
        notification.notificationOccurred(.warning)
        notification.prepare()
    }

    /// HIGH NOON, boss defeated, purchases.
    func success() {
        guard isEnabled else { return }
        notification.notificationOccurred(.success)
        notification.prepare()
    }

    /// Menu buttons.
    func tap() {
        guard isEnabled else { return }
        light.impactOccurred(intensity: 0.6)
    }
}
