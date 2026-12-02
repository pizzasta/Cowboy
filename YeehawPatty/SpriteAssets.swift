//
//  SpriteAssets.swift
//  Yeehaw Patty — Cowgirl vs. Cheeseburger
//
//  The Asset-Ready Sprite System.
//
//  Every visual first looks in Assets.xcassets for an image with the exact
//  name below. If it isn't there yet, a stylized placeholder is drawn in code
//  so the game is fully playable out of the box. Add a transparent PNG with
//  the same name and it replaces the placeholder on the next launch — no
//  code changes needed.
//

import SpriteKit
import UIKit

// MARK: - Asset names

enum GameAsset: String, CaseIterable {
    // Required art (see README)
    case backgroundDesert  = "bg_desert_sunset"
    case cowgirlIdle       = "cowgirl_idle"
    case cowgirlShoot      = "cowgirl_shoot"
    case burgerClassic     = "burger_classic"
    case burgerDoubleBacon = "burger_double_bacon"
    case goldenCurlyFry    = "golden_curly_fry"
    case soggySalad        = "hazard_soggy_salad"
    case bossTripleDecker  = "boss_triple_decker"
    case splatKetchup      = "splat_ketchup"
    case splatMustard      = "splat_mustard"
    case flyingPickle      = "flying_pickle"
    case flyingLettuce     = "flying_lettuce"

    // Optional extras — placeholders are fine forever, but you can override them too.
    case flyingCheese      = "flying_cheese"
    case muzzleFlash       = "fx_muzzle_flash"
    case cowboyHat         = "icon_cowboy_hat"

    // Set 2: wholesome & hilarious extras
    case sidekickAlvie         = "sidekick_alvie"
    case mountPony             = "mount_pony"
    case iconGreasyGold        = "icon_greasy_gold"
    case goldSacks             = "gold_sacks"
    case weaponKetchupCannon   = "weapon_ketchup_cannon"
    case weaponMustardRepeater = "weapon_mustard_repeater"
    case hazardTumbleweed      = "hazard_tumbleweed"
    case hazardRanch           = "hazard_ranch"
    case powerupChili          = "powerup_chili"
    case badgeNoSalads         = "badge_no_salads"
    case badgeBurgerBrawler    = "badge_burger_brawler"
    case signScore             = "sign_score"
    case signWantedGold        = "sign_wanted_gold"

    // Hot Sauce Hallucination (FEVER-DREAM mode)
    case backgroundFever       = "bg_fever"
    case feverBurger           = "fever_burger"
    case feverBurgerAlt        = "fever_burger_alt"
    case feverDouble           = "fever_double"
    case powerupGhostPepper    = "powerup_ghost_pepper"

    // Boss wave: The Angry Customer
    case bossAngryCustomer     = "boss_angry_customer"
    case thrownReceipt         = "thrown_receipt"
    case thrownBag             = "thrown_bag"
    case thrownRanchCup        = "thrown_ranch_cup"
    case thrownFries           = "thrown_fries"
    case badgeManager          = "badge_manager"

    // Mid-run chaos
    case iceCreamMachine       = "hazard_ice_cream_machine"
    case unplugSwitch          = "ice_cream_unplug_switch"
    case thrownIceCream        = "thrown_ice_cream"
    case thrownBolt            = "thrown_bolt"
    case driveThruSpeaker      = "drive_thru_speaker"
}

/// Internal effect textures that are always generated in code.
enum FXTexture: CaseIterable {
    case softDot
    case vignette
    case crack
    case ranchSplat
    case fireBorder
}

// MARK: - Loader

@MainActor
final class SpriteSystem {
    static let shared = SpriteSystem()

    private var images: [GameAsset: UIImage] = [:]
    private var textures: [GameAsset: SKTexture] = [:]
    private var fxTextures: [FXTexture: SKTexture] = [:]
    private var customArt: [GameAsset: Bool] = [:]

    private init() {}

    /// `true` when a real PNG with this name exists in the asset catalog / bundle.
    func hasCustomArt(_ asset: GameAsset) -> Bool {
        if let known = customArt[asset] { return known }
        let found = UIImage(named: asset.rawValue) != nil
        customArt[asset] = found
        return found
    }

    func image(_ asset: GameAsset) -> UIImage {
        if let cached = images[asset] { return cached }
        let image = UIImage(named: asset.rawValue) ?? PlaceholderArt.image(for: asset)
        images[asset] = image
        return image
    }

    func texture(_ asset: GameAsset) -> SKTexture {
        if let cached = textures[asset] { return cached }
        let texture = SKTexture(image: image(asset))
        textures[asset] = texture
        return texture
    }

    func fxTexture(_ kind: FXTexture) -> SKTexture {
        if let cached = fxTextures[kind] { return cached }
        let texture = SKTexture(image: PlaceholderArt.fx(kind))
        fxTextures[kind] = texture
        return texture
    }

    /// Builds every texture up-front so nothing is drawn mid-gunfight.
    func preload() {
        GameAsset.allCases.forEach { _ = texture($0) }
        FXTexture.allCases.forEach { _ = fxTexture($0) }
    }
}

// MARK: - Placeholder art

/// Stylized stand-in art drawn with Core Graphics. Deliberately simple —
/// the real joke lands once you drop in photorealistic PNGs.
enum PlaceholderArt {

