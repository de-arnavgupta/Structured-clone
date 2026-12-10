import SwiftUI

struct IconPickerSheet: View {
    @Binding var selectedSymbol: String
    let accentColor: Color

    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""
    @State private var selectedCategory: IconCategory?

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        categoryChip(title: "All", category: nil)
                        ForEach(IconCategory.allCases) { category in
                            categoryChip(title: category.rawValue, category: category)
                        }
                    }
                    .padding(.horizontal, 16)
                }

                ScrollView {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 4), spacing: 14) {
                        ForEach(filteredIcons) { item in
                            let isSelected = item.symbol == selectedSymbol
                            Button {
                                AudioHapticEngine.shared.playSelectionTick()
                                selectedSymbol = item.symbol
                                dismiss()
                            } label: {
                                VStack(spacing: 6) {
                                    Circle()
                                        .fill(isSelected ? accentColor : accentColor.opacity(0.14))
                                        .frame(width: 50, height: 50)
                                        .overlay {
                                            Image(systemName: item.symbol)
                                                .font(.system(size: 20, weight: .semibold))
                                                .foregroundStyle(isSelected ? .white : accentColor)
                                        }
                                    Text(item.label)
                                        .structText(.caption2, weight: .medium)
                                        .foregroundStyle(StructTheme.inkSecondary)
                                        .lineLimit(1)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(16)
                }
            }
            .background(StructTheme.paperCanvas.ignoresSafeArea())
            .navigationTitle("Choose Icon")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $searchText, prompt: "Search icons or activities")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private var filteredIcons: [CuratedIcon] {
        IconSuggestionEngine.catalog.filter { item in
            let matchesCategory = selectedCategory == nil || item.category == selectedCategory
            guard !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return matchesCategory
            }
            let q = searchText.lowercased()
            let matchesQuery = item.label.lowercased().contains(q)
                || item.keywords.contains(where: { $0.contains(q) })
            return matchesCategory && matchesQuery
        }
    }

    private func categoryChip(title: String, category: IconCategory?) -> some View {
        let active = selectedCategory == category
        return Button {
            AudioHapticEngine.shared.playSelectionTick()
            selectedCategory = category
        } label: {
            Text(title)
                .structText(.caption, weight: .semibold)
                .foregroundStyle(active ? .white : StructTheme.inkSecondary)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(active ? accentColor : StructTheme.secondarySurface, in: .capsule)
        }
        .buttonStyle(.plain)
    }
}
