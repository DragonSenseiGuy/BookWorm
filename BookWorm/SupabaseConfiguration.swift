import Foundation
import Supabase

enum SupabaseConfigurationError: LocalizedError {
    case missingValue(String)
    case invalidURL

    var errorDescription: String? {
        switch self {
        case .missingValue(let name):
            "Missing \(name). Add it to Config/Local.xcconfig to enable Supabase."
        case .invalidURL:
            "SUPABASE_URL must be a valid HTTPS URL."
        }
    }
}

struct SupabaseConfiguration {
    let url: URL
    let anonKey: String

    init(bundle: Bundle = .main) throws {
        let urlString = try Self.value(named: "SupabaseURL", setting: "SUPABASE_URL", in: bundle)
        let anonKey = try Self.value(named: "SupabaseAnonKey", setting: "SUPABASE_ANON_KEY", in: bundle)

        guard let url = URL(string: urlString), url.scheme == "https", url.host != nil else {
            throw SupabaseConfigurationError.invalidURL
        }

        self.url = url
        self.anonKey = anonKey
    }

    func makeClient() -> SupabaseClient {
        SupabaseClient(supabaseURL: url, supabaseKey: anonKey)
    }

    private static func value(named key: String, setting: String, in bundle: Bundle) throws -> String {
        guard
            let value = bundle.object(forInfoDictionaryKey: key) as? String,
            !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
            !value.contains("$(")
        else {
            throw SupabaseConfigurationError.missingValue(setting)
        }
        return value.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
