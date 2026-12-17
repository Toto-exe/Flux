import SwiftUI

/// Una lista che resta in fondo: all'apertura e ogni volta che cambia qualcosa.
struct BottomScroll<Content: View>: View {
    var changes: [Int]
    @ViewBuilder var content: Content

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    content
                    Color.clear.frame(height: 1).id("fine")
                }
            }
            .defaultScrollAnchor(.bottom, for: .initialOffset)
            .onAppear { down(proxy, animated: false) }
            .onChange(of: changes) { _, _ in down(proxy, animated: true) }
        }
    }

    /// Aspetto che la riga nuova sia disegnata, poi scendo (e ricontrollo a fine animazione).
    private func down(_ proxy: ScrollViewProxy, animated: Bool) {
        Task { @MainActor in
            for delay in [30, 350] {
                try? await Task.sleep(for: .milliseconds(delay))
                withAnimation(animated ? .easeOut(duration: 0.2) : nil) { proxy.scrollTo("fine", anchor: .bottom) }
            }
        }
    }
}
