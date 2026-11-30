//
//  GameView.swift
//  Yeehaw Patty — Cowgirl vs. Cheeseburger
//
//  SwiftUI shell: hosts the SpriteKit scene and draws the main menu,
//  pause screen and the deadpan Western game-over screen on top of it.
//

import Combine
import SpriteKit
import SwiftUI
import UIKit

// MARK: - View model

@MainActor
final class GameViewModel: ObservableObject {
    enum Phase {
        case menu
        case playing
        case paused
        case gameOver
    }

    struct RunResult {
        let score: Int
        let goldEarned: Int
        let highScore: Int
        let isNewHighScore: Bool
        let epitaph: String
        let newBadges: [Badge]
        let receipt: [ReceiptLine]
        let orderNumber: Int
        let timestamp: String
    }

    @Published var phase: Phase = .menu
    @Published var isShopOpen = false
    @Published private(set) var result: RunResult?

    let scene: GameScene

    init() {
        let scene = GameScene(size: CGSize(width: 390, height: 844))
        scene.scaleMode = .resizeFill
        self.scene = scene
        scene.gameDelegate = self

        SoundManager.shared.preload()
        SoundManager.shared.startMusic()
        Haptics.shared.prepare()
    }

    func startGame() {
        Haptics.shared.tap()
        isShopOpen = false
        result = nil
        phase = .playing
        SoundManager.shared.setMusicDucked(false)
        scene.startNewRun(weapon: GameData.shared.equippedWeapon)
    }

    func pause() {
        guard phase == .playing else { return }
        scene.isGameplayPaused = true
        phase = .paused
        SoundManager.shared.setMusicDucked(true)
    }

    func resume() {
        guard phase == .paused else { return }
        Haptics.shared.tap()
        scene.isGameplayPaused = false
        phase = .playing
        SoundManager.shared.setMusicDucked(false)
    }

    func quitToMenu() {
        Haptics.shared.tap()
        scene.isGameplayPaused = false
        scene.abandonRun()
        isShopOpen = false
        phase = .menu
        SoundManager.shared.setMusicDucked(false)
    }

    func openShop() {
        Haptics.shared.tap()
        isShopOpen = true
    }
}

extension GameViewModel: GameSceneDelegate {
    func gameSceneDidEnd(score: Int, goldEarned: Int, epitaph: String, newBadges: [Badge], receipt: [ReceiptLine]) {
        let data = GameData.shared
        let isNew = data.recordRun(score: score, goldEarned: goldEarned)
        result = RunResult(score: score, goldEarned: goldEarned, highScore: data.highScore,
                           isNewHighScore: isNew, epitaph: epitaph, newBadges: newBadges,
                           receipt: receipt, orderNumber: Int.random(in: 1000...9999),
                           timestamp: Date().formatted(date: .numeric, time: .shortened))
        phase = .gameOver
        if isNew || !newBadges.isEmpty { Haptics.shared.success() }
    }

    func gameSceneDidRequestPause() {
        pause()
    }
}

// MARK: - Root view

struct GameView: View {
    @StateObject private var model = GameViewModel()

    var body: some View {
        ZStack {
            SpriteView(scene: model.scene, options: [.ignoresSiblingOrder])
                .ignoresSafeArea()

            switch model.phase {
            case .menu:
                MainMenuOverlay(model: model)
                    .transition(.opacity)
            case .paused:
                PauseOverlay(model: model)
                    .transition(.opacity)
            case .gameOver:
                if let result = model.result {
                    DeathReceiptOverlay(result: result, model: model)
                        .transition(.opacity.combined(with: .scale(scale: 0.95)))
                }
            case .playing:
                EmptyView()
            }

            if model.isShopOpen {
                WeaponShopView(isPresented: $model.isShopOpen)
                    .transition(.move(edge: .bottom))
                    .zIndex(10)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: model.phase)
        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: model.isShopOpen)
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.willResignActiveNotification)) { _ in
            model.pause()
        }
        .preferredColorScheme(.dark)
    }
}

// MARK: - Shared styling

enum WesternPalette {
    static let parchment = Color(red: 0.94, green: 0.86, blue: 0.68)
    static let parchmentDark = Color(red: 0.84, green: 0.72, blue: 0.52)
    static let ink = Color(red: 0.20, green: 0.11, blue: 0.05)
    static let leather = Color(red: 0.42, green: 0.24, blue: 0.12)
    static let leatherDark = Color(red: 0.28, green: 0.15, blue: 0.07)
    static let gold = Color(red: 1.0, green: 0.80, blue: 0.30)
    static let goldDark = Color(red: 0.85, green: 0.55, blue: 0.12)
    static let blood = Color(red: 0.65, green: 0.08, blue: 0.06)
}

