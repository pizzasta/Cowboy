//
//  GameScene.swift
//  Yeehaw Patty — Cowgirl vs. Cheeseburger
//
//  The quick-draw arcade loop: targets, shooting, HIGH NOON, boss waves,
//  particles, screen shake and the HUD.
//

import CoreMotion
import SpriteKit
import UIKit

// MARK: - Tuning knobs

enum Tuning {
    static let startingLives = 3

    static let bossInterval: CGFloat = 30          // seconds of play between bosses
    static let bossWarningDuration: CGFloat = 2.6
    static let bossHP = 15

    static let highNoonStreak = 10
    static let highNoonDuration: CGFloat = 5        // real-time seconds
    static let highNoonTimeScale: CGFloat = 0.35    // slow-mo factor

    /// Where the road meets the horizon, measured from the TOP of `bg_desert_sunset` (0...1).
    /// Match this to your background art. (The built-in placeholder uses its own value.)
    static let horizonFromTop: CGFloat = 0.693
    static let placeholderHorizonFromTop: CGFloat = 0.42

    /// Where the road vanishes, measured from the LEFT of `bg_desert_sunset` (0...1).
    static let roadVanishX: CGFloat = 0.266
    static let placeholderRoadVanishX: CGFloat = 0.5

    /// Revolver tip inside `cowgirl_shoot`, as a fraction of the sprite:
    /// x from the center (+ = right), y from the feet (0 = feet, 1 = top of hat).
    static let muzzleOffset = CGPoint(x: 0.36, y: 0.86)
    static let placeholderMuzzleOffset = CGPoint(x: 0.36, y: 0.885)

    /// Cowgirl width as a fraction of screen width, and a cap in points.
    static let cowgirlWidthFraction: CGFloat = 0.46
    static let cowgirlMaxWidth: CGFloat = 240

    static let noSaladsBadgeScore = 300

    // Hot Sauce Hallucination
    static let feverDuration: CGFloat = 7           // real-time seconds
    static let feverMultiplier = 5
    static let feverSwirl: CGFloat = 46             // how wildly targets swirl, in points

    // Boss wave: The Angry Customer (alternates with the Manager's Special)
    static let customerThrows = 14                  // things she lobs before storming off
    static let complaintsPerHat = 4                 // hits on Patty before a hat is lost
    static let customerPenalty = 100                // points lost for shooting a customer
    static let customerGold = 20
    static let customerFlawlessGold = 15

    // Clogged condiment guns
    static let shakesToUnclog: CGFloat = 6
    static let shakeThresholdG: Double = 2.0        // acceleration (in g) that counts as a real shake
    static let tapUnclogValue: CGFloat = 0.25       // taps help a little; shaking is the real fix
    static let noClogsBefore: CGFloat = 6           // seconds of grace at the start of a run

    // Ranch on the lens
    static let ranchSafeProgress: CGFloat = 0.5     // shoot ranch before it's this close and it pops harmlessly
    static let ranchScrubEffort: CGFloat = 2.4      // higher = more scrubbing per glob
    static let ranchGiveUpAfter: TimeInterval = 25  // eventually it slides off on its own

    // Broken ice cream machine
    static let iceCreamFirstAfter: CGFloat = 40
    static let iceCreamGap: ClosedRange<CGFloat> = 55...80
    static let iceCreamMaxLife: CGFloat = 16

    // Drive-thru speaker gamble
    static let supersizeGoldMultiplier = 3
    static let supersizePace: CGFloat = 1.3          // speed boost for supersized burgers
    static let offendedSalads = 6

    static let maxTargetsOnScreen = 9
    static let touchSlop: CGFloat = 22              // extra forgiveness for thumbs
}

enum Fonts {
    static let western = "Copperplate-Bold"
    static let deadpan = "AmericanTypewriter-Bold"
}

private enum ScenePalette {
    static let gold = UIColor(red: 1.0, green: 0.80, blue: 0.30, alpha: 1)
    static let silver = UIColor(red: 0.88, green: 0.90, blue: 0.96, alpha: 1)
    static let bloodRed = UIColor(red: 0.55, green: 0.04, blue: 0.03, alpha: 1)
    static let crumb = UIColor(red: 0.88, green: 0.60, blue: 0.30, alpha: 1)
    static let dust = UIColor(red: 0.85, green: 0.70, blue: 0.50, alpha: 1)
    static let bacon = UIColor(red: 0.62, green: 0.18, blue: 0.10, alpha: 1)
    static let sadGreen = UIColor(red: 0.50, green: 0.55, blue: 0.32, alpha: 1)
    static let twig = UIColor(red: 0.55, green: 0.38, blue: 0.20, alpha: 1)
    static let ranch = UIColor(red: 0.97, green: 0.95, blue: 0.86, alpha: 1)
    static let flame = UIColor(red: 1.00, green: 0.35, blue: 0.08, alpha: 1)
    static let paper = UIColor(red: 0.95, green: 0.92, blue: 0.84, alpha: 1)
    static let neon: [UIColor] = [
        UIColor(red: 1.00, green: 0.10, blue: 0.60, alpha: 1),   // hot pink
        UIColor(red: 0.20, green: 1.00, blue: 0.90, alpha: 1),   // cyan
        UIColor(red: 0.70, green: 1.00, blue: 0.10, alpha: 1),   // lime
        UIColor(red: 1.00, green: 0.85, blue: 0.10, alpha: 1),   // yellow
        UIColor(red: 0.65, green: 0.30, blue: 1.00, alpha: 1)    // violet
    ]
}

// MARK: - Delegate

@MainActor
protocol GameSceneDelegate: AnyObject {
    func gameSceneDidEnd(score: Int, goldEarned: Int, epitaph: String, newBadges: [Badge], receipt: [ReceiptLine])
    func gameSceneDidRequestPause()
}

// MARK: - Targets

enum TargetKind {
    case classic
    case doubleBacon
    case curlyFry
    case salad
    case boss
    case tumbleweed   // Feral Tumbleweed: rolls along the ground, bonus target
    case ranch        // Dreaded Ranch Dressing: shoot it and it gets EVERYWHERE
    case chili        // Winged chili power-up: instant HIGH NOON
    case ghostPepper  // Hot Sauce Hallucination: 7 seconds of FEVER-DREAM, x5
    case customer     // The Angry Customer. Do NOT shoot her.
    case debris       // Whatever she's throwing: salads, fries, receipts, bags, ranch
    case iceCreamMachine  // Broken machine: bolted down, can't be shot
    case unplugSwitch     // The glowing red switch on its side: shoot this

    /// (points, Greasy Gold)
    var reward: (points: Int, gold: Int) {
        switch self {
        case .classic:     return (10, 1)
        case .doubleBacon: return (25, 3)
        case .curlyFry:    return (50, 5)
        case .boss:        return (250, 15)
        case .salad:       return (0, 0)
        case .tumbleweed:  return (15, 2)
        case .ranch:       return (0, 0)
        case .chili:       return (20, 2)
        case .ghostPepper: return (50, 5)
        case .customer:    return (0, 0)
        case .iceCreamMachine: return (0, 0)
        case .unplugSwitch:    return (150, 10)
        case .debris:      return (5, 0)
        }
    }
}

enum DeathCause {
    case classic, doubleBacon, boss, salad, customer, unknown
}

final class Target: SKSpriteNode {
    enum Motion {
        /// Charges down the dusty road from the horizon toward the cowgirl.
        case road(startX: CGFloat, endX: CGFloat, duration: CGFloat)
        /// Lobbed across the sky on a ballistic arc that lands on the cowgirl.
        case lob(gravity: CGFloat)
        /// Flies straight across the screen with a wobble (fries, salads). Harmless if it escapes.
        case zip(speed: CGFloat, baseY: CGFloat, amplitude: CGFloat, frequency: CGFloat)
        /// Storms back and forth across the screen (uses `velocity.dx`).
        case patrol(baseY: CGFloat)
        /// Sits in one spot (after dropping in from `dropHeight`), vibrating if it's broken.
        case fixed(baseY: CGFloat)
    }

    let kind: TargetKind
    let motion: Motion
    let maxHP: Int
    let baseSize: CGSize
    let baseRadius: CGFloat

    var hp: Int
    var progress: CGFloat = 0
    var velocity: CGVector = .zero
    var spin: CGFloat = 0
    var age: CGFloat = 0
    var minScale: CGFloat = 0.32
    var isDead = false
    var isCracked = false
    var leaving = false
    var dropHeight: CGFloat = 0
    var revisionVariant: Int = 0
    /// The asset this target normally wears (fever mode swaps it temporarily).
    var lookAsset: GameAsset = .burgerClassic
    /// Fever-mode swirl currently added on top of the normal motion.
    var appliedSwirl: CGVector = .zero
    let swirlPhase = CGFloat.random(in: 0..<(2 * .pi))

    init(kind: TargetKind, texture: SKTexture, size: CGSize, hp: Int, motion: Motion) {
        self.kind = kind
        self.motion = motion
        self.hp = hp
        self.maxHP = hp
        self.baseSize = size
        self.baseRadius = (size.width + size.height) / 4
        super.init(texture: texture, color: .white, size: size)
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }
}

// MARK: - Labels

/// An SKLabelNode with a hard drop shadow so text reads over bright desert skies.
final class ShadowLabel: SKNode {
    private let main = SKLabelNode()
    private let shadow = SKLabelNode()

    init(font: String, size: CGFloat, color: UIColor,
         align: SKLabelHorizontalAlignmentMode = .center,
         vertical: SKLabelVerticalAlignmentMode = .center) {
        super.init()
        for label in [shadow, main] {
            label.fontName = font
            label.fontSize = size
            label.horizontalAlignmentMode = align
            label.verticalAlignmentMode = vertical
            addChild(label)
        }
        shadow.fontColor = UIColor(white: 0, alpha: 0.75)
        shadow.position = CGPoint(x: 2, y: -2)
        shadow.zPosition = -0.1
        main.fontColor = color
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    var text: String {
        get { main.text ?? "" }
        set {
            main.text = newValue
            shadow.text = newValue
        }
    }

    var fontColor: UIColor? {
        get { main.fontColor }
        set { main.fontColor = newValue }
    }

    func setMultiline(maxWidth: CGFloat) {
        for label in [main, shadow] {
            label.numberOfLines = 0
            label.preferredMaxLayoutWidth = maxWidth
        }
    }
}

// MARK: - Debris particles

private struct Debris {
    let node: SKSpriteNode
    var velocity: CGVector
    let spin: CGFloat
    var life: CGFloat
}

// MARK: - GameScene

final class GameScene: SKScene {

    weak var gameDelegate: GameSceneDelegate?

    /// Set by the SwiftUI layer. Freezes gameplay without killing ambient effects.
    var isGameplayPaused = false

    // Layers
    private let world = SKNode()          // everything that shakes
    private let targetLayer = SKNode()
    private let fxLayer = SKNode()
    private let hud = SKNode()
    private let bannerLayer = SKNode()

    // Scenery
    private let background = SKSpriteNode()
    private let cowgirl = SKSpriteNode()
    private let farDust = SKEmitterNode()
    private let nearDust = SKEmitterNode()

    // Cinematic overlays
    private let sepia = SKSpriteNode(color: .white, size: CGSize(width: 1, height: 1))
    private let vignette = SKSpriteNode()
    private let topBar = SKSpriteNode(color: .black, size: CGSize(width: 1, height: 1))
    private let bottomBar = SKSpriteNode(color: .black, size: CGSize(width: 1, height: 1))

    // HUD
    private let scoreLabel = ShadowLabel(font: Fonts.western, size: 36, color: .white, align: .left, vertical: .top)
    private let bestLabel = ShadowLabel(font: Fonts.western, size: 13, color: UIColor(white: 1, alpha: 0.8), align: .left, vertical: .top)
    private let goldLabel = ShadowLabel(font: Fonts.western, size: 18, color: ScenePalette.gold, align: .right, vertical: .top)
    private let streakLabel = ShadowLabel(font: Fonts.western, size: 18, color: .white)
    private var hatNodes: [SKSpriteNode] = []
    private let pauseButton = SKShapeNode(circleOfRadius: 19)
    private let bossBar = SKNode()
    private let bossBarBack = SKSpriteNode(color: UIColor(white: 0, alpha: 0.7), size: CGSize(width: 1, height: 1))
    private let bossBarFill = SKSpriteNode(color: UIColor(red: 0.85, green: 0.12, blue: 0.08, alpha: 1), size: CGSize(width: 1, height: 1))
    private let bossBarLabel = ShadowLabel(font: Fonts.western, size: 14, color: .white)
    private let goldIcon = SKSpriteNode()

    // Set 2 extras
    private let alvie = SKSpriteNode()        // the sidekick, in her rocking chair
    private let pony = SKSpriteNode()         // the drive-thru mount
    private let ranchLayer = SKNode()         // ranch dressing covering the screen

    // Layout
    private var built = false
    private var lastInsets: UIEdgeInsets = .zero
    private var horizonY: CGFloat = 0
    private var groundY: CGFloat = 0
    private var vanishX: CGFloat = 0
    private var cowgirlWidth: CGFloat = 120
    private var letterboxShown = false
    private var dustWarmed = false

    // Run state
    private(set) var isRunning = false
    private var weapon: Weapon = .rustySixShooter
    private var score = 0
    private var goldEarned = 0
    private var lives = Tuning.startingLives
    private var streak = 0
    private var elapsed: CGFloat = 0
    private var spawnTimer: CGFloat = 1.2
    private var targets: [Target] = []
    private var debris: [Debris] = []
    private var lastDeathCause: DeathCause = .unknown
    private var gameOverCountdown: CGFloat?
    private var shotASalad = false
    private var badgesThisRun: [Badge] = []

    // Boss
    private enum BossPhase {
        case none
        case warning(remaining: CGFloat)
        case active
        case customer
    }
    private var bossPhase: BossPhase = .none
    private var bossTimer: CGFloat = 0
    private var bossCount = 0
    private var nextWaveIsCustomer = false

    // Angry Customer wave
    private weak var customer: Target?
    private var customerThrowsLeft = 0
    private var customerThrowTotal = 0
    private var customerThrowTimer: CGFloat = 0
    private var customerLeaving = false
    private var complaints = 0
    private var complaintsThisWave = 0
    private let complaintLabel = ShadowLabel(font: Fonts.western, size: 13, color: .white)
    // Clogged bottle
    private let motion = CMMotionManager()
    private var isClogged = false
    private var shotsUntilClog = Int.max
    private var shakeProgress: CGFloat = 0
    private var lastShakeTime: CGFloat = -1
    private let clogNode = SKNode()
    private let clogBand = SKSpriteNode(color: UIColor(red: 0.6, green: 0.03, blue: 0.02, alpha: 1), size: CGSize(width: 1, height: 1))
    private let clogTitle = ShadowLabel(font: Fonts.western, size: 46, color: .white)
    private let clogSubtitle = ShadowLabel(font: Fonts.deadpan, size: 20, color: UIColor(red: 1, green: 0.85, blue: 0.3, alpha: 1))
    private let clogMeter = ShadowLabel(font: Fonts.western, size: 22, color: .white)
    private let clogBottle = SKSpriteNode()

    // Ranch on the lens
    private var ranchOnLens = 0
    private var ranchScrubDistance: CGFloat = 0

