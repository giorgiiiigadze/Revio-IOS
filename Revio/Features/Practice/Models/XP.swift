/// Experience points, shown in the app as a brain that fills up once per level.
/// The backend calculates every saved total. The rules here only count along during a session.
enum XP {
    /// A correct answer earns 1 XP, or 2 when it recalls a concept that was due.
    static func earned(correctAnswers: Int, sessionType: String?) -> Int {
        correctAnswers * (sessionType == "recall" ? 2 : 1)
    }
}

/// What a finished session earned, with the bonus included, and the total right after it.
struct SessionXP: Decodable {
    let earned: Int
    let total: Int
}

struct LearnerProgress: Decodable {
    let xp_total: Int
    let level: XPLevel

    enum CodingKeys: CodingKey { case xp_total, level }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        xp_total = try c.decode(Int.self, forKey: .xp_total)
        // Older servers only send the total.
        level = try c.decodeIfPresent(XPLevel.self, forKey: .level) ?? XPLevel(total: xp_total)
    }
}

/// Where the total XP puts the learner.
nonisolated struct XPLevel: Decodable, Equatable {
    let number: Int
    let xp_into_level: Int
    let level_cost: Int

    var remaining: Int { max(0, level_cost - xp_into_level) }
    /// From 0 to 1.
    var fraction: Double { level_cost > 0 ? min(1, max(0, Double(xp_into_level) / Double(level_cost))) : 0 }
}

nonisolated extension XPLevel {
    /// The backend's rule, repeated to count along after a session: 10 XP, then 5 more each level, up to 100.
    init(total: Int) {
        var number = 1, cost = 10, rest = max(0, total)
        while rest >= cost {
            rest -= cost
            number += 1
            cost = min(cost + 5, 100)
        }
        self.init(number: number, xp_into_level: rest, level_cost: cost)
    }
}
