import UIKit

// MARK: - Configuration
// Versioned model: use /v1/predictions with "version" key (not the /models/ endpoint)
private let kModelVersion  = "d1d6ea8c8be89d664a07a457526f7128109dee7030fdac424788d762c71ed111"
private let kStyleImageKey = "input_image"    // target image (style reference — where face lands)
private let kUserPhotoKey  = "swap_image"     // user's face to swap in

// MARK: - Manager

@MainActor
final class ReplicateManager {
    static let shared = ReplicateManager()
    private init() {}

    private var apiToken: String {
        Bundle.main.infoDictionary?["REPLICATE_API_TOKEN"] as? String ?? ""
    }

    /// Generates a face-swapped image.
    /// - Parameters:
    ///   - styleImageURL: Public URL of the style reference image (target_image).
    ///   - userPhoto:     UIImage selected by the user (swap_image — face source).
    ///   - prompt:        Prompt text from the style's `prompt` field (passed as extra context if supported).
    func generate(styleImageURL: String?, userPhoto: UIImage, prompt: String) async throws -> UIImage {
        let predictionID = try await createPrediction(styleImageURL: styleImageURL, userPhoto: userPhoto, prompt: prompt)
        return try await poll(id: predictionID)
    }

    // MARK: - Private

    private func createPrediction(styleImageURL: String?, userPhoto: UIImage, prompt: String) async throws -> String {
        guard let jpeg = userPhoto.jpegData(compressionQuality: 0.85) else {
            throw ReplicateError.imageConversionFailed
        }
        let userPhotoDataURI = "data:image/jpeg;base64,\(jpeg.base64EncodedString())"

        // Versioned predictions use /v1/predictions (not /models/)
        guard let url = URL(string: "https://api.replicate.com/v1/predictions") else {
            throw ReplicateError.invalidModelID
        }

        var input: [String: Any] = [kUserPhotoKey: userPhotoDataURI]
        if let styleURL = styleImageURL, !styleURL.isEmpty {
            input[kStyleImageKey] = styleURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiToken)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "version": kModelVersion,
            "input": input
        ])

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? ""
            throw ReplicateError.apiError(body)
        }

        struct CreateResponse: Decodable { let id: String }
        return try JSONDecoder().decode(CreateResponse.self, from: data).id
    }

    private func poll(id: String) async throws -> UIImage {
        guard let url = URL(string: "https://api.replicate.com/v1/predictions/\(id)") else {
            throw ReplicateError.invalidModelID
        }
        var request = URLRequest(url: url)
        request.setValue("Bearer \(apiToken)", forHTTPHeaderField: "Authorization")

        // Poll every 2 seconds, max 3 minutes
        for _ in 0..<90 {
            try await Task.sleep(for: .seconds(2))
            let (data, _) = try await URLSession.shared.data(for: request)
            let result = try JSONDecoder().decode(PollResponse.self, from: data)

            switch result.status {
            case "succeeded":
                guard let outputURL = result.firstOutputURL else { throw ReplicateError.noOutput }
                let (imgData, _) = try await URLSession.shared.data(from: outputURL)
                guard let image = UIImage(data: imgData) else { throw ReplicateError.imageConversionFailed }
                return image
            case "failed", "canceled":
                throw ReplicateError.generationFailed(result.error ?? "Bilinmeyen hata")
            default:
                continue
            }
        }
        throw ReplicateError.timeout
    }
}

// MARK: - Codable

private struct PollResponse: Decodable {
    let status: String
    let output: OutputValue?
    let error: String?

    var firstOutputURL: URL? {
        switch output {
        case .list(let urls): return urls.first.flatMap(URL.init)
        case .single(let str): return URL(string: str)
        case nil: return nil
        }
    }

    enum OutputValue: Decodable {
        case list([String])
        case single(String)

        init(from decoder: Decoder) throws {
            let container = try decoder.singleValueContainer()
            if let arr = try? container.decode([String].self) {
                self = .list(arr)
            } else {
                self = .single(try container.decode(String.self))
            }
        }
    }
}

// MARK: - Errors

enum ReplicateError: LocalizedError {
    case imageConversionFailed
    case invalidModelID
    case apiError(String)
    case noOutput
    case generationFailed(String)
    case timeout

    var errorDescription: String? {
        switch self {
        case .imageConversionFailed:     return "Fotoğraf işlenemedi"
        case .invalidModelID:            return "Geçersiz model ID"
        case .apiError(let detail):      return "API hatası: \(detail)"
        case .noOutput:                  return "Model çıktı üretmedi"
        case .generationFailed(let msg): return "Üretim hatası: \(msg)"
        case .timeout:                   return "İstek zaman aşımına uğradı (3 dk)"
        }
    }
}
