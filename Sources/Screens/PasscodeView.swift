import SwiftUI

/// Экран кода доступа — запасной способ входа, когда Face ID не прошёл.
struct PasscodeView: View {
    @EnvironmentObject private var app: AppModel

    @State private var digits = ""
    @State private var shake = false

    private let length = 4

    var body: some View {
        ZStack {
            C.bg.ignoresSafeArea()
            VStack(spacing: 26) {
                Spacer()

                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 46))
                    .foregroundStyle(C.primary)

                VStack(spacing: 8) {
                    Text("Введите код")
                        .font(F.body(17, .semibold))
                        .foregroundStyle(C.text)
                    Text("Face ID не прошёл — введите код доступа")
                        .font(F.body(13))
                        .foregroundStyle(C.muted)
                        .multilineTextAlignment(.center)
                }

                dots
                    .offset(x: shake ? -10 : 0)
                    .animation(.default.repeatCount(3, autoreverses: true).speed(6), value: shake)

                Spacer()

                if Biometrics.available {
                    Button {
                        Task { await app.retryFaceID() }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "faceid")
                            Text("Использовать Face ID")
                        }
                        .font(F.body(15, .medium))
                        .foregroundStyle(C.primary)
                    }
                    .buttonStyle(.plain)
                    .padding(.bottom, 8)
                }

                keypad
                    .padding(.bottom, 30)
            }
            .padding(.horizontal, 32)
        }
    }

    private var dots: some View {
        HStack(spacing: 18) {
            ForEach(0..<length, id: \.self) { index in
                Circle()
                    .fill(index < digits.count ? C.primary : Color.clear)
                    .overlay(Circle().stroke(index < digits.count ? C.primary : C.border, lineWidth: 1.5))
                    .frame(width: 14, height: 14)
            }
        }
    }

    private var keypad: some View {
        VStack(spacing: 14) {
            ForEach(0..<4, id: \.self) { row in
                HStack(spacing: 18) {
                    ForEach(0..<3, id: \.self) { col in
                        let value = row * 3 + col + 1
                        if value <= 9 {
                            key(String(value))
                        } else if value == 10 {
                            Color.clear.frame(width: 72, height: 72)
                        } else if value == 11 {
                            key("0")
                        } else {
                            Button {
                                if !digits.isEmpty { digits.removeLast() }
                            } label: {
                                Image(systemName: "delete.left")
                                    .font(.system(size: 22, weight: .medium))
                                    .foregroundStyle(C.text)
                                    .frame(width: 72, height: 72)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    private func key(_ value: String) -> some View {
        Button {
            guard digits.count < length else { return }
            digits += value
            if digits.count == length {
                let code = digits
                Task {
                    if await app.submitPasscode(code) {
                        digits = ""
                    } else {
                        digits = ""
                        shake.toggle()
                    }
                }
            }
        } label: {
            Text(value)
                .font(.system(size: 30, weight: .regular, design: .rounded))
                .foregroundStyle(C.text)
                .frame(width: 72, height: 72)
                .background(C.card)
                .clipShape(Circle())
        }
        .buttonStyle(.plain)
    }
}
