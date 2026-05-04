import SwiftUI

struct CachedAsyncImage: View {
    let url: String
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image = image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
            } else {
                Image(systemName: "cloud.fill")
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(.secondary)
            }
        }
        .onAppear {
            ImageCache.shared.loadImage(from: url) { loaded in
                self.image = loaded
            }
        }
    }
}
