import SwiftUI

private struct UndoDelete: ViewModifier {
    private static let visibleTime = Duration.seconds(6)

    @Environment(LedgerStore.self) private var store

    func body(content: Content) -> some View {
        content.safeAreaInset(edge: .bottom) {
            if let expense = store.lastDeleted {
                HStack {
                    Text("Deleted \(expense.amountVND.vndText)")
                    Button("Undo") {
                        Task { await store.restore(expense) }
                    }
                    .bold()
                }
                .padding()
                .glassEffect(.regular.interactive())
                .padding(.bottom, 8)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .task(id: expense.id) {
                    guard (try? await Task.sleep(for: Self.visibleTime)) != nil else { return }
                    store.forgetLastDeleted()
                }
            }
        }
        .animation(.default, value: store.lastDeleted)
    }
}

extension View {
    func undoesDeletes() -> some View {
        modifier(UndoDelete())
    }
}