    // Broken ice cream machine
    private weak var machine: Target?
    private weak var machineSwitch: Target?
    private var nextIceCreamAt: CGFloat = Tuning.iceCreamFirstAfter
    private var machineSprayTimer: CGFloat = 0
    private var machineLife: CGFloat = 0
    private var machineSmokeTimer: CGFloat = 0
    private var isMachineActive: Bool { machine.map { !$0.isDead } ?? false }

    // Drive-thru speaker gamble
    private var speakerActive = false
    private var pendingSpeaker: CGFloat?
    private var supersized = false
    private var offendedSaladsLeft = 0
    private var offendedTimer: CGFloat = 0
    private let speakerNode = SKNode()
    private let speakerYes = SKShapeNode(rectOf: CGSize(width: 130, height: 56), cornerRadius: 12)
    private let speakerNo = SKShapeNode(rectOf: CGSize(width: 130, height: 56), cornerRadius: 12)
    private var pace: CGFloat { supersized ? Tuning.supersizePace : 1 }

    // Death receipt stats
    private var kills: [TargetKind: Int] = [:]
    private var earnedBy: [TargetKind: Int] = [:]
    private var saladsShot = 0
    private var customersShot = 0
    private var complaintsTotal = 0

    private var isCustomerWave: Bool { if case .customer = bossPhase { return true } else { return false } }
    private weak var boss: Target?

    // Time
    private var lastUpdateTime: TimeInterval = 0
    private var realTime: CGFloat = 0
    private var timeScale: CGFloat = 1
    private var highNoonRemaining: CGFloat = 0
    private var sepiaAmount: CGFloat = 0
    private var lastShotTime: CGFloat = -1
    private var shootPoseRemaining: CGFloat = 0

    private var isHighNoon: Bool { highNoonRemaining > 0 }
    private var feverRemaining: CGFloat = 0
    private var isFever: Bool { feverRemaining > 0 }
    private var scoreMultiplier: Int { isFever ? Tuning.feverMultiplier : (isHighNoon ? 2 : 1) }
    private let feverBackground = SKSpriteNode()
    private let fireBorder = SKSpriteNode()
    private var isBossAlive: Bool { boss.map { !$0.isDead } ?? false }

    // MARK: Lifecycle

