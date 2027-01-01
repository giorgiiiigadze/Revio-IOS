import Foundation

/// Where the tiles of an ordering exercise go while one of them is dragged.
enum TileOrder {
    /// The distance from the top of the list to the tile at `position`.
    static func top(of position: Int, heights: [CGFloat], spacing: CGFloat) -> CGFloat {
        heights.prefix(position).reduce(0) { $0 + $1 + spacing }
    }

    /// The order once a tile is held with its top edge at `top`. It takes the nearest place between the others.
    static func moving(_ id: String, to top: CGFloat, in order: [String],
                       heights: [String: CGFloat], spacing: CGFloat) -> [String] {
        guard order.contains(id) else { return order }
        var others = order.filter { $0 != id }
        let otherHeights = others.map { heights[$0, default: 0] }
        let places = (0...others.count).map { Self.top(of: $0, heights: otherHeights, spacing: spacing) }
        let nearest = places.indices.min { abs(places[$0] - top) < abs(places[$1] - top) }
        others.insert(id, at: nearest ?? 0)
        return others
    }
}
