import AppKit

@main
struct RecognitionTests {
    static func main() throws {
        let cli = URL(fileURLWithPath: CommandLine.arguments[1])
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        try Clipboard.copy("before", to: pasteboard)
        let first = pasteboard.changeCount
        try Clipboard.copy("newer", to: pasteboard)
        let written = try Clipboard.copy("old", to: pasteboard, ifUnchanged: first)
        precondition(!written && pasteboard.string(forType: .string) == "newer")
        func recognize(_ name: String, mode: RecognitionMode = .mixed) throws -> String {
            let url = URL(fileURLWithPath: "tests/fixtures/\(name).png")
            let image = NSImage(contentsOf: url)!.cgImage(forProposedRect: nil, context: nil, hints: nil)!
            let start = Date()
            let result = try LocalOCR.run(image, mode: mode, executable: cli, task: Process())
            let success = try Clipboard.copy(result, to: pasteboard, ifUnchanged: pasteboard.changeCount)
            precondition(success && pasteboard.string(forType: .string) == result)
            print(name, String(format: "%.2fs", -start.timeIntervalSinceNow), result)
            return result.replacingOccurrences(of: " ", with: "").replacingOccurrences(of: "{2}", with: "2")
        }
        do { _ = try recognize("blank"); fatalError("Blank image accepted") } catch is LensError {}
        do { _ = try LocalOCR.clean(Data("incomplete\n\n".utf8), mode: .mixed); fatalError("Truncation accepted") } catch is LensError {}
        let mixed = try recognize("mixed")
        precondition(mixed.hasPrefix("ガウス積分は次の式で表される。") && mixed.hasSuffix("Theintegralisfinite."))
        precondition(mixed.contains("\\int_{-\\infty}^{\\infty}e^{-x^2}dx=\\sqrt{\\pi}"))
        let dark = try recognize("dark")
        precondition(dark.contains("a^2+b^2=c^2"))
        let fraction = try recognize("fraction", mode: .formula)
        precondition(fraction == "\\frac{x^2}{a^2}-\\frac{y^2}{b^2}=1")
        let binomial = try recognize("binomial")
        precondition(binomial.contains("\\sum_{k=0}^{n}") && binomial.contains("\\binom{n}{k}") && binomial.contains("=(1+x)"))
        print("PASS: local vision model, clipboard, protection of newer copies, empty region and truncation")
    }
}
