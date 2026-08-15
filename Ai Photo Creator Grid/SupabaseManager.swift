import SwiftUI
import Foundation
import Combine
#if canImport(Supabase)
import Supabase
#endif

// MARK: - Supabase Data Models

struct SupabaseCategory: Identifiable, Codable {
    let id: String
    let name: String
    let description: String?
    let coverImageUrl: String?
    let iconName: String?
    let displayOrder: Int?
    let isActive: Bool?
    
    enum CodingKeys: String, CodingKey {
        case id
        case name
        case description
        case coverImageUrl = "cover_image_url"
        case iconName = "icon_name"
        case displayOrder = "display_order"
        case isActive = "is_active"
    }
}

struct SupabaseStyle: Identifiable, Codable {
    let id: String
    let categoryId: String
    let name: String
    let description: String?
    let previewImageUrl: String?
    let imagecount: Int?
    let isPremium: Bool?
    let isPopular: Bool?
    let isNew: Bool?
    let displayOrder: Int?
    let prompt: String
    let negativePrompt: String?
    let tags: [String]?
    
    enum CodingKeys: String, CodingKey {
        case id
        case categoryId = "category_id"
        case name
        case description
        case previewImageUrl = "preview_image_url"
        case imagecount
        case isPremium = "is_premium"
        case isPopular = "is_popular"
        case isNew = "is_new"
        case displayOrder = "display_order"
        case prompt
        case negativePrompt = "negative_prompt"
        case tags
    }
    
    /// Returns `previewImageUrl` if set, otherwise builds the Supabase Storage URL
    /// from the style's `name` field: files/{name}.jpeg
    var displayImage: String {
        if let url = previewImageUrl, !url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return url
        }
        let encoded = name.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? name
        return "https://gxrqguzwkytdyrazsbtl.supabase.co/storage/v1/object/public/files/\(encoded).jpeg"
    }
}

// MARK: - Supabase Manager

@MainActor
final class SupabaseManager: ObservableObject {
    static let shared = SupabaseManager()
    
    // Supabase Configuration
    let supabaseURL = URL(string: "https://gxrqguzwkytdyrazsbtl.supabase.co")!
    let supabasePublishableKey = "sb_publishable_E4xYfkHUpdbhhYDmmTLNAg_9odkqdn-"
    
    @Published var categories: [SupabaseCategory] = []
    @Published var styles: [SupabaseStyle] = []
    @Published var isLoading = false
    @Published var errorMessage: String? = nil
    
    #if canImport(Supabase)
    private lazy var client: SupabaseClient = {
        SupabaseClient(
            supabaseURL: supabaseURL,
            supabaseKey: supabasePublishableKey,
            options: SupabaseClientOptions(
                auth: .init(emitLocalSessionAsInitialSession: true)
            )
        )
    }()
    #endif
    
    private init() {}
    
    /// Fetches Categories and Styles from Supabase Database
    func fetchCatalogData() async {
        isLoading = true
        errorMessage = nil
        
        #if canImport(Supabase)
        do {
            // Fetch active categories
            let fetchedCategories: [SupabaseCategory] = try await client
                .from("categories")
                .select()
                .eq("is_active", value: true)
                .order("display_order", ascending: true)
                .execute()
                .value
            
            // Fetch styles
            let fetchedStyles: [SupabaseStyle] = try await client
                .from("styles")
                .select()
                .order("display_order", ascending: true)
                .execute()
                .value
            
            self.categories = fetchedCategories
            self.styles = fetchedStyles
            print("✅ Supabase data loaded: \(fetchedCategories.count) categories, \(fetchedStyles.count) styles.")
        } catch {
            print("⚠️ Supabase Fetch Error: \(error.localizedDescription)")
            self.errorMessage = error.localizedDescription
        }
        #else
        print("ℹ️ Supabase SDK package is not yet added in SPM. Local catalog will be used.")
        #endif
        
        isLoading = false
    }
}
