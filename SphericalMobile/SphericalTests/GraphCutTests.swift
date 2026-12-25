import Testing
@testable import Spherical

struct GraphCutTests {
    /// Checks small random grids against trying every possible split.
    @Test func cutIsTheCheapestPossible() {
        var generator = SystemRandomNumberGenerator()
        let width = 4
        let height = 3
        let count = width * height
        var links = [Int32](repeating: -1, count: count * 4)
        for node in 0..<count {
            let x = node % width
            let y = node / width
            if x > 0 { links[node * 4] = Int32(node - 1) }
            if x < width - 1 { links[node * 4 + 1] = Int32(node + 1) }
            if y > 0 { links[node * 4 + 2] = Int32(node - width) }
            if y < height - 1 { links[node * 4 + 3] = Int32(node + width) }
        }
        for _ in 0..<200 {
            var graph = GraphCut(neighbors: links)
            var capacity = [Float](repeating: 0, count: count * 4)
            var terminal = [Float](repeating: 0, count: count)
            for node in 0..<count {
                terminal[node] = Float(Int.random(in: -9...9,
                                                  using: &generator))
                graph.setTerminal(terminal[node], for: node)
                for direction in 0..<4 where links[node * 4 + direction] >= 0 {
                    let value = Float(Int.random(in: 0...6, using: &generator))
                    capacity[node * 4 + direction] = value
                    graph.setCapacity(value, from: node, direction: direction)
                }
            }
            graph.solve()

            func cost(_ isSource: (Int) -> Bool) -> Float {
                var total: Float = 0
                for node in 0..<count {
                    guard isSource(node) else {
                        total += max(terminal[node], 0)
                        continue
                    }
                    total += max(-terminal[node], 0)
                    for direction in 0..<4 {
                        let other = Int(links[node * 4 + direction])
                        if other >= 0, !isSource(other) {
                            total += capacity[node * 4 + direction]
                        }
                    }
                }
                return total
            }
            let best = (0..<(1 << count)).map { split in
                cost { split & (1 << $0) != 0 }
            }.min()
            #expect(cost { graph.isOnSourceSide($0) } == best)
        }
    }
}