    override init(size: CGSize) {
        super.init(size: size)
        scaleMode = .resizeFill
        anchorPoint = .zero
        buildScene()
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func didMove(to view: SKView) {
        view.isMultipleTouchEnabled = true
        layoutScene()
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        layoutScene()
    }

    // MARK: Build

    private func buildScene() {
        backgroundColor = UIColor(red: 0.10, green: 0.05, blue: 0.04, alpha: 1)
        let art = SpriteSystem.shared
        art.preload()

        addChild(world)

        background.texture = art.texture(.backgroundDesert)
        background.zPosition = -100
        world.addChild(background)

        feverBackground.texture = art.texture(.backgroundFever)
        feverBackground.zPosition = -99
        feverBackground.alpha = 0
        world.addChild(feverBackground)

        configureDust(farDust, near: false)
        world.addChild(farDust)

        targetLayer.zPosition = 0
        world.addChild(targetLayer)

        cowgirl.anchorPoint = CGPoint(x: 0.5, y: 0)
        cowgirl.zPosition = 40
        world.addChild(cowgirl)

        configureDust(nearDust, near: true)
        world.addChild(nearDust)

        fxLayer.zPosition = 60
        world.addChild(fxLayer)

        sepia.blendMode = .multiply
        sepia.zPosition = 80
        sepia.isHidden = true
        addChild(sepia)

        vignette.texture = art.fxTexture(.vignette)
        vignette.alpha = 0
        vignette.zPosition = 85
        addChild(vignette)

        fireBorder.texture = art.fxTexture(.fireBorder)
        fireBorder.alpha = 0
        fireBorder.zPosition = 86
        fireBorder.blendMode = .add
        addChild(fireBorder)

        topBar.anchorPoint = CGPoint(x: 0.5, y: 0)
        bottomBar.anchorPoint = CGPoint(x: 0.5, y: 1)
        topBar.zPosition = 95
        bottomBar.zPosition = 95
        addChild(topBar)
        addChild(bottomBar)

        hud.zPosition = 100
        hud.isHidden = true
        addChild(hud)
        bannerLayer.zPosition = 110
        addChild(bannerLayer)

        [scoreLabel, bestLabel, goldLabel, streakLabel].forEach { hud.addChild($0) }

        let hatTexture = art.texture(.cowboyHat)
        for _ in 0..<Tuning.startingLives {
            let hat = SKSpriteNode(texture: hatTexture)
            hat.size = sized(hatTexture, width: 30)
            hud.addChild(hat)
            hatNodes.append(hat)
        }

        pauseButton.fillColor = UIColor(white: 0, alpha: 0.35)
        pauseButton.strokeColor = UIColor(white: 1, alpha: 0.6)
        pauseButton.lineWidth = 1.5
        for x: CGFloat in [-5, 5] {
            let bar = SKSpriteNode(color: .white, size: CGSize(width: 4, height: 14))
            bar.position = CGPoint(x: x, y: 0)
            bar.zPosition = 1
            pauseButton.addChild(bar)
        }
        hud.addChild(pauseButton)

        bossBarBack.anchorPoint = CGPoint(x: 0, y: 0.5)
        bossBarFill.anchorPoint = CGPoint(x: 0, y: 0.5)
        bossBarFill.zPosition = 1
        bossBarLabel.text = "THE MANAGER'S SPECIAL"
        bossBar.addChild(bossBarBack)
        bossBar.addChild(bossBarFill)
        bossBar.addChild(bossBarLabel)
        complaintLabel.position = CGPoint(x: 0, y: -22)
        complaintLabel.isHidden = true
        bossBar.addChild(complaintLabel)
        bossBar.isHidden = true
        hud.addChild(bossBar)

        // CLOGGED! SHAKE THE BOTTLE!
        clogBand.alpha = 0.88
        clogBand.zPosition = -1
        clogNode.addChild(clogBand)
        clogTitle.text = "CLOGGED!"
        clogTitle.position = CGPoint(x: 0, y: 34)
        clogNode.addChild(clogTitle)
        clogSubtitle.position = CGPoint(x: 0, y: -4)
        clogNode.addChild(clogSubtitle)
        clogMeter.position = CGPoint(x: 0, y: -40)
        clogNode.addChild(clogMeter)
        clogBottle.zPosition = 1
        clogNode.addChild(clogBottle)
        clogNode.zPosition = 20
        clogNode.isHidden = true
        hud.addChild(clogNode)

        goldIcon.texture = art.texture(.iconGreasyGold)
        hud.addChild(goldIcon)

        alvie.texture = art.texture(.sidekickAlvie)
        alvie.anchorPoint = CGPoint(x: 0.5, y: 0)
        alvie.zPosition = 38
        world.addChild(alvie)
        let rock = SKAction.sequence([.rotate(toAngle: 0.07, duration: 0.9), .rotate(toAngle: -0.05, duration: 0.9)])
        rock.timingMode = .easeInEaseOut
        alvie.run(.repeatForever(rock), withKey: "rock")

        pony.texture = art.texture(.mountPony)
        pony.anchorPoint = CGPoint(x: 0.5, y: 0)
        pony.zPosition = 37
        world.addChild(pony)
        let breathe = SKAction.sequence([.scaleY(to: 1.02, duration: 1.4), .scaleY(to: 1.0, duration: 1.4)])
        breathe.timingMode = .easeInEaseOut
        pony.run(.repeatForever(breathe), withKey: "breathe")

        ranchLayer.zPosition = 88
        addChild(ranchLayer)

        built = true
        applyPose(shooting: false)
        layoutScene()
    }

    private func configureDust(_ emitter: SKEmitterNode, near: Bool) {
        emitter.particleTexture = SpriteSystem.shared.fxTexture(.softDot)
        emitter.particleBirthRate = near ? 1.2 : 7
        emitter.particleLifetime = near ? 6 : 9
        emitter.particleLifetimeRange = 3
        emitter.emissionAngle = 0
        emitter.emissionAngleRange = 0.35
        emitter.particleSpeed = near ? 90 : 38
        emitter.particleSpeedRange = near ? 40 : 26
        emitter.particleAlpha = near ? 0.12 : 0.28
        emitter.particleAlphaRange = near ? 0.06 : 0.18
        emitter.particleAlphaSpeed = -0.02
        emitter.particleScale = near ? 1.6 : 0.35
        emitter.particleScaleRange = near ? 0.8 : 0.3
        emitter.particleColor = UIColor(red: 0.96, green: 0.82, blue: 0.62, alpha: 1)
        emitter.particleColorBlendFactor = 1
        emitter.particleBlendMode = .alpha
        emitter.zPosition = near ? 50 : -50
    }

    // MARK: Layout

    private func layoutScene() {
        guard built, size.width > 1, size.height > 1 else { return }
        let w = size.width, h = size.height
        let insets = view?.safeAreaInsets ?? .zero
        lastInsets = insets
        let center = CGPoint(x: w / 2, y: h / 2)

        // Background: aspect-fill
        if let texture = background.texture {
            let ts = texture.size()
            let s = max(w / ts.width, h / ts.height)
            background.size = CGSize(width: ts.width * s, height: ts.height * s)
        }
        background.position = center
        feverBackground.size = background.size
        feverBackground.position = center
        let horizonFraction = SpriteSystem.shared.hasCustomArt(.backgroundDesert)
            ? Tuning.horizonFromTop : Tuning.placeholderHorizonFromTop
        horizonY = background.position.y + background.size.height * (0.5 - horizonFraction)
        let vanishFraction = SpriteSystem.shared.hasCustomArt(.backgroundDesert)
            ? Tuning.roadVanishX : Tuning.placeholderRoadVanishX
        vanishX = background.position.x + background.size.width * (vanishFraction - 0.5)

        // Cowgirl, bottom center
        cowgirlWidth = min(w * Tuning.cowgirlWidthFraction, Tuning.cowgirlMaxWidth)
        applyPose(shooting: shootPoseRemaining > 0)
        cowgirl.position = CGPoint(x: w / 2, y: insets.bottom + 6)
        groundY = cowgirl.position.y + cowgirl.size.height * 0.5

        // Sidekicks flank the cowgirl
        if let texture = alvie.texture {
            alvie.size = sized(texture, width: min(w * 0.26, 140))
            alvie.position = CGPoint(x: alvie.size.width * 0.45, y: insets.bottom + 4)
        }
        if let texture = pony.texture {
            pony.size = sized(texture, width: min(w * 0.36, 200))
            pony.position = CGPoint(x: w - pony.size.width * 0.38, y: insets.bottom + 2)
        }

        // Dust drifts left-to-right across the whole screen
        for emitter in [farDust, nearDust] {
            emitter.position = CGPoint(x: -40, y: h / 2)
            emitter.particlePositionRange = CGVector(dx: 0, dy: h)
        }
        if !dustWarmed {
            dustWarmed = true
            farDust.advanceSimulationTime(12)
            nearDust.advanceSimulationTime(8)
        }

        // Overlays
        sepia.size = size
        fireBorder.size = size
        fireBorder.position = center
        sepia.position = center
        vignette.size = size
        vignette.position = center

        let barHeight = max(56, h * 0.1)
        topBar.size = CGSize(width: w, height: barHeight + insets.top)
        bottomBar.size = CGSize(width: w, height: barHeight + insets.bottom)
        topBar.removeAction(forKey: "letterbox")
        bottomBar.removeAction(forKey: "letterbox")
        topBar.position = CGPoint(x: w / 2, y: letterboxShown ? h - topBar.size.height : h)
        bottomBar.position = CGPoint(x: w / 2, y: letterboxShown ? bottomBar.size.height : 0)

        // HUD
        let top = h - max(insets.top, 20) - 6
        scoreLabel.position = CGPoint(x: 18, y: top)
        bestLabel.position = CGPoint(x: 20, y: top - 40)
        for (i, hat) in hatNodes.enumerated() {
            hat.position = CGPoint(x: 34 + CGFloat(i) * 36, y: top - 74)
        }
        pauseButton.position = CGPoint(x: w - 36, y: top - 20)
        goldLabel.position = CGPoint(x: w - 18, y: top - 50)
        if let texture = goldIcon.texture { goldIcon.size = sized(texture, width: 24) }
        positionGoldIcon()
        streakLabel.position = CGPoint(x: w / 2, y: top - 112)

        let barWidth = w * 0.72
        bossBar.position = CGPoint(x: w / 2, y: top - 146)
        bossBarBack.size = CGSize(width: barWidth, height: 14)
        bossBarBack.position = CGPoint(x: -barWidth / 2, y: 0)
        bossBarFill.size = CGSize(width: barWidth - 4, height: 10)
        bossBarFill.position = CGPoint(x: -barWidth / 2 + 2, y: 0)
        bossBarLabel.position = CGPoint(x: 0, y: 20)

        clogNode.position = CGPoint(x: w / 2, y: h * 0.42)
        clogBand.size = CGSize(width: w, height: 150)
        clogBottle.position = CGPoint(x: w / 2 - 50, y: 6)
    }

    private func sized(_ texture: SKTexture, width: CGFloat) -> CGSize {
        let s = texture.size()
        guard s.width > 0 else { return CGSize(width: width, height: width) }
        return CGSize(width: width, height: width * s.height / s.width)
    }

    private func applyPose(shooting: Bool) {
        let texture = SpriteSystem.shared.texture(shooting ? .cowgirlShoot : .cowgirlIdle)
        cowgirl.texture = texture
        cowgirl.size = sized(texture, width: cowgirlWidth)
    }

    private var muzzlePoint: CGPoint {
        let offset = SpriteSystem.shared.hasCustomArt(.cowgirlShoot) ? Tuning.muzzleOffset : Tuning.placeholderMuzzleOffset
        return CGPoint(x: cowgirl.position.x + cowgirl.size.width * offset.x,
                       y: cowgirl.position.y + cowgirl.size.height * offset.y)
    }

    // MARK: Run control (called from SwiftUI)

    func startNewRun(weapon: Weapon) {
        self.weapon = weapon
        clearClog()
        clearField()

        score = 0
        goldEarned = 0
        lives = Tuning.startingLives
        streak = 0
        elapsed = 0
        spawnTimer = 1.2
        bossTimer = 0
        bossCount = 0
        bossPhase = .none
        boss = nil
        highNoonRemaining = 0
        endFever(animated: false)
        timeScale = 1
        gameOverCountdown = nil
        lastDeathCause = .unknown
        lastShotTime = -1
        nextWaveIsCustomer = false
        customer = nil
        customerLeaving = false
        complaints = 0
        complaintsThisWave = 0
        ranchOnLens = 0
        machine = nil
        machineSwitch = nil
        nextIceCreamAt = Tuning.iceCreamFirstAfter + CGFloat.random(in: 0...15)
        speakerActive = false
        pendingSpeaker = nil
        supersized = false
        offendedSaladsLeft = 0
        speakerNode.removeFromParent()
        kills = [:]
        earnedBy = [:]
        saladsShot = 0
        customersShot = 0
        complaintsTotal = 0
        shotASalad = false
        badgesThisRun = []

        resetCowgirl()
        setLetterbox(false, animated: false)
        isGameplayPaused = false
        isRunning = true
        hud.isHidden = false
        bossBar.isHidden = true
        updateHUD()

        showBanner("DRAW.", subtitle: nil, font: Fonts.deadpan, size: 46, color: .white, duration: 0.8)
    }

    /// Quit to menu mid-run.
    func abandonRun() {
        isRunning = false
        gameOverCountdown = nil
        highNoonRemaining = 0
        endFever(animated: true)
        clearClog()
        clearField()
        resetCowgirl()
        setLetterbox(false, animated: true)
        hud.isHidden = true
    }

    private func resetCowgirl() {
        cowgirl.removeAllActions()
        cowgirl.zRotation = 0
        cowgirl.yScale = 1
        cowgirl.alpha = 1
        shootPoseRemaining = 0
        applyPose(shooting: false)
    }

    private func clearField() {
        targets.forEach { $0.removeFromParent() }
        targets.removeAll()
        targetLayer.removeAllChildren()
        debris.removeAll()
        fxLayer.removeAllChildren()
        bannerLayer.removeAllChildren()
        ranchLayer.removeAllChildren()
        speakerNode.removeAllChildren()
        speakerNode.removeFromParent()
        speakerActive = false
        vignette.removeAllActions()
        vignette.alpha = 0
        world.removeAction(forKey: "shake")
        world.position = .zero
    }

    // MARK: Update loop

    override func update(_ currentTime: TimeInterval) {
        let raw = lastUpdateTime > 0 ? currentTime - lastUpdateTime : 1.0 / 60.0
        lastUpdateTime = currentTime

        if let view, view.safeAreaInsets != lastInsets { layoutScene() }
        guard !isGameplayPaused else { return }

        let dt = CGFloat(min(max(raw, 0), 1.0 / 20.0))
        realTime += dt

        // Ease in and out of slow motion
        let targetScale: CGFloat = isHighNoon ? Tuning.highNoonTimeScale : 1
        timeScale += (targetScale - timeScale) * min(1, dt * 8)
        let gdt = dt * timeScale

        // Golden sepia grade
        let sepiaTarget: CGFloat = isHighNoon && !isFever ? 1 : 0
        sepiaAmount += (sepiaTarget - sepiaAmount) * min(1, dt * 5)
        applySepia()

        updateDebris(gdt)

        if shootPoseRemaining > 0 {
            shootPoseRemaining -= dt
            if shootPoseRemaining <= 0 { applyPose(shooting: false) }
        }

        guard isRunning else { return }

        if let countdown = gameOverCountdown {
            let remaining = countdown - dt
            gameOverCountdown = remaining
            if remaining <= 0 { finishGameOver() }
            return
        }

        // The drive-thru speaker freezes the action while it waits for an answer.
        if speakerActive { return }
        if let waiting = pendingSpeaker {
            let next = waiting - dt
            pendingSpeaker = next > 0 ? next : nil
            if next <= 0 { showSpeaker() }
        }

        elapsed += gdt
        if isClogged { pollShake() }
        updateIceCreamMachine(gdt)
        updateOffendedSalads(gdt)

        if isHighNoon {
            highNoonRemaining -= dt
            if highNoonRemaining <= 0 { endHighNoon() }
            updateHUD()
        }

        if isFever {
            feverRemaining -= dt
            if feverRemaining <= 0 { endFever(animated: true) }
            updateHUD()
        }

        updateBoss(gdt)
        updateSpawning(gdt)
        updateTargets(gdt)
    }

    private func applySepia() {
        if sepiaAmount < 0.01 {
            sepia.isHidden = true
            return
        }
        sepia.isHidden = false
        let a = sepiaAmount
        sepia.color = UIColor(red: 1, green: 1 - 0.18 * a, blue: 1 - 0.48 * a, alpha: 1)
    }

    // MARK: Spawning

    private func updateSpawning(_ dt: CGFloat) {
        if case .warning = bossPhase { return }

        spawnTimer -= dt
        guard spawnTimer <= 0 else { return }

        let base = max(0.48, 1.3 - elapsed * 0.009) * (isFever ? 0.55 : 1) * (supersized ? 0.5 : 1)
        spawnTimer = isBossAlive ? base * 2.8 : base * CGFloat.random(in: 0.75...1.25)

        guard targets.count < Tuning.maxTargetsOnScreen else { return }

        if isCustomerWave {
            // Regular targets keep coming behind her, just fewer of them.
            spawnTimer = base * 1.9
            let pick = CGFloat.random(in: 0..<1)
            spawn(pick < 0.6 ? .classic : (pick < 0.85 ? .doubleBacon : .curlyFry))
            return
        }

        if isBossAlive {
            // The Manager sends in the sides to distract you.
            spawn([TargetKind.salad, .curlyFry, .ranch].randomElement() ?? .salad)
            return
        }

        let saladChance: CGFloat = elapsed > 6 ? 0.12 : 0
        let fryChance: CGFloat = 0.08
        let doubleChance: CGFloat = elapsed > 12 ? min(0.3, 0.12 + elapsed * 0.002) : 0
        // FEVER-DREAM: pure burger chaos, no hazards.
        if isFever {
            let pick = CGFloat.random(in: 0..<1)
            spawn(pick < 0.55 ? .classic : (pick < 0.85 ? .doubleBacon : .curlyFry))
            return
        }

        // Set 2 extras get their own roll so the burger mix stays the same.
        let extraRoll = CGFloat.random(in: 0..<1)
        if elapsed > 8, extraRoll < 0.08 { spawn(.tumbleweed); return }
        if elapsed > 15, extraRoll >= 0.08, extraRoll < 0.13 { spawn(.ranch); return }
        if elapsed > 10, !isHighNoon, extraRoll >= 0.13, extraRoll < 0.165 { spawn(.chili); return }
        if elapsed > 20, extraRoll >= 0.165, extraRoll < 0.19 { spawn(.ghostPepper); return }

        let roll = CGFloat.random(in: 0..<1)
        if elapsed > 18, extraRoll > 0.85 { spawnRevisionBurger(); return }

        if roll < saladChance {
            spawn(.salad)
        } else if roll < saladChance + fryChance {
            spawn(.curlyFry)
        } else if roll < saladChance + fryChance + doubleChance {
            spawn(.doubleBacon)
        } else {
            spawn(.classic)
        }
    }

    private func makeTarget(_ kind: TargetKind, asset: GameAsset, width: CGFloat, hp: Int, motion: Target.Motion) -> Target {
        let worn = isFever ? (feverAsset(for: kind) ?? asset) : asset
        let texture = SpriteSystem.shared.texture(worn)
        let target = Target(kind: kind, texture: texture, size: sized(texture, width: width), hp: hp, motion: motion)
        target.lookAsset = asset
        return target
    }

    /// Googly-eyed, hat-wearing, multi-eyed hallucination versions.
    private func feverAsset(for kind: TargetKind) -> GameAsset? {
        switch kind {
        case .classic:     return .feverBurger
        case .doubleBacon: return .feverBurgerAlt
        case .boss:        return .feverDouble
        default:           return nil
        }
    }

    /// Re-skins a live target for (or back from) FEVER-DREAM mode, keeping its width.
    private func applyLook(_ target: Target) {
        let asset = isFever ? (feverAsset(for: target.kind) ?? target.lookAsset) : target.lookAsset
        let texture = SpriteSystem.shared.texture(asset)
        target.texture = texture
        target.size = sized(texture, width: target.baseSize.width)
    }

    private func add(_ target: Target) {
        target.alpha = 0
        target.run(.fadeIn(withDuration: 0.15))
        targetLayer.addChild(target)
        targets.append(target)
    }

    private func spawn(_ kind: TargetKind) {
        let w = size.width, h = size.height

        switch kind {
        case .classic, .doubleBacon:
            let isDouble = kind == .doubleBacon
            let asset: GameAsset = isDouble ? .burgerDoubleBacon : .burgerClassic
            let width = w * (isDouble ? 0.3 : 0.25)
            let hp = isDouble ? 2 : 1

            if Bool.random() {
                // Charge down the road
                let duration = max(2.6, 5.2 - elapsed * 0.025) * (isDouble ? 1.15 : 1) / pace
                let startX = vanishX + CGFloat.random(in: -w * 0.04...w * 0.04)
                let endX = w / 2 + CGFloat.random(in: -w * 0.3...w * 0.3)
                let target = makeTarget(kind, asset: asset, width: width, hp: hp,
                                        motion: .road(startX: startX, endX: endX, duration: duration))
                target.position = CGPoint(x: startX, y: horizonY)
                target.setScale(target.minScale)
                add(target)
            } else {
                // Lobbed across the desert sky
                let gravity: CGFloat = 420
                let target = makeTarget(kind, asset: asset, width: width, hp: hp, motion: .lob(gravity: gravity))
                let fromLeft = Bool.random()
                let x0 = fromLeft ? -width * 0.6 : w + width * 0.6
                let y0 = h * CGFloat.random(in: 0.55...0.8)
                let flightTime = max(2.3, 3.8 - elapsed * 0.015) / pace
                let x1 = w * CGFloat.random(in: 0.22...0.78)
                target.velocity = CGVector(dx: (x1 - x0) / flightTime,
                                           dy: (groundY - y0 + 0.5 * gravity * flightTime * flightTime) / flightTime)
                target.position = CGPoint(x: x0, y: y0)
                target.spin = CGFloat.random(in: -1.2...1.2)
                target.zPosition = 12
                add(target)
            }

        case .curlyFry:
            let width = w * 0.2
            let fromLeft = Bool.random()
            let speed = w / CGFloat.random(in: 0.95...1.3) * (fromLeft ? 1 : -1) * pace
            let baseY = h * CGFloat.random(in: 0.45...0.78)
            let target = makeTarget(.curlyFry, asset: .goldenCurlyFry, width: width, hp: 1,
                                    motion: .zip(speed: speed, baseY: baseY, amplitude: 34, frequency: 9))
            target.position = CGPoint(x: fromLeft ? -width : w + width, y: baseY)
            target.spin = fromLeft ? -9 : 9
            target.zPosition = 14
            add(target)

        case .salad:
            let width = w * 0.27
            let fromLeft = Bool.random()
            let speed = w / CGFloat.random(in: 4.5...6) * (fromLeft ? 1 : -1)
            let baseY = h * CGFloat.random(in: 0.42...0.72)
            let target = makeTarget(.salad, asset: .soggySalad, width: width, hp: 1,
                                    motion: .zip(speed: speed, baseY: baseY, amplitude: 10, frequency: 2))
            target.position = CGPoint(x: fromLeft ? -width : w + width, y: baseY)
            target.zPosition = 13
            add(target)

        case .tumbleweed:
            // Rolls along the ground between the cowgirl and the horizon.
            let width = w * 0.2
            let fromLeft = Bool.random()
            let speed = w / CGFloat.random(in: 2.2...3.2) * (fromLeft ? 1 : -1)
            let baseY = groundY + (horizonY - groundY) * CGFloat.random(in: 0.3...0.7)
            let target = makeTarget(.tumbleweed, asset: .hazardTumbleweed, width: width, hp: 1,
                                    motion: .zip(speed: speed, baseY: baseY, amplitude: 14, frequency: 8))
            target.position = CGPoint(x: fromLeft ? -width : w + width, y: baseY)
            target.spin = -speed / (width / 2)
            target.zPosition = 11
            add(target)

        case .ranch:
            // Floats up the road straight at the camera lens, growing as it comes.
            let width = w * 0.26
            let startX = vanishX + CGFloat.random(in: -w * 0.04...w * 0.04)
            let endX = w * CGFloat.random(in: 0.3...0.7)
            let duration = max(3.2, 4.8 - elapsed * 0.01) / pace
            let target = makeTarget(.ranch, asset: .hazardRanch, width: width, hp: 1,
                                    motion: .road(startX: startX, endX: endX, duration: duration))
            target.minScale = 0.28
            target.setScale(target.minScale)
            target.position = CGPoint(x: startX, y: horizonY)
            add(target)

        case .chili:
            let width = w * 0.22
            let fromLeft = Bool.random()
            let speed = w / CGFloat.random(in: 1.6...2.2) * (fromLeft ? 1 : -1)
            let baseY = h * CGFloat.random(in: 0.55...0.8)
            let target = makeTarget(.chili, asset: .powerupChili, width: width, hp: 1,
                                    motion: .zip(speed: speed, baseY: baseY, amplitude: 40, frequency: 4))
            target.position = CGPoint(x: fromLeft ? -width : w + width, y: baseY)
            target.zPosition = 15
            add(target)

        case .ghostPepper:
            // Rare, fast and blazing. Blink and you miss the hallucination.
            let width = w * 0.22
            let fromLeft = Bool.random()
            let speed = w / CGFloat.random(in: 1.3...1.7) * (fromLeft ? 1 : -1)
            let baseY = h * CGFloat.random(in: 0.5...0.78)
            let target = makeTarget(.ghostPepper, asset: .powerupGhostPepper, width: width, hp: 1,
                                    motion: .zip(speed: speed, baseY: baseY, amplitude: 28, frequency: 6))
            target.position = CGPoint(x: fromLeft ? -width : w + width, y: baseY)
            target.xScale = fromLeft ? -1 : 1      // the art faces left
            target.color = UIColor(red: 1, green: 0.15, blue: 0.05, alpha: 1)
            target.zPosition = 16
            add(target)
            let pulse = SKAction.sequence([
                .colorize(withColorBlendFactor: 0.45, duration: 0.15),
                .colorize(withColorBlendFactor: 0.05, duration: 0.15)
            ])
            target.run(.repeatForever(pulse), withKey: "pulse")

        case .boss:
            spawnBoss()

        case .customer, .debris, .iceCreamMachine, .unplugSwitch:
            break   // spawned by their events (spawnCustomer / lobDebris / startIceCreamEvent)
        }
    }

    // MARK: Target movement

    private func updateTargets(_ dt: CGFloat) {
        let w = size.width

        for target in targets where !target.isDead {
            target.age += dt
            // Remove last frame's fever swirl so the real motion stays on course.
            target.position.x -= target.appliedSwirl.dx
            target.position.y -= target.appliedSwirl.dy
            target.appliedSwirl = .zero

            switch target.motion {
            case let .road(startX, endX, duration):
                target.progress = min(1, target.progress + dt / duration)
                let p = target.progress
                let eased = pow(p, 1.4)
                let gallop = abs(sin(target.age * 14)) * 5 * p
                target.position = CGPoint(x: startX + (endX - startX) * p,
                                          y: horizonY + (groundY - horizonY) * eased + gallop)
                target.setScale(target.minScale + (1 - target.minScale) * p)
                target.zPosition = 2 + p * 10
                if p >= 1 { targetReachedCowgirl(target) }

            case let .lob(gravity):
                target.velocity.dy -= gravity * dt
                target.position.x += target.velocity.dx * dt
                target.position.y += target.velocity.dy * dt
                target.zRotation += target.spin * dt
                if target.velocity.dy < 0 && target.position.y <= groundY {
                    targetReachedCowgirl(target)
                }

            case let .zip(speed, baseY, amplitude, frequency):
                target.position.x += speed * dt
                target.position.y = baseY + sin(target.age * frequency) * amplitude
                if target.kind == .salad || target.kind == .chili || target.kind == .ghostPepper {
                    target.zRotation = sin(target.age * 2.2) * 0.08
                } else {
                    target.zRotation += target.spin * dt
                }
                let margin = target.baseRadius * 2 + 40
                if (speed > 0 && target.position.x > w + margin) || (speed < 0 && target.position.x < -margin) {
                    target.isDead = true
                    target.removeFromParent()
                }

            case let .patrol(baseY):
                // Storm-walk with a stomp and a lot of hand-waving.
                if target.kind == .salad && target.age > 12 { target.leaving = true }   // offended salads give up
                if !target.leaving {
                    if target.position.x < w * 0.22 && target.velocity.dx < 0 { target.velocity.dx = abs(target.velocity.dx) }
                    if target.position.x > w * 0.78 && target.velocity.dx > 0 { target.velocity.dx = -abs(target.velocity.dx) }
                }
                target.position.x += target.velocity.dx * dt
                target.position.y = baseY + abs(sin(target.age * 9)) * 8
                target.zRotation = sin(target.age * 5) * 0.07
                if target.leaving && (target.position.x > w + target.baseSize.width || target.position.x < -target.baseSize.width) {
                    target.isDead = true
                    target.removeFromParent()
                }


            case let .fixed(baseY):
                if target.dropHeight > 0 {
                    target.dropHeight = max(0, target.dropHeight - 1500 * dt)
                    if target.dropHeight == 0 && target.kind == .iceCreamMachine { machineLanded(target) }
                }
                let rattle = target.kind == .iceCreamMachine && target.dropHeight == 0 ? sin(target.age * 47) * 2 : 0
                target.position.y = baseY + target.dropHeight + rattle
            }
        }

        if isFever {
            let steady: Set<TargetKind> = [.ghostPepper, .customer, .iceCreamMachine, .unplugSwitch]
            for target in targets where !target.isDead && !steady.contains(target.kind) {
                let amp = Tuning.feverSwirl
                let swirl = CGVector(dx: cos(target.age * 5.3 + target.swirlPhase) * amp,
                                     dy: sin(target.age * 7.1 + target.swirlPhase) * amp * 0.7)
                target.position.x += swirl.dx
                target.position.y += swirl.dy
                target.appliedSwirl = swirl
            }
        }

        targets.removeAll { $0.isDead }
    }

    private func targetReachedCowgirl(_ target: Target) {
        guard !target.isDead else { return }
        if target.kind == .debris {
            debrisHitPatty(target)
            return
        }
        if target.kind == .ranch {
            ranchHitsLens(target)
            return
        }
        target.isDead = true

        let position = target.position
        splatDecal(at: CGPoint(x: position.x, y: groundY), style: .ketchup, scale: target.kind == .boss ? 2.2 : 1.0)
        burgerExplosion(target.kind, at: position, intensity: 0.6)
        target.run(.sequence([
            .group([.scale(by: 1.3, duration: 0.12), .fadeOut(withDuration: 0.12)]),
            .removeFromParent()
        ]))

        let cause: DeathCause
        switch target.kind {
        case .boss:
            cause = .boss
            bossBar.isHidden = true
            showBanner("TRAMPLED.", subtitle: nil, font: Fonts.deadpan, size: 40, color: .white, duration: 1.2)
            shake(20)
        case .doubleBacon:
            cause = .doubleBacon
            shake(12)
        default:
            cause = .classic
            shake(10)
        }
        loseLife(cause: cause)
    }

    // MARK: Input

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard isRunning, !isGameplayPaused else { return }

        for touch in touches {
            let scenePoint = touch.location(in: self)
            let dx = scenePoint.x - pauseButton.position.x
            let dy = scenePoint.y - pauseButton.position.y
            if dx * dx + dy * dy < 34 * 34 {
                if gameOverCountdown == nil { gameDelegate?.gameSceneDidRequestPause() }
                return
            }
            guard gameOverCountdown == nil else { return }
            if speakerActive {
                handleSpeakerTap(at: scenePoint)
                return
            }
            if isOnRanch(scenePoint) { continue }   // that's a scrub, not a shot
            fire(at: touch.location(in: world))
        }
    }

