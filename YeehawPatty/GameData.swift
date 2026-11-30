//
//  GameData.swift
//  Yeehaw Patty — Cowgirl vs. Cheeseburger
//
//  Persistent player data (UserDefaults) and the weapon catalog.
//  100% offline. Nothing leaves the device.
//

import Foundation
import UIKit

// MARK: - Weapons

/// What kind of condiment decal a weapon leaves behind on a hit.
enum SplatStyle {
    case ketchup
    case mustard
    case none
}

/// The Greasy Gold weapon catalog. Each weapon changes the muzzle flash,
/// splatter, gunshot sound and "feel" of the quick-draw.
enum Weapon: String, CaseIterable, Identifiable {
    case rustySixShooter  = "rusty_six_shooter"
    case ketchupCannon    = "ketchup_cannon"
    case mustardRepeater  = "mustard_repeater"
    case goldenSpatula    = "golden_spatula"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .rustySixShooter: return "Rusty Six-Shooter"
        case .ketchupCannon:   return "The Ketchup Cannon"
        case .mustardRepeater: return "Mustard Repeater"
        case .goldenSpatula:   return "The Golden Spatula"
        }
    }

    var tagline: String {
        switch self {
        case .rustySixShooter: return "Belonged to her daddy. Smells like his cologne and regret."
        case .ketchupCannon:   return "Huge red splatters on every hit. Dry cleaning not included."
        case .mustardRepeater: return "Bright yellow. Fires fast. Pairs with nothing."
        case .goldenSpatula:   return "Not technically a firearm. Burgers leave the county. CLANG."
        }
    }

    var emoji: String {
        switch self {
        case .rustySixShooter: return "🤠"
        case .ketchupCannon:   return "🍅"
        case .mustardRepeater: return "🌭"
        case .goldenSpatula:   return "🍳"
        }
    }

    /// Price in Greasy Gold.
    var cost: Int {
        switch self {
        case .rustySixShooter: return 0
        case .ketchupCannon:   return 50
        case .mustardRepeater: return 120
        case .goldenSpatula:   return 250
        }
    }

    /// Minimum seconds between shots.
    var cooldown: CGFloat {
        switch self {
        case .rustySixShooter: return 0.09
        case .ketchupCannon:   return 0.15
        case .mustardRepeater: return 0.05
        case .goldenSpatula:   return 0.11
        }
    }

    /// Shop display ratings, out of 5.
    var fireRateRating: Int {
        switch self {
        case .rustySixShooter: return 3
        case .ketchupCannon:   return 2
        case .mustardRepeater: return 5
        case .goldenSpatula:   return 3
        }
    }

    var messRating: Int {
        switch self {
        case .rustySixShooter: return 2
        case .ketchupCannon:   return 5
        case .mustardRepeater: return 3
        case .goldenSpatula:   return 1
        }
    }

    var flashColor: UIColor {
        switch self {
        case .rustySixShooter: return UIColor(red: 1.00, green: 0.80, blue: 0.40, alpha: 1)
        case .ketchupCannon:   return UIColor(red: 1.00, green: 0.20, blue: 0.12, alpha: 1)
        case .mustardRepeater: return UIColor(red: 1.00, green: 0.88, blue: 0.10, alpha: 1)
        case .goldenSpatula:   return UIColor(red: 0.90, green: 0.92, blue: 1.00, alpha: 1)
        }
    }

    var flashScale: CGFloat {
        switch self {
        case .rustySixShooter: return 1.0
        case .ketchupCannon:   return 1.6
        case .mustardRepeater: return 0.8
        case .goldenSpatula:   return 1.2
        }
    }

    var splat: SplatStyle {
        switch self {
        case .rustySixShooter: return .ketchup
        case .ketchupCannon:   return .ketchup
        case .mustardRepeater: return .mustard
        case .goldenSpatula:   return .none
        }
    }

    var splatScale: CGFloat {
        switch self {
        case .rustySixShooter: return 0.55
        case .ketchupCannon:   return 1.5
        case .mustardRepeater: return 0.9
        case .goldenSpatula:   return 0
        }
    }

    /// Additional splats scattered around the main one.
    var extraSplats: Int {
        switch self {
        case .ketchupCannon:   return 2
        case .mustardRepeater: return 1
        default:               return 0
        }
    }

    /// How far a hit shoves armored burgers / the boss back up the road (0...1 of the trip).
    var knockback: CGFloat {
        switch self {
        case .rustySixShooter: return 0.04
        case .ketchupCannon:   return 0.07
        case .mustardRepeater: return 0.03
        case .goldenSpatula:   return 0.20
        }
    }

    /// Screen shake in points.
    var shake: CGFloat {
        switch self {
        case .rustySixShooter: return 3
        case .ketchupCannon:   return 7
        case .mustardRepeater: return 2
        case .goldenSpatula:   return 5
        }
    }

    /// Condiment guns clog. Shake the phone to fix them.
    var canClog: Bool {
        self == .ketchupCannon || self == .mustardRepeater
    }

    /// How many shots before the next clog (picked at random from this range).
    var shotsBetweenClogs: ClosedRange<Int> {
        switch self {
        case .ketchupCannon:   return 18...30
        case .mustardRepeater: return 30...48
        default:               return Int.max...Int.max
        }
    }

    /// Shop artwork, when there is some. Others fall back to `emoji`.
    var iconAsset: GameAsset? {
        switch self {
        case .ketchupCannon:   return .weaponKetchupCannon
        case .mustardRepeater: return .weaponMustardRepeater
        default:               return nil
        }
    }

    var sound: SoundEffect {
        self == .goldenSpatula ? .spatulaClang : .revolver
    }

    /// Playback rate applied to the shot sound so one revolver file can serve three guns.
    var soundRate: Float {
        switch self {
        case .rustySixShooter: return 1.0
        case .ketchupCannon:   return 0.72
        case .mustardRepeater: return 1.35
        case .goldenSpatula:   return 1.0
        }
    }
}

