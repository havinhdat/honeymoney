import SwiftUI

struct CategoryEditView: View {
    nonisolated static let symbols = [
        "tag", "cup.and.saucer", "fork.knife", "takeoutbag.and.cup.and.straw", "wineglass", "birthday.cake", "carrot", "cart",
        "bag", "tshirt", "sparkles", "scissors", "car", "motorcycle", "bus", "tram", "airplane", "fuelpump", "parkingsign",
        "house", "sofa", "washer", "bolt", "drop", "flame", "wifi", "phone", "desktopcomputer", "gamecontroller", "popcorn",
        "music.note", "camera", "book", "graduationcap", "dumbbell", "cross.case", "pills", "heart", "gift", "banknote",
        "creditcard", "shield", "figure.2.and.child.holdinghands", "stroller", "pawprint", "leaf", "wrench.and.screwdriver",
        "ellipsis.circle"
    ]

    @Environment(LedgerStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    private let original: Category
    @State private var category: Category
    @ScaledMetric(relativeTo: .body) private var cellSize = 48

    init(category: Category) {
        original = category
        _category = State(initialValue: category)
    }

    private var trimmedName: String {
        category.name.trimmingCharacters(in: .whitespaces)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        CategoryIcon(category: category)
                        TextField("Name", text: $category.name)
                    }
                }
                Section("Color") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: cellSize))]) {
                        ForEach(CategoryColor.allCases, id: \.self) { color in
                            choice(isSelected: category.color == color, label: Text(color.name)) {
                                category.color = color
                            } content: {
                                Circle().fill(color.color).padding(8)
                            }
                        }
                    }
                }
                Section("Icon") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: cellSize))]) {
                        ForEach(Self.symbols, id: \.self) { symbol in
                            choice(isSelected: category.symbol == symbol, label: Text(verbatim: symbol.replacingOccurrences(of: ".", with: " "))) {
                                category.symbol = symbol
                            } content: {
                                Image(systemName: symbol).font(.title3)
                            }
                        }
                    }
                }
            }
            .showsSaveErrors(inSheet: true)
            .interactiveDismissDisabled(category != original)
            .navigationTitle("Category")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        var saved = category
                        saved.name = trimmedName
                        Task {
                            if await store.put(saved, editedFrom: original) { dismiss() }
                        }
                    }
                    .disabled(trimmedName.isEmpty)
                }
            }
        }
    }

    private func choice(
        isSelected: Bool,
        label: Text,
        action: @escaping () -> Void,
        @ViewBuilder content: () -> some View
    ) -> some View {
        Button(action: action) {
            content()
                .frame(width: cellSize, height: cellSize)
                .background(isSelected ? Color.accentColor.opacity(0.2) : .clear, in: .rect(cornerRadius: 10))
                .overlay {
                    if isSelected {
                        RoundedRectangle(cornerRadius: 10).strokeBorder(Color.accentColor, lineWidth: 2)
                    }
                }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#Preview {
    CategoryEditView(category: CategoryDefaults.all[0])
        .previewStore()
}