    // MARK: Shooting

    private func fire(at point: CGPoint) {
        guard realTime - lastShotTime >= weapon.cooldown else { return }
        lastShotTime = realTime

        if isClogged {
            // Nothing comes out but a sad little pffft.
            SoundManager.shared.play(.clogPfft, volume: 0.8, rate: Float.random(in: 0.85...1.2))
            Haptics.shared.tap()
            registerShake(power: motion.isAccelerometerAvailable ? Tuning.tapUnclogValue : 1)
            return
        }

        SoundManager.shared.play(weapon.sound, volume: 0.9, rate: weapon.soundRate)
        Haptics.shared.gunshot(weapon)

        applyPose(shooting: true)
        shootPoseRemaining = 0.16
        cowgirl.run(.sequence([.scaleY(to: 0.97, duration: 0.03), .scaleY(to: 1, duration: 0.08)]), withKey: "recoil")

        let muzzle = muzzlePoint
        muzzleFlash(at: muzzle)
        tracer(from: muzzle, to: point)
        shake(weapon.shake)

        if let struck = target(at: point) {
            hit(struck, at: point)
        } else {
            missed(at: point)
        }

        if weapon.canClog && elapsed > Tuning.noClogsBefore {
            shotsUntilClog -= 1
            if shotsUntilClog <= 0 { clog() }
        }
    }

    // MARK: Clogged condiment guns

    private func resetClogCounter() {
        let range = weapon.shotsBetweenClogs
        shotsUntilClog = weapon.canClog ? Int.random(in: range) : Int.max
    }

    private func clog() {
        guard !isClogged else { return }
        isClogged = true
        shakeProgress = 0
        lastShakeTime = -1

        if motion.isAccelerometerAvailable {
            motion.accelerometerUpdateInterval = 1.0 / 60.0
            motion.startAccelerometerUpdates()
            clogSubtitle.text = "SHAKE THE BOTTLE!"
        } else {
            clogSubtitle.text = "TAP LIKE YOU MEAN IT!"   // simulator / no motion sensor
        }

        if let asset = weapon.iconAsset {
            let texture = SpriteSystem.shared.texture(asset)
            clogBottle.texture = texture
            clogBottle.size = sized(texture, width: 70)
            clogBottle.isHidden = false
            clogTitle.position = CGPoint(x: 40, y: 34)
            clogSubtitle.position = CGPoint(x: 40, y: -4)
            clogMeter.position = CGPoint(x: 40, y: -40)
            clogBottle.position = CGPoint(x: -size.width * 0.32, y: 0)
        } else {
            clogBottle.isHidden = true
        }
        updateClogMeter()

        clogNode.isHidden = false
        clogNode.alpha = 1
        clogNode.setScale(0.6)
        clogNode.run(.scale(to: 1, duration: 0.12))
        let blink = SKAction.sequence([.fadeAlpha(to: 0.25, duration: 0.22), .fadeAlpha(to: 1, duration: 0.22)])
        clogTitle.run(.repeatForever(blink), withKey: "blink")

        SoundManager.shared.play(.clogPfft, volume: 1, rate: 0.8)
        Haptics.shared.warning()
        popup("pffft.", at: muzzlePoint, color: .white, size: 18)
    }

    /// Reads the accelerometer each frame while clogged. A sharp spike = one good shake.
    private func pollShake() {
        guard let a = motion.accelerometerData?.acceleration else { return }
        let magnitude = (a.x * a.x + a.y * a.y + a.z * a.z).squareRoot()
        if magnitude > Tuning.shakeThresholdG && realTime - lastShakeTime > 0.14 {
            lastShakeTime = realTime
            registerShake(power: 1)
        }
    }

    private func registerShake(power: CGFloat) {
        guard isClogged else { return }
        shakeProgress += power

        // Aggressive wet pffft-splat, buzz, and a wobbling bottle
        if power >= 1 {
            SoundManager.shared.play(.bottleShake, volume: 1, rate: Float.random(in: 0.8...1.3))
            Haptics.shared.splat()
            shake(5)
        }
        clogBottle.removeAction(forKey: "wiggle")
        clogBottle.run(.sequence([
            .rotate(toAngle: 0.35, duration: 0.05),
            .rotate(toAngle: -0.35, duration: 0.08),
            .rotate(toAngle: 0, duration: 0.05)
        ]), withKey: "wiggle")
        let color = weapon == .ketchupCannon ? ScenePalette.flame : ScenePalette.gold
        let drip = CGPoint(x: clogNode.position.x + clogBottle.position.x, y: clogNode.position.y + 30)
        spawnDebris(SpriteSystem.shared.fxTexture(.softDot), at: drip, count: power >= 1 ? 4 : 1,
                    width: size.width * 0.03, speed: 120...360, tint: color)

        updateClogMeter()
        if shakeProgress >= Tuning.shakesToUnclog { unclog() }
    }

    private func unclog() {
        isClogged = false
        motion.stopAccelerometerUpdates()
        clogTitle.removeAction(forKey: "blink")
        clogNode.run(.sequence([.fadeOut(withDuration: 0.15), .hide()]))

        // The glorious release: condiment everywhere.
        let style: SplatStyle = weapon == .mustardRepeater ? .mustard : .ketchup
        for _ in 0..<7 {
            splatDecal(at: CGPoint(x: size.width * CGFloat.random(in: 0.1...0.9),
                                   y: size.height * CGFloat.random(in: 0.25...0.85)),
                       style: style, scale: CGFloat.random(in: 1.0...1.8))
        }
        SoundManager.shared.play(.unclogSplat)
        Haptics.shared.bossHit()
        Haptics.shared.success()
        shake(16)
        showBanner("UNCLOGGED!", subtitle: nil, font: Fonts.western, size: 44, color: ScenePalette.gold, duration: 0.9)
        if Bool.random() { alvieSays("Alvie needs a towel.") }
        resetClogCounter()
    }

    private func clearClog() {
        isClogged = false
        shakeProgress = 0
        motion.stopAccelerometerUpdates()
        clogTitle.removeAction(forKey: "blink")
        clogNode.removeAllActions()
        clogNode.isHidden = true
        resetClogCounter()
    }

    private func updateClogMeter() {
        let total = Int(Tuning.shakesToUnclog)
        let filled = min(total, Int(shakeProgress))
        clogMeter.text = "SHAKE " + String(repeating: "●", count: filled) + String(repeating: "○", count: total - filled)
    }

    private func target(at point: CGPoint) -> Target? {
        var best: Target?
        var bestScore = CGFloat.greatestFiniteMagnitude
        for target in targets where !target.isDead {
            let dx = target.position.x - point.x
            let dy = target.position.y - point.y
            let distance = (dx * dx + dy * dy).squareRoot()
            let radius = target.baseRadius * abs(target.yScale) + Tuning.touchSlop
            guard distance <= radius else { continue }
            // Closest (relative to size) wins; nearer-to-camera breaks ties.
            var score = distance / radius - target.zPosition * 0.001
            if target.kind == .customer || target.kind == .iceCreamMachine { score += 1 }   // anything else in range wins
            if score < bestScore {
                bestScore = score
                best = target
            }
        }
        return best
    }

    private func spawnRevisionBurger() {
        let w = size.width
        let variant = Int.random(in: 1...3)
        let y = size.height * CGFloat.random(in: 0.48...0.75)
        let t = makeTarget(.classic, asset: .burgerClassic, width: w * 0.25, hp: 1, motion: .zip(speed: -w / 3, baseY: y, amplitude: 18, frequency: 5))
        t.revisionVariant = variant
        t.position = CGPoint(x: w + t.baseSize.width, y: y)
        let label = SKLabelNode(fontNamed: Fonts.deadpan)
        label.text = ["", "EXTRA PICKLE", "SLIDER BOX", "99¢ SPECIAL"][variant]
        label.fontSize = 13
        label.fontColor = .yellow
        label.position.y = t.baseSize.height * 0.55
        label.zPosition = 2
        t.addChild(label)
        add(t)
    }

    private func hit(_ target: Target, at point: CGPoint) {
        if target.revisionVariant == 1, Int(target.age * 2) % 2 == 0 {
            addScore(20, gold: 2, at: target.position)
            popup("PETTY CRIT!", at: point, color: .yellow, size: 24)
        } else if target.revisionVariant == 2 {
            target.isDead = true
            target.removeFromParent()
            popup("SLIDER STAMPEDE!", at: point, color: .yellow, size: 20)
            for i in 0..<3 {
                let y = target.position.y + CGFloat(i - 1) * 38
                let mini = makeTarget(.classic, asset: .burgerClassic, width: size.width * 0.14, hp: 1, motion: .zip(speed: (i == 0 ? -1 : 1) * size.width * 0.65, baseY: y, amplitude: 12, frequency: 8))
                mini.position = CGPoint(x: target.position.x, y: y)
                add(mini)
            }
            Haptics.shared.splat()
            return
        } else if target.revisionVariant == 3 {
            addScore(50, gold: 25, at: point)
            popup("JACKPOT!", at: point, color: .yellow, size: 24)
        }
        switch target.kind {
        case .salad:
            shotTheSalad(target)
        case .boss:
            damageBoss(target, at: point)
        case .doubleBacon where !target.isCracked:
            crack(target, at: point)
        case .ranch:
            shootRanch(target, at: point)
        case .customer:
            shotTheCustomer(target)
        case .iceCreamMachine:
            popup("IT'S BOLTED DOWN.", at: CGPoint(x: point.x, y: point.y + 30), color: .white, size: 15)
            SoundManager.shared.play(.spatulaClang, volume: 0.5, rate: 1.4)
            Haptics.shared.tap()
        case .unplugSwitch:
            unplugMachine(target)
        case .debris:
            swatDebris(target, at: point)
        case .classic, .doubleBacon, .curlyFry, .tumbleweed, .chili, .ghostPepper:
            destroy(target, at: point)
        }
    }

    private func missed(at point: CGPoint) {
        if streak >= 3 {
            popup("STREAK LOST", at: CGPoint(x: point.x, y: point.y + 20), color: UIColor(white: 1, alpha: 0.8), size: 16)
        }
        streak = 0
        updateHUD()
        spawnDebris(SpriteSystem.shared.fxTexture(.softDot), at: point, count: 6,
                    width: size.width * 0.05, speed: 60...170, tint: ScenePalette.dust)
    }

    private func knockBack(_ target: Target, amount: CGFloat) {
        switch target.motion {
        case .road:
            target.progress = max(0, target.progress - amount)
        case .lob:
            target.velocity.dy += amount * 3000
        case .zip, .patrol, .fixed:
            break
        }
    }

    private func crack(_ target: Target, at point: CGPoint) {
        target.isCracked = true
        target.hp -= 1

        let crack = SKSpriteNode(texture: SpriteSystem.shared.fxTexture(.crack))
        crack.size = CGSize(width: target.baseSize.width * 0.75, height: target.baseSize.height * 0.75)
        crack.zPosition = 1
        target.addChild(crack)
        target.color = UIColor(red: 1, green: 0.55, blue: 0.2, alpha: 1)
        target.colorBlendFactor = 0.25

        knockBack(target, amount: weapon.knockback)
        spawnDebris(SpriteSystem.shared.texture(.flyingCheese), at: point, count: 5,
                    width: size.width * 0.06, speed: 220...520)
        weaponSplat(at: point, scale: 0.6)

        popup("FOIL RIPPED!", at: CGPoint(x: target.position.x, y: target.position.y + 30), color: ScenePalette.gold, size: 18)
        SoundManager.shared.play(.burgerSplat, volume: 0.6, rate: 1.2)
        Haptics.shared.splat()
    }

