import SwiftUI

struct StorageFailedView: View {
    let tryAgain: () -> Void

    var body: some View {
        ZStack {
            ZStack {
                DesignTokens.pageBackground
                DesignTokens.scrimGradient
            }
            .ignoresSafeArea()

            ScanMessageView(
                title: "Can’t Open Your Setups",
                systemImage: "exclamationmark.triangle",
                message: Text("""
                    Skema Photo couldn’t read the setups on this iPhone. Nothing was deleted. \
                    Try again, or restart your iPhone.
                    """)
            ) {
                ScanPrimaryButton(title: "Try Again", action: tryAgain)
            }
            .padding(.horizontal, 24)
        }
    }
}

#Preview {
    StorageFailedView {}
}
