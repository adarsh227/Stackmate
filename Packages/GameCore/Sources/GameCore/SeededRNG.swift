/// A small, fast random generator (SplitMix64) whose whole state is one saved number.
///
/// The helpers below are our own rather than the standard library's `randomElement(using:)` and
/// `shuffled(using:)`, whose algorithms may change between Swift versions. A seed must always
/// give the same run.
public struct SeededRNG: Codable, Sendable, Equatable {
    public private(set) var state: UInt64

    public init(seed: UInt64) { state = seed }

    /// An independent generator for one purpose, for example one per board.
    public init(seed: UInt64, stream: UInt64) {
        var mixer = SeededRNG(seed: seed ^ (stream &+ 1) &* 0xD1B5_4A32_D192_ED03)
        state = mixer.next()
    }

    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// A number in 0..<bound.
    public mutating func int(below bound: Int) -> Int {
        precondition(bound > 0)
        return Int(next() % UInt64(bound))
    }

    public mutating func pick<T>(_ items: [T]) -> T { items[int(below: items.count)] }

    public mutating func shuffled<T>(_ items: [T]) -> [T] {
        var result = items
        guard result.count > 1 else { return result }
        for i in stride(from: result.count - 1, to: 0, by: -1) {
            result.swapAt(i, int(below: i + 1))
        }
        return result
    }
}