    private func destroy(_ target: Target, at point: CGPoint) {
        target.isDead = true

        let multiplier = scoreMultiplier
        let reward = target.kind.reward
        addScore(reward.points * multiplier, gold: reward.gold, at: target.position)
        record(target.kind, points: reward.points * multiplier)
        streak += 1

        burgerExplosion(target.kind, at: target.position)
        weaponSplat(at: point, scale: 1)
        SoundManager.shared.play(.burgerSplat, volume: 0.9, rate: Float.random(in: 0.92...1.08))
        Haptics.shared.splat()

        if weapon == .goldenSpatula {
            // Massive knockback: the whole burger leaves the county.
            popup("CLANG!", at: CGPoint(x: point.x, y: point.y + 40), color: ScenePalette.silver, size: 28)
            let direction: CGFloat = point.x < size.width / 2 ? -1 : 1
            target.run(.sequence([
                .group([
                    .moveBy(x: direction * size.width, y: size.height * 0.5, duration: 0.55),
                    .rotate(byAngle: -direction * 10, duration: 0.55),
                    .fadeOut(withDuration: 0.55)
                ]),
                .removeFromParent()
            ]))
        } else {
            target.run(.sequence([
                .group([.scale(by: 1.25, duration: 0.07), .fadeOut(withDuration: 0.07)]),
                .removeFromParent()
            ]))
        }

        if target.kind == .ghostPepper {
            startFever()
        } else if target.kind == .chili {
            startHighNoon(spicy: true)
        } else {
            checkHighNoon()
        }
        updateHUD()
    }

    // MARK: Ranch on the lens

    private func shootRanch(_ target: Target, at point: CGPoint) {
        if target.progress < Tuning.ranchSafeProgress {
            // Still far away: it pops harmlessly in the distance.
            target.isDead = true
            let points = 10 * scoreMultiplier
            addScore(points, gold: 1, at: target.position)
            record(.ranch, points: points)
            burgerExplosion(.ranch, at: target.position, intensity: 0.5)
            popup("RANCH AVERTED.", at: CGPoint(x: target.position.x, y: target.position.y + 30),
                  color: ScenePalette.gold, size: 15)
            SoundManager.shared.play(.burgerSplat, volume: 0.5, rate: 1.3)
            Haptics.shared.splat()
            target.run(.sequence([.group([.scale(by: 1.3, duration: 0.08), .fadeOut(withDuration: 0.08)]),
                                  .removeFromParent()]))
            updateHUD()
        } else {
            ranchHitsLens(target)
        }
    }

    /// The packet bursts directly onto the "camera lens": thick ranch over half the screen.
    private func ranchHitsLens(_ target: Target) {
        target.isDead = true
        target.removeAllActions()
        target.run(.sequence([.group([.scale(by: 2.2, duration: 0.1), .fadeOut(withDuration: 0.1)]), .removeFromParent()]))
        streak = 0
        ranchOnLens += 1
        if isHighNoon { endHighNoon() }

        SoundManager.shared.play(.burgerSplat, volume: 1, rate: 0.55)
        Haptics.shared.warning()
        Haptics.shared.bossHit()
        shake(14)
        showBanner("RANCH ON THE LENS!", subtitle: "SCRUB IT OFF WITH YOUR THUMB!", font: Fonts.western, size: 30,
                   color: .white, duration: 1.6)
        alvieSays("Alvie is not cleaning that.")

        let leftSide = Bool.random()
        let texture = SpriteSystem.shared.fxTexture(.ranchSplat)
        for _ in 0..<5 {
            let glob = SKSpriteNode(texture: texture)
            glob.size = sized(texture, width: size.width * CGFloat.random(in: 0.55...0.85))
            let x = leftSide ? size.width * CGFloat.random(in: 0.05...0.45) : size.width * CGFloat.random(in: 0.55...0.95)
            glob.position = CGPoint(x: x, y: size.height * CGFloat.random(in: 0.2...0.85))
            glob.zRotation = CGFloat.random(in: 0..<(2 * .pi))
            glob.alpha = 0.97
            glob.setScale(0.25)
            ranchLayer.addChild(glob)
            glob.run(.sequence([
                .scale(to: 1, duration: 0.08),
                .moveBy(x: 0, y: -40, duration: Tuning.ranchGiveUpAfter),   // slow, gross drip
                .fadeOut(withDuration: 1),
                .removeFromParent()
            ]))
        }
        updateHUD()
    }

    /// Windshield-wiper your thumb across the ranch to clear it.
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard isRunning, !isGameplayPaused, !ranchLayer.children.isEmpty else { return }
        for touch in touches {
            let point = touch.location(in: self)
            let previous = touch.previousLocation(in: self)
            let distance = hypot(point.x - previous.x, point.y - previous.y)
            guard distance > 1 else { continue }

            var scrubbed = false
            for case let glob as SKSpriteNode in ranchLayer.children where glob.contains(point) && glob.alpha > 0.05 {
                glob.alpha -= distance / (glob.size.width * Tuning.ranchScrubEffort)
                scrubbed = true
                if glob.alpha <= 0.12 {
                    glob.removeAllActions()
                    glob.run(.sequence([.fadeOut(withDuration: 0.12), .removeFromParent()]))
                    glob.alpha = 0.05
                    Haptics.shared.tap()
                }
            }
            if scrubbed {
                ranchScrubDistance += distance
                if ranchScrubDistance > 70 {
                    ranchScrubDistance = 0
                    SoundManager.shared.play(.ranchWipe, volume: 0.7, rate: Float.random(in: 0.85...1.2))
                    spawnDebris(SpriteSystem.shared.fxTexture(.softDot), at: touch.location(in: world), count: 2,
                                width: size.width * 0.03, speed: 60...180, tint: ScenePalette.ranch)
                }
                if !ranchLayer.children.contains(where: { $0.alpha > 0.06 }) {
                    popup("LENS CLEAN.", at: CGPoint(x: size.width / 2, y: size.height * 0.55), color: ScenePalette.gold, size: 22)
                    Haptics.shared.success()
                }
            }
        }
    }

    private func isOnRanch(_ point: CGPoint) -> Bool {
        ranchLayer.children.contains { $0.alpha > 0.12 && $0.contains(point) }
    }

    private func shotTheSalad(_ target: Target) {
        target.isDead = true
        shotASalad = true
        saladsShot += 1
        alvieSays("Alvie saw that.")
        streak = 0
        if isHighNoon { endHighNoon() }

        SoundManager.shared.play(.saladFail)
        Haptics.shared.saladFail()
        flashVignette(strength: 1, hold: 0.5)
        showBanner("REALLY? A SALAD?", subtitle: nil, font: Fonts.deadpan, size: 32, color: .white, duration: 1.6)

        spawnDebris(SpriteSystem.shared.texture(.flyingLettuce), at: target.position, count: 6,
                    width: size.width * 0.08, speed: 120...320, tint: ScenePalette.sadGreen)

        // The salad wilts. Slowly. With dignity.
        target.removeAllActions()
        target.run(.sequence([
            .group([
                .scaleY(to: target.yScale * 0.55, duration: 0.5),
                .moveBy(x: 0, y: -40, duration: 0.5),
                .rotate(byAngle: 0.4, duration: 0.5),
                .fadeOut(withDuration: 0.6)
            ]),
            .removeFromParent()
        ]))

        loseLife(cause: .salad, quiet: true)
    }

    private func addScore(_ points: Int, gold: Int, at position: CGPoint) {
        score += points
        goldEarned += gold * (supersized ? Tuning.supersizeGoldMultiplier : 1)
        let multiplier = scoreMultiplier
        let text = multiplier > 1 ? "+\(points) x\(multiplier)" : "+\(points)"
        let color: UIColor = isFever ? ScenePalette.neon.randomElement() ?? ScenePalette.gold
            : (isHighNoon ? ScenePalette.gold : .white)
        popup(text, at: position, color: color, size: isFever ? 32 : 26)
        if gold > 0 {
            goldLabel.removeAction(forKey: "pulse")
            goldLabel.setScale(1)
            goldLabel.run(.sequence([.scale(to: 1.25, duration: 0.06), .scale(to: 1, duration: 0.12)]), withKey: "pulse")
        }
    }

    // MARK: Lives & game over

    private func loseLife(cause: DeathCause, quiet: Bool = false) {
        guard lives > 0, gameOverCountdown == nil else { return }
        lives -= 1
        lastDeathCause = cause
        streak = 0

        // The lost hat blows away in the wind.
        if lives < hatNodes.count, let ghost = hatNodes[lives].copy() as? SKSpriteNode {
            hud.addChild(ghost)
            ghost.run(.sequence([
                .group([
                    .moveBy(x: 60, y: 40, duration: 0.7),
                    .rotate(byAngle: -2.5, duration: 0.7),
                    .fadeOut(withDuration: 0.7)
                ]),
                .removeFromParent()
            ]))
        }

        if !quiet {
            flashVignette(strength: 0.7, hold: 0.25)
            Haptics.shared.warning()
        }
        shake(12)
        updateHUD()

        if lives <= 0 { triggerGameOver() }
    }

    private func triggerGameOver() {
        gameOverCountdown = 1.8
        highNoonRemaining = 0
        endFever(animated: true)
        clearClog()
        bossBar.isHidden = true
        setLetterbox(true, animated: true)

        for target in targets {
            target.isDead = true
            target.run(.sequence([.fadeOut(withDuration: 0.6), .removeFromParent()]))
        }
        targets.removeAll()

        cowgirl.run(.rotate(toAngle: .pi / 2 * 0.95, duration: 0.6, shortestUnitArc: true))
        showBanner("THE END.", subtitle: nil, font: Fonts.deadpan, size: 44, color: .white, duration: 1.4)
        updateHUD()
    }

    private func finishGameOver() {
        gameOverCountdown = nil
        isRunning = false
        setLetterbox(false, animated: true)
        hud.isHidden = true
        resetCowgirl()
        if !shotASalad && score >= Tuning.noSaladsBadgeScore {
            earn(.noSaladsAllowed, announce: false)
        }
        gameDelegate?.gameSceneDidEnd(score: score, goldEarned: goldEarned, epitaph: makeEpitaph(),
                                      newBadges: badgesThisRun, receipt: makeReceipt())
    }

    private func makeEpitaph() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm a"
        let time = formatter.string(from: Date())

        let specific: [String]
        switch lastDeathCause {
        case .doubleBacon:
            specific = ["Trampled by a Double Bacon Melt at \(time).",
                        "Two patties. Zero mercy."]
        case .classic:
            specific = ["Outdrawn by a sesame seed bun.",
                        "Flattened by a perfectly ordinary cheeseburger at \(time)."]
        case .boss:
            specific = ["The Manager's Special was, in fact, very special.",
                        "Trampled by a Triple-Decker at \(time). No refunds."]
        case .salad:
            specific = ["She died doing what she loved: refusing to eat a side salad.",
                        "Shot a salad. The desert does not forgive."]
        case .customer:
            specific = ["Asked to speak to the manager. The manager was Death.",
                        "Killed by a strongly worded receipt at \(time)."]
        case .unknown:
            specific = []
        }

        let generic = [
            "Trampled by a Double Bacon Melt at \(time).",
            "She died doing what she loved: refusing to eat a side salad.",
            "Outdrawn by a sesame seed bun.",
            "Too much cheddar. Not enough grit.",
            "The drive-thru claimed another soul.",
            "Hold the pickles. Hold the funeral.",
            "Survived by her horse, who is a vegetarian."
        ]

