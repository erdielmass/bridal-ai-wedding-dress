import SwiftUI
import Foundation
import Combine
#if canImport(FirebaseFirestore)
import FirebaseFirestore
import FirebaseCore
#endif

// MARK: - Firestore Document Models

struct FirestoreCategory: Identifiable, Codable {
    let id: String
    let name: String
    let order: Int
    let isActive: Bool
    let description: String?
    let image: String?

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case order
        case isActive
        case description
        case image
    }

    init(id: String, name: String, order: Int = 1, isActive: Bool = true, description: String? = nil, image: String? = nil) {
        self.id = id
        self.name = name
        self.order = order
        self.isActive = isActive
        self.description = description
        self.image = image
    }
}

struct FirestoreStyle: Identifiable, Codable {
    let id: String
    let categoryId: String
    let name: String?
    let description: String?
    let image: String?
    let isActive: Bool
    let isNew: Bool
    let isPopular: Bool
    let isPremium: Bool
    let negativePrompt: String?
    let order: Int
    let prompt: String?

    enum CodingKeys: String, CodingKey {
        case id
        case categoryId
        case name
        case description
        case image
        case isActive
        case isNew
        case isPopular
        case isPremium
        case negativePrompt
        case order
        case prompt
    }

    init(id: String, categoryId: String, name: String? = nil, description: String? = nil, image: String? = nil, isActive: Bool = true, isNew: Bool = false, isPopular: Bool = false, isPremium: Bool = false, negativePrompt: String? = nil, order: Int = 1, prompt: String? = nil) {
        self.id = id
        self.categoryId = categoryId
        self.name = name
        self.description = description
        self.image = image
        self.isActive = isActive
        self.isNew = isNew
        self.isPopular = isPopular
        self.isPremium = isPremium
        self.negativePrompt = negativePrompt
        self.order = order
        self.prompt = prompt
    }

    /// Default fallback image if `image` field is empty or nil
    var displayImage: String {
        if let img = image, !img.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return img
        }
        return "https://images.unsplash.com/photo-1594552072238-b8a33785b261?q=80&w=800&auto=format&fit=crop" // Default elegant wedding dress fallback photo URL
    }
}

// MARK: - Firestore Manager

@MainActor
final class FirestoreManager: ObservableObject {
    static let shared = FirestoreManager()

    @Published var categories: [FirestoreCategory] = []
    @Published var styles: [FirestoreStyle] = []
    @Published var isLoading = false
    @Published var errorMessage: String? = nil

    private init() {}

    /// Initializes Firebase SDK if needed
    func initializeFirebase() {
        #if canImport(FirebaseCore)
        if FirebaseApp.app() == nil {
            FirebaseApp.configure()
            print("✅ Firebase initialized successfully with GoogleService-Info.plist")
        }
        #endif
    }

    /// Fetches Categories and Styles from Firebase Firestore
    func fetchCatalogFromFirestore() async {
        isLoading = true
        errorMessage = nil

        #if canImport(FirebaseFirestore)
        let db = Firestore.firestore()

        do {
            // 1. Fetch Categories
            let catSnapshot = try await db.collection("categories")
                .whereField("isActive", isEqualTo: true)
                .order(by: "order")
                .getDocuments()

            var fetchedCategories: [FirestoreCategory] = []
            for doc in catSnapshot.documents {
                if let cat = try? doc.data(as: FirestoreCategory.self) {
                    fetchedCategories.append(cat)
                } else {
                    let data = doc.data()
                    let cat = FirestoreCategory(
                        id: (data["id"] as? String) ?? doc.documentID,
                        name: (data["name"] as? String) ?? "Kategori",
                        order: (data["order"] as? Int) ?? 1,
                        isActive: (data["isActive"] as? Bool) ?? true,
                        description: data["description"] as? String,
                        image: data["image"] as? String
                    )
                    fetchedCategories.append(cat)
                }
            }

            // 2. Fetch Styles
            let styleSnapshot = try await db.collection("styles")
                .getDocuments()

            var fetchedStyles: [FirestoreStyle] = []
            for doc in styleSnapshot.documents {
                if let style = try? doc.data(as: FirestoreStyle.self) {
                    fetchedStyles.append(style)
                } else {
                    let data = doc.data()
                    let style = FirestoreStyle(
                        id: (data["id"] as? String) ?? doc.documentID,
                        categoryId: (data["categoryId"] as? String) ?? "",
                        name: (data["name"] as? String) ?? (data["description"] as? String) ?? "Gelinlik Stili",
                        description: data["description"] as? String,
                        image: data["image"] as? String,
                        isActive: (data["isActive"] as? Bool) ?? true,
                        isNew: (data["isNew"] as? Bool) ?? false,
                        isPopular: (data["isPopular"] as? Bool) ?? false,
                        isPremium: (data["isPremium"] as? Bool) ?? false,
                        negativePrompt: data["negativePrompt"] as? String,
                        order: (data["order"] as? Int) ?? 1,
                        prompt: data["prompt"] as? String
                    )
                    fetchedStyles.append(style)
                }
            }

            self.categories = fetchedCategories
            self.styles = fetchedStyles
            print("✅ Firestore: Loaded \(fetchedCategories.count) categories and \(fetchedStyles.count) styles.")
        } catch {
            print("❌ Firestore Fetch Error: \(error.localizedDescription)")
            self.errorMessage = error.localizedDescription
        }
        #else
        print("ℹ️ FirebaseFirestore SDK package not yet added to Xcode SPM.")
        #endif

        isLoading = false
    }
}
