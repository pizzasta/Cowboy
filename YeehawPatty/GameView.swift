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
    func gameSceneDidEnd(score: Int, goldEarned: Int, epitaph: String, newBadges: [Badge]) {
        let data = GameData.shared
        let isNew = data.recordRun(score: score, goldEarned: goldEarned)
        result = RunResult(score: score, goldEarned: goldEarned, highScore: data.highScore,
                           isNewHighScore: isNew, epitaph: epitaph, newBadges: newBadges)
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
                    GameOverOverlay(result: result, model: model)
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

// MARK: - Game over

private struct GameOverOverlay: View {
    let result: GameViewModel.RunResult
    @ObservedObject var model: GameViewModel

    var body: some View {
        ZStack {
            Color.black.opacity(0.6).ignoresSafeArea()

            VStack(spacing: 14) {
                VStack(spacing: 2) {
                    Text("HERE LIES")
                        .font(.western(16))
                        .tracking(3)
                    Text("THE COWGIRL")
                        .font(.western(34))
                        .minimumScaleFactor(0.7)
                        .lineLimit(1)
                }
                .foregroundColor(WesternPalette.ink)

                Rectangle()
                    .fill(WesternPalette.ink.opacity(0.6))
                    .frame(height: 2)
                    .padding(.horizontal, 20)

                Text("\u{201C}\(result.epitaph)\u{201D}")
                    .font(.typewriter(17))
                    .italic()
                    .foregroundColor(WesternPalette.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)

                if result.isNewHighScore {
                    Text("★ NEW HIGH SCORE ★")
                        .font(.western(16))
                        .foregroundColor(WesternPalette.blood)
                }

                ForEach(result.newBadges) { badge in
                    HStack(spacing: 10) {
                        AssetImage(asset: badge.asset)
                            .frame(width: 44, height: 44)
                        VStack(alignment: .leading, spacing: 1) {
                            Text("BADGE EARNED")
                                .font(.western(11))
                                .foregroundColor(WesternPalette.blood)
                            Text(badge.title.uppercased())
                                .font(.western(16))
                                .foregroundColor(WesternPalette.ink)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 8)
                }

                VStack(spacing: 6) {
                    statRow("SCORE", "\(result.score)")
                    statRow("HIGH SCORE", "\(result.highScore)")
                    HStack {
                        Text("GREASY GOLD")
                            .font(.western(15))
                        Spacer()
                        AssetImage(asset: .iconGreasyGold)
                            .frame(width: 20, height: 20)
                        Text("+\(result.goldEarned)")
                            .font(.western(20))
                    }
                    .foregroundColor(WesternPalette.ink)
                    .padding(.horizontal, 8)
                }
                .padding(.vertical, 6)

                Button("RIDE AGAIN") { model.startGame() }
                    .buttonStyle(WesternButtonStyle(kind: .primary))

                HStack(spacing: 12) {
                    Button("SHOP") { model.openShop() }
                        .buttonStyle(WesternButtonStyle(kind: .secondary))
                    Button("MENU") { model.quitToMenu() }
                        .buttonStyle(WesternButtonStyle(kind: .secondary))
                }
            }
            .padding(24)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(LinearGradient(colors: [WesternPalette.parchment, WesternPalette.parchmentDark],
                                         startPoint: .top, endPoint: .bottom))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(WesternPalette.leatherDark, lineWidth: 4)
            )
            .shadow(color: .black.opacity(0.6), radius: 20, x: 0, y: 10)
            .padding(.horizontal, 22)
        }
    }

    private func statRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
                .font(.western(15))
            Spacer()
            Text(value)
                .font(.western(20))
        }
        .foregroundColor(WesternPalette.ink)
        .padding(.horizontal, 8)
    }
}
