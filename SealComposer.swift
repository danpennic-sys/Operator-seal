import SwiftUI
import UIKit

// Note + photo input and the SEAL button. State lives in SealViewModel.
struct SealComposer: View {
    @Binding var noteText: String
    @Binding var selectedImage: UIImage?
    let canSeal: Bool
    let onPickPhoto: () -> Void
    let onSeal: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: AppConstants.Spacing.md) {
            Text("What are you sealing?")
                .font(AppConstants.Typography.headline)
            TextEditor(text: $noteText)
                .frame(minHeight: AppConstants.Size.editorMinHeight)
                .overlay(
                    RoundedRectangle(cornerRadius: AppConstants.Size.thumbnailCornerRadius)
                        .stroke(Color.secondary.opacity(0.4), lineWidth: 1)
                )
            HStack(alignment: .top, spacing: AppConstants.Spacing.md) {
                if let image = selectedImage {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(height: AppConstants.Size.thumbnailHeight)
                        .clipShape(RoundedRectangle(
                            cornerRadius: AppConstants.Size.thumbnailCornerRadius))
                }
                Button(selectedImage == nil ? "Add photo" : "Change photo",
                       action: onPickPhoto)
                    .buttonStyle(.bordered)
                if selectedImage != nil {
                    Button("Remove") { selectedImage = nil }
                        .buttonStyle(.bordered)
                }
            }
            Button("SEAL", action: onSeal)
                .buttonStyle(.borderedProminent)
                .frame(maxWidth: .infinity)
                .disabled(!canSeal)
        }
    }
}