    static func image(for asset: GameAsset) -> UIImage {
        switch asset {
        case .backgroundDesert:
            return render(CGSize(width: 750, height: 1624), scale: 1, drawBackground)
        case .cowgirlIdle:
            return render(CGSize(width: 200, height: 320)) { ctx, size in drawCowgirl(ctx, size, shooting: false) }
        case .cowgirlShoot:
            return render(CGSize(width: 200, height: 320)) { ctx, size in drawCowgirl(ctx, size, shooting: true) }
        case .burgerClassic:
            return render(CGSize(width: 220, height: 170)) { ctx, size in
                drawBurger(ctx, in: CGRect(origin: .zero, size: size).insetBy(dx: 14, dy: 12),
                           layers: [.bunTop, .lettuce, .tomato, .cheese, .patty, .bunBottom])
            }
        case .burgerDoubleBacon:
            return render(CGSize(width: 240, height: 240)) { ctx, size in
                drawBurger(ctx, in: CGRect(origin: .zero, size: size).insetBy(dx: 14, dy: 14),
                           layers: [.bunTop, .lettuce, .cheese, .patty, .bacon, .cheese, .patty, .bacon, .bunBottom])
            }
        case .goldenCurlyFry:
            return render(CGSize(width: 160, height: 160), drawCurlyFry)
        case .soggySalad:
            return render(CGSize(width: 220, height: 170), drawSalad)
        case .bossTripleDecker:
            return render(CGSize(width: 420, height: 480), drawBoss)
        case .splatKetchup:
            return render(CGSize(width: 160, height: 160)) { ctx, size in
                drawSplat(ctx, size, color: rgb(0.72, 0.04, 0.04), seed: 1.3)
            }
        case .splatMustard:
            return render(CGSize(width: 160, height: 160)) { ctx, size in
                drawSplat(ctx, size, color: rgb(0.98, 0.78, 0.05), seed: 2.1)
            }
        case .flyingPickle:
            return render(CGSize(width: 64, height: 64), drawPickle)
        case .flyingLettuce:
            return render(CGSize(width: 84, height: 60), drawLettuce)
        case .flyingCheese:
            return render(CGSize(width: 60, height: 60), drawCheese)
        case .muzzleFlash:
            return render(CGSize(width: 128, height: 128), drawMuzzleFlash)
        case .cowboyHat:
            return render(CGSize(width: 90, height: 56), drawHat)
        case .sidekickAlvie:         return emoji("🐈", CGSize(width: 200, height: 240))
        case .mountPony:             return emoji("🐴", CGSize(width: 260, height: 240))
        case .iconGreasyGold:        return emoji("🪙", CGSize(width: 64, height: 64))
        case .goldSacks:             return emoji("💰", CGSize(width: 160, height: 110))
        case .weaponKetchupCannon:   return emoji("🍅", CGSize(width: 160, height: 160))
        case .weaponMustardRepeater: return emoji("🌭", CGSize(width: 160, height: 140))
        case .hazardTumbleweed:      return emoji("🌾", CGSize(width: 160, height: 140))
        case .hazardRanch:           return emoji("🥛", CGSize(width: 150, height: 160))
        case .powerupChili:          return emoji("🌶️", CGSize(width: 160, height: 160))
        case .badgeNoSalads:         return emoji("🥗", CGSize(width: 160, height: 160))
        case .badgeBurgerBrawler:    return emoji("🍔", CGSize(width: 160, height: 160))
        case .signScore:             return emoji("🪧", CGSize(width: 120, height: 160))
        case .signWantedGold:        return emoji("🪧", CGSize(width: 120, height: 160))
        case .backgroundFever:
            return render(CGSize(width: 750, height: 1624), scale: 1) { ctx, size in
                linear(ctx, in: CGRect(origin: .zero, size: size),
                       colors: [rgb(0.07, 0.02, 0.16), rgb(0.45, 0.08, 0.55), rgb(1.0, 0.35, 0.55), rgb(1.0, 0.7, 0.3), rgb(0.55, 0.15, 0.45)],
                       locations: [0, 0.3, 0.55, 0.62, 1])
            }
        case .feverBurger:           return emoji("🍔", CGSize(width: 180, height: 180))
        case .feverBurgerAlt:        return emoji("🍔", CGSize(width: 200, height: 200))
        case .feverDouble:           return emoji("👁️", CGSize(width: 300, height: 380))
        case .powerupGhostPepper:    return emoji("🌶️", CGSize(width: 180, height: 160))
        case .bossAngryCustomer:     return emoji("😡", CGSize(width: 220, height: 300))
        case .thrownReceipt:         return emoji("🧾", CGSize(width: 140, height: 90))
        case .thrownBag:             return emoji("🛍️", CGSize(width: 120, height: 140))
        case .thrownRanchCup:        return emoji("🥛", CGSize(width: 120, height: 120))
        case .thrownFries:           return emoji("🍟", CGSize(width: 100, height: 70))
        case .badgeManager:          return emoji("📛", CGSize(width: 160, height: 120))
        case .iceCreamMachine:       return render(CGSize(width: 220, height: 300), drawIceCreamMachine)
        case .unplugSwitch:          return render(CGSize(width: 90, height: 90), drawUnplugSwitch)
        case .thrownIceCream:        return render(CGSize(width: 96, height: 84), drawIceCreamGlob)
        case .thrownBolt:            return render(CGSize(width: 60, height: 60), drawBolt)
        case .driveThruSpeaker:      return render(CGSize(width: 200, height: 300), drawSpeaker)
        }
    }

    static func fx(_ kind: FXTexture) -> UIImage {
        switch kind {
        case .softDot:
            return render(CGSize(width: 32, height: 32)) { ctx, size in
                radial(ctx, center: CGPoint(x: size.width / 2, y: size.height / 2), from: 0, to: size.width / 2,
                       colors: [rgb(1, 1, 1, 1), rgb(1, 1, 1, 0.5), rgb(1, 1, 1, 0)], locations: [0, 0.45, 1])
            }
        case .vignette:
            return render(CGSize(width: 300, height: 600), scale: 1) { ctx, size in
                radial(ctx, center: CGPoint(x: size.width / 2, y: size.height / 2), from: 0, to: 340,
                       colors: [rgb(0.8, 0, 0, 0), rgb(0.8, 0, 0, 0.05), rgb(0.75, 0, 0, 0.9)],
                       locations: [0, 0.45, 1], extend: true)
            }
        case .crack:
            return render(CGSize(width: 100, height: 100), drawCrack)
        case .fireBorder:
            return render(CGSize(width: 300, height: 600), scale: 1) { ctx, size in
                radial(ctx, center: CGPoint(x: size.width / 2, y: size.height / 2), from: 0, to: 345,
                       colors: [rgb(1, 0.3, 0, 0), rgb(1, 0.35, 0.02, 0), rgb(1, 0.45, 0.05, 0.75), rgb(1, 0.85, 0.3, 1)],
                       locations: [0, 0.62, 0.86, 1], extend: true)
            }
        case .ranchSplat:
            return render(CGSize(width: 220, height: 220)) { ctx, size in
                drawSplat(ctx, size, color: rgb(0.97, 0.95, 0.86), seed: 3.7)
                rgb(0.55, 0.65, 0.40, 0.8).setFill()
                for i in 0..<14 {
                    UIBezierPath(ovalIn: CGRect(x: 60 + 100 * hash(CGFloat(i) * 1.9), y: 60 + 100 * hash(CGFloat(i) * 3.1),
                                                width: 4, height: 4)).fill()
                }
            }
        }
    }

    // MARK: Mid-run chaos art

