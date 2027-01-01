import SwiftUI

struct EmptyStateView<Icon: View>: View {
    private let title: LocalizedStringKey
    private let icon: Icon

    init(_ title: LocalizedStringKey, @ViewBuilder icon: () -> Icon) {
        self.title = title
        self.icon = icon()
    }

    var body: some View {
        ContentUnavailableView {
            Label {
                Text(title)
                    .font(.title2.bold())
                    .foregroundStyle(DesignTokens.textPrimary)
            } icon: {
                icon
            }
        }
    }
}

extension EmptyStateView where Icon == Image {
    init(_ title: LocalizedStringKey, systemImage: String) {
        self.init(title) { Image(systemName: systemImage) }
    }
}

#Preview {
    EmptyStateView("No References Yet", systemImage: "photo")
}
