/// Experience points, shown in the app as a brain that fills up.
/// The backend calculates every saved total. The rules here only count along during a session.
enum XP {
    static let perBrain = 10

    /// A correct answer earns 1 XP, or 2 when it recalls a concept that was due.
    static func earned(correctAnswers: Int, sessionType: String?) -> Int {
        correctAnswers * (sessionType == "recall" ? 2 : 1)
    }

    static func filledBrains(total: Int) -> Int { total / perBrain }

    /// XP inside the brain being filled. A brain that was just filled stays full until the next point.
    static func inCurrentBrain(total: Int) -> Int {
        guard total > 0 else { return 0 }
        return (total - 1) % perBrain + 1
    }
}

/// What a finished session earned, with the bonus included, and the total right after it.
struct SessionXP: Decodable {
    let earned: Int
    let total: Int
}

struct LearnerProgress: Decodable {
    let xp_total: Int
}
