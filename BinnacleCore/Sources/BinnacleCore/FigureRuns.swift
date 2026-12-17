import Foundation

/// A line cut into runs of figures and of words, so the app can set a
/// readout's figures in a face of their own (`Readout` in the app's
/// `Theme.swift`): Suffix Serif's figures are old-style and proportional,
/// so the plate's and the board's live figures take Charter's, which are
/// lining and tabular.
public enum FigureRuns {
    public struct Run: Equatable, Sendable {
        public var text: String
        public var isFigure: Bool

        public init(_ text: String, isFigure: Bool) {
            self.text = text
            self.isFigure = isFigure
        }
    }

    /// `text` in runs, in order, joining back to `text`. A figure run is the
    /// digits 0 to 9, with a point, comma or colon between two of them
    /// ("1.2", "23:30") and a degree sign straight after one ("030°"). A
    /// point that ends a sentence ("5."), and a comma after a degree sign
    /// ("030°, 0.4"), stay with the words.
    public static func split(_ text: String) -> [Run] {
        let characters = Array(text)
        func isDigit(_ i: Int) -> Bool {
            characters.indices.contains(i) && ("0"..."9").contains(characters[i])
        }
        var runs: [Run] = []
        for (i, c) in characters.enumerated() {
            let figure = isDigit(i)
                || (".,:".contains(c) && isDigit(i - 1) && isDigit(i + 1))
                || (c == "°" && isDigit(i - 1))
            if let last = runs.last, last.isFigure == figure {
                runs[runs.count - 1].text.append(c)
            } else {
                runs.append(Run(String(c), isFigure: figure))
            }
        }
        return runs
    }
}
