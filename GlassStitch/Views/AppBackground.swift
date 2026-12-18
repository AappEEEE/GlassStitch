import SwiftUI

/// A soft, colorful mesh gives Liquid Glass something meaningful to refract on every screen.
struct AppBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    private let points: [SIMD2<Float>] = [
        SIMD2<Float>(0.0, 0.0), SIMD2<Float>(0.5, 0.0), SIMD2<Float>(1.0, 0.0),
        SIMD2<Float>(0.0, 0.34), SIMD2<Float>(0.52, 0.30), SIMD2<Float>(1.0, 0.36),
        SIMD2<Float>(0.0, 0.68), SIMD2<Float>(0.46, 0.72), SIMD2<Float>(1.0, 0.66),
        SIMD2<Float>(0.0, 1.0), SIMD2<Float>(0.5, 1.0), SIMD2<Float>(1.0, 1.0)
    ]

    var body: some View {
        MeshGradient(
            width: 3,
            height: 4,
            points: points,
            colors: colorScheme == .dark ? darkColors : lightColors
        )
        .overlay {
            LinearGradient(
                colors: [
                    Color.white.opacity(colorScheme == .dark ? 0.04 : 0.16),
                    Color.clear,
                    Color.black.opacity(colorScheme == .dark ? 0.24 : 0.05)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var lightColors: [Color] {
        [
            Color(red: 0.72, green: 0.86, blue: 1.00),
            Color(red: 0.80, green: 0.92, blue: 1.00),
            Color(red: 0.68, green: 0.80, blue: 1.00),
            Color(red: 0.80, green: 0.84, blue: 0.99),
            Color(red: 0.98, green: 0.86, blue: 0.93),
            Color(red: 0.72, green: 0.93, blue: 0.94),
            Color(red: 0.76, green: 0.90, blue: 1.00),
            Color(red: 0.84, green: 0.88, blue: 1.00),
            Color(red: 0.93, green: 0.84, blue: 1.00),
            Color(red: 0.70, green: 0.88, blue: 0.98),
            Color(red: 0.78, green: 0.92, blue: 1.00),
            Color(red: 0.72, green: 0.80, blue: 0.98)
        ]
    }

    private var darkColors: [Color] {
        [
            Color(red: 0.04, green: 0.10, blue: 0.22),
            Color(red: 0.04, green: 0.17, blue: 0.27),
            Color(red: 0.08, green: 0.11, blue: 0.31),
            Color(red: 0.09, green: 0.08, blue: 0.26),
            Color(red: 0.25, green: 0.09, blue: 0.26),
            Color(red: 0.05, green: 0.22, blue: 0.26),
            Color(red: 0.05, green: 0.14, blue: 0.30),
            Color(red: 0.10, green: 0.12, blue: 0.33),
            Color(red: 0.22, green: 0.09, blue: 0.30),
            Color(red: 0.03, green: 0.16, blue: 0.25),
            Color(red: 0.05, green: 0.11, blue: 0.27),
            Color(red: 0.10, green: 0.07, blue: 0.23)
        ]
    }
}

extension Color {
    static let glassAccent = Color(red: 0.08, green: 0.45, blue: 0.98)
}