extension Font {
    static func western(_ size: CGFloat) -> Font { .custom("Copperplate-Bold", size: size) }
    static func typewriter(_ size: CGFloat) -> Font { .custom("AmericanTypewriter", size: size) }
    static func typewriterBold(_ size: CGFloat) -> Font { .custom("AmericanTypewriter-Bold", size: size) }
}

/// Shows a game asset (your PNG, or its placeholder) in SwiftUI.
struct AssetImage: View {
    let asset: GameAsset

    var body: some View {
        Image(uiImage: SpriteSystem.shared.image(asset))
            .resizable()
            .scaledToFit()
    }
}

struct WesternButtonStyle: ButtonStyle {
    enum Kind {
        case primary
        case secondary
    }

    var kind: Kind = .primary

    func makeBody(configuration: Configuration) -> some View {
        let isPrimary = kind == .primary
        return configuration.label
            .font(.western(isPrimary ? 26 : 17))
            .foregroundColor(isPrimary ? WesternPalette.ink : WesternPalette.parchment)
            .padding(.vertical, isPrimary ? 16 : 11)
            .padding(.horizontal, 22)
            .frame(maxWidth: isPrimary ? 300 : 220)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(LinearGradient(
                        colors: isPrimary
                            ? [WesternPalette.gold, WesternPalette.goldDark]
                            : [WesternPalette.leather, WesternPalette.leatherDark],
                        startPoint: .top, endPoint: .bottom))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(WesternPalette.ink.opacity(0.85), lineWidth: 2)
            )
            .shadow(color: .black.opacity(0.45), radius: 0, x: 0, y: configuration.isPressed ? 1 : 4)
            .offset(y: configuration.isPressed ? 3 : 0)
            .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
    }
}

// MARK: - Main menu

private struct MainMenuOverlay: View {
    @ObservedObject var model: GameViewModel
    @ObservedObject private var data = GameData.shared

