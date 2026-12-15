// CUSTOM: coda02-port
import Combine
import Foundation
import SwiftUI

@MainActor
final class Coda02SearchHistoryStore: ObservableObject {
    static let shared = Coda02SearchHistoryStore()
    @Published private(set) var queries: [String]
    private let defaults: UserDefaults
    private let storageKey: String

    init(defaults: UserDefaults = .standard, storageKey: String = "search.history") {
        self.defaults = defaults
        self.storageKey = storageKey
        let saved = defaults.stringArray(forKey: storageKey) ?? []
        queries = Array(saved.prefix(10))
        if queries.count != saved.count { defaults.set(queries, forKey: storageKey) }
    }

    func record(_ query: String) {
        let value = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return }
        queries.removeAll { $0.localizedCaseInsensitiveCompare(value) == .orderedSame }
        queries.insert(value, at: 0)
        queries = Array(queries.prefix(10))
        defaults.set(queries, forKey: storageKey)
    }

    func remove(_ query: String) {
        queries.removeAll { $0 == query }
        defaults.set(queries, forKey: storageKey)
    }

    func clear() {
        queries.removeAll()
        defaults.removeObject(forKey: storageKey)
    }
}

struct Coda02SearchHistoryView: View {
    @ObservedObject var history: Coda02SearchHistoryStore
    let apply: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.control) {
            HStack {
                Text("搜索历史").font(Theme.Typography.sectionTitle)
                Spacer()
                if !history.queries.isEmpty {
                    Button("清空") { history.clear() }.font(Theme.Typography.secondary)
                }
            }
            if history.queries.isEmpty {
                Text("搜索后会在这里保留最近 10 条记录")
                    .font(Theme.Typography.secondary)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
            } else {
                ForEach(history.queries, id: \.self) { query in
                    HStack {
                        Button { apply(query) } label: {
                            Label(query, systemImage: "clock")
                                .lineLimit(1)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .buttonStyle(.plain)
                        Button { history.remove(query) } label: {
                            Image(systemName: "xmark")
                                .frame(width: 36, height: 36)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("删除搜索记录")
                    }
                    .frame(minHeight: 40)
                }
            }
        }
        .padding(.horizontal, Theme.Layout.contentInset)
    }
}
