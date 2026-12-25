/// Splits a graph whose nodes have up to four neighbors into a source side
/// and a sink side, cutting the least total capacity. This is the max-flow
/// method of Boykov and Kolmogorov.
nonisolated struct GraphCut: Sendable {
    private static let free: UInt8 = 0
    private static let source: UInt8 = 1
    private static let sink: UInt8 = 2
    private static let atTerminal: Int8 = 4
    private static let orphaned: Int8 = -1

    /// Four entries per node, -1 where there is no neighbor. Directions 0
    /// and 1 are opposites, as are 2 and 3.
    private let neighbors: [Int32]
    private var capacity: [Float]
    /// Above zero, capacity from the source; below zero, to the sink.
    private var terminal: [Float]
    private var tree: [UInt8]
    /// Direction of each node's parent in its search tree.
    private var parent: [Int8]
    private var queue: [Int] = []
    private var head = 0
    private var isQueued: [Bool]

    init(neighbors: [Int32]) {
        let count = neighbors.count / 4
        self.neighbors = neighbors
        capacity = [Float](repeating: 0, count: neighbors.count)
        terminal = [Float](repeating: 0, count: count)
        tree = [UInt8](repeating: Self.free, count: count)
        parent = [Int8](repeating: Self.orphaned, count: count)
        isQueued = [Bool](repeating: false, count: count)
    }

    /// Sets the capacity from a node to its neighbor in a direction.
    mutating func setCapacity(_ value: Float, from node: Int, direction: Int) {
        capacity[node * 4 + direction] = value
    }

    /// Positive values tie the node to the source, negative to the sink.
    mutating func setTerminal(_ value: Float, for node: Int) {
        terminal[node] = value
    }

    func isOnSourceSide(_ node: Int) -> Bool {
        tree[node] == Self.source
    }

    mutating func solve() {
        for node in terminal.indices where terminal[node] != 0 {
            tree[node] = terminal[node] > 0 ? Self.source : Self.sink
            parent[node] = Self.atTerminal
            activate(node)
        }
        while head < queue.count {
            let node = queue[head]
            head += 1
            isQueued[node] = false
            grow(node)
        }
    }

    private mutating func activate(_ node: Int) {
        guard !isQueued[node] else { return }
        isQueued[node] = true
        queue.append(node)
    }

    private func neighbor(_ node: Int, _ direction: Int) -> Int {
        Int(neighbors[node * 4 + direction])
    }

    /// Room left on the edge that would make `node` the parent of its
    /// neighbor in `direction`, within the given tree.
    private func room(
        from node: Int,
        direction: Int,
        in side: UInt8
    ) -> Float {
        side == Self.source
            ? capacity[node * 4 + direction]
            : capacity[neighbor(node, direction) * 4 + (direction ^ 1)]
    }

    private mutating func grow(_ node: Int) {
        var direction = 0
        while direction < 4 {
            let side = tree[node]
            guard side != Self.free else { return }
            let next = neighbor(node, direction)
            guard next >= 0,
                  room(from: node, direction: direction, in: side) > 0 else {
                direction += 1
                continue
            }
            if tree[next] == Self.free {
                tree[next] = side
                parent[next] = Int8(direction ^ 1)
                activate(next)
                direction += 1
            } else if tree[next] != side {
                // The trees meet: push flow, then look at this edge again.
                if side == Self.source {
                    augment(from: node, direction: direction)
                } else {
                    augment(from: next, direction: direction ^ 1)
                }
            } else {
                direction += 1
            }
        }
    }

    /// Sends as much flow as fits along the path through one edge from the
    /// source tree to the sink tree.
    private mutating func augment(from start: Int, direction: Int) {
        let end = neighbor(start, direction)
        var amount = capacity[start * 4 + direction]

        var node = start
        while parent[node] != Self.atTerminal {
            let up = Int(parent[node])
            let above = neighbor(node, up)
            amount = min(amount, capacity[above * 4 + (up ^ 1)])
            node = above
        }
        let sourceRoot = node
        amount = min(amount, terminal[sourceRoot])
        node = end
        while parent[node] != Self.atTerminal {
            let up = Int(parent[node])
            amount = min(amount, capacity[node * 4 + up])
            node = neighbor(node, up)
        }
        let sinkRoot = node
        amount = min(amount, -terminal[sinkRoot])

        var orphans: [Int] = []
        capacity[start * 4 + direction] -= amount
        capacity[end * 4 + (direction ^ 1)] += amount
        node = start
        while parent[node] != Self.atTerminal {
            let up = Int(parent[node])
            let above = neighbor(node, up)
            capacity[above * 4 + (up ^ 1)] -= amount
            capacity[node * 4 + up] += amount
            if capacity[above * 4 + (up ^ 1)] <= 0 {
                parent[node] = Self.orphaned
                orphans.append(node)
            }
            node = above
        }
        node = end
        while parent[node] != Self.atTerminal {
            let up = Int(parent[node])
            let above = neighbor(node, up)
            capacity[node * 4 + up] -= amount
            capacity[above * 4 + (up ^ 1)] += amount
            if capacity[node * 4 + up] <= 0 {
                parent[node] = Self.orphaned
                orphans.append(node)
            }
            node = above
        }
        terminal[sourceRoot] -= amount
        if terminal[sourceRoot] <= 0 {
            parent[sourceRoot] = Self.orphaned
            orphans.append(sourceRoot)
        }
        terminal[sinkRoot] += amount
        if terminal[sinkRoot] >= 0 {
            parent[sinkRoot] = Self.orphaned
            orphans.append(sinkRoot)
        }
        adopt(&orphans)
    }

    private func reachesTerminal(_ start: Int) -> Bool {
        var node = start
        while parent[node] != Self.atTerminal {
            guard parent[node] != Self.orphaned else { return false }
            node = neighbor(node, Int(parent[node]))
        }
        return true
    }

    /// Finds new parents for cut-off nodes, or frees them.
    private mutating func adopt(_ orphans: inout [Int]) {
        while let node = orphans.popLast() {
            let side = tree[node]
            let found = (0..<4).first { direction in
                let other = neighbor(node, direction)
                return other >= 0 && tree[other] == side
                    && room(from: other, direction: direction ^ 1,
                            in: side) > 0
                    && reachesTerminal(other)
            }
            if let found {
                parent[node] = Int8(found)
                continue
            }
            for direction in 0..<4 {
                let other = neighbor(node, direction)
                guard other >= 0, tree[other] == side else { continue }
                if room(from: other, direction: direction ^ 1, in: side) > 0 {
                    activate(other)
                }
                if parent[other] == Int8(direction ^ 1) {
                    parent[other] = Self.orphaned
                    orphans.append(other)
                }
            }
            tree[node] = Self.free
        }
    }
}
