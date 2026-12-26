import SwiftUI

struct APIList<Item: Decodable & Identifiable, Row: View>: View {
    let service: KnowledgeService
    let path: String
    let title: String
    @ViewBuilder var row: (Item) -> Row
    @State private var items: [Item] = []
    @State private var next: String?
    @State private var busy = false
    @State private var loaded = false
    @State private var error: String?
    @State private var retryReset = true
    @State private var loadRevision = 0
    var body: some View {
        List {
            ForEach(items) { item in row(item) }
            if busy { ProgressView("Loading…") }
            if loaded && items.isEmpty && error == nil { Text("Nothing here yet. Add study material to get started.") }
            if let error { Text(error).foregroundStyle(RevioDesign.Colors.error); Button("Retry") { Task { await load(reset: retryReset) } } }
            if next != nil { Button("Load more") { Task { await load(reset: false) } }.disabled(busy) }
        }
        .scrollContentBackground(.hidden)
        .background(RevioDesign.Colors.tabPageBackground.ignoresSafeArea())
        .navigationTitle(title)
        .task { if !loaded { await load(reset: true) } }
        .onReceive(NotificationCenter.default.publisher(for: .revioLearningChanged)) { _ in Task { await load(reset: true) } }
        .refreshable { await load(reset: true) }
    }
    private func load(reset: Bool) async {
        guard reset || !busy else { return }
        loadRevision += 1
        let revision = loadRevision
        busy = true; error = nil
        defer { if revision == loadRevision { busy = false } }
        do {
            let page: Page<[Item]> = try await service.get(reset ? path : (next ?? path))
            let nextPath = try page.next.map(service.nextPath)
            guard revision == loadRevision else { return }
            if reset { items = page.results } else {
                items += page.results.filter { item in !items.contains { $0.id == item.id } }
            }
            next = nextPath; loaded = true
        } catch {
            guard revision == loadRevision, !Task.isCancelled else { return }
            retryReset = reset
            self.error = learningError(error)
        }
    }
}
