import Foundation

extension Pipe {
    // Drain BuildKit continuously but only retain the tail for diagnostics.
    func readFile(tailBytes: Int? = nil) -> String {
        var data = Data()
        while true {
            let chunk = fileHandleForReading.availableData
            if chunk.isEmpty { break }
            data.append(chunk)
            if let tailBytes, data.count > tailBytes {
                data = Data(data.suffix(tailBytes))
            }
        }
        return String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
