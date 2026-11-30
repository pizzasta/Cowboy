//
//  WeaponShopView.swift
//  Yeehaw Patty — Cowgirl vs. Cheeseburger
//
//  The Greasy Gold Weapon Shop (SwiftUI overlay).
//

import SwiftUI

struct WeaponShopView: View {
    @Binding var isPresented: Bool
    @ObservedObject private var data = GameData.shared
    @State private var brokeMessageFor: Weapon?

    var body: some View {
        ZStack {
            Color.black.opacity(0.7)
                .ignoresSafeArea()
                .onTapGesture { close() }

            VStack(spacing: 0) {
                header

                ScrollView {
                    VStack(spacing: 12) {
                        ForEach(Weapon.allCases) { weapon in
                            row(for: weapon)
                        }
                    }
                    .padding(16)
                }

                Text("All sales final. Like your life choices.")
                    .font(.typewriter(12))
                    .italic()
                    .foregroundColor(WesternPalette.ink.opacity(0.7))
                    .padding(.bottom, 14)
            }
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(LinearGradient(colors: [WesternPalette.parchment, WesternPalette.parchmentDark],
                                         startPoint: .top, endPoint: .bottom))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(WesternPalette.leatherDark, lineWidth: 4)
            )
            .padding(.horizontal, 14)
            .padding(.vertical, 40)
        }
    }

    // MARK: Header

    private var header: some View {
        VStack(spacing: 8) {
            HStack {
                Spacer()
                Button(action: close) {
                    Image(systemName: "xmark")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(WesternPalette.parchment)
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(WesternPalette.leatherDark))
                }
                .accessibilityLabel("Close shop")
            }

            AssetImage(asset: .goldSacks)
                .frame(height: 64)

            Text("GREASY GOLD")
                .font(.western(30))
                .foregroundColor(WesternPalette.ink)
            Text("WEAPON SHOP")
                .font(.western(16))
                .tracking(3)
                .foregroundColor(WesternPalette.leather)

            HStack(spacing: 6) {
                AssetImage(asset: .iconGreasyGold)
                    .frame(width: 22, height: 22)
                Text("\(data.greasyGold) GOLD")
                    .font(.western(20))
                    .foregroundColor(WesternPalette.ink)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
            .background(Capsule().fill(WesternPalette.gold.opacity(0.35)))
        }
        .padding(.horizontal, 14)
        .padding(.top, 12)
        .padding(.bottom, 4)
    }

    // MARK: Rows

    private func row(for weapon: Weapon) -> some View {
        let unlocked = data.isUnlocked(weapon)
        let equipped = data.equippedWeapon == weapon

        return HStack(alignment: .center, spacing: 12) {
            Group {
                if let asset = weapon.iconAsset {
                    AssetImage(asset: asset)
                        .padding(4)
                } else {
                    Text(weapon.emoji)
                        .font(.system(size: 38))
                }
            }
            .frame(width: 60, height: 60)
            .background(Circle().fill(Color(uiColor: weapon.flashColor).opacity(0.35)))

            VStack(alignment: .leading, spacing: 4) {
                Text(weapon.displayName.uppercased())
                    .font(.western(16))
                    .foregroundColor(WesternPalette.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(weapon.tagline)
                    .font(.typewriter(12))
                    .foregroundColor(WesternPalette.ink.opacity(0.8))
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 10) {
                    rating("RATE", weapon.fireRateRating)
                    rating("MESS", weapon.messRating)
                }
                if weapon.canClog {
                    Text("⚠︎ May clog. Shake your phone to fix.")
                        .font(.typewriterBold(11))
                        .foregroundColor(WesternPalette.blood)
                }
                if brokeMessageFor == weapon {
                    Text("Insufficient grease.")
                        .font(.typewriterBold(12))
                        .foregroundColor(WesternPalette.blood)
                }
            }

            Spacer(minLength: 0)

            actionButton(for: weapon, unlocked: unlocked, equipped: equipped)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(equipped ? WesternPalette.gold.opacity(0.3) : Color.white.opacity(0.25))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(equipped ? WesternPalette.goldDark : WesternPalette.ink.opacity(0.25),
                        lineWidth: equipped ? 2 : 1)
        )
    }

    @ViewBuilder
    private func actionButton(for weapon: Weapon, unlocked: Bool, equipped: Bool) -> some View {
        if equipped {
            Text("EQUIPPED")
                .font(.western(12))
                .foregroundColor(WesternPalette.ink)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(Capsule().stroke(WesternPalette.ink, lineWidth: 1.5))
        } else if unlocked {
            Button("EQUIP") {
                data.equip(weapon)
                Haptics.shared.tap()
            }
            .font(.western(14))
            .foregroundColor(WesternPalette.parchment)
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(Capsule().fill(WesternPalette.leather))
        } else {
            let affordable = data.canAfford(weapon)
            Button {
                buy(weapon)
            } label: {
                VStack(spacing: 0) {
                    Text("\(weapon.cost)")
                        .font(.western(17))
                    Text("GOLD")
                        .font(.western(9))
                }
                .foregroundColor(WesternPalette.ink)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Capsule().fill(affordable ? WesternPalette.gold : Color.gray.opacity(0.4)))
                .overlay(Capsule().stroke(WesternPalette.ink.opacity(0.7), lineWidth: 1.5))
            }
            .accessibilityLabel("Buy \(weapon.displayName) for \(weapon.cost) Greasy Gold")
        }
    }

    private func rating(_ title: String, _ value: Int) -> some View {
        HStack(spacing: 3) {
            Text(title)
                .font(.western(9))
                .foregroundColor(WesternPalette.ink.opacity(0.7))
            ForEach(0..<5, id: \.self) { i in
                Circle()
                    .fill(i < value ? WesternPalette.blood : WesternPalette.ink.opacity(0.2))
                    .frame(width: 6, height: 6)
            }
        }
    }

    // MARK: Actions

    private func buy(_ weapon: Weapon) {
        if data.purchase(weapon) {
            brokeMessageFor = nil
            Haptics.shared.success()
            SoundManager.shared.play(weapon.sound, rate: weapon.soundRate)
        } else {
            brokeMessageFor = weapon
            Haptics.shared.saladFail()
        }
    }

    private func close() {
        Haptics.shared.tap()
        isPresented = false
    }
}
