import SwiftUI
import UIKit

struct ContentView: View {
    @StateObject private var kan = KanModel()
    private let amber = Color(red: 232/255, green: 163/255, blue: 61/255)
    private let ink = Color(red: 25/255, green: 20/255, blue: 16/255)

    var body: some View {
        VStack(spacing: 16) {
            CameraView(session: kan.camera.session,
                       onRead: { kan.read() },
                       onRepeat: { kan.repeatLast() },
                       onHoldRepeat: { kan.nextLanguage() })
                .frame(height: 220)
                .clipShape(RoundedRectangle(cornerRadius: 18))
                .accessibilityHidden(true)

            Text(kan.status)
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(amber)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.updatesFrequently)

            ScrollView {
                Text(kan.result)
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }

            Text(kan.info).font(.footnote).foregroundStyle(.gray).frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 12) {
                // Not a Button: a Button also fires its tap when a long press is released, which started a
                // reading and cut the practice off. Tap and long press here are exclusive.
                Text("Read").font(.title3.bold()).foregroundStyle(ink)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .background(Capsule().fill(amber))
                    .contentShape(Capsule())
                    .onTapGesture { kan.read() }
                    .onLongPressGesture(minimumDuration: 0.8) {
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        kan.playIntro()
                    }
                    .accessibilityElement()
                    .accessibilityLabel("Read")
                    .accessibilityAddTraits(.isButton)
                    .accessibilityHint("Aims with beeps, then reads the text aloud. The volume up button does the same. Press and hold for the practice.")
                    .accessibilityAction { kan.read() }
                    .accessibilityAction(named: "Practice") { kan.playIntro() }

                Button { kan.repeatLast() } label: {
                    Label(kan.lang.repeatLabel, systemImage: "arrow.counterclockwise")
                        .font(.title3.bold()).frame(maxWidth: .infinity, minHeight: 56)
                }
                .buttonStyle(.bordered).tint(amber)
                .accessibilityLabel("Repeat")
                .accessibilityHint("Says the last reading again. The volume down button does the same.")
            }

            HStack(spacing: 12) {

                Button { kan.nextLanguage() } label: {
                    Text(kan.lang.nameInOwnScript).font(.title3.bold()).frame(maxWidth: .infinity, minHeight: 56)
                }
                .buttonStyle(.bordered).tint(amber)
                .accessibilityLabel("Language: \(kan.lang.nameInOwnScript)")
                .accessibilityHint("Switches between English, Sinhala and Tamil.")

                ShareLink(item: kan.log.url) {
                    Image(systemName: "square.and.arrow.up").font(.title3).frame(minWidth: 56, minHeight: 56)
                }
                .buttonStyle(.bordered).tint(.gray)
                .accessibilityLabel("Share test log")
            }
        }
        .padding(18)
        .background(ink.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true; kan.start() }
    }
}
