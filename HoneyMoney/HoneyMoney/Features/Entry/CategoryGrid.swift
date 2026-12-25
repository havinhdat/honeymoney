import SwiftUI

struct CategoryGrid: View {
    let categories: [Category]
    let likelyIds: Set<String>
    let select: (Category) -> Void

    @ScaledMetric(relativeTo: .caption) private var minimumWidth = 78

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: minimumWidth), spacing: 8)], spacing: 8) {
            ForEach(categories) { category in
                Button {
                    select(category)
                } label: {
                    VStack(spacing: 4) {
                        CategoryIcon(category: category)
                        Text(verbatim: " ")
                            .font(.caption)
                            .frame(maxWidth: .infinity)
                            .overlay {
                                Text(category.name)
                                    .font(.caption)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.65)
                            }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .padding(.horizontal, 2)
                    .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 14))
                    .overlay {
                        if likelyIds.contains(category.id) {
                            RoundedRectangle(cornerRadius: 14).strokeBorder(category.color.color, lineWidth: 2)
                        }
                    }
                    .contentShape(.rect(cornerRadius: 14))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(category.name)
                .accessibilityValue(likelyIds.contains(category.id) ? Text("Suggested") : Text(verbatim: ""))
                .accessibilityHint("Saves the expense")
                .accessibilityIdentifier("category-\(category.id)")
            }
        }
        .padding(.horizontal)
        .padding(.bottom)
    }
}