// MARK: - Death receipt

/// One printed line on the game-over receipt.
struct ReceiptLine: Identifiable {
    let id = UUID()
    let quantity: Int
    let item: String
    let price: String
    var isFatal = false
}

// MARK: - Dumb achievement badges

enum Badge: String, CaseIterable, Identifiable {
    case noSaladsAllowed = "no_salads_allowed"
    case burgerBrawler   = "burger_brawler"
    case managersBadge   = "managers_badge"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .noSaladsAllowed: return "No Salads Allowed"
        case .burgerBrawler:   return "Burger Brawler"
        case .managersBadge:   return "Manager's Badge"
        }
    }

    var requirement: String {
        switch self {
        case .noSaladsAllowed: return "Score 300+ without shooting a single salad."
        case .burgerBrawler:   return "Defeat the Manager's Special."
        case .managersBadge:   return "Survive the Angry Customer with zero complaints."
        }
    }

    var asset: GameAsset {
        switch self {
        case .noSaladsAllowed: return .badgeNoSalads
        case .burgerBrawler:   return .badgeBurgerBrawler
        case .managersBadge:   return .badgeManager
        }
    }
}

// MARK: - Persistent game data

@MainActor
final class GameData: ObservableObject {
    static let shared = GameData()

    private let defaults = UserDefaults.standard

    private enum Key {
        static let highScore       = "yp.highScore"
        static let greasyGold      = "yp.greasyGold"
        static let unlockedWeapons = "yp.unlockedWeapons"
        static let equippedWeapon  = "yp.equippedWeapon"
        static let soundEnabled    = "yp.soundEnabled"
        static let hapticsEnabled  = "yp.hapticsEnabled"
        static let badges          = "yp.badges"
    }

    @Published private(set) var highScore: Int
    @Published private(set) var greasyGold: Int
    @Published private(set) var unlockedWeapons: Set<Weapon>
    @Published private(set) var equippedWeapon: Weapon
    @Published private(set) var badges: Set<Badge>

    @Published var soundEnabled: Bool {
        didSet {
            defaults.set(soundEnabled, forKey: Key.soundEnabled)
            SoundManager.shared.applySettings()
        }
    }

    @Published var hapticsEnabled: Bool {
        didSet { defaults.set(hapticsEnabled, forKey: Key.hapticsEnabled) }
    }

    private init() {
        defaults.register(defaults: [
            Key.soundEnabled: true,
            Key.hapticsEnabled: true
        ])

        highScore = defaults.integer(forKey: Key.highScore)
        greasyGold = defaults.integer(forKey: Key.greasyGold)

        let storedUnlocks = defaults.stringArray(forKey: Key.unlockedWeapons) ?? []
        var unlocks = Set(storedUnlocks.compactMap(Weapon.init(rawValue:)))
        unlocks.insert(.rustySixShooter)
        unlockedWeapons = unlocks

        let storedEquipped = defaults.string(forKey: Key.equippedWeapon).flatMap(Weapon.init(rawValue:))
        if let storedEquipped, unlocks.contains(storedEquipped) {
            equippedWeapon = storedEquipped
        } else {
            equippedWeapon = .rustySixShooter
        }

        badges = Set((defaults.stringArray(forKey: Key.badges) ?? []).compactMap(Badge.init(rawValue:)))

        soundEnabled = defaults.bool(forKey: Key.soundEnabled)
        hapticsEnabled = defaults.bool(forKey: Key.hapticsEnabled)
    }

    // MARK: Runs

    /// Banks a finished run. Returns `true` when it set a new high score.
    @discardableResult
    func recordRun(score: Int, goldEarned: Int) -> Bool {
        greasyGold += max(0, goldEarned)
        defaults.set(greasyGold, forKey: Key.greasyGold)

        guard score > highScore else { return false }
        highScore = score
        defaults.set(highScore, forKey: Key.highScore)
        return true
    }

    // MARK: Badges

    /// Unlocks a badge. Returns `true` only the first time.
    @discardableResult
    func unlock(_ badge: Badge) -> Bool {
        guard !badges.contains(badge) else { return false }
        badges.insert(badge)
        defaults.set(badges.map(\.rawValue), forKey: Key.badges)
        return true
    }

    // MARK: Shop

    func isUnlocked(_ weapon: Weapon) -> Bool {
        unlockedWeapons.contains(weapon)
    }

    func canAfford(_ weapon: Weapon) -> Bool {
        greasyGold >= weapon.cost
    }

    /// Spends Greasy Gold to unlock a weapon and equips it. Returns `false` if the player is broke.
    @discardableResult
    func purchase(_ weapon: Weapon) -> Bool {
        guard !isUnlocked(weapon) else {
            equip(weapon)
            return true
        }
        guard canAfford(weapon) else { return false }

        greasyGold -= weapon.cost
        unlockedWeapons.insert(weapon)
        defaults.set(greasyGold, forKey: Key.greasyGold)
        defaults.set(unlockedWeapons.map(\.rawValue), forKey: Key.unlockedWeapons)
        equip(weapon)
        return true
    }

    func equip(_ weapon: Weapon) {
        guard isUnlocked(weapon) else { return }
        equippedWeapon = weapon
        defaults.set(weapon.rawValue, forKey: Key.equippedWeapon)
    }
}
