import SwiftUI

struct KeyboardNavigationBar: View {
    nonisolated static let smallestKeyboardHeight: CGFloat = 150

    @Binding var screen: AppScreen
    let hideKeyboard: () -> Void

    var body: some View {
        GlassEffectContainer {
            HStack(spacing: 8) {
                HStack(spacing: 0) {
                    ForEach(AppScreen.allCases) { item in
                        button(for: item)
                    }
                }
                .padding(4)
                .glassEffect(.regular.interactive(), in: .capsule)
                Button("Hide keyboard", systemImage: "keyboard.chevron.compact.down", action: hideKeyboard)
                    .labelStyle(.iconOnly)
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .controlSize(.large)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.large)
        .padding(.horizontal)
        .padding(.bottom, 8)
    }

    private func button(for item: AppScreen) -> some View {
        Button {
            guard item != screen else { return }
            hideKeyboard()
            screen = item
        } label: {
            VStack(spacing: 2) {
                Image(systemName: item.symbol)
                    .symbolVariant(.fill)
                    .font(.body)
                    .frame(height: 22)
                Text(item.title)
                    .font(.caption2.weight(.medium))
                    .lineLimit(1)
            }
            .foregroundStyle(item == screen ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(item == screen ? AnyShapeStyle(.quaternary) : AnyShapeStyle(.clear), in: .capsule)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(item == screen ? .isSelected : [])
        .accessibilityIdentifier("keyboard-\(item)")
        .accessibilityShowsLargeContentViewer {
            Label { Text(item.title) } icon: { Image(systemName: item.symbol) }
        }
    }
}

#Preview {
    @Previewable @State var screen = AppScreen.entry
    KeyboardNavigationBar(screen: $screen) {}
}