    var body: some View {
        ZStack {
            LinearGradient(colors: [.black.opacity(0.75), .clear, .clear, .black.opacity(0.55)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()

            VStack(spacing: 16) {
                VStack(spacing: 6) {
                    Text("YEEHAW PATTY")
                        .font(.western(46))
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                        .foregroundStyle(LinearGradient(colors: [WesternPalette.gold, WesternPalette.goldDark],
                                                        startPoint: .top, endPoint: .bottom))
                        .shadow(color: .black, radius: 0, x: 2, y: 3)
                    Text("COWGIRL vs. CHEESEBURGER")
                        .font(.typewriterBold(15))
                        .tracking(2)
                        .foregroundColor(WesternPalette.parchment)
                        .shadow(color: .black, radius: 0, x: 1, y: 1)
                }
                .padding(.top, 36)

                HStack(alignment: .top, spacing: 26) {
                    signpost(.signScore, value: "\(data.highScore)", label: "High score")
                    signpost(.signWantedGold, value: "\(data.greasyGold)", label: "Greasy Gold")
                }
                .padding(.top, 4)

                badgeShelf

                Spacer()

                VStack(spacing: 14) {
                    Button("DRAW!") { model.startGame() }
                        .buttonStyle(WesternButtonStyle(kind: .primary))

                    Button("WEAPON SHOP") { model.openShop() }
                        .buttonStyle(WesternButtonStyle(kind: .secondary))

                    Text("Equipped: \(data.equippedWeapon.displayName)")
                        .font(.typewriter(13))
                        .foregroundColor(WesternPalette.parchment.opacity(0.85))

                    HStack(spacing: 18) {
                        settingToggle(isOn: data.soundEnabled,
                                      on: "speaker.wave.2.fill", off: "speaker.slash.fill",
                                      label: "Sound") { data.soundEnabled.toggle() }
                        settingToggle(isOn: data.hapticsEnabled,
                                      on: "iphone.radiowaves.left.and.right", off: "iphone.slash",
                                      label: "Haptics") { data.hapticsEnabled.toggle() }
                    }
                    .padding(.top, 4)

                    Text("Tap burgers. Do not shoot the salad.")
                        .font(.typewriter(13))
                        .italic()
                        .foregroundColor(WesternPalette.parchment.opacity(0.75))
                }
                .padding(.bottom, 150) // leave the cowgirl visible at the bottom
            }
            .padding(.horizontal, 20)
        }
    }

    private func signpost(_ asset: GameAsset, value: String, label: String) -> some View {
        VStack(spacing: 2) {
            AssetImage(asset: asset)
                .frame(height: 62)
            Text(value)
                .font(.western(24))
                .foregroundColor(.white)
                .shadow(color: .black, radius: 0, x: 1, y: 2)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label): \(value)")
    }

    private var badgeShelf: some View {
        HStack(spacing: 14) {
            ForEach(Badge.allCases) { badge in
                let earned = data.badges.contains(badge)
                AssetImage(asset: badge.asset)
                    .frame(width: 46, height: 46)
                    .saturation(earned ? 1 : 0)
                    .opacity(earned ? 1 : 0.35)
                    .accessibilityLabel("\(badge.title) badge, \(earned ? "earned" : "locked"). \(badge.requirement)")
            }
        }
    }

    private func settingToggle(isOn: Bool, on: String, off: String, label: String,
                               action: @escaping () -> Void) -> some View {
        Button {
            action()
            Haptics.shared.tap()
        } label: {
            Image(systemName: isOn ? on : off)
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(isOn ? WesternPalette.gold : WesternPalette.parchment.opacity(0.5))
                .frame(width: 46, height: 46)
                .background(Circle().fill(Color.black.opacity(0.45)))
                .overlay(Circle().stroke(WesternPalette.parchment.opacity(0.4), lineWidth: 1))
        }
        .accessibilityLabel("\(label) \(isOn ? "on" : "off")")
    }
}

// MARK: - Pause

private struct PauseOverlay: View {
    @ObservedObject var model: GameViewModel

    var body: some View {
        ZStack {
            Color.black.opacity(0.65).ignoresSafeArea()
            VStack(spacing: 18) {
                Text("TAKING FIVE")
                    .font(.western(38))
                    .foregroundColor(WesternPalette.gold)
                Text("The burgers will wait. They have nowhere to be.")
                    .font(.typewriter(15))
                    .foregroundColor(WesternPalette.parchment)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 30)
                Button("RESUME") { model.resume() }
                    .buttonStyle(WesternButtonStyle(kind: .primary))
                    .padding(.top, 10)
                Button("QUIT TO MENU") { model.quitToMenu() }
                    .buttonStyle(WesternButtonStyle(kind: .secondary))
            }
        }
    }
}

// MARK: - Game over: the Death Receipt

private struct DeathReceiptOverlay: View {
    let result: GameViewModel.RunResult
    @ObservedObject var model: GameViewModel
    @State private var printed = false
    @State private var shareImage: Image?

    var body: some View {
        ZStack {
            Color.black.opacity(0.7).ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    // The printer slot the receipt feeds out of
                    RoundedRectangle(cornerRadius: 6)
                        .fill(LinearGradient(colors: [Color(white: 0.3), Color(white: 0.08)],
                                             startPoint: .top, endPoint: .bottom))
                        .frame(width: 326, height: 20)
                        .overlay(Capsule().fill(Color.black).frame(width: 300, height: 5))
                        .zIndex(1)

                    ReceiptPaper(result: result)
                        .offset(y: printed ? 0 : -1200)
                        .frame(width: 304)
                        .clipped()

                    VStack(spacing: 12) {
                        Button("RIDE AGAIN") { model.startGame() }
                            .buttonStyle(WesternButtonStyle(kind: .primary))
                        HStack(spacing: 10) {
                            if let shareImage {
                                ShareLink(item: shareImage,
                                          preview: SharePreview("My Yeehaw Patty death receipt", image: shareImage)) {
                                    Text("SHARE")
                                }
                                .buttonStyle(WesternButtonStyle(kind: .secondary))
                            }
                            Button("SHOP") { model.openShop() }
                                .buttonStyle(WesternButtonStyle(kind: .secondary))
                            Button("MENU") { model.quitToMenu() }
                                .buttonStyle(WesternButtonStyle(kind: .secondary))
                        }
                    }
                    .padding(.top, 22)
                    .padding(.horizontal, 12)
                    .opacity(printed ? 1 : 0)
                    .animation(.easeIn(duration: 0.3).delay(1.5), value: printed)
                }
                .padding(.top, 40)
                .padding(.bottom, 30)
                .frame(maxWidth: .infinity)
            }
        }
        .onAppear {
            SoundManager.shared.play(.receiptPrint)
            withAnimation(.easeOut(duration: 1.6)) { printed = true }

            // Render a copy for sharing (people WILL screenshot these).
            let renderer = ImageRenderer(content:
                ReceiptPaper(result: result)
                    .frame(width: 304)
                    .padding(24)
                    .background(Color(red: 0.12, green: 0.08, blue: 0.06)))
            renderer.scale = 3
            if let image = renderer.uiImage {
                shareImage = Image(uiImage: image)
            }
        }
    }
}

