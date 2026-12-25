extension Array where Element == [Double] {
    /// Solves `self * x = values` by Gaussian elimination with pivoting.
    /// Returns `nil` when the matrix is singular.
    nonisolated func solving(_ values: [Double]) -> [Double]? {
        var matrix = self
        var values = values
        let size = values.count
        for column in 0..<size {
            guard let pivot = (column..<size).max(by: {
                abs(matrix[$0][column]) < abs(matrix[$1][column])
            }), abs(matrix[pivot][column]) > 1e-12 else { return nil }
            matrix.swapAt(column, pivot)
            values.swapAt(column, pivot)
            for row in (column + 1)..<size {
                let factor = matrix[row][column] / matrix[column][column]
                guard factor != 0 else { continue }
                for index in column..<size {
                    matrix[row][index] -= factor * matrix[column][index]
                }
                values[row] -= factor * values[column]
            }
        }
        var result = [Double](repeating: 0, count: size)
        for row in stride(from: size - 1, through: 0, by: -1) {
            var total = values[row]
            for index in (row + 1)..<size {
                total -= matrix[row][index] * result[index]
            }
            result[row] = total / matrix[row][row]
        }
        return result
    }
}