    private static func drawIceCreamMachine(_ ctx: CGContext, _ size: CGSize) {
        let steelLight = rgb(0.86, 0.87, 0.9), steelDark = rgb(0.45, 0.47, 0.52)
        // Hopper
        let hopper = UIBezierPath(roundedRect: CGRect(x: 44, y: 8, width: 132, height: 42), cornerRadius: 8)
        linear(ctx, in: CGRect(x: 44, y: 8, width: 132, height: 42), colors: [steelLight, steelDark], clip: hopper)
        // Body
        let bodyRect = CGRect(x: 18, y: 44, width: 184, height: 228)
        let body = UIBezierPath(roundedRect: bodyRect, cornerRadius: 14)
        linear(ctx, in: bodyRect, colors: [rgb(0.92, 0.93, 0.95), rgb(0.62, 0.64, 0.68), rgb(0.40, 0.42, 0.46)], clip: body)
        rgb(0.2, 0.2, 0.22).setStroke(); body.lineWidth = 3; body.stroke()
        // Brushed-steel streaks
        rgb(1, 1, 1, 0.25).setStroke()
        for i in 0..<8 {
            let streak = UIBezierPath()
            streak.move(to: CGPoint(x: 30 + CGFloat(i) * 22, y: 52))
            streak.addLine(to: CGPoint(x: 24 + CGFloat(i) * 22, y: 262))
            streak.lineWidth = 2
            streak.stroke()
        }
        // Error display
        let panel = UIBezierPath(roundedRect: CGRect(x: 42, y: 62, width: 136, height: 46), cornerRadius: 6)
        rgb(0.05, 0.05, 0.06).setFill(); panel.fill()
        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont(name: "Courier-Bold", size: 22) ?? UIFont.boldSystemFont(ofSize: 22),
            .foregroundColor: rgb(1, 0.15, 0.1)
        ]
        ("ERR 0x1CE" as NSString).draw(at: CGPoint(x: 52, y: 72), withAttributes: attrs)
        // Scorch marks
        rgb(0.1, 0.08, 0.06, 0.55).setFill()
        UIBezierPath(ovalIn: CGRect(x: 140, y: 118, width: 50, height: 36)).fill()
        UIBezierPath(ovalIn: CGRect(x: 26, y: 200, width: 40, height: 26)).fill()
        // Nozzle + melting soft-serve
        rgb(0.3, 0.31, 0.34).setFill()
        UIBezierPath(roundedRect: CGRect(x: 94, y: 140, width: 32, height: 46), cornerRadius: 6).fill()
        rgb(1, 0.98, 0.92).setFill()
        blob([CGPoint(x: 92, y: 186), CGPoint(x: 128, y: 186), CGPoint(x: 134, y: 214), CGPoint(x: 116, y: 236),
              CGPoint(x: 104, y: 222), CGPoint(x: 90, y: 238), CGPoint(x: 86, y: 210)]).fill()
        // Drip tray
        rgb(0.18, 0.18, 0.2).setFill()
        UIBezierPath(roundedRect: CGRect(x: 40, y: 250, width: 140, height: 18), cornerRadius: 4).fill()
        // Feet
        rgb(0.15, 0.15, 0.17).setFill()
        UIBezierPath(rect: CGRect(x: 30, y: 270, width: 22, height: 22)).fill()
        UIBezierPath(rect: CGRect(x: 168, y: 270, width: 22, height: 22)).fill()
    }

    private static func drawUnplugSwitch(_ ctx: CGContext, _ size: CGSize) {
        let c = CGPoint(x: size.width / 2, y: size.height / 2)
        radial(ctx, center: c, from: 0, to: size.width / 2,
               colors: [rgb(1, 0.15, 0.1, 0.9), rgb(1, 0.1, 0.05, 0.35), rgb(1, 0, 0, 0)], locations: [0, 0.55, 1])
        rgb(0.12, 0.12, 0.14).setFill()
        UIBezierPath(roundedRect: CGRect(x: 26, y: 18, width: 38, height: 54), cornerRadius: 6).fill()
        rgb(0.95, 0.12, 0.08).setFill()
        UIBezierPath(roundedRect: CGRect(x: 32, y: 24, width: 26, height: 24), cornerRadius: 4).fill()
        rgb(1, 0.6, 0.55).setFill()
        UIBezierPath(roundedRect: CGRect(x: 35, y: 27, width: 20, height: 6), cornerRadius: 3).fill()
    }

    private static func drawIceCreamGlob(_ ctx: CGContext, _ size: CGSize) {
        var points: [CGPoint] = []
        let c = CGPoint(x: size.width / 2, y: size.height * 0.45)
        for i in 0..<14 {
            let a = CGFloat(i) / 14 * 2 * .pi
            let r = size.width * 0.34 * (0.75 + 0.25 * abs(sin(CGFloat(i) * 2.1)))
            points.append(CGPoint(x: c.x + cos(a) * r, y: c.y + sin(a) * r * 0.8))
        }
        rgb(1, 0.98, 0.92).setFill()
        blob(points).fill()
        for (x, len) in [(0.35, 0.3), (0.6, 0.42)] as [(CGFloat, CGFloat)] {
            UIBezierPath(roundedRect: CGRect(x: size.width * x, y: c.y, width: 9, height: size.height * len),
                         cornerRadius: 4.5).fill()
        }
        rgb(0.85, 0.8, 0.72).setStroke()
        let swirl = UIBezierPath()
        swirl.move(to: CGPoint(x: c.x - 18, y: c.y))
        swirl.addQuadCurve(to: CGPoint(x: c.x + 16, y: c.y - 6), controlPoint: CGPoint(x: c.x, y: c.y - 18))
        swirl.lineWidth = 3
        swirl.stroke()
        rgb(1, 1, 1, 0.8).setFill()
        UIBezierPath(ovalIn: CGRect(x: c.x - 18, y: c.y - 16, width: 14, height: 8)).fill()
    }

    private static func drawBolt(_ ctx: CGContext, _ size: CGSize) {
        let c = CGPoint(x: size.width / 2, y: size.height / 2)
        var hex: [CGPoint] = []
        for i in 0..<6 {
            let a = CGFloat(i) / 6 * 2 * .pi
            hex.append(CGPoint(x: c.x + cos(a) * 26, y: c.y + sin(a) * 26))
        }
        let nut = polygon(hex)
        linear(ctx, in: CGRect(origin: .zero, size: size), colors: [rgb(0.8, 0.82, 0.86), rgb(0.38, 0.4, 0.44)], clip: nut)
        rgb(0.15, 0.15, 0.17).setStroke(); nut.lineWidth = 2; nut.stroke()
        rgb(0.22, 0.23, 0.26).setFill()
        UIBezierPath(ovalIn: CGRect(x: c.x - 11, y: c.y - 11, width: 22, height: 22)).fill()
    }

    private static func drawSpeaker(_ ctx: CGContext, _ size: CGSize) {
        // Post
        rgb(0.22, 0.22, 0.24).setFill()
        UIBezierPath(rect: CGRect(x: 90, y: 160, width: 20, height: 140)).fill()
        // Housing
        let box = CGRect(x: 26, y: 14, width: 148, height: 160)
        let housing = UIBezierPath(roundedRect: box, cornerRadius: 18)
        linear(ctx, in: box, colors: [rgb(0.32, 0.36, 0.34), rgb(0.16, 0.18, 0.17)], clip: housing)
        rgb(0.08, 0.08, 0.08).setStroke(); housing.lineWidth = 4; housing.stroke()
        // ORDER HERE strip
        rgb(0.98, 0.78, 0.15).setFill()
        UIBezierPath(roundedRect: CGRect(x: 40, y: 26, width: 120, height: 26), cornerRadius: 5).fill()
        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont(name: "Copperplate-Bold", size: 17) ?? UIFont.boldSystemFont(ofSize: 17),
            .foregroundColor: rgb(0.15, 0.1, 0.05)
        ]
        ("ORDER HERE" as NSString).draw(at: CGPoint(x: 50, y: 29), withAttributes: attrs)
        // Grille
        rgb(0.05, 0.05, 0.05).setFill()
        for row in 0..<6 {
            for col in 0..<8 {
                UIBezierPath(ovalIn: CGRect(x: 46 + CGFloat(col) * 14, y: 66 + CGFloat(row) * 14, width: 8, height: 8)).fill()
            }
        }
        // Red "talking" light
        radial(ctx, center: CGPoint(x: 156, y: 160), from: 0, to: 14,
               colors: [rgb(1, 0.2, 0.15, 1), rgb(1, 0.1, 0.05, 0)])
    }

    /// Generic placeholder: an emoji on a transparent canvas.
    private static func emoji(_ glyph: String, _ size: CGSize) -> UIImage {
        render(size) { _, size in
            let attrs: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: min(size.width, size.height) * 0.78)]
            let text = glyph as NSString
            let measured = text.size(withAttributes: attrs)
            text.draw(at: CGPoint(x: (size.width - measured.width) / 2, y: (size.height - measured.height) / 2),
                      withAttributes: attrs)
        }
    }

    // MARK: Rendering helpers

    private static func render(_ size: CGSize, scale: CGFloat = 2,
                               _ draw: (CGContext, CGSize) -> Void) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = false
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            draw(context.cgContext, size)
        }
    }

    static func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> UIColor {
        UIColor(red: r, green: g, blue: b, alpha: a)
    }

    private static func linear(_ ctx: CGContext, in rect: CGRect, colors: [UIColor],
                               locations: [CGFloat]? = nil, clip: UIBezierPath? = nil) {
        guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                        colors: colors.map(\.cgColor) as CFArray,
                                        locations: locations) else { return }
        ctx.saveGState()
        if let clip { clip.addClip() } else { ctx.clip(to: rect) }
        ctx.drawLinearGradient(gradient,
                               start: CGPoint(x: rect.midX, y: rect.minY),
                               end: CGPoint(x: rect.midX, y: rect.maxY),
                               options: [])
        ctx.restoreGState()
    }

    private static func radial(_ ctx: CGContext, center: CGPoint, from r0: CGFloat, to r1: CGFloat,
                               colors: [UIColor], locations: [CGFloat]? = nil, extend: Bool = false) {
        guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                        colors: colors.map(\.cgColor) as CFArray,
                                        locations: locations) else { return }
        ctx.drawRadialGradient(gradient, startCenter: center, startRadius: r0,
                               endCenter: center, endRadius: r1,
                               options: extend ? [.drawsAfterEndLocation] : [])
    }

    private static func polygon(_ points: [CGPoint]) -> UIBezierPath {
        let path = UIBezierPath()
        guard let first = points.first else { return path }
        path.move(to: first)
        points.dropFirst().forEach { path.addLine(to: $0) }
        path.close()
        return path
    }

    /// Smooth closed blob through the given points (quadratic midpoint smoothing).
    private static func blob(_ points: [CGPoint]) -> UIBezierPath {
        let path = UIBezierPath()
        let n = points.count
        guard n > 2 else { return path }
        func mid(_ a: CGPoint, _ b: CGPoint) -> CGPoint { CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2) }
        path.move(to: mid(points[n - 1], points[0]))
        for i in 0..<n {
            path.addQuadCurve(to: mid(points[i], points[(i + 1) % n]), controlPoint: points[i])
        }
        path.close()
        return path
    }

    /// Deterministic pseudo-random 0...1 so placeholders look the same every launch.
    private static func hash(_ x: CGFloat) -> CGFloat {
        let v = sin(x * 12.9898) * 43758.5453
        return v - floor(v)
    }

    // MARK: Background

    private static func drawBackground(_ ctx: CGContext, _ size: CGSize) {
        let w = size.width, h = size.height
        let horizon = h * 0.42

        // Sky
        linear(ctx, in: CGRect(x: 0, y: 0, width: w, height: horizon + 2),
               colors: [rgb(0.16, 0.08, 0.20), rgb(0.55, 0.18, 0.24), rgb(0.95, 0.48, 0.22), rgb(1.0, 0.78, 0.48)],
               locations: [0, 0.45, 0.82, 1])

        // Sun + glow
        let sunCenter = CGPoint(x: w * 0.5, y: horizon - h * 0.045)
        radial(ctx, center: sunCenter, from: 0, to: w * 0.62,
               colors: [rgb(1, 0.86, 0.55, 0.85), rgb(1, 0.6, 0.3, 0)])
        rgb(1, 0.92, 0.68).setFill()
        UIBezierPath(ovalIn: CGRect(x: sunCenter.x - w * 0.11, y: sunCenter.y - w * 0.11,
                                    width: w * 0.22, height: w * 0.22)).fill()

        // Far mesas
        rgb(0.42, 0.18, 0.22).setFill()
        polygon([
            CGPoint(x: 0, y: horizon), CGPoint(x: 0, y: horizon - 70), CGPoint(x: 40, y: horizon - 78),
            CGPoint(x: 70, y: horizon - 120), CGPoint(x: 170, y: horizon - 124), CGPoint(x: 195, y: horizon - 80),
            CGPoint(x: 250, y: horizon - 60), CGPoint(x: 300, y: horizon)
        ]).fill()
        polygon([
            CGPoint(x: w * 0.6, y: horizon), CGPoint(x: w * 0.66, y: horizon - 55), CGPoint(x: w * 0.72, y: horizon - 150),
            CGPoint(x: w * 0.9, y: horizon - 156), CGPoint(x: w * 0.93, y: horizon - 100), CGPoint(x: w, y: horizon - 90),
            CGPoint(x: w, y: horizon)
        ]).fill()
        // Nearer mesas
        rgb(0.27, 0.11, 0.13).setFill()
        polygon([
            CGPoint(x: 0, y: horizon), CGPoint(x: 0, y: horizon - 28), CGPoint(x: 120, y: horizon - 34),
            CGPoint(x: 150, y: horizon - 12), CGPoint(x: 230, y: horizon)
        ]).fill()
        polygon([
            CGPoint(x: w * 0.7, y: horizon), CGPoint(x: w * 0.76, y: horizon - 22), CGPoint(x: w, y: horizon - 30),
            CGPoint(x: w, y: horizon)
        ]).fill()

        // Ground
        linear(ctx, in: CGRect(x: 0, y: horizon, width: w, height: h - horizon),
               colors: [rgb(0.80, 0.50, 0.30), rgb(0.62, 0.35, 0.19), rgb(0.36, 0.19, 0.10)],
               locations: [0, 0.45, 1])

        // Dusty road
        let road = polygon([
            CGPoint(x: w * 0.47, y: horizon), CGPoint(x: w * 0.53, y: horizon),
            CGPoint(x: w * 1.05, y: h), CGPoint(x: -w * 0.05, y: h)
        ])
        linear(ctx, in: CGRect(x: 0, y: horizon, width: w, height: h - horizon),
               colors: [rgb(0.86, 0.66, 0.46), rgb(0.62, 0.45, 0.32)], clip: road)

        // Wagon ruts
        rgb(0.42, 0.28, 0.18, 0.55).setStroke()
        for side: CGFloat in [-1, 1] {
            let rut = UIBezierPath()
            rut.move(to: CGPoint(x: w * 0.5 + side * w * 0.008, y: horizon))
            rut.addLine(to: CGPoint(x: w * 0.5 + side * w * 0.26, y: h))
            rut.lineWidth = 7
            rut.stroke()
        }

        // Cacti
        drawCactus(base: CGPoint(x: w * 0.10, y: h * 0.63), height: h * 0.16)
        drawCactus(base: CGPoint(x: w * 0.88, y: h * 0.72), height: h * 0.22)
        drawCactus(base: CGPoint(x: w * 0.30, y: horizon + 26), height: 48)
        drawCactus(base: CGPoint(x: w * 0.74, y: horizon + 40), height: 64)

        // Rocks
        rgb(0.30, 0.18, 0.12).setFill()
        let rocks: [(CGFloat, CGFloat, CGFloat)] = [(0.18, 0.80, 70), (0.82, 0.88, 90), (0.62, 0.55, 30), (0.36, 0.60, 24)]
        for (x, y, rw) in rocks {
            UIBezierPath(ovalIn: CGRect(x: w * x, y: h * y, width: rw, height: rw * 0.45)).fill()
        }

        // Cinematic vignette
        radial(ctx, center: CGPoint(x: w / 2, y: h * 0.5), from: w * 0.45, to: h * 0.72,
               colors: [rgb(0, 0, 0, 0), rgb(0, 0, 0, 0.55)], extend: true)
    }

    private static func drawCactus(base: CGPoint, height: CGFloat) {
        let trunkW = height * 0.2
        rgb(0.16, 0.26, 0.14).setFill()
        UIBezierPath(roundedRect: CGRect(x: base.x - trunkW / 2, y: base.y - height, width: trunkW, height: height),
                     cornerRadius: trunkW / 2).fill()
        // Left arm
        let armW = trunkW * 0.75
        UIBezierPath(roundedRect: CGRect(x: base.x - trunkW * 1.6, y: base.y - height * 0.55, width: trunkW * 1.4, height: armW),
                     cornerRadius: armW / 2).fill()
        UIBezierPath(roundedRect: CGRect(x: base.x - trunkW * 1.6, y: base.y - height * 0.85, width: armW, height: height * 0.36),
                     cornerRadius: armW / 2).fill()
        // Right arm
        UIBezierPath(roundedRect: CGRect(x: base.x + trunkW * 0.2, y: base.y - height * 0.42, width: trunkW * 1.3, height: armW),
                     cornerRadius: armW / 2).fill()
        UIBezierPath(roundedRect: CGRect(x: base.x + trunkW * 0.85, y: base.y - height * 0.7, width: armW, height: height * 0.33),
                     cornerRadius: armW / 2).fill()
    }

    // MARK: Cowgirl
    //
    // 200 x 320. The gun tip in the shooting pose sits at (172, 36), which is what
    // `Tuning.muzzleOffset` in GameScene points at. Adjust that value if your real
    // art holds the revolver somewhere else.

    private static func drawCowgirl(_ ctx: CGContext, _ size: CGSize, shooting: Bool) {
        let skin = rgb(0.93, 0.75, 0.60)
        let shirt = rgb(0.66, 0.12, 0.10)
        let vest = rgb(0.43, 0.27, 0.13)
        let denim = rgb(0.18, 0.27, 0.45)
        let leather = rgb(0.30, 0.16, 0.08)
        let hatColor = rgb(0.42, 0.25, 0.12)
        let hair = rgb(0.86, 0.64, 0.30)
        let ink = rgb(0.12, 0.07, 0.04)
        let gunMetal = rgb(0.22, 0.22, 0.25)

        // Shadow
        rgb(0, 0, 0, 0.3).setFill()
        UIBezierPath(ovalIn: CGRect(x: 40, y: 302, width: 120, height: 16)).fill()

        // Boots + legs
        leather.setFill()
        UIBezierPath(roundedRect: CGRect(x: 66, y: 268, width: 28, height: 42), cornerRadius: 6).fill()
        UIBezierPath(roundedRect: CGRect(x: 106, y: 268, width: 28, height: 42), cornerRadius: 6).fill()
        denim.setFill()
        UIBezierPath(roundedRect: CGRect(x: 70, y: 186, width: 24, height: 88), cornerRadius: 5).fill()
        UIBezierPath(roundedRect: CGRect(x: 106, y: 186, width: 24, height: 88), cornerRadius: 5).fill()

        // Hair (behind)
        hair.setFill()
        UIBezierPath(roundedRect: CGRect(x: 68, y: 54, width: 64, height: 78), cornerRadius: 26).fill()

        // Torso
        shirt.setFill()
        UIBezierPath(roundedRect: CGRect(x: 64, y: 100, width: 72, height: 88), cornerRadius: 14).fill()
        vest.setFill()
        UIBezierPath(roundedRect: CGRect(x: 64, y: 102, width: 20, height: 84), cornerRadius: 8).fill()
        UIBezierPath(roundedRect: CGRect(x: 116, y: 102, width: 20, height: 84), cornerRadius: 8).fill()

        // Belt + buckle
        leather.setFill()
        UIBezierPath(rect: CGRect(x: 64, y: 180, width: 72, height: 12)).fill()
        rgb(0.95, 0.76, 0.30).setFill()
        UIBezierPath(roundedRect: CGRect(x: 92, y: 180, width: 16, height: 12), cornerRadius: 2).fill()

        // Neck, bandana, head
        skin.setFill()
        UIBezierPath(rect: CGRect(x: 92, y: 86, width: 16, height: 18)).fill()
        rgb(0.78, 0.10, 0.10).setFill()
        polygon([CGPoint(x: 84, y: 98), CGPoint(x: 116, y: 98), CGPoint(x: 100, y: 116)]).fill()
        skin.setFill()
        UIBezierPath(ovalIn: CGRect(x: 76, y: 48, width: 48, height: 54)).fill()

        // Deadpan face
        ink.setFill()
        UIBezierPath(roundedRect: CGRect(x: 87, y: 72, width: 9, height: 3), cornerRadius: 1.5).fill()
        UIBezierPath(roundedRect: CGRect(x: 104, y: 72, width: 9, height: 3), cornerRadius: 1.5).fill()
        ink.setStroke()
        let mouth = UIBezierPath()
        mouth.move(to: CGPoint(x: 93, y: 89))
        mouth.addLine(to: CGPoint(x: 107, y: 89))
        mouth.lineWidth = 2
        mouth.stroke()

        // Hat
        hatColor.setFill()
        let crown = UIBezierPath()
        crown.move(to: CGPoint(x: 72, y: 50))
        crown.addCurve(to: CGPoint(x: 128, y: 50), controlPoint1: CGPoint(x: 70, y: 4), controlPoint2: CGPoint(x: 130, y: 4))
        crown.close()
        crown.fill()
        UIBezierPath(ovalIn: CGRect(x: 44, y: 40, width: 112, height: 20)).fill()
        ink.setFill()
        UIBezierPath(rect: CGRect(x: 73, y: 38, width: 54, height: 6)).fill()

        // Left arm (always down)
        shirt.setFill()
        UIBezierPath(roundedRect: CGRect(x: 50, y: 104, width: 16, height: 70), cornerRadius: 8).fill()
        skin.setFill()
        UIBezierPath(ovalIn: CGRect(x: 49, y: 170, width: 18, height: 18)).fill()

        if shooting {
            // Right arm raised, revolver pointed up the road
            let arm = UIBezierPath()
            arm.move(to: CGPoint(x: 134, y: 112))
            arm.addLine(to: CGPoint(x: 158, y: 64))
            arm.lineWidth = 16
            arm.lineCapStyle = .round
            shirt.setStroke()
            arm.stroke()
            skin.setFill()
            UIBezierPath(ovalIn: CGRect(x: 150, y: 52, width: 18, height: 18)).fill()

            let barrel = UIBezierPath()
            barrel.move(to: CGPoint(x: 160, y: 60))
            barrel.addLine(to: CGPoint(x: 172, y: 36))
            barrel.lineWidth = 7
            barrel.lineCapStyle = .butt
            gunMetal.setStroke()
            barrel.stroke()
            gunMetal.setFill()
            UIBezierPath(roundedRect: CGRect(x: 156, y: 54, width: 12, height: 10), cornerRadius: 3).fill()
        } else {
            // Right arm down, hand resting on the holstered revolver
            shirt.setFill()
            UIBezierPath(roundedRect: CGRect(x: 134, y: 104, width: 16, height: 70), cornerRadius: 8).fill()
            leather.setFill()
            UIBezierPath(roundedRect: CGRect(x: 132, y: 184, width: 18, height: 34), cornerRadius: 4).fill()
            gunMetal.setFill()
            UIBezierPath(roundedRect: CGRect(x: 136, y: 174, width: 10, height: 14), cornerRadius: 2).fill()
            skin.setFill()
            UIBezierPath(ovalIn: CGRect(x: 133, y: 168, width: 18, height: 18)).fill()
        }
    }

    // MARK: Burgers

    enum BurgerLayer {
        case bunTop, lettuce, cheese, patty, bacon, tomato, bunMid, bunBottom

        var weight: CGFloat {
            switch self {
            case .bunTop:    return 0.32
            case .lettuce:   return 0.08
            case .cheese:    return 0.06
            case .patty:     return 0.17
            case .bacon:     return 0.07
            case .tomato:    return 0.07
            case .bunMid:    return 0.09
            case .bunBottom: return 0.15
            }
        }
    }

    static func drawBurger(_ ctx: CGContext, in rect: CGRect, layers: [BurgerLayer]) {
        let total = layers.reduce(0) { $0 + $1.weight }
        var y = rect.minY
        var slices: [(BurgerLayer, CGRect, Int)] = []
        for (i, layer) in layers.enumerated() {
            let h = rect.height * layer.weight / total
            slices.append((layer, CGRect(x: rect.minX, y: y, width: rect.width, height: h), i))
            y += h
        }
        // Bottom-up so drips and lettuce overlap the layer beneath them.
        for (layer, r, i) in slices.reversed() {
            drawLayer(ctx, layer, r, seed: CGFloat(i) * 3.7)
        }
    }

    private static func drawLayer(_ ctx: CGContext, _ layer: BurgerLayer, _ r: CGRect, seed: CGFloat) {
        let w = r.width, h = r.height
        let outline = rgb(0.18, 0.08, 0.02, 0.35)

        switch layer {
        case .bunTop:
            let dome = UIBezierPath()
            dome.move(to: CGPoint(x: r.minX, y: r.maxY + 2))
            dome.addCurve(to: CGPoint(x: r.maxX, y: r.maxY + 2),
                          controlPoint1: CGPoint(x: r.minX, y: r.minY - h * 0.25),
                          controlPoint2: CGPoint(x: r.maxX, y: r.minY - h * 0.25))
            dome.close()
            linear(ctx, in: r.insetBy(dx: 0, dy: -h * 0.1),
                   colors: [rgb(0.97, 0.68, 0.33), rgb(0.80, 0.46, 0.18)], clip: dome)
            outline.setStroke(); dome.lineWidth = 2; dome.stroke()
            // Glisten
            rgb(1, 1, 1, 0.45).setFill()
            UIBezierPath(ovalIn: CGRect(x: r.minX + w * 0.2, y: r.minY + h * 0.14, width: w * 0.24, height: h * 0.16)).fill()
            rgb(1, 1, 1, 0.25).setFill()
            UIBezierPath(ovalIn: CGRect(x: r.minX + w * 0.48, y: r.minY + h * 0.1, width: w * 0.1, height: h * 0.08)).fill()
            // Sesame seeds
            rgb(1, 0.95, 0.80).setFill()
            for i in 0..<11 {
                let fx = 0.16 + 0.68 * hash(seed + CGFloat(i) * 1.17)
                let fy = 0.3 + 0.45 * hash(seed + CGFloat(i) * 2.31)
                UIBezierPath(ovalIn: CGRect(x: r.minX + w * fx, y: r.minY + h * fy, width: max(5, w * 0.035), height: max(3, w * 0.02))).fill()
            }

        case .lettuce:
            let path = UIBezierPath()
            let left = r.minX - w * 0.04, right = r.maxX + w * 0.04
            path.move(to: CGPoint(x: left, y: r.minY))
            path.addLine(to: CGPoint(x: right, y: r.minY))
            let bumps = 9
            let step = (right - left) / CGFloat(bumps)
            for i in (0..<bumps).reversed() {
                let x0 = left + CGFloat(i) * step
                path.addQuadCurve(to: CGPoint(x: x0, y: r.maxY - h * 0.2),
                                  controlPoint: CGPoint(x: x0 + step / 2, y: r.maxY + h * 0.9))
            }
            path.close()
            rgb(0.36, 0.72, 0.22).setFill(); path.fill()
            rgb(0.18, 0.45, 0.10).setStroke(); path.lineWidth = 1.5; path.stroke()

        case .cheese:
            let path = UIBezierPath()
            let left = r.minX - w * 0.02, right = r.maxX + w * 0.02
            path.move(to: CGPoint(x: left, y: r.minY))
            path.addLine(to: CGPoint(x: right, y: r.minY))
            path.addLine(to: CGPoint(x: right, y: r.maxY))
            for fx in [0.78, 0.48, 0.16] as [CGFloat] {
                let cx = r.minX + w * fx
                path.addLine(to: CGPoint(x: cx + w * 0.06, y: r.maxY))
                path.addQuadCurve(to: CGPoint(x: cx - w * 0.06, y: r.maxY),
                                  controlPoint: CGPoint(x: cx, y: r.maxY + h * 3.2))
            }
            path.addLine(to: CGPoint(x: left, y: r.maxY))
            path.close()
            rgb(1.0, 0.76, 0.12).setFill(); path.fill()
            rgb(0.75, 0.45, 0.02, 0.6).setStroke(); path.lineWidth = 1.5; path.stroke()

        case .patty:
            let body = UIBezierPath(roundedRect: r.insetBy(dx: -w * 0.03, dy: 0), cornerRadius: h * 0.45)
            linear(ctx, in: r, colors: [rgb(0.42, 0.24, 0.13), rgb(0.26, 0.14, 0.07)], clip: body)
            outline.setStroke(); body.lineWidth = 2; body.stroke()
            rgb(0.16, 0.08, 0.03, 0.7).setFill()
            for i in 0..<14 {
                let fx = 0.05 + 0.9 * hash(seed + CGFloat(i) * 0.71)
                let fy = 0.2 + 0.6 * hash(seed + CGFloat(i) * 1.93)
                UIBezierPath(ovalIn: CGRect(x: r.minX + w * fx, y: r.minY + h * fy, width: 4, height: 3)).fill()
            }
            // Grease glisten
            rgb(1, 1, 1, 0.3).setFill()
            UIBezierPath(ovalIn: CGRect(x: r.minX + w * 0.15, y: r.minY + h * 0.15, width: w * 0.2, height: h * 0.18)).fill()
            UIBezierPath(ovalIn: CGRect(x: r.minX + w * 0.62, y: r.minY + h * 0.2, width: w * 0.1, height: h * 0.12)).fill()

        case .bacon:
            let strip = UIBezierPath()
            let left = r.minX - w * 0.05, right = r.maxX + w * 0.05
            let segments = 24
            var top: [CGPoint] = []
            var bottom: [CGPoint] = []
            for i in 0...segments {
                let t = CGFloat(i) / CGFloat(segments)
                let x = left + (right - left) * t
                let wave = sin(t * .pi * 5) * h * 0.25
                top.append(CGPoint(x: x, y: r.minY + h * 0.1 + wave))
                bottom.append(CGPoint(x: x, y: r.maxY - h * 0.05 + wave))
            }
            strip.move(to: top[0])
            top.dropFirst().forEach { strip.addLine(to: $0) }
            bottom.reversed().forEach { strip.addLine(to: $0) }
            strip.close()
            rgb(0.68, 0.20, 0.13).setFill(); strip.fill()
            let fat = UIBezierPath()
            fat.move(to: CGPoint(x: left, y: (top[0].y + bottom[0].y) / 2))
            for i in 0...segments {
                fat.addLine(to: CGPoint(x: top[i].x, y: (top[i].y + bottom[i].y) / 2))
            }
            fat.lineWidth = max(2, h * 0.18)
            rgb(0.97, 0.78, 0.66).setStroke(); fat.stroke()

        case .tomato:
            let slice = UIBezierPath(roundedRect: r.insetBy(dx: w * 0.02, dy: 0), cornerRadius: h * 0.4)
            rgb(0.86, 0.17, 0.13).setFill(); slice.fill()
            rgb(1, 0.55, 0.45).setFill()
            for i in 0..<6 {
                UIBezierPath(ovalIn: CGRect(x: r.minX + w * (0.12 + CGFloat(i) * 0.14), y: r.midY - 2, width: 6, height: 4)).fill()
            }

        case .bunMid:
            let bun = UIBezierPath(roundedRect: r, cornerRadius: h * 0.35)
            linear(ctx, in: r, colors: [rgb(0.95, 0.66, 0.34), rgb(0.82, 0.50, 0.22)], clip: bun)
            outline.setStroke(); bun.lineWidth = 2; bun.stroke()

        case .bunBottom:
            let bun = UIBezierPath(roundedRect: r, byRoundingCorners: [.bottomLeft, .bottomRight, .topLeft, .topRight],
                                   cornerRadii: CGSize(width: h * 0.45, height: h * 0.45))
            linear(ctx, in: r, colors: [rgb(0.92, 0.60, 0.28), rgb(0.70, 0.40, 0.16)], clip: bun)
            outline.setStroke(); bun.lineWidth = 2; bun.stroke()
        }
    }

    private static func drawBoss(_ ctx: CGContext, _ size: CGSize) {
        let w = size.width, h = size.height
        let burgerRect = CGRect(x: 18, y: h * 0.17, width: w - 36, height: h * 0.8)

        // Toothpick + flag
        rgb(0.85, 0.72, 0.5).setStroke()
        let pick = UIBezierPath()
        pick.move(to: CGPoint(x: w * 0.5, y: burgerRect.minY + 30))
        pick.addLine(to: CGPoint(x: w * 0.5, y: 6))
        pick.lineWidth = 6
        pick.stroke()
        let flag = UIBezierPath(rect: CGRect(x: w * 0.5, y: 6, width: 120, height: 44))
        rgb(0.75, 0.08, 0.06).setFill(); flag.fill()
        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont(name: "Copperplate-Bold", size: 20) ?? UIFont.boldSystemFont(ofSize: 20),
            .foregroundColor: UIColor.white
        ]
        ("SPECIAL" as NSString).draw(at: CGPoint(x: w * 0.5 + 10, y: 16), withAttributes: attrs)

        drawBurger(ctx, in: burgerRect, layers: [
            .bunTop, .lettuce, .cheese, .patty, .bacon, .bunMid,
            .tomato, .cheese, .patty, .bacon, .bunMid,
            .lettuce, .cheese, .patty, .bunBottom
        ])
    }

    // MARK: Curly fry

    private static func drawCurlyFry(_ ctx: CGContext, _ size: CGSize) {
        let c = CGPoint(x: size.width / 2, y: size.height / 2)
        radial(ctx, center: c, from: 0, to: size.width * 0.5,
               colors: [rgb(1, 0.85, 0.3, 0.45), rgb(1, 0.85, 0.3, 0)])
        let spiral = UIBezierPath()
        let turns: CGFloat = 4.2 * .pi
        for i in 0...220 {
            let t = CGFloat(i) / 220 * turns
            let r = 8 + t * 4.4
            let p = CGPoint(x: c.x + cos(t) * r, y: c.y + sin(t) * r)
            if i == 0 { spiral.move(to: p) } else { spiral.addLine(to: p) }
        }
        spiral.lineCapStyle = .round
        spiral.lineJoinStyle = .round
        spiral.lineWidth = 18; rgb(0.58, 0.33, 0.04).setStroke(); spiral.stroke()
        spiral.lineWidth = 13; rgb(1.0, 0.74, 0.18).setStroke(); spiral.stroke()
        spiral.lineWidth = 4;  rgb(1.0, 0.93, 0.6).setStroke(); spiral.stroke()
    }

    // MARK: Salad

    private static func drawSalad(_ ctx: CGContext, _ size: CGSize) {
        // Clamshell base
        let base = UIBezierPath(roundedRect: CGRect(x: 14, y: 62, width: 192, height: 94), cornerRadius: 18)
        rgb(1, 1, 1, 0.22).setFill(); base.fill()

        // Sad, wilted contents
        let greens = [rgb(0.55, 0.62, 0.38), rgb(0.47, 0.55, 0.31), rgb(0.60, 0.58, 0.34), rgb(0.52, 0.50, 0.30)]
        for i in 0..<13 {
            let x = 26 + 160 * hash(CGFloat(i) * 1.3)
            let y = 74 + 54 * hash(CGFloat(i) * 2.9)
            greens[i % greens.count].setFill()
            let leaf = UIBezierPath(ovalIn: CGRect(x: -22, y: -10, width: 44, height: 20))
            leaf.apply(CGAffineTransform(rotationAngle: hash(CGFloat(i) * 4.1) * .pi))
            leaf.apply(CGAffineTransform(translationX: x, y: y))
            leaf.fill()
        }
        // Three croutons. Exactly three.
        rgb(0.85, 0.68, 0.42).setFill()
        for (x, y) in [(60.0, 96.0), (120.0, 112.0), (150.0, 84.0)] {
            UIBezierPath(roundedRect: CGRect(x: x, y: y, width: 13, height: 11), cornerRadius: 2).fill()
        }
        // Parmesan dust
        rgb(1, 1, 0.92, 0.8).setFill()
        for i in 0..<18 {
            UIBezierPath(ovalIn: CGRect(x: 30 + 150 * hash(CGFloat(i) * 0.77), y: 80 + 50 * hash(CGFloat(i) * 1.61),
                                        width: 3, height: 3)).fill()
        }
        rgb(1, 1, 1, 0.7).setStroke(); base.lineWidth = 3; base.stroke()

        // Lid with condensation
        let lid = UIBezierPath(roundedRect: CGRect(x: 10, y: 34, width: 200, height: 38), cornerRadius: 16)
        rgb(1, 1, 1, 0.18).setFill(); lid.fill()
        rgb(1, 1, 1, 0.65).setStroke(); lid.lineWidth = 3; lid.stroke()
        rgb(1, 1, 1, 0.5).setFill()
        for i in 0..<10 {
            let d = 3 + 4 * hash(CGFloat(i) * 5.3)
            UIBezierPath(ovalIn: CGRect(x: 24 + 170 * hash(CGFloat(i) * 3.3), y: 40 + 24 * hash(CGFloat(i) * 7.1),
                                        width: d, height: d)).fill()
        }

        // Label
        let label = UIBezierPath(roundedRect: CGRect(x: 66, y: 120, width: 88, height: 26), cornerRadius: 4)
        rgb(1, 1, 1, 0.92).setFill(); label.fill()
        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont(name: "AmericanTypewriter-Bold", size: 12) ?? UIFont.boldSystemFont(ofSize: 12),
            .foregroundColor: rgb(0.35, 0.35, 0.35)
        ]
        ("SIDE SALAD" as NSString).draw(at: CGPoint(x: 74, y: 125), withAttributes: attrs)
    }

    // MARK: Particles

    private static func drawSplat(_ ctx: CGContext, _ size: CGSize, color: UIColor, seed: CGFloat) {
        let c = CGPoint(x: size.width / 2, y: size.height / 2)
        let radius = size.width * 0.3
        let n = 16
        var points: [CGPoint] = []
        for i in 0..<n {
            let a = CGFloat(i) / CGFloat(n) * 2 * .pi
            let r = radius * (0.6 + 0.4 * abs(sin(CGFloat(i) * 2.7 + seed)))
            points.append(CGPoint(x: c.x + cos(a) * r, y: c.y + sin(a) * r))
        }
        color.setFill()
        blob(points).fill()
        for i in 0..<7 {
            let a = hash(seed + CGFloat(i)) * 2 * .pi
            let dist = radius * (1.1 + 0.4 * hash(seed * 2 + CGFloat(i)))
            let d = 6 + 10 * hash(seed * 3 + CGFloat(i))
            UIBezierPath(ovalIn: CGRect(x: c.x + cos(a) * dist - d / 2, y: c.y + sin(a) * dist - d / 2,
                                        width: d, height: d)).fill()
        }
        rgb(1, 1, 1, 0.35).setFill()
        UIBezierPath(ovalIn: CGRect(x: c.x - radius * 0.45, y: c.y - radius * 0.5, width: radius * 0.5, height: radius * 0.3)).fill()
    }

    private static func drawPickle(_ ctx: CGContext, _ size: CGSize) {
        let rect = CGRect(origin: .zero, size: size).insetBy(dx: 4, dy: 4)
        rgb(0.30, 0.45, 0.10).setFill()
        UIBezierPath(ovalIn: rect).fill()
        rgb(0.66, 0.78, 0.32).setFill()
        UIBezierPath(ovalIn: rect.insetBy(dx: 6, dy: 6)).fill()
        rgb(0.92, 0.94, 0.72).setFill()
        let c = CGPoint(x: size.width / 2, y: size.height / 2)
        for i in 0..<6 {
            let a = CGFloat(i) / 6 * 2 * .pi
            UIBezierPath(ovalIn: CGRect(x: c.x + cos(a) * 11 - 3, y: c.y + sin(a) * 11 - 2, width: 6, height: 4)).fill()
        }
    }

    private static func drawLettuce(_ ctx: CGContext, _ size: CGSize) {
        let c = CGPoint(x: size.width / 2, y: size.height / 2)
        var points: [CGPoint] = []
        let n = 22
        for i in 0..<n {
            let a = CGFloat(i) / CGFloat(n) * 2 * .pi
            let wobble: CGFloat = i % 2 == 0 ? 1 : 0.8
            points.append(CGPoint(x: c.x + cos(a) * size.width * 0.45 * wobble,
                                  y: c.y + sin(a) * size.height * 0.42 * wobble))
        }
        rgb(0.40, 0.76, 0.25).setFill()
        blob(points).fill()
        rgb(0.75, 0.92, 0.55).setStroke()
        let vein = UIBezierPath()
        vein.move(to: CGPoint(x: size.width * 0.12, y: c.y))
        vein.addLine(to: CGPoint(x: size.width * 0.88, y: c.y))
        vein.lineWidth = 3
        vein.stroke()
    }

    private static func drawCheese(_ ctx: CGContext, _ size: CGSize) {
        let shard = polygon([
            CGPoint(x: 6, y: 10), CGPoint(x: size.width - 6, y: 6), CGPoint(x: size.width * 0.55, y: size.height - 6)
        ])
        rgb(1.0, 0.78, 0.15).setFill(); shard.fill()
        rgb(0.8, 0.5, 0.05).setStroke(); shard.lineWidth = 2; shard.stroke()
    }

    private static func drawMuzzleFlash(_ ctx: CGContext, _ size: CGSize) {
        let c = CGPoint(x: size.width / 2, y: size.height / 2)
        var spikes: [CGPoint] = []
        for i in 0..<16 {
            let a = CGFloat(i) / 16 * 2 * .pi
            let r = i % 2 == 0 ? size.width * 0.48 : size.width * 0.16
            spikes.append(CGPoint(x: c.x + cos(a) * r, y: c.y + sin(a) * r))
        }
        rgb(1, 0.95, 0.75, 0.85).setFill()
        polygon(spikes).fill()
        radial(ctx, center: c, from: 0, to: size.width * 0.4,
               colors: [rgb(1, 1, 1, 1), rgb(1, 0.95, 0.7, 0.8), rgb(1, 0.8, 0.4, 0)])
    }

    private static func drawHat(_ ctx: CGContext, _ size: CGSize) {
        let brown = rgb(0.58, 0.35, 0.16)
        brown.setFill()
        let crown = UIBezierPath()
        crown.move(to: CGPoint(x: 22, y: 40))
        crown.addCurve(to: CGPoint(x: 68, y: 40), controlPoint1: CGPoint(x: 18, y: -6), controlPoint2: CGPoint(x: 72, y: -6))
        crown.close()
        crown.fill()
        UIBezierPath(ovalIn: CGRect(x: 2, y: 34, width: 86, height: 18)).fill()
        rgb(0.2, 0.1, 0.04).setFill()
        UIBezierPath(rect: CGRect(x: 23, y: 30, width: 44, height: 6)).fill()
    }

    private static func drawCrack(_ ctx: CGContext, _ size: CGSize) {
        rgb(0.12, 0.05, 0.02, 0.85).setStroke()
        let c = CGPoint(x: size.width * 0.52, y: size.height * 0.4)
        for i in 0..<5 {
            let path = UIBezierPath()
            path.move(to: c)
            var p = c
            let a = CGFloat(i) / 5 * 2 * .pi + 0.3
            for step in 1...4 {
                let jitter = (hash(CGFloat(i * 10 + step)) - 0.5) * 0.9
                p = CGPoint(x: p.x + cos(a + jitter) * 11, y: p.y + sin(a + jitter) * 11)
                path.addLine(to: p)
            }
            path.lineWidth = 3
            path.lineJoinStyle = .round
            path.stroke()
        }
    }
}
