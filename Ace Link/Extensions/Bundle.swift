import AppKit

extension Bundle {
    static func application(id: String) -> Bundle? {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: id).flatMap(Bundle.init(url:))
    }

    var name: String {
        infoDictionary?["CFBundleName"] as? String ?? bundleURL.deletingPathExtension().lastPathComponent
    }

    private var documentTypes: [[String: Any]] {
        infoDictionary?["CFBundleDocumentTypes"] as? [[String: Any]] ?? []
    }

    private func declares(_ value: String, for key: String) -> Bool {
        documentTypes.contains { type in
            guard let values = type[key] as? [String] else { return false }
            return values.contains { $0.caseInsensitiveCompare(value) == .orderedSame }
        }
    }

    var supportsMKV: Bool { declares("mkv", for: "CFBundleTypeExtensions") }
    var supportsMovies: Bool { declares("public.movie", for: "LSItemContentTypes") }

    var isBrowser: Bool {
        documentTypes.contains { type in
            type["CFBundleTypeRole"] as? String == "Viewer" &&
                (type["CFBundleTypeName"] as? String)?.caseInsensitiveCompare("HTML Document") == .orderedSame
        }
    }
}