        if !specific.isEmpty, CGFloat.random(in: 0..<1) < 0.6, let line = specific.randomElement() {
            return line
        }
        return generic.randomElement() ?? "The drive-thru claimed another soul."
    }

    // MARK: HIGH NOON

    // MARK: Hot Sauce Hallucination

    private func startFever() {
        guard gameOverCountdown == nil else { return }
        let wasFever = isFever
        feverRemaining = Tuning.feverDuration
        streak = 0

        // FEVER-DREAM replaces HIGH NOON's letterbox and sepia.
        if isHighNoon {
            highNoonRemaining = 0
            setLetterbox(false, animated: true)
        }

        feverBackground.removeAction(forKey: "fade")
        feverBackground.run(.fadeAlpha(to: 1, duration: 0.35), withKey: "fade")

        fireBorder.removeAllActions()
        fireBorder.alpha = 1
        let flicker = SKAction.sequence([
            .group([.fadeAlpha(to: 0.7, duration: 0.08), .scale(to: 1.015, duration: 0.08)]),
            .group([.fadeAlpha(to: 1.0, duration: 0.1), .scale(to: 1.0, duration: 0.1)])
        ])
        fireBorder.run(.repeatForever(flicker), withKey: "flicker")

        if !wasFever {
            targets.filter { !$0.isDead }.forEach(applyLook)
            if let boss, !boss.isDead { applyLook(boss) }
            SoundManager.shared.play(.feverStart)
            SoundManager.shared.play(.highNoonWhistle, volume: 0.8, rate: 1.6)
            SoundManager.shared.setFeverMusic(true)
            alvieSays("Alvie has seen things.")
        }
        Haptics.shared.success()
        Haptics.shared.bossHit()
        shake(26)
        flashVignette(strength: 0.6, hold: 0.1)
        showBanner("FEVER-DREAM TIME!", subtitle: "x\(Tuning.feverMultiplier)!!", font: Fonts.western, size: 40,
                   color: ScenePalette.gold, duration: 1.8)
        updateHUD()
    }

    private func endFever(animated: Bool) {
        let wasFever = isFever
        feverRemaining = 0
        fireBorder.removeAllActions()
        feverBackground.removeAction(forKey: "fade")
        if animated {
            fireBorder.run(.fadeOut(withDuration: 0.4))
            feverBackground.run(.fadeAlpha(to: 0, duration: 0.6), withKey: "fade")
        } else {
            fireBorder.alpha = 0
            fireBorder.setScale(1)
            feverBackground.alpha = 0
        }
        SoundManager.shared.setFeverMusic(false)
        if wasFever {
            targets.filter { !$0.isDead }.forEach(applyLook)
            if let boss, !boss.isDead { applyLook(boss) }
        }
        updateHUD()
    }

    private func checkHighNoon() {
        guard !isHighNoon, streak >= Tuning.highNoonStreak else { return }
        startHighNoon(spicy: false)
    }

    /// Starts (or, for the chili, refreshes) HIGH NOON.
    private func startHighNoon(spicy: Bool) {
        guard gameOverCountdown == nil, !isFever else { return }
        streak = 0
        highNoonRemaining = Tuning.highNoonDuration
        setLetterbox(true, animated: true)
        SoundManager.shared.play(.highNoonWhistle)
        Haptics.shared.success()
        showBanner("HIGH NOON", subtitle: spicy ? "SPICY. 2X POINTS" : "2X POINTS",
                   font: Fonts.western, size: 52, color: ScenePalette.gold, duration: 1.6)
        updateHUD()
    }

    private func endHighNoon() {
        highNoonRemaining = 0
        if gameOverCountdown == nil { setLetterbox(false, animated: true) }
        updateHUD()
    }

    private func setLetterbox(_ shown: Bool, animated: Bool) {
        letterboxShown = shown
        let h = size.height
        let topY = shown ? h - topBar.size.height : h
        let bottomY = shown ? bottomBar.size.height : 0

        topBar.removeAction(forKey: "letterbox")
        bottomBar.removeAction(forKey: "letterbox")

        if animated {
            let top = SKAction.moveTo(y: topY, duration: 0.35)
            let bottom = SKAction.moveTo(y: bottomY, duration: 0.35)
            top.timingMode = .easeOut
            bottom.timingMode = .easeOut
            topBar.run(top, withKey: "letterbox")
            bottomBar.run(bottom, withKey: "letterbox")
        } else {
            topBar.position.y = topY
            bottomBar.position.y = bottomY
        }
    }

    // MARK: Boss wave

    private func updateBoss(_ dt: CGFloat) {
        switch bossPhase {
        case .none:
            guard !isMachineActive else { return }
            bossTimer += dt
            if bossTimer >= Tuning.bossInterval {
                bossTimer = 0
                supersized = false
                bossPhase = .warning(remaining: Tuning.bossWarningDuration)
                if nextWaveIsCustomer { announceCustomer() } else { announceBoss() }
            }
        case let .warning(remaining):
            let next = remaining - dt
            if next <= 0 {
                if nextWaveIsCustomer {
                    spawnCustomer()
                    bossPhase = .customer
                } else {
                    spawnBoss()
                    bossPhase = .active
                }
                nextWaveIsCustomer.toggle()
            } else {
                bossPhase = .warning(remaining: next)
            }
        case .active:
            if isBossAlive {
                updateBossBar()
            } else {
                bossPhase = .none
                bossBar.isHidden = true
                boss = nil
                pendingSpeaker = 1.8     // wave survived: the speaker crackles to life
            }
        case .customer:
            updateCustomer(dt)
        }
    }

    // MARK: Boss wave: The Angry Customer

    private func announceCustomer() {
        showBanner("SHE WANTS TO SPEAK\nTO THE MANAGER.", subtitle: "SHOOT WHAT SHE THROWS. NOT HER.",
                   font: Fonts.western, size: 26, color: .white, duration: Tuning.bossWarningDuration,
                   blink: true, band: ScenePalette.bloodRed)
        SoundManager.shared.play(.siren)
        Haptics.shared.warning()
        flashVignette(strength: 0.6, hold: 0.8)
    }

    private func spawnCustomer() {
        let w = size.width, h = size.height
        let width = min(w * 0.42, 230)
        let target = makeTarget(.customer, asset: .bossAngryCustomer, width: width, hp: 1,
                                motion: .patrol(baseY: h * 0.6))
        target.position = CGPoint(x: w + width * 0.6, y: h * 0.6)
        target.velocity = CGVector(dx: -w * 0.24, dy: 0)
        target.zPosition = 18
        add(target)
        customer = target

        customerThrowTotal = Tuning.customerThrows
        customerThrowsLeft = Tuning.customerThrows
        customerThrowTimer = 1.0
        customerLeaving = false
        complaintsThisWave = 0

        bossBarLabel.text = "ANGER LEVEL"
        complaintLabel.isHidden = false
        bossBar.isHidden = false
        updateAngerBar()
        shake(10)
    }

    private func updateCustomer(_ dt: CGFloat) {
        guard let customer, !customer.isDead else {
            finishCustomerWave()
            return
        }

        if !customerLeaving {
            customerThrowTimer -= dt
            if customerThrowTimer <= 0 && customerThrowsLeft > 0 {
                customerThrows(from: customer)
                customerThrowsLeft -= 1
                customerThrowTimer = CGFloat.random(in: 0.75...1.2)
            }
            let debrisInFlight = targets.contains { $0.kind == .debris && !$0.isDead }
            if customerThrowsLeft <= 0 && !debrisInFlight {
                // Out of things to throw. She storms off to write a review.
                customerLeaving = true
                customer.leaving = true
                customer.velocity.dx = size.width * 0.6
                showBanner("SHE LEFT A 1-STAR REVIEW.", subtitle: nil, font: Fonts.deadpan, size: 28,
                           color: .white, duration: 1.6)
            }
        }
        updateAngerBar()
    }

    private func customerThrows(from customer: Target) {
        let w = size.width
        let roll = CGFloat.random(in: 0..<1)
        let hand = CGPoint(x: customer.position.x - customer.baseSize.width * 0.3,
                           y: customer.position.y + customer.baseSize.height * 0.15)

        if roll < 0.25 {
            // Loose fries come in handfuls.
            for i in 0..<3 {
                lobDebris(.thrownFries, width: w * 0.1, from: hand, delayFactor: 1 + CGFloat(i) * 0.08)
            }
        } else if roll < 0.5 {
            lobDebris(.soggySalad, width: w * 0.2, from: hand)
        } else if roll < 0.7 {
            lobDebris(.thrownReceipt, width: w * 0.18, from: hand)
        } else if roll < 0.85 {
            lobDebris(.thrownBag, width: w * 0.13, from: hand)
        } else {
            lobDebris(.thrownRanchCup, width: w * 0.13, from: hand)
        }
        if Bool.random() {
            popup(["MANAGER!", "RUINED.", "UNACCEPTABLE.", "I HAVE A COUPON.", "I'M A REGULAR."].randomElement() ?? "MANAGER!",
                  at: CGPoint(x: customer.position.x, y: customer.position.y + customer.baseSize.height * 0.55),
                  color: .white, size: 15)
        }
    }

    /// Lobs one piece of debris on an arc that lands right on Patty.
    private func lobDebris(_ asset: GameAsset, width: CGFloat, from start: CGPoint, delayFactor: CGFloat = 1) {
        let gravity: CGFloat = 520
        let target = makeTarget(.debris, asset: asset, width: width, hp: 1, motion: .lob(gravity: gravity))
        target.lookAsset = asset
        let flightTime = CGFloat.random(in: 1.5...2.0) * delayFactor
        let landX = cowgirl.position.x + CGFloat.random(in: -size.width * 0.12...size.width * 0.12)
        target.velocity = CGVector(dx: (landX - start.x) / flightTime,
                                   dy: (groundY - start.y + 0.5 * gravity * flightTime * flightTime) / flightTime)
        target.position = start
        target.spin = CGFloat.random(in: -6...6)
        target.zPosition = 20
        add(target)
    }

    private func swatDebris(_ target: Target, at point: CGPoint) {
        target.isDead = true
        let reward = TargetKind.debris.reward
        addScore(reward.points * scoreMultiplier, gold: reward.gold, at: target.position)
        record(.debris, points: reward.points * scoreMultiplier)
        streak += 1
        burgerExplosion(.debris, at: target.position)
        weaponSplat(at: point, scale: 0.6)
        let line = target.lookAsset == .soggySalad
            ? "SALAD EXCEPTION."
            : (["DENIED.", "NO REFUNDS.", "RETURN TO SENDER.", "NOT TODAY."].randomElement() ?? "DENIED.")
        popup(line, at: CGPoint(x: target.position.x, y: target.position.y + 30), color: ScenePalette.gold, size: 15)
        SoundManager.shared.play(.burgerSplat, volume: 0.6, rate: 1.3)
        Haptics.shared.splat()
        target.run(.sequence([
            .group([.scale(by: 1.3, duration: 0.08), .fadeOut(withDuration: 0.08)]),
            .removeFromParent()
        ]))
        checkHighNoon()
        updateHUD()
    }

    private func debrisHitPatty(_ target: Target) {
        target.isDead = true
        burgerExplosion(.debris, at: target.position, intensity: 0.6)
        target.run(.sequence([.fadeOut(withDuration: 0.15), .removeFromParent()]))

        complaints += 1
        complaintsThisWave += 1
        complaintsTotal += 1
        streak = 0
        let landing: String
        switch target.lookAsset {
        case .thrownIceCream: landing = "BRAIN FREEZE."
        case .thrownBolt:     landing = "BONK."
        default:              landing = "COMPLAINT FILED."
        }
        popup(landing, at: CGPoint(x: cowgirl.position.x, y: groundY + 60), color: .white, size: 16)
        flashVignette(strength: 0.35, hold: 0.15)
        Haptics.shared.splat()
        shake(6)

        if complaints >= Tuning.complaintsPerHat {
            complaints = 0
            loseLife(cause: .customer)
        }
        updateAngerBar()
        updateHUD()
    }

    private func shotTheCustomer(_ target: Target) {
        score = max(0, score - Tuning.customerPenalty)
        customersShot += 1
        streak = 0
        customerThrowsLeft += 3          // she is now MORE upset
        customerThrowTotal += 3
        customerThrowTimer = 0.2

        target.removeAction(forKey: "flash")
        target.color = .red
        target.colorBlendFactor = 0.6
        target.run(.colorize(withColorBlendFactor: 0, duration: 0.3), withKey: "flash")

        showBanner("SHE'S A CUSTOMER.", subtitle: "-\(Tuning.customerPenalty). SHE'S CALLING CORPORATE.",
                   font: Fonts.deadpan, size: 30, color: .white, duration: 1.4)
        alvieSays("Alvie is filing a report.")
        SoundManager.shared.play(.saladFail)
        Haptics.shared.saladFail()
        flashVignette(strength: 0.8, hold: 0.3)
        updateHUD()
    }

    private func finishCustomerWave() {
        bossPhase = .none
        bossBar.isHidden = true
        complaintLabel.isHidden = true
        customer = nil
        customerLeaving = false

        let flawless = complaintsThisWave == 0
        let gold = Tuning.customerGold + (flawless ? Tuning.customerFlawlessGold : 0)
        addScore(300 * scoreMultiplier, gold: gold, at: CGPoint(x: size.width / 2, y: size.height * 0.5))
        record(.customer, points: 300 * scoreMultiplier)   // so the receipt adds up
        showBanner(flawless ? "FLAWLESS SERVICE." : "SHE'S GONE.", subtitle: "+\(gold) GREASY GOLD",
                   font: Fonts.deadpan, size: 34, color: ScenePalette.gold, duration: 1.6)
        if flawless {
            earn(.managersBadge)
            alvieSays("Alvie would like to speak to YOU.")
        }
        Haptics.shared.success()
        pendingSpeaker = 2.0
    }

    private func updateAngerBar() {
        let inFlight = targets.filter { $0.kind == .debris && !$0.isDead }.count
        let total = max(1, customerThrowTotal)
        bossBarFill.xScale = max(0, min(1, CGFloat(customerThrowsLeft + inFlight) / CGFloat(total)))
        let filled = String(repeating: "●", count: complaints)
        let empty = String(repeating: "○", count: max(0, Tuning.complaintsPerHat - complaints))
        complaintLabel.text = "COMPLAINT METER \(filled)\(empty)"
    }

    private func announceBoss() {
        showBanner("THE MANAGER'S SPECIAL\nAPPROACHES.", subtitle: "\(Tuning.bossHP) TAPS. NO SUBSTITUTIONS.",
                   font: Fonts.western, size: 28, color: .white, duration: Tuning.bossWarningDuration,
                   blink: true, band: ScenePalette.bloodRed)
        Haptics.shared.warning()
        flashVignette(strength: 0.5, hold: 0.8)
    }

    private func spawnBoss() {
        let w = size.width
        bossCount += 1
        let width = min(w * 0.8, 420)
        let duration = max(6.5, 10.5 - CGFloat(bossCount - 1) * 0.8)
        let target = makeTarget(.boss, asset: .bossTripleDecker, width: width, hp: Tuning.bossHP,
                                motion: .road(startX: vanishX, endX: w / 2, duration: duration))
        target.minScale = 0.42
        target.setScale(target.minScale)
        target.position = CGPoint(x: vanishX, y: horizonY)
        add(target)
        boss = target

        bossBarLabel.text = "THE MANAGER'S SPECIAL"
        complaintLabel.isHidden = true
        bossBar.isHidden = false
        updateBossBar()
        shake(8)
    }

    private func updateBossBar() {
        guard let boss else { return }
        bossBarFill.xScale = max(0, CGFloat(boss.hp) / CGFloat(boss.maxHP))
    }

    private func damageBoss(_ target: Target, at point: CGPoint) {
        target.hp -= 1
        score += 5 * scoreMultiplier
        earnedBy[.boss, default: 0] += 5 * scoreMultiplier   // hits count toward the boss line on the receipt

        target.removeAction(forKey: "flash")
        target.color = .white
        target.colorBlendFactor = 0.7
        target.run(.colorize(withColorBlendFactor: 0, duration: 0.15), withKey: "flash")

        knockBack(target, amount: weapon.knockback * 0.35)

        let art = SpriteSystem.shared
        spawnDebris(art.texture(.flyingCheese), at: point, count: 2, width: size.width * 0.06, speed: 250...550)
        spawnDebris(art.texture(.flyingLettuce), at: point, count: 1, width: size.width * 0.08, speed: 250...550)
        spawnDebris(art.fxTexture(.softDot), at: point, count: 3, width: size.width * 0.035, speed: 200...500, tint: ScenePalette.crumb)
        weaponSplat(at: point, scale: 0.5)

        SoundManager.shared.play(.burgerSplat, volume: 0.7, rate: Float.random(in: 0.85...1.1))
        Haptics.shared.bossHit()
        shake(weapon.shake + 3)

        if target.hp <= 0 {
            defeatBoss(target)
        } else {
            updateBossBar()
        }
        updateHUD()
    }

    private func defeatBoss(_ target: Target) {
        target.isDead = true
        let multiplier = scoreMultiplier
        let reward = TargetKind.boss.reward
        addScore(reward.points * multiplier, gold: reward.gold, at: target.position)
        record(.boss, points: reward.points * multiplier)
        streak += 3
        earn(.burgerBrawler)
        alvieSays("Alvie approves.")

        burgerExplosion(.boss, at: target.position)
        for i in 0..<3 {
            let offset = CGPoint(x: CGFloat.random(in: -60...60), y: CGFloat.random(in: -60...60))
            splatDecal(at: CGPoint(x: target.position.x + offset.x, y: target.position.y + offset.y),
                       style: i % 2 == 0 ? .ketchup : .mustard, scale: 1.6)
        }
        target.run(.sequence([
            .group([.scale(by: 1.4, duration: 0.18), .fadeOut(withDuration: 0.18)]),
            .removeFromParent()
        ]))

        showBanner("ORDER UP.", subtitle: "+\(reward.points * multiplier)  ·  +\(reward.gold) GREASY GOLD",
                   font: Fonts.deadpan, size: 44, color: ScenePalette.gold, duration: 1.4)
        SoundManager.shared.play(.burgerSplat, volume: 1, rate: 0.7)
        Haptics.shared.success()
        shake(22)
        bossBar.isHidden = true
        checkHighNoon()
    }

    // MARK: Effects

    private func shake(_ amount: CGFloat) {
        guard amount > 0 else { return }
        world.removeAction(forKey: "shake")
        var steps: [SKAction] = []
        for i in 0..<4 {
            let falloff = amount * (1 - CGFloat(i) * 0.2)
            steps.append(.move(to: CGPoint(x: CGFloat.random(in: -falloff...falloff),
                                           y: CGFloat.random(in: -falloff...falloff)), duration: 0.03))
        }
        steps.append(.move(to: .zero, duration: 0.04))
        world.run(.sequence(steps), withKey: "shake")
    }

    private func muzzleFlash(at point: CGPoint) {
        let texture = SpriteSystem.shared.texture(.muzzleFlash)
        let flash = SKSpriteNode(texture: texture)
        flash.size = sized(texture, width: size.width * 0.16 * weapon.flashScale)
        flash.position = point
        flash.zPosition = 20
        flash.color = weapon.flashColor
        flash.colorBlendFactor = 0.65
        flash.blendMode = .add
        flash.zRotation = CGFloat.random(in: 0..<(2 * .pi))
        flash.setScale(0.5)
        fxLayer.addChild(flash)
        flash.run(.sequence([
            .group([.scale(to: 1.15, duration: 0.05), .fadeOut(withDuration: 0.09)]),
            .removeFromParent()
        ]))
    }

    private func tracer(from start: CGPoint, to end: CGPoint) {
        let path = CGMutablePath()
        path.move(to: start)
        path.addLine(to: end)
        let line = SKShapeNode(path: path)
        line.strokeColor = isFever ? (ScenePalette.neon.randomElement() ?? weapon.flashColor) : weapon.flashColor
        line.lineCap = .round
        switch weapon {
        case .ketchupCannon: line.lineWidth = 6
        case .goldenSpatula: line.lineWidth = 8
        default:             line.lineWidth = 2.5
        }
        line.alpha = 0.85
        line.zPosition = 15
        fxLayer.addChild(line)
        line.run(.sequence([.fadeOut(withDuration: 0.09), .removeFromParent()]))
    }

    private func weaponSplat(at point: CGPoint, scale: CGFloat) {
        if isFever {
            // Neon sparks and rainbow condiments.
            let dot = SpriteSystem.shared.fxTexture(.softDot)
            for color in ScenePalette.neon {
                spawnDebris(dot, at: point, count: 3, width: size.width * 0.035, speed: 250...800, tint: color)
            }
            for _ in 0..<3 {
                let spread: CGFloat = 50
                splatDecal(at: CGPoint(x: point.x + CGFloat.random(in: -spread...spread),
                                       y: point.y + CGFloat.random(in: -spread...spread)),
                           style: Bool.random() ? .ketchup : .mustard, scale: 0.7 * scale,
                           tint: ScenePalette.neon.randomElement())
            }
            return
        }
        if weapon == .goldenSpatula {
            spawnDebris(SpriteSystem.shared.fxTexture(.softDot), at: point, count: 8,
                        width: size.width * 0.03, speed: 300...700, tint: ScenePalette.silver)
            return
        }
        splatDecal(at: point, style: weapon.splat, scale: weapon.splatScale * scale)
        for _ in 0..<weapon.extraSplats {
            let spread = 46 * weapon.splatScale
            splatDecal(at: CGPoint(x: point.x + CGFloat.random(in: -spread...spread),
                                   y: point.y + CGFloat.random(in: -spread...spread)),
                       style: weapon.splat, scale: weapon.splatScale * scale * 0.55)
        }
    }

    private func splatDecal(at point: CGPoint, style: SplatStyle, scale: CGFloat, tint: UIColor? = nil) {
        let asset: GameAsset
        switch style {
        case .ketchup: asset = .splatKetchup
        case .mustard: asset = .splatMustard
        case .none:    return
        }
        guard scale > 0 else { return }
        let texture = SpriteSystem.shared.texture(asset)
        let splat = SKSpriteNode(texture: texture)
        splat.size = sized(texture, width: size.width * 0.2 * scale)
        splat.position = point
        splat.zRotation = CGFloat.random(in: 0..<(2 * .pi))
        splat.zPosition = -5
        splat.alpha = 0.92
        if let tint {
            splat.color = tint
            splat.colorBlendFactor = 0.85
            splat.blendMode = .add
        }
        splat.setScale(0.35)
        fxLayer.addChild(splat)
        splat.run(.sequence([
            .scale(to: 1, duration: 0.07),
            .wait(forDuration: 0.7),
            .fadeOut(withDuration: 0.8),
            .removeFromParent()
        ]))
    }

    private func burgerExplosion(_ kind: TargetKind, at point: CGPoint, intensity: CGFloat = 1) {
        let art = SpriteSystem.shared
        let w = size.width
        let dot = art.fxTexture(.softDot)
        func n(_ count: Int) -> Int { max(1, Int(CGFloat(count) * intensity)) }

        switch kind {
        case .classic:
            spawnDebris(art.texture(.flyingLettuce), at: point, count: n(4), width: w * 0.09, speed: 250...650)
            spawnDebris(art.texture(.flyingPickle), at: point, count: n(3), width: w * 0.06, speed: 250...650)
            spawnDebris(art.texture(.flyingCheese), at: point, count: n(3), width: w * 0.06, speed: 250...650)
            spawnDebris(dot, at: point, count: n(5), width: w * 0.035, speed: 200...550, tint: ScenePalette.crumb)
        case .doubleBacon:
            spawnDebris(art.texture(.flyingLettuce), at: point, count: n(4), width: w * 0.09, speed: 250...700)
            spawnDebris(art.texture(.flyingPickle), at: point, count: n(3), width: w * 0.06, speed: 250...700)
            spawnDebris(art.texture(.flyingCheese), at: point, count: n(6), width: w * 0.065, speed: 250...700)
            spawnDebris(dot, at: point, count: n(6), width: w * 0.035, speed: 200...600, tint: ScenePalette.crumb)
            spawnDebris(dot, at: point, count: n(5), width: w * 0.04, speed: 200...600, tint: ScenePalette.bacon)
        case .curlyFry:
            spawnDebris(dot, at: point, count: n(16), width: w * 0.04, speed: 150...600, tint: ScenePalette.gold)
        case .boss:
            spawnDebris(art.texture(.flyingLettuce), at: point, count: n(12), width: w * 0.11, speed: 350...950)
            spawnDebris(art.texture(.flyingPickle), at: point, count: n(10), width: w * 0.07, speed: 350...950)
            spawnDebris(art.texture(.flyingCheese), at: point, count: n(14), width: w * 0.08, speed: 350...950)
            spawnDebris(dot, at: point, count: n(16), width: w * 0.045, speed: 300...900, tint: ScenePalette.crumb)
        case .salad:
            spawnDebris(art.texture(.flyingLettuce), at: point, count: n(6), width: w * 0.08, speed: 120...320, tint: ScenePalette.sadGreen)
        case .tumbleweed:
            spawnDebris(dot, at: point, count: n(14), width: w * 0.035, speed: 150...550, tint: ScenePalette.twig)
            spawnDebris(dot, at: point, count: n(8), width: w * 0.05, speed: 60...200, tint: ScenePalette.dust)
        case .ranch:
            spawnDebris(dot, at: point, count: n(12), width: w * 0.05, speed: 200...600, tint: ScenePalette.ranch)
        case .chili:
            spawnDebris(dot, at: point, count: n(18), width: w * 0.04, speed: 200...700, tint: ScenePalette.gold)
            spawnDebris(dot, at: point, count: n(8), width: w * 0.04, speed: 200...700, tint: ScenePalette.flame)
        case .ghostPepper:
            spawnDebris(dot, at: point, count: n(24), width: w * 0.05, speed: 300...900, tint: ScenePalette.flame)
            for color in ScenePalette.neon {
                spawnDebris(dot, at: point, count: n(4), width: w * 0.04, speed: 300...900, tint: color)
            }
        case .debris:
            spawnDebris(dot, at: point, count: n(8), width: w * 0.035, speed: 150...500, tint: ScenePalette.paper)
        case .iceCreamMachine:
            spawnDebris(art.texture(.thrownBolt), at: point, count: n(10), width: w * 0.06, speed: 300...800)
            spawnDebris(dot, at: point, count: n(14), width: w * 0.05, speed: 200...700, tint: ScenePalette.paper)
        case .unplugSwitch:
            spawnDebris(dot, at: point, count: n(14), width: w * 0.03, speed: 200...600, tint: ScenePalette.gold)
        case .customer:
            break
        }
    }

    private func spawnDebris(_ texture: SKTexture, at point: CGPoint, count: Int, width: CGFloat,
                             speed: ClosedRange<CGFloat>, tint: UIColor? = nil) {
        let budget = max(0, 180 - debris.count)
        for _ in 0..<min(count, budget) {
            let node = SKSpriteNode(texture: texture)
            node.size = sized(texture, width: width * CGFloat.random(in: 0.7...1.2))
            node.position = point
            node.zPosition = CGFloat.random(in: 0...5)
            node.zRotation = CGFloat.random(in: 0..<(2 * .pi))
            if let tint {
                node.color = tint
                node.colorBlendFactor = 0.85
            }
            fxLayer.addChild(node)

            let angle = CGFloat.random(in: 0.1 * .pi...0.9 * .pi)   // mostly upward
            let magnitude = CGFloat.random(in: speed)
            debris.append(Debris(node: node,
                                 velocity: CGVector(dx: cos(angle) * magnitude, dy: sin(angle) * magnitude),
                                 spin: CGFloat.random(in: -10...10),
                                 life: CGFloat.random(in: 0.8...1.3)))
        }
    }

    private func updateDebris(_ dt: CGFloat) {
        var i = 0
        while i < debris.count {
            var piece = debris[i]
            piece.life -= dt
            if piece.life <= 0 {
                piece.node.removeFromParent()
                debris.swapAt(i, debris.count - 1)
                debris.removeLast()
                continue
            }
            piece.velocity.dy -= 1100 * dt
            piece.node.position.x += piece.velocity.dx * dt
            piece.node.position.y += piece.velocity.dy * dt
            piece.node.zRotation += piece.spin * dt
            piece.node.alpha = min(1, piece.life / 0.35)
            debris[i] = piece
            i += 1
        }
    }

    private func flashVignette(strength: CGFloat, hold: TimeInterval) {
        vignette.removeAllActions()
        vignette.alpha = strength
        vignette.run(.sequence([.wait(forDuration: hold), .fadeOut(withDuration: 0.5)]))
    }

    private func popup(_ text: String, at point: CGPoint, color: UIColor, size fontSize: CGFloat) {
        let label = ShadowLabel(font: Fonts.western, size: fontSize, color: color)
        label.text = text
        label.position = point
        label.zPosition = 30
        label.setScale(0.6)
        fxLayer.addChild(label)
        label.run(.sequence([
            .group([
                .sequence([.scale(to: 1.08, duration: 0.1), .scale(to: 1, duration: 0.08)]),
                .moveBy(x: 0, y: 64, duration: 0.8),
                .sequence([.wait(forDuration: 0.45), .fadeOut(withDuration: 0.35)])
            ]),
            .removeFromParent()
        ]))
    }

    private func showBanner(_ title: String, subtitle: String?, font: String, size fontSize: CGFloat,
                            color: UIColor, duration: CGFloat, blink: Bool = false, band: UIColor? = nil) {
        let w = size.width
        let node = SKNode()
        node.position = CGPoint(x: w / 2, y: size.height * 0.6)

        let lineCount = CGFloat(title.components(separatedBy: "\n").count)
        if let band {
            let height = fontSize * 1.3 * lineCount + (subtitle == nil ? 40 : 70)
            let strip = SKSpriteNode(color: band, size: CGSize(width: w, height: height))
            strip.alpha = 0.88
            strip.position = CGPoint(x: 0, y: subtitle == nil ? 0 : -10)
            strip.zPosition = -1
            node.addChild(strip)
        }

        let titleLabel = ShadowLabel(font: font, size: fontSize, color: color)
        titleLabel.text = title
        titleLabel.setMultiline(maxWidth: w - 32)
        titleLabel.position = CGPoint(x: 0, y: subtitle == nil ? 0 : 14)
        node.addChild(titleLabel)

        if let subtitle {
            let sub = ShadowLabel(font: Fonts.deadpan, size: 17, color: .white)
            sub.text = subtitle
            sub.position = CGPoint(x: 0, y: -fontSize * 0.65 * lineCount - 14)
            node.addChild(sub)
        }

        node.alpha = 0
        node.setScale(0.7)
        bannerLayer.addChild(node)

        var steps: [SKAction] = [.group([.fadeIn(withDuration: 0.15), .scale(to: 1, duration: 0.15)])]
        if blink {
            let pulse = SKAction.sequence([.fadeAlpha(to: 0.35, duration: 0.18), .fadeAlpha(to: 1, duration: 0.18)])
            steps.append(.repeat(pulse, count: max(1, Int(duration / 0.36))))
        } else {
            steps.append(.wait(forDuration: TimeInterval(duration)))
        }
        steps.append(.fadeOut(withDuration: 0.25))
        steps.append(.removeFromParent())
        node.run(.sequence(steps))
    }

    // MARK: Death receipt

    private func record(_ kind: TargetKind, points: Int) {
        kills[kind, default: 0] += 1
        earnedBy[kind, default: 0] += points
    }

    private func makeReceipt() -> [ReceiptLine] {
        let menu: [(TargetKind, String)] = [
            (.classic, "Classic Burgers"),
            (.doubleBacon, "Double Bacon Melts"),
            (.curlyFry, "Curly Fries"),
            (.boss, "Manager's Specials"),
            (.tumbleweed, "Feral Tumbleweeds"),
            (.chili, "Winged Chilis"),
            (.ghostPepper, "Ghost Peppers"),
            (.debris, "Thrown Items Returned"),
            (.ranch, "Ranch Averted"),
            (.unplugSwitch, "Ice Cream Machines Unplugged"),
            (.customer, "Angry Customers Survived")
        ]
        var lines: [ReceiptLine] = []
        for (kind, name) in menu {
            guard let count = kills[kind], count > 0 else { continue }
            lines.append(ReceiptLine(quantity: count, item: name, price: "$\(earnedBy[kind] ?? 0)"))
        }
        if kills[.boss] == nil, let hits = earnedBy[.boss], hits > 0 {
            lines.append(ReceiptLine(quantity: 1, item: "Triple-Decker (Escaped)", price: "$\(hits)"))
        }
        if ranchOnLens > 0 {
            lines.append(ReceiptLine(quantity: ranchOnLens, item: "Ranch To The Face", price: "MESSY"))
        }
        if customersShot > 0 {
            lines.append(ReceiptLine(quantity: customersShot, item: "Customers Shot",
                                     price: "-$\(customersShot * Tuning.customerPenalty)"))
        }
        if complaintsTotal > 0 {
            lines.append(ReceiptLine(quantity: complaintsTotal, item: "Complaints Filed", price: "NOTED"))
        }
        if saladsShot > 0 {
            lines.append(ReceiptLine(quantity: saladsShot, item: saladsShot == 1 ? "Side Salad Shot" : "Side Salads Shot",
                                     price: lastDeathCause == .salad ? "FATAL" : "-\(saladsShot) HAT",
                                     isFatal: lastDeathCause == .salad))
        }
        switch lastDeathCause {
        case .classic:     lines.append(ReceiptLine(quantity: 1, item: "Trampled By Burger", price: "FATAL", isFatal: true))
        case .doubleBacon: lines.append(ReceiptLine(quantity: 1, item: "Trampled By Bacon", price: "FATAL", isFatal: true))
        case .boss:        lines.append(ReceiptLine(quantity: 1, item: "Triple-Decker Trample", price: "FATAL", isFatal: true))
        case .customer:    lines.append(ReceiptLine(quantity: 1, item: "Death By Complaint", price: "FATAL", isFatal: true))
        case .salad, .unknown: break
        }
        if lines.isEmpty {
            lines.append(ReceiptLine(quantity: 0, item: "Burgers Shot", price: "$0"))
        }
        return lines
    }

    // MARK: Broken ice cream machine

    private func updateIceCreamMachine(_ dt: CGFloat) {
        if !isMachineActive {
            guard case .none = bossPhase, !isFever, elapsed >= nextIceCreamAt else { return }
            startIceCreamEvent()
            return
        }
        guard let machine, machine.dropHeight == 0 else { return }

        machineLife += dt
        machineSprayTimer -= dt
        machineSmokeTimer -= dt

        // Violent spraying: melted ice cream and loose bolts, aimed at Patty
        if machineSprayTimer <= 0 {
            machineSprayTimer = CGFloat.random(in: 0.4...0.65)
            let nozzle = CGPoint(x: machine.position.x, y: machine.position.y - machine.baseSize.height * 0.1)
            if CGFloat.random(in: 0..<1) < 0.65 {
                lobDebris(.thrownIceCream, width: size.width * 0.13, from: nozzle)
            } else {
                lobDebris(.thrownBolt, width: size.width * 0.07, from: nozzle)
            }
            SoundManager.shared.play(.machineSpark, volume: 0.6, rate: Float.random(in: 0.8...1.3))
        }

        // Smoke and sparks
        if machineSmokeTimer <= 0 {
            machineSmokeTimer = 0.12
            let top = CGPoint(x: machine.position.x + CGFloat.random(in: -20...20),
                              y: machine.position.y + machine.baseSize.height * 0.45)
            let puff = SKSpriteNode(texture: SpriteSystem.shared.fxTexture(.softDot))
            puff.size = CGSize(width: 26, height: 26)
            puff.color = UIColor(white: 0.25, alpha: 1)
            puff.colorBlendFactor = 1
            puff.alpha = 0.7
            puff.position = top
            puff.zPosition = 25
            fxLayer.addChild(puff)
            puff.run(.sequence([
                .group([.moveBy(x: CGFloat.random(in: -20...20), y: 90, duration: 1.2),
                        .scale(to: 3, duration: 1.2), .fadeOut(withDuration: 1.2)]),
                .removeFromParent()
            ]))
            if Bool.random() {
                spawnDebris(SpriteSystem.shared.fxTexture(.softDot), at: top, count: 3,
                            width: size.width * 0.02, speed: 150...420, tint: ScenePalette.gold)
            }
        }

        if machineLife >= Tuning.iceCreamMaxLife {
            machineGivesUp(machine)
        }
    }

    private func startIceCreamEvent() {
        let w = size.width
        showBanner("CRITICAL ERROR:\nICE CREAM MACHINE BROKEN.", subtitle: "SHOOT THE RED UNPLUG SWITCH!",
                   font: Fonts.western, size: 24, color: .white, duration: 2.2, blink: true, band: ScenePalette.bloodRed)
        SoundManager.shared.play(.siren)
        Haptics.shared.warning()

        let width = min(w * 0.34, 180)
        let baseY = groundY + (horizonY - groundY) * 0.65
        let x = w * CGFloat.random(in: 0.3...0.7)
        let body = makeTarget(.iceCreamMachine, asset: .iceCreamMachine, width: width, hp: 1, motion: .fixed(baseY: baseY))
        body.dropHeight = size.height
        body.position = CGPoint(x: x, y: baseY + body.dropHeight)
        body.zPosition = 16
        add(body)
        machine = body

        let switchWidth = width * 0.3
        let switchOffset = CGPoint(x: width * 0.5, y: body.baseSize.height * 0.05)
        let plug = makeTarget(.unplugSwitch, asset: .unplugSwitch, width: switchWidth, hp: 1,
                              motion: .fixed(baseY: baseY + switchOffset.y))
        plug.dropHeight = size.height
        plug.position = CGPoint(x: x + switchOffset.x, y: baseY + switchOffset.y + plug.dropHeight)
        plug.zPosition = 17
        add(plug)
        machineSwitch = plug
        let glow = SKAction.sequence([.scale(to: 1.25, duration: 0.25), .scale(to: 1.0, duration: 0.25)])
        plug.run(.repeatForever(glow), withKey: "glow")

        machineLife = 0
        machineSprayTimer = 0.8
        machineSmokeTimer = 0
        nextIceCreamAt = elapsed + CGFloat.random(in: Tuning.iceCreamGap)
    }

    private func machineLanded(_ machine: Target) {
        shake(18)
        Haptics.shared.bossHit()
        SoundManager.shared.play(.spatulaClang, volume: 1, rate: 0.6)
        spawnDebris(SpriteSystem.shared.fxTexture(.softDot), at: CGPoint(x: machine.position.x, y: machine.position.y - machine.baseSize.height * 0.45),
                    count: 10, width: size.width * 0.06, speed: 60...220, tint: ScenePalette.dust)
    }

    private func unplugMachine(_ plug: Target) {
        guard let machine else { return }
        plug.isDead = true
        plug.removeAllActions()
        plug.run(.sequence([.fadeOut(withDuration: 0.15), .removeFromParent()]))

        let reward = TargetKind.unplugSwitch.reward
        addScore(reward.points * scoreMultiplier, gold: reward.gold, at: machine.position)
        record(.unplugSwitch, points: reward.points * scoreMultiplier)
        streak += 1

        machine.isDead = true
        machine.run(.sequence([
            .colorize(with: UIColor(white: 0.2, alpha: 1), colorBlendFactor: 0.6, duration: 0.3),
            .wait(forDuration: 0.6),
            .group([.fadeOut(withDuration: 0.6), .moveBy(x: 0, y: -30, duration: 0.6)]),
            .removeFromParent()
        ]))
        burgerExplosion(.unplugSwitch, at: plug.position)
        showBanner("MACHINE UNPLUGGED.", subtitle: "SERVICE RESUMES IN 6–8 BUSINESS DAYS.", font: Fonts.deadpan,
                   size: 30, color: ScenePalette.gold, duration: 1.6)
        SoundManager.shared.play(.unplug)
        Haptics.shared.success()
        alvieSays("Alvie misses the soft serve.")
        checkHighNoon()
        updateHUD()
    }

    private func machineGivesUp(_ machine: Target) {
        machine.isDead = true
        machineSwitch?.isDead = true
        machineSwitch?.run(.sequence([.fadeOut(withDuration: 0.2), .removeFromParent()]))
        burgerExplosion(.iceCreamMachine, at: machine.position)
        machine.run(.sequence([.group([.scale(by: 1.3, duration: 0.15), .fadeOut(withDuration: 0.15)]), .removeFromParent()]))
        showBanner("THE MACHINE GAVE UP.", subtitle: "NO SOFT SERVE TODAY.", font: Fonts.deadpan, size: 30,
                   color: .white, duration: 1.4)
        shake(16)
    }

    // MARK: Drive-thru speaker gamble

    private func showSpeaker() {
        guard isRunning, gameOverCountdown == nil else { return }
        speakerActive = true
        let w = size.width, h = size.height
        speakerNode.removeAllActions()
        speakerNode.removeAllChildren()
        speakerNode.removeFromParent()
        speakerNode.alpha = 1
        speakerNode.zPosition = 40
        hud.addChild(speakerNode)

        let dim = SKSpriteNode(color: UIColor(white: 0, alpha: 0.6), size: size)
        dim.position = CGPoint(x: w / 2, y: h / 2)
        speakerNode.addChild(dim)

        let texture = SpriteSystem.shared.texture(.driveThruSpeaker)
        let box = SKSpriteNode(texture: texture)
        box.size = sized(texture, width: min(w * 0.42, 210))
        box.position = CGPoint(x: w / 2, y: h * 0.6)
        speakerNode.addChild(box)
        box.run(.repeatForever(.sequence([.rotate(toAngle: 0.02, duration: 0.07), .rotate(toAngle: -0.02, duration: 0.07)])))

        let question = ShadowLabel(font: Fonts.deadpan, size: 21, color: .white)
        question.text = "*kssshh* Would you like to\nSupersize your next wave? *krrk*"
        question.setMultiline(maxWidth: w - 40)
        question.position = CGPoint(x: w / 2, y: h * 0.37)
        speakerNode.addChild(question)
        // Distorted, crackling delivery
        question.run(.repeatForever(.sequence([
            .moveBy(x: 2, y: 0, duration: 0.04), .moveBy(x: -3, y: 1, duration: 0.04),
            .moveBy(x: 1, y: -1, duration: 0.04), .fadeAlpha(to: 0.6, duration: 0.03), .fadeAlpha(to: 1, duration: 0.05)
        ])))

        let fine = ShadowLabel(font: Fonts.deadpan, size: 13, color: UIColor(white: 1, alpha: 0.8))
        fine.text = "YES: 2X burgers, faster, 3X Greasy Gold.   NO: ...fine."
        fine.setMultiline(maxWidth: w - 40)
        fine.position = CGPoint(x: w / 2, y: h * 0.29)
        speakerNode.addChild(fine)

        for (button, title, fill, x) in [(speakerYes, "YES", ScenePalette.gold, w / 2 - 78),
                                         (speakerNo, "NO", UIColor(red: 0.42, green: 0.24, blue: 0.12, alpha: 1), w / 2 + 78)] {
            button.removeAllChildren()
            button.fillColor = fill
            button.strokeColor = UIColor(red: 0.2, green: 0.11, blue: 0.05, alpha: 1)
            button.lineWidth = 3
            button.position = CGPoint(x: x, y: h * 0.2)
            let label = SKLabelNode(fontNamed: Fonts.western)
            label.text = title
            label.fontSize = 28
            label.fontColor = title == "YES" ? UIColor(red: 0.2, green: 0.11, blue: 0.05, alpha: 1) : .white
            label.verticalAlignmentMode = .center
            label.zPosition = 1
            button.addChild(label)
            speakerNode.addChild(button)
        }

        SoundManager.shared.play(.speakerCrackle)
        Haptics.shared.tap()
    }

    private func handleSpeakerTap(at point: CGPoint) {
        if speakerYes.contains(point) {
            chooseSupersize(true)
        } else if speakerNo.contains(point) {
            chooseSupersize(false)
        }
    }

    private func chooseSupersize(_ yes: Bool) {
        speakerActive = false
        speakerNode.run(.sequence([.fadeOut(withDuration: 0.2), .removeFromParent()]))
        if yes {
            supersized = true
            showBanner("SUPERSIZED.", subtitle: "2X BURGERS · FASTER · 3X GREASY GOLD", font: Fonts.western,
                       size: 40, color: ScenePalette.gold, duration: 1.5)
            SoundManager.shared.play(.speakerCrackle, rate: 1.3)
            Haptics.shared.success()
        } else {
            showBanner("*sigh* \"Suit yourself.\"", subtitle: nil, font: Fonts.deadpan, size: 28,
                       color: .white, duration: 1.6)
            SoundManager.shared.play(.speakerSigh)
            Haptics.shared.warning()
            offendedSaladsLeft = Tuning.offendedSalads
            offendedTimer = 1.2
        }
        updateHUD()
    }

    private func updateOffendedSalads(_ dt: CGFloat) {
        guard offendedSaladsLeft > 0 else { return }
        offendedTimer -= dt
        guard offendedTimer <= 0 else { return }
        offendedTimer = 0.55
        offendedSaladsLeft -= 1

        // Angry, offended salads that pace in front of you to block your shots.
        let w = size.width
        let fromLeft = Bool.random()
        let width = w * 0.24
        let baseY = groundY + (horizonY - groundY) * CGFloat.random(in: 0.55...1.2)
        let salad = makeTarget(.salad, asset: .soggySalad, width: width, hp: 1, motion: .patrol(baseY: baseY))
        salad.position = CGPoint(x: fromLeft ? -width : w + width, y: baseY)
        salad.velocity = CGVector(dx: w * CGFloat.random(in: 0.18...0.3) * (fromLeft ? 1 : -1), dy: 0)
        salad.color = UIColor(red: 1, green: 0.2, blue: 0.15, alpha: 1)
        salad.colorBlendFactor = 0.3
        salad.zPosition = 19
        add(salad)
        popup(["HMPH.", "RUDE.", "WE'RE HEALTHY.", "WOW. OKAY."].randomElement() ?? "HMPH.",
              at: CGPoint(x: fromLeft ? width : w - width, y: baseY + 40), color: .white, size: 14)
    }

    // MARK: Set 2 helpers

    /// Unlocks a badge (first time only) and, mid-run, shows it off.
    private func earn(_ badge: Badge, announce: Bool = true) {
        guard GameData.shared.unlock(badge) else { return }
        badgesThisRun.append(badge)
        guard announce else { return }

        let texture = SpriteSystem.shared.texture(badge.asset)
        let toast = SKNode()
        toast.position = CGPoint(x: size.width / 2, y: size.height * 0.36)
        let icon = SKSpriteNode(texture: texture)
        icon.size = sized(texture, width: min(size.width * 0.3, 130))
        toast.addChild(icon)
        let title = ShadowLabel(font: Fonts.western, size: 18, color: ScenePalette.gold)
        title.text = "BADGE: \(badge.title.uppercased())"
        title.position = CGPoint(x: 0, y: -icon.size.height / 2 - 18)
        toast.addChild(title)
        toast.setScale(0.4)
        toast.alpha = 0
        bannerLayer.addChild(toast)
        toast.run(.sequence([
            .group([.fadeIn(withDuration: 0.2), .scale(to: 1, duration: 0.2)]),
            .wait(forDuration: 1.6),
            .group([.fadeOut(withDuration: 0.4), .moveBy(x: 0, y: 40, duration: 0.4)]),
            .removeFromParent()
        ]))
        Haptics.shared.success()
    }

    /// Alvie offers deadpan commentary from her rocking chair.
    private func alvieSays(_ line: String) {
        let label = ShadowLabel(font: Fonts.deadpan, size: 14, color: .white)
        label.text = line
        let anchor = alvie.position
        label.position = CGPoint(x: max(90, anchor.x + 30), y: anchor.y + alvie.size.height + 14)
        label.alpha = 0
        label.zPosition = 30
        fxLayer.addChild(label)
        label.run(.sequence([
            .fadeIn(withDuration: 0.15),
            .wait(forDuration: 1.8),
            .fadeOut(withDuration: 0.4),
            .removeFromParent()
        ]))
    }

    private func positionGoldIcon() {
        let textWidth = CGFloat(goldLabel.text.count) * 11.5
        goldIcon.position = CGPoint(x: goldLabel.position.x - textWidth - 16, y: goldLabel.position.y - 10)
    }

    // MARK: HUD

    private func updateHUD() {
        scoreLabel.text = "\(score)"
        bestLabel.text = "BEST \(max(GameData.shared.highScore, score))"
        goldLabel.text = "+\(goldEarned)"
        positionGoldIcon()

        for (i, hat) in hatNodes.enumerated() {
            hat.alpha = i < lives ? 1 : 0.2
        }

        if isFever {
            streakLabel.isHidden = false
            streakLabel.fontColor = ScenePalette.neon.randomElement() ?? ScenePalette.gold
            streakLabel.text = "FEVER-DREAM · x\(Tuning.feverMultiplier) · \(Int(feverRemaining.rounded(.up)))"
        } else if isHighNoon {
            streakLabel.isHidden = false
            streakLabel.fontColor = ScenePalette.gold
            streakLabel.text = "HIGH NOON · 2X · \(Int(highNoonRemaining.rounded(.up)))"
        } else if streak >= 2 {
            streakLabel.isHidden = false
            streakLabel.fontColor = .white
            streakLabel.text = "STREAK \(streak)/\(Tuning.highNoonStreak)"
        } else if supersized {
            streakLabel.isHidden = false
            streakLabel.fontColor = ScenePalette.gold
            streakLabel.text = "SUPERSIZED · \(Tuning.supersizeGoldMultiplier)X GOLD"
        } else {
            streakLabel.isHidden = true
        }
    }
}
