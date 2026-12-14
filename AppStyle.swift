import SwiftUI

// Shared spacing, sizing, and typography. One place to tune the app's
// look instead of fixed values repeated across views.
enum AppConstants {
    enum Spacing {
        static let xs: CGFloat = 4
        static let sm: CGFloat = 8
        static let md: CGFloat = 12
        static let lg: CGFloat = 20
    }
    enum Size {
        static let cardCornerRadius: CGFloat = 10
        static let thumbnailCornerRadius: CGFloat = 8
        static let thumbnailHeight: CGFloat = 80
        static let editorMinHeight: CGFloat = 100
        static let verifyEditorHeight: CGFloat = 250
        // Longest edge kept when trimming a selected photo before sealing.
        static let maxPhotoDimension: CGFloat = 1600
        static let photoJPEGQuality: CGFloat = 0.8
    }
    enum Typography {
        static let title = Font.title2.weight(.bold)
        static let headline = Font.headline
        static let subheadline = Font.subheadline
        static let caption = Font.caption
        static let captionSemibold = Font.caption.weight(.semibold)
        static let preview = Font.title3
        static let verdict = Font.largeTitle.weight(.bold)
        static let mono = Font.system(.body, design: .monospaced)
    }
}

// The one card look: padded, container-relative background (adapts to
// Dark Mode), rounded corners. Tint only for the error banner variant.
struct CardStyle: ViewModifier {
    var tint: Color? = nil

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .background(
                tint?.opacity(0.1)
                    ?? Color(uiColor: .secondarySystemBackground)
            )
            .clipShape(RoundedRectangle(cornerRadius: AppConstants.Size.cardCornerRadius))
    }
}

extension View {
    func cardStyle(tint: Color? = nil) -> some View {
        modifier(CardStyle(tint: tint))
    }
}