/// The crumpled fast-food receipt itself. Also rendered to an image for sharing.
struct ReceiptPaper: View {
    let result: GameViewModel.RunResult

    let columns = 32
    let ink = Color(red: 0.16, green: 0.14, blue: 0.13)
    let fatalRed = Color(red: 0.72, green: 0.06, blue: 0.04)

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            centered("YEEHAW PATTY DRIVE-THRU", weight: .heavy, size: 15)
            centered("ROUTE 66 & NOWHERE, AZ")
            centered("ORDER #\(result.orderNumber)   \(result.timestamp)")
            rule()

            ForEach(result.receipt) { line in
                row("\(line.quantity)x \(line.item)", line.price)
                    .foregroundColor(line.isFatal ? fatalRed : ink)
                    .fontWeight(line.isFatal ? .heavy : .regular)
            }

            rule()
            row("SUBTOTAL", "$\(result.score)")
            row("GREASY GOLD", "+\(result.goldEarned)")
            row("HIGH SCORE", "\(result.highScore)")
            rule()
            centered("TOTAL: YOU ARE COOKED", weight: .heavy, size: 17)
            rule()

            if result.isNewHighScore {
                centered("*** NEW HIGH SCORE ***", weight: .heavy)
                    .foregroundColor(fatalRed)
            }
            ForEach(result.newBadges) { badge in
                centered("BADGE EARNED: \(badge.title.uppercased())", weight: .bold)
            }
            Text("NOTE: \(result.epitaph)")
                .font(mono(12))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, 2)
            rule()
            centered("Served by: Alvie the Cat")
            centered("Thank you. Come again. Or don't.")

            barcode
                .frame(height: 40)
                .padding(.top, 8)
            centered("0451866\(result.orderNumber)", size: 11)
        }
        .font(mono(13))
        .foregroundColor(ink)
        .padding(.horizontal, 14)
        .padding(.top, 16)
        .padding(.bottom, 28)
        .background(
            ReceiptShape()
                .fill(LinearGradient(colors: [Color(red: 0.99, green: 0.98, blue: 0.94),
                                              Color(red: 0.93, green: 0.91, blue: 0.85)],
                                     startPoint: .top, endPoint: .bottom))
                .overlay(
                    // Crumple creases
                    LinearGradient(colors: [.clear, .black.opacity(0.06), .clear, .black.opacity(0.04),
                                            .clear, .black.opacity(0.05), .clear],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                        .clipShape(ReceiptShape())
                )
                .shadow(color: .black.opacity(0.5), radius: 10, x: 0, y: 6)
        )
        .accessibilityElement(children: .combine)
    }

    private func mono(_ size: CGFloat, _ weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }

    private func centered(_ text: String, weight: Font.Weight = .semibold, size: CGFloat = 13) -> some View {
        Text(text)
            .font(mono(size, weight))
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, alignment: .center)
    }

    /// "14x Classic Burgers ....... $140", padded to the receipt width.
    private func row(_ left: String, _ right: String) -> Text {
        let maxLeft = columns - right.count - 3
        let trimmed = left.count > maxLeft ? String(left.prefix(max(1, maxLeft - 1))) + "…" : left
        let dots = max(2, columns - trimmed.count - right.count - 2)
        return Text(trimmed + " " + String(repeating: ".", count: dots) + " " + right)
    }

    private func rule() -> some View {
        Text(String(repeating: "-", count: columns))
            .frame(maxWidth: .infinity, alignment: .center)
            .lineLimit(1)
    }

    private var barcode: some View {
        HStack(alignment: .top, spacing: 2) {
            ForEach(0..<44, id: \.self) { i in
                Rectangle()
                    .fill(ink)
                    .frame(width: CGFloat(1 + (i * 7 + result.orderNumber) % 3))
            }
        }
        .frame(maxWidth: .infinity)
    }
}

/// Paper with a torn, zig-zag bottom edge.
struct ReceiptShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let tooth: CGFloat = 9
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - tooth))
        var x = rect.maxX
        var down = true
        while x > rect.minX {
            x = max(rect.minX, x - tooth)
            path.addLine(to: CGPoint(x: x, y: down ? rect.maxY : rect.maxY - tooth))
            down.toggle()
        }
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
        path.closeSubpath()
        return path
    }
}
