import AppKit

struct LensError: LocalizedError {
    let errorDescription: String?
    init(_ description: String) { errorDescription = description }
}

enum RecognitionMode: String, CaseIterable {
    case mixed = "文章と数式"
    case formula = "数式のみ（LaTeX 本体）"
    var prompt: String { self == .mixed ? "Text Recognition:" : "Formula Recognition:" }
}

enum LocalOCR {
    static let model = "GLM-OCR-Q8_0.gguf"
    static let projector = "mmproj-GLM-OCR-Q8_0.gguf"
    static let weights = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("TeX Lens/GLM-OCR", isDirectory: true)

    // Bound the memory and vision token budget. Flatten transparency on white.
    static func png(_ image: CGImage) throws -> Data {
        guard image.width >= 8, image.height >= 8 else { throw LensError("もう少し広く選択してください。") }
        let w = Double(image.width), h = Double(image.height)
        let factor = min(1, 3200 / max(w,h), sqrt(1_550_000 / (w*h)))
        let width = max(8, Int(w * factor)), height = max(8, Int(h * factor))
        var pixels = [UInt8](repeating: 255, count: width * height)
        let gray = CGColorSpaceCreateDeviceGray()
        return try pixels.withUnsafeMutableBytes { bytes in
            guard let context = CGContext(data: bytes.baseAddress, width: width, height: height,
                                          bitsPerComponent: 8, bytesPerRow: width, space: gray,
                                          bitmapInfo: CGImageAlphaInfo.none.rawValue) else {
                throw LensError("画像を読み込めませんでした。")
            }
            context.interpolationQuality = .high
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            let samples = bytes.bindMemory(to: UInt8.self)
            var sum: Double = 0, squared: Double = 0
            for pixel in samples {
                let value = Double(pixel)
                sum += value
                squared += value * value
            }
            let mean = sum / Double(samples.count)
            guard squared / Double(samples.count) - mean * mean >= 9 else {
                throw LensError("文字が見つかりません。範囲を選び直してください。")
            }
            if mean < 120 {
                for i in samples.indices { samples[i] = 255 - samples[i] }
            }
            guard let raster = context.makeImage(),
                  let png = NSBitmapImageRep(cgImage: raster).representation(using: .png, properties: [:]) else {
                throw LensError("画像を変換できませんでした。")
            }
            return png
        }
    }

    static func clean(_ data: Data, mode: RecognitionMode) throws -> String {
        // b13665 emits a newline on EOS, then two at exit. A token-limit exit only emits the latter.
        guard let raw = String(data: data, encoding: .utf8), raw.hasSuffix("\n\n\n") else {
            throw LensError("読み取りが途中で止まりました。範囲を小さくしてお試しください。")
        }
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if mode == .formula {
            for (left, right) in [("$$","$$"), ("\\[","\\]"), ("\\(","\\)"), ("$","$")] {
                if text.hasPrefix(left), text.hasSuffix(right), text.count >= left.count + right.count {
                    text = String(text.dropFirst(left.count).dropLast(right.count))
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                    break
                }
            }
        }
        guard !text.isEmpty else { throw LensError("認識結果が空です。範囲を選び直してください。") }
        return text
    }

    static func run(_ image: CGImage, mode: RecognitionMode, executable: URL, task: Process) throws -> String {
        let modelURL = weights.appendingPathComponent(model)
        let projectorURL = weights.appendingPathComponent(projector)
        guard [modelURL, projectorURL].allSatisfy({ FileManager.default.isReadableFile(atPath: $0.path) }) else {
            throw LensError("GLM-OCR が見つかりません。scripts/setup.sh を実行してください。")
        }
        let png = try png(image)
        // The decoder needs seekable input. tmpfile() unlinks it immediately on macOS.
        guard let file = tmpfile() else { throw LensError("一時ファイルを開けませんでした。") }
        defer { fclose(file) }
        let input = FileHandle(fileDescriptor: fileno(file), closeOnDealloc: false)
        try input.write(contentsOf: png)
        try input.seek(toOffset: 0)
        let output = Pipe()
        task.executableURL = executable
        task.environment = ["HOME": NSHomeDirectory(), "PATH": "/usr/bin:/bin", "LC_ALL": "en_US.UTF-8"]
        task.arguments = ["--offline", "--no-warmup", "-m", modelURL.path, "--mmproj", projectorURL.path,
                          "-c", "6144", "-n", "3072", "--temp", "0", "--image", "/dev/stdin", "-p", mode.prompt]
        task.standardInput = input
        task.standardOutput = output
        task.standardError = FileHandle.nullDevice
        try task.run()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        task.waitUntilExit()
        guard task.terminationStatus == 0 else {
            throw LensError("GLM-OCR を実行できませんでした（終了コード \(task.terminationStatus)）。")
        }
        return try clean(data, mode: mode)
    }
}

enum Clipboard {
    // Do not lose newer clipboard content while inference is running.
    @discardableResult
    static func copy(_ text: String, to board: NSPasteboard = .general, ifUnchanged count: Int? = nil) throws -> Bool {
        guard count == nil || board.changeCount == count else { return false }
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw LensError("コピーする文字がありません。") }
        board.clearContents()
        guard board.setString(text, forType: .string) else { throw LensError("コピーできませんでした。") }
        return true
    }
}
