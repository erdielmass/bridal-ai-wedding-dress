import SwiftUI
import PhotosUI
import UIKit

// MARK: - Models

struct StyleItem: Identifiable {
    let id: String
    let name: String
    let note: String
    let kicker: String
    let gradientTop: Color
    let gradientBot: Color
    var imageUrl: String? = nil
    var prompt: String = ""
}

struct StyleSection: Identifiable {
    let id: String
    let kicker: String
    let title: String
    let items: [StyleItem]
}

struct SettingsRow: Identifiable {
    let id: String
    let label: String
    let hint: String
    let value: String
}

private let settingsRows: [SettingsRow] = [
    SettingsRow(id: "account", label: "Account",  hint: "Signed in as you@studio.app",      value: "Manage"),
    SettingsRow(id: "model",   label: "Model",    hint: "Generation engine",                 value: "v3 Turbo"),
    SettingsRow(id: "quality", label: "Quality",  hint: "Render resolution",                 value: "High"),
    SettingsRow(id: "credits", label: "Credits",  hint: "Renders remaining this month",       value: "128"),
    SettingsRow(id: "about",   label: "About",    hint: "Version, terms & privacy",           value: "1.0.0"),
]

// MARK: - App Enums

enum AppTab { case generate, explore, camera, favorites, settings }
enum GenerationPhase { case idle, running, done }

// MARK: - Haptic Engine (shared generators — avoids CoreHaptics -4805 "player not running" error)

enum HapticEngine {
    private static let light        = UIImpactFeedbackGenerator(style: .light)
    private static let soft         = UIImpactFeedbackGenerator(style: .soft)
    private static let medium       = UIImpactFeedbackGenerator(style: .medium)
    private static let notification = UINotificationFeedbackGenerator()

    static func prepare() {
        light.prepare()
        soft.prepare()
        medium.prepare()
        notification.prepare()
    }

    static func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        switch style {
        case .light:  light.impactOccurred()
        case .soft:   soft.impactOccurred()
        case .medium: medium.impactOccurred()
        default:      UIImpactFeedbackGenerator(style: style).impactOccurred()
        }
    }

    static func notify(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        notification.notificationOccurred(type)
    }
}

// MARK: - Design Tokens

extension Color {
    static let accent = Color(red: 0.48, green: 0.28, blue: 1.0)
    static let accentDark = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.70, green: 0.58, blue: 1.0, alpha: 1)
            : UIColor(red: 0.35, green: 0.15, blue: 0.88, alpha: 1)
    })
}

// Tactile press feedback for all card buttons
struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1.0)
            .opacity(configuration.isPressed ? 0.88 : 1.0)
            .animation(.spring(response: 0.22, dampingFraction: 0.65), value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed { HapticEngine.impact(.light) }
            }
    }
}

// MARK: - Root View

struct ContentView: View {
    @AppStorage("appTheme") private var appTheme: String = "system"
    @State private var selectedTab: AppTab = .generate
    @State private var selectedItem: StyleItem? = nil
    @State private var selectedCategoryItems: [StyleItem] = []

    private var preferredColorScheme: ColorScheme? {
        switch appTheme {
        case "light": return .light
        case "dark":  return .dark
        default:      return nil
        }
    }

    var body: some View {
        ZStack {
            HomeView(
                selectedTab: $selectedTab,
                onOpenStyle: { item, items in
                    selectedItem = item
                    selectedCategoryItems = items
                }
            )

            if let item = selectedItem {
                DetailView(item: item, categoryItems: selectedCategoryItems) { selectedItem = nil }
                    .transition(.asymmetric(
                        insertion: .move(edge: .trailing).combined(with: .opacity),
                        removal:   .move(edge: .trailing).combined(with: .opacity)
                    ))
                    .zIndex(1)
            }
        }
        .preferredColorScheme(preferredColorScheme)
        .animation(.spring(response: 0.38, dampingFraction: 0.85), value: selectedItem?.id)
    }
}

// MARK: - Home View

struct HomeView: View {
    @Binding var selectedTab: AppTab
    let onOpenStyle: (StyleItem, [StyleItem]) -> Void
    @State private var showPaywall = false

    var body: some View {
        VStack(spacing: 0) {
            // Header
            VStack(alignment: .leading, spacing: 4) {
                // Top row: app label + action buttons
                HStack(alignment: .center) {
                    Text("BRIDAL ATELIER")
                        .font(.system(size: 11, weight: .semibold))
                        .kerning(1.5)
                        .foregroundColor(.accent)
                    Spacer()
                    HStack(spacing: 10) {
                        // Credits pill — tap → paywall
                        Button { showPaywall = true } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "sparkles")
                                    .font(.system(size: 11, weight: .semibold))
                                Text("128")
                                    .font(.system(size: 13, weight: .bold))
                            }
                            .foregroundColor(.white)
                            .padding(.horizontal, 13)
                            .padding(.vertical, 8)
                            .background(
                                Capsule()
                                    .fill(LinearGradient(colors: [.accent, .accentDark], startPoint: .leading, endPoint: .trailing))
                            )
                            .shadow(color: Color.accent.opacity(0.35), radius: 8, y: 4)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("128 credits remaining — tap to upgrade")

                        // Settings button
                        Button {
                            withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                                selectedTab = .settings
                            }
                        } label: {
                            Circle()
                                .fill(LinearGradient(colors: [.accent, .accentDark], startPoint: .topLeading, endPoint: .bottomTrailing))
                                .frame(width: 38, height: 38)
                                .overlay(Image(systemName: "gearshape.fill").font(.system(size: 15)).foregroundColor(.white))
                                .shadow(color: Color.accent.opacity(0.38), radius: 7, y: 4)
                        }
                        .accessibilityLabel("Settings")
                    }
                    .sheet(isPresented: $showPaywall) {
                        PaywallView()
                    }
                }

            }
            .padding(.horizontal, 22)
            .padding(.top, 6)
            .padding(.bottom, 14)

            // Tab content — views kept alive with opacity to avoid re-creation on tab switch
            ZStack {
                GenerateTabView(onOpenStyle: onOpenStyle)
                    .opacity(selectedTab == .generate ? 1 : 0)
                    .allowsHitTesting(selectedTab == .generate)
                ExploreTabView(onOpenStyle: onOpenStyle)
                    .opacity(selectedTab == .explore ? 1 : 0)
                    .allowsHitTesting(selectedTab == .explore)
                CameraTabView()
                    .opacity(selectedTab == .camera ? 1 : 0)
                    .allowsHitTesting(selectedTab == .camera)
                FavoritesTabView()
                    .opacity(selectedTab == .favorites ? 1 : 0)
                    .allowsHitTesting(selectedTab == .favorites)
                SettingsTabView()
                    .opacity(selectedTab == .settings ? 1 : 0)
                    .allowsHitTesting(selectedTab == .settings)
            }
            .animation(.easeInOut(duration: 0.18), value: selectedTab)
        }
        .background(Color(.systemBackground))
        // Tab bar floats over content as a safe-area inset — no opaque band between content and pill
        .safeAreaInset(edge: .bottom, spacing: 0) {
            CustomTabBar(selectedTab: $selectedTab)
        }
    }
}

// MARK: - Generate Tab

struct GenerateTabView: View {
    let onOpenStyle: (StyleItem, [StyleItem]) -> Void

    @ObservedObject private var firestoreManager = FirestoreManager.shared
    @ObservedObject private var supabaseManager = SupabaseManager.shared

    private var currentCatalog: [StyleSection] {
        if !supabaseManager.categories.isEmpty {
            return supabaseManager.categories.map { cat in
                let catStyles = supabaseManager.styles.filter { $0.categoryId == cat.id }
                let items: [StyleItem] = catStyles.map { style in
                    StyleItem(
                        id: style.id,
                        name: style.name,
                        note: style.description ?? "",
                        kicker: String(format: "%02d", cat.displayOrder ?? 1),
                        gradientTop: Color(red: 0.85, green: 0.65, blue: 0.70),
                        gradientBot: Color(red: 0.60, green: 0.35, blue: 0.45),
                        imageUrl: style.displayImage,
                        prompt: style.prompt
                    )
                }
                return StyleSection(
                    id: cat.id,
                    kicker: String(format: "%02d", cat.displayOrder ?? 1),
                    title: cat.name,
                    items: items.isEmpty ? [
                        StyleItem(
                            id: "\(cat.id)_default",
                            name: "Gelinlik Modeli",
                            note: cat.description ?? "Özel gelinlik tasarımı",
                            kicker: "01",
                            gradientTop: Color(red: 0.90, green: 0.75, blue: 0.80),
                            gradientBot: Color(red: 0.65, green: 0.40, blue: 0.50),
                            imageUrl: "https://images.unsplash.com/photo-1594552072238-b8a33785b261?q=80&w=800&auto=format&fit=crop"
                        )
                    ] : items
                )
            }
        } else if !firestoreManager.categories.isEmpty {
            return firestoreManager.categories.map { cat in
                let catStyles = firestoreManager.styles.filter { $0.categoryId == cat.id }
                let items: [StyleItem] = catStyles.map { style in
                    StyleItem(
                        id: style.id,
                        name: style.name ?? (style.description ?? "Gelinlik Modeli"),
                        note: style.description ?? "",
                        kicker: String(format: "%02d", cat.order),
                        gradientTop: Color(red: 0.85, green: 0.65, blue: 0.70),
                        gradientBot: Color(red: 0.60, green: 0.35, blue: 0.45),
                        imageUrl: style.displayImage,
                        prompt: style.prompt ?? ""
                    )
                }
                return StyleSection(
                    id: cat.id,
                    kicker: String(format: "%02d", cat.order),
                    title: cat.name,
                    items: items.isEmpty ? [
                        StyleItem(
                            id: "\(cat.id)_default",
                            name: "Gelinlik Modeli",
                            note: cat.description ?? "Özel gelinlik tasarımı",
                            kicker: "01",
                            gradientTop: Color(red: 0.90, green: 0.75, blue: 0.80),
                            gradientBot: Color(red: 0.65, green: 0.40, blue: 0.50),
                            imageUrl: "https://images.unsplash.com/photo-1594552072238-b8a33785b261?q=80&w=800&auto=format&fit=crop"
                        )
                    ] : items
                )
            }
        }
        return []
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                if supabaseManager.isLoading && supabaseManager.categories.isEmpty {
                    SkeletonGenerateView()
                        .padding(.top, 18)
                        .transition(.opacity)
                } else {
                    let featuredEntries: [FeaturedCarouselView.Entry] = Array(currentCatalog.prefix(10)).compactMap { section in
                        guard let first = section.items.first else { return nil }
                        return .init(item: first, sectionTitle: section.title, categoryItems: section.items)
                    }
                    if !featuredEntries.isEmpty {
                        FeaturedCarouselView(entries: featuredEntries, onOpenStyle: onOpenStyle)
                            .padding(.horizontal, 22)
                            .padding(.top, 18)
                    }

                    ForEach(currentCatalog) { section in
                        let sectionItems = section.items
                        SectionRowView(section: section, onOpenStyle: { item in onOpenStyle(item, sectionItems) })
                            .padding(.top, 20)
                    }
                }
            }
            .padding(.bottom, 24)
            .animation(.easeInOut(duration: 0.35), value: supabaseManager.isLoading)
        }
    }
}

// MARK: - Featured Carousel (10 slides · pill dots · 3s auto-advance)

struct FeaturedCarouselView: View {
    struct Entry {
        let item: StyleItem
        let sectionTitle: String
        let categoryItems: [StyleItem]
    }

    let entries: [Entry]
    let onOpenStyle: (StyleItem, [StyleItem]) -> Void

    @State private var currentIndex: Int = 0

    var body: some View {
        VStack(spacing: 14) {
            TabView(selection: $currentIndex) {
                ForEach(Array(entries.enumerated()), id: \.offset) { index, entry in
                    FeaturedCardView(
                        item: entry.item,
                        sectionTitle: entry.sectionTitle,
                        onOpen: { onOpenStyle($0, entry.categoryItems) }
                    )
                    .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .aspectRatio(5/4, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 22))

            // Pill dot indicators
            HStack(spacing: 5) {
                ForEach(0..<entries.count, id: \.self) { i in
                    Capsule()
                        .fill(i == currentIndex ? Color.accent : Color.secondary.opacity(0.28))
                        .frame(width: i == currentIndex ? 22 : 7, height: 7)
                        .animation(.spring(response: 0.38, dampingFraction: 0.72), value: currentIndex)
                }
            }
        }
        .task {
            guard entries.count > 1 else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(3))
                withAnimation(.easeInOut(duration: 0.55)) {
                    currentIndex = (currentIndex + 1) % entries.count
                }
            }
        }
    }
}

// MARK: - Featured Card

struct FeaturedCardView: View {
    let item: StyleItem
    let sectionTitle: String
    let onOpen: (StyleItem) -> Void

    @State private var shineX: CGFloat = -1.0

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            // Background Image or Color Gradient Fallback
            let validUrlString = (item.imageUrl?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
                ? item.imageUrl!
                : "https://images.unsplash.com/photo-1594552072238-b8a33785b261?q=80&w=800&auto=format&fit=crop"

            if let url = URL(string: validUrlString) {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFill()
                    default:
                        LinearGradient(
                            colors: [item.gradientTop, item.gradientBot],
                            startPoint: .topTrailing, endPoint: .bottomLeading
                        )
                    }
                }
                .aspectRatio(5/4, contentMode: .fill)
            } else {
                LinearGradient(
                    colors: [item.gradientTop, item.gradientBot],
                    startPoint: .topTrailing, endPoint: .bottomLeading
                )
                .aspectRatio(5/4, contentMode: .fill)
            }

            // Scrim
            LinearGradient(
                stops: [
                    .init(color: .black.opacity(0.84), location: 0),
                    .init(color: .black.opacity(0.30), location: 0.33),
                    .init(color: .clear, location: 0.62),
                ],
                startPoint: .bottom, endPoint: .top
            )
            .clipShape(RoundedRectangle(cornerRadius: 22))

            // Shine sweep
            GeometryReader { geo in
                LinearGradient(
                    colors: [.clear, .white.opacity(0.22), .clear],
                    startPoint: .leading, endPoint: .trailing
                )
                .frame(width: geo.size.width * 0.45)
                .rotationEffect(.degrees(18))
                .offset(x: shineX * geo.size.width * 1.6)
                .allowsHitTesting(false)
            }
            .clipShape(RoundedRectangle(cornerRadius: 22))

            // Featured badge (top-left)
            VStack(alignment: .leading) {
                Text("FEATURED")
                    .font(.system(size: 11, weight: .semibold))
                    .kerning(1.8)
                    .foregroundColor(.white)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 6)
                    .background(.ultraThinMaterial)
                    .clipShape(Capsule())
                    .overlay(Capsule().strokeBorder(.white.opacity(0.28), lineWidth: 1))
                Spacer()
            }
            .padding(15)

            // Bottom content
            VStack(alignment: .leading, spacing: 0) {
                Text("\(item.kicker) · \(sectionTitle.uppercased())")
                    .font(.system(size: 11, weight: .semibold))
                    .kerning(2.5)
                    .foregroundColor(.white.opacity(0.72))
                    .padding(.bottom, 5)
                Text(item.name.uppercased())
                    .font(.system(size: 31, weight: .black))
                    .kerning(0.6)
                    .foregroundColor(.white)
                    .lineLimit(2)
                Text(item.note)
                    .font(.system(size: 12.5))
                    .foregroundColor(.white.opacity(0.84))
                    .fixedSize(horizontal: false, vertical: true)
                    .lineSpacing(3)
                    .padding(.top, 6)
                    .padding(.bottom, 13)
                Button(action: { onOpen(item) }) {
                    Text("TRY THIS STYLE")
                        .font(.system(size: 13, weight: .bold))
                        .kerning(0.8)
                        .foregroundColor(.black.opacity(0.78))
                        .padding(.horizontal, 22)
                        .padding(.vertical, 11)
                        .background(.white.opacity(0.92))
                        .clipShape(Capsule())
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("Try \(item.name) style")
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 18)
        }
        .clipShape(RoundedRectangle(cornerRadius: 22))
        .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(.white.opacity(0.22), lineWidth: 1))
        .shadow(color: .black.opacity(0.22), radius: 22, y: 10)
        .onAppear {
            shineX = -1.0
            withAnimation(.linear(duration: 4.6).repeatForever(autoreverses: false).delay(1.2)) {
                shineX = 1.4
            }
        }
    }
}

// MARK: - Scroll offset preference key (for jelly effect)

private struct HScrollOffsetKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}


// MARK: - Section Row (snap + jelly + haptics)

struct SectionRowView: View {
    let section: StyleSection
    let onOpenStyle: (StyleItem) -> Void

    @State private var snappedID: String? = nil
    @State private var jellyAngle: Double = 0
    @State private var prevOffset: CGFloat = 0

    private let haptics = UISelectionFeedbackGenerator()

    private func isActive(_ item: StyleItem) -> Bool {
        if let id = snappedID { return id == item.id }
        return section.items.first?.id == item.id
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(LinearGradient(colors: [.accent, .accentDark], startPoint: .top, endPoint: .bottom))
                    .frame(width: 4, height: 22)
                Text(section.title.uppercased())
                    .font(.system(size: 20, weight: .black))
                    .kerning(0.3)
            }
            .padding(.horizontal, 22)
            .padding(.bottom, 12)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 15) {
                    ForEach(section.items) { item in
                        StyleCardView(item: item, isActive: isActive(item), onOpen: onOpenStyle)
                            .frame(width: 180, height: 240)
                            .rotation3DEffect(
                                .degrees(jellyAngle),
                                axis: (x: 0, y: 1, z: 0),
                                perspective: 0.6
                            )
                    }
                }
                .scrollTargetLayout()
                .background(
                    GeometryReader { geo in
                        Color.clear.preference(
                            key: HScrollOffsetKey.self,
                            value: geo.frame(in: .named("hscroll-\(section.id)")).minX
                        )
                    }
                )
                .padding(.horizontal, 22)
                .padding(.vertical, 2)
                .padding(.bottom, 8)
            }
            .coordinateSpace(name: "hscroll-\(section.id)")
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $snappedID)
            .onPreferenceChange(HScrollOffsetKey.self) { offset in
                let delta = offset - prevOffset
                prevOffset = offset
                guard abs(delta) > 1 else { return }
                let target = max(-7.0, min(7.0, Double(-delta) * 0.10))
                withAnimation(.interactiveSpring(response: 0.16, dampingFraction: 0.55)) {
                    jellyAngle = target
                }
                withAnimation(.spring(response: 0.50, dampingFraction: 0.52).delay(0.08)) {
                    jellyAngle = 0
                }
            }
            .onChange(of: snappedID) { _, _ in haptics.selectionChanged() }
            .onAppear { haptics.prepare() }
        }
    }
}

// MARK: - Style Card (3:4)

struct StyleCardView: View {
    let item: StyleItem
    var isActive: Bool = false
    let onOpen: (StyleItem) -> Void

    var body: some View {
        Button(action: { onOpen(item) }) {
            ZStack(alignment: .bottomLeading) {
                // Background Image or Color Gradient Fallback
                let validUrlString = (item.imageUrl?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
                    ? item.imageUrl!
                    : "https://images.unsplash.com/photo-1594552072238-b8a33785b261?q=80&w=800&auto=format&fit=crop"

                Color.clear // anchor ZStack to fill parent frame

                if let url = URL(string: validUrlString) {
                    AsyncImage(url: url) { phase in
                        switch phase {
                        case .success(let image):
                            image
                                .resizable()
                                .scaledToFill()
                                .frame(width: 180, height: 240)
                                .clipped()
                        default:
                            ZStack {
                                LinearGradient(
                                    colors: [item.gradientTop, item.gradientBot],
                                    startPoint: .topLeading, endPoint: .bottomTrailing
                                )
                                Image(systemName: "sparkles")
                                    .font(.system(size: 32))
                                    .foregroundColor(.white.opacity(0.4))
                            }
                            .frame(width: 180, height: 240)
                        }
                    }
                } else {
                    LinearGradient(
                        colors: [item.gradientTop, item.gradientBot],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    )
                    .frame(width: 180, height: 240)
                }

                LinearGradient(
                    stops: [
                        .init(color: .black.opacity(0.85), location: 0),
                        .init(color: .black.opacity(0.28), location: 0.38),
                        .init(color: .clear, location: 0.6),
                    ],
                    startPoint: .bottom, endPoint: .top
                )

                // Active card: corner shine
                RadialGradient(
                    colors: [Color.white.opacity(0.22), Color.clear],
                    center: .topLeading, startRadius: 0, endRadius: 110
                )
                .opacity(isActive ? 1 : 0)
                .allowsHitTesting(false)

                VStack(alignment: .leading, spacing: 8) {
                    Text(item.name.uppercased())
                        .font(.system(size: 16, weight: .black))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                    // Active → accent gradient pill; inactive → frosted white pill
                    Text("TRY STYLE")
                        .font(.system(size: 11, weight: .bold))
                        .kerning(0.4)
                        .foregroundColor(isActive ? .white : .black.opacity(0.78))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background {
                            if isActive {
                                Capsule()
                                    .fill(LinearGradient(
                                        colors: [.accent, .accentDark],
                                        startPoint: .leading, endPoint: .trailing
                                    ))
                            } else {
                                Capsule().fill(.white.opacity(0.92))
                            }
                        }
                }
                .padding(.horizontal, 15)
                .padding(.bottom, 16)
            }
            .clipShape(RoundedRectangle(cornerRadius: 22))
            .overlay(
                RoundedRectangle(cornerRadius: 22).strokeBorder(
                    // Active: bright white ring; inactive: barely-there white
                    isActive ? Color.white.opacity(0.88) : Color.white.opacity(0.20),
                    lineWidth: isActive ? 2.5 : 1
                )
            )
            .shadow(
                color: isActive ? Color.accent.opacity(0.32) : .black.opacity(0.14),
                radius: isActive ? 20 : 12,
                y: isActive ? 9 : 6
            )
            .scaleEffect(isActive ? 1.03 : 1.0)
            .animation(.spring(response: 0.32, dampingFraction: 0.72), value: isActive)
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("Try \(item.name) style")
    }
}

// MARK: - Explore Tab

struct ExploreTabView: View {
    let onOpenStyle: (StyleItem, [StyleItem]) -> Void
    private let columns = [GridItem(.flexible(), spacing: 15), GridItem(.flexible(), spacing: 15)]
    @State private var appeared = false
    @ObservedObject private var supabaseManager = SupabaseManager.shared
    @ObservedObject private var firestoreManager = FirestoreManager.shared

    private var exploreItems: [StyleItem] {
        if !supabaseManager.styles.isEmpty {
            return supabaseManager.styles.map { style in
                StyleItem(
                    id: style.id,
                    name: style.name,
                    note: style.description ?? "",
                    kicker: "01",
                    gradientTop: Color(red: 0.85, green: 0.65, blue: 0.70),
                    gradientBot: Color(red: 0.60, green: 0.35, blue: 0.45),
                    imageUrl: style.displayImage,
                    prompt: style.prompt
                )
            }
        } else if !firestoreManager.styles.isEmpty {
            return firestoreManager.styles.map { style in
                StyleItem(
                    id: style.id,
                    name: style.name ?? (style.description ?? "Gelinlik Modeli"),
                    note: style.description ?? "",
                    kicker: "01",
                    gradientTop: Color(red: 0.85, green: 0.65, blue: 0.70),
                    gradientBot: Color(red: 0.60, green: 0.35, blue: 0.45),
                    imageUrl: style.displayImage,
                    prompt: style.prompt ?? ""
                )
            }
        }
        return []
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            if exploreItems.isEmpty {
                VStack(spacing: 16) {
                    Image(systemName: "photo.on.rectangle.angled")
                        .font(.system(size: 44))
                        .foregroundColor(.secondary)
                    Text("Stiller yükleniyor…")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 80)
            } else {
                let items = exploreItems
                LazyVGrid(columns: columns, spacing: 15) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        ExploreCardView(item: item, onOpen: { onOpenStyle($0, items) }, index: index)
                            .opacity(appeared ? 1 : 0)
                            .offset(y: appeared ? 0 : 22)
                            .animation(
                                .spring(response: 0.48, dampingFraction: 0.76)
                                .delay(Double(index) * 0.055),
                                value: appeared
                            )
                    }
                }
                .padding(.horizontal, 22)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
        }
        .onAppear {
            appeared = false
            Task {
                try? await Task.sleep(for: .milliseconds(50))
                appeared = true
            }
        }
    }
}

// MARK: - Explore Card (1:1)

struct ExploreCardView: View {
    let item: StyleItem
    let onOpen: (StyleItem) -> Void
    var index: Int = 0

    private var cardRatio: CGFloat { index % 2 == 0 ? 1.0 : 0.82 }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            // Color-coded gradient background
            RoundedRectangle(cornerRadius: 22)
                .fill(LinearGradient(
                    colors: [item.gradientTop, item.gradientBot],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                ))
                .aspectRatio(cardRatio, contentMode: .fill)

            // Kicker badge top-left
            VStack(alignment: .leading) {
                Text(item.kicker)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.white.opacity(0.9))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(.ultraThinMaterial)
                    .clipShape(Capsule())
                    .overlay(Capsule().strokeBorder(.white.opacity(0.25), lineWidth: 0.5))
                Spacer()
            }
            .padding(10)

            LinearGradient(
                stops: [
                    .init(color: .black.opacity(0.85), location: 0),
                    .init(color: .black.opacity(0.22), location: 0.4),
                    .init(color: .clear, location: 0.62),
                ],
                startPoint: .bottom, endPoint: .top
            )

            HStack(alignment: .bottom, spacing: 6) {
                Text(item.name.uppercased())
                    .font(.system(size: 14, weight: .black))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Spacer(minLength: 4)
                Button(action: { onOpen(item) }) {
                    Text("TRY")
                        .font(.system(size: 11, weight: .bold))
                        .kerning(0.5)
                        .foregroundColor(.black.opacity(0.78))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 5)
                        .background(.white.opacity(0.92))
                        .clipShape(Capsule())
                        .frame(minWidth: 44, minHeight: 44, alignment: .center)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("Try \(item.name) style")
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 11)
        }
        .clipShape(RoundedRectangle(cornerRadius: 22))
        .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(.white.opacity(0.22), lineWidth: 1))
        .shadow(color: .black.opacity(0.15), radius: 12, y: 6)
    }
}

// MARK: - Paywall

struct PaywallView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var selectedPlan: PaywallPlan = .annual
    @State private var appeared = false

    enum PaywallPlan { case annual, monthly }

    private let features: [(icon: String, title: String, subtitle: String)] = [
        ("infinity",               "Sınırsız Üretim",   "Kredi sınırı olmadan istediğin kadar oluştur"),
        ("wand.and.stars",         "Premium Stiller",    "Özel ve yeni çıkan stillere öncelikli erişim"),
        ("bolt.fill",              "Öncelikli İşlem",    "Reklamlar olmadan anında sonuç"),
        ("arrow.down.circle.fill", "HD İndirme",         "Yüksek çözünürlüklü fotoğrafları kaydet"),
    ]

    var body: some View {
        ZStack(alignment: .topTrailing) {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {

                    // ── Hero header ──────────────────────────────────────
                    ZStack(alignment: .bottom) {
                        LinearGradient(
                            colors: [.accent, Color(red: 0.58, green: 0.32, blue: 1.0)],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        )
                        // Subtle light burst
                        RadialGradient(
                            colors: [.white.opacity(0.22), .clear],
                            center: .init(x: 0.5, y: 0.25),
                            startRadius: 0, endRadius: 220
                        )
                        .allowsHitTesting(false)

                        VStack(spacing: 14) {
                            ZStack {
                                Circle()
                                    .fill(.white.opacity(0.18))
                                    .frame(width: 76, height: 76)
                                Image(systemName: "sparkles")
                                    .font(.system(size: 32, weight: .semibold))
                                    .foregroundColor(.white)
                            }
                            .shadow(color: .white.opacity(0.30), radius: 20, y: 0)

                            VStack(spacing: 6) {
                                Text("BRIDAL ATELIER")
                                    .font(.system(size: 11, weight: .semibold))
                                    .kerning(2.0)
                                    .foregroundColor(.white.opacity(0.70))
                                Text("PRO'ya Geç")
                                    .font(.system(size: 34, weight: .black))
                                    .foregroundColor(.white)
                                Text("Sınırları ortadan kaldır, en iyi\nfotoğrafların oluşsun.")
                                    .font(.system(size: 14))
                                    .foregroundColor(.white.opacity(0.75))
                                    .multilineTextAlignment(.center)
                            }
                        }
                        .padding(.top, 60)
                        .padding(.bottom, 40)
                        .scaleEffect(appeared ? 1 : 0.88)
                        .opacity(appeared ? 1 : 0)
                        .animation(.spring(response: 0.50, dampingFraction: 0.72).delay(0.05), value: appeared)
                    }
                    // Bottom curve
                    .clipShape(
                        UnevenRoundedRectangle(
                            bottomLeadingRadius: 32,
                            bottomTrailingRadius: 32
                        )
                    )

                    // ── Features ─────────────────────────────────────────
                    VStack(spacing: 10) {
                        ForEach(Array(features.enumerated()), id: \.offset) { i, feat in
                            HStack(spacing: 14) {
                                ZStack {
                                    Circle()
                                        .fill(Color.accent.opacity(0.10))
                                        .frame(width: 42, height: 42)
                                    Image(systemName: feat.icon)
                                        .font(.system(size: 16, weight: .semibold))
                                        .foregroundColor(.accent)
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(feat.title)
                                        .font(.system(size: 14, weight: .semibold))
                                    Text(feat.subtitle)
                                        .font(.system(size: 12))
                                        .foregroundColor(.secondary)
                                }
                                Spacer()
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 18))
                                    .foregroundColor(.accent)
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                            .background(Color(.systemGray6), in: RoundedRectangle(cornerRadius: 14))
                            .offset(y: appeared ? 0 : 18)
                            .opacity(appeared ? 1 : 0)
                            .animation(.spring(response: 0.46, dampingFraction: 0.78).delay(0.14 + Double(i) * 0.06), value: appeared)
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.top, 28)

                    // ── Plan picker ───────────────────────────────────────
                    HStack(spacing: 12) {
                        planButton(.annual,  title: "Yıllık",  price: "₺399", badge: "EN POPÜLER", note: "₺33/ay · %50 tasarruf")
                        planButton(.monthly, title: "Aylık",   price: "₺79",  badge: nil,          note: "Her ay yenilenir")
                    }
                    .padding(.horizontal, 22)
                    .padding(.top, 22)
                    .offset(y: appeared ? 0 : 18)
                    .opacity(appeared ? 1 : 0)
                    .animation(.spring(response: 0.46, dampingFraction: 0.78).delay(0.38), value: appeared)

                    // ── CTA ───────────────────────────────────────────────
                    Button {
                        // RevenueCat purchase call goes here
                    } label: {
                        Text("Hemen Başla")
                            .font(.system(size: 17, weight: .black))
                            .kerning(0.3)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 56)
                            .background(
                                LinearGradient(colors: [.accent, .accentDark], startPoint: .leading, endPoint: .trailing)
                            )
                            .clipShape(Capsule())
                            .shadow(color: Color.accent.opacity(0.42), radius: 16, y: 7)
                    }
                    .buttonStyle(PressStyle())
                    .padding(.horizontal, 22)
                    .padding(.top, 22)
                    .offset(y: appeared ? 0 : 16)
                    .opacity(appeared ? 1 : 0)
                    .animation(.spring(response: 0.46, dampingFraction: 0.78).delay(0.44), value: appeared)

                    Button { dismiss() } label: {
                        Text("Şimdi değil")
                            .font(.system(size: 13))
                            .foregroundColor(.secondary)
                            .padding(.vertical, 16)
                    }

                    Text("Abonelik otomatik yenilenir. İstediğin zaman iptal edebilirsin.")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary.opacity(0.55))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                        .padding(.bottom, 32)
                }
            }
            .background(Color(.systemBackground))

            // ── X close button ────────────────────────────────────────
            Button { dismiss() } label: {
                ZStack {
                    Circle()
                        .fill(.white.opacity(0.22))
                        .frame(width: 34, height: 34)
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.white)
                }
            }
            .padding(.top, 16)
            .padding(.trailing, 20)
            .buttonStyle(.plain)
        }
        .onAppear { appeared = true }
    }

    @ViewBuilder
    private func planButton(_ plan: PaywallPlan, title: String, price: String, badge: String?, note: String) -> some View {
        let sel = selectedPlan == plan
        Button { withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) { selectedPlan = plan } } label: {
            VStack(spacing: 6) {
                if let badge {
                    Text(badge)
                        .font(.system(size: 8, weight: .black))
                        .kerning(0.8)
                        .foregroundColor(.white)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Color.accent, in: Capsule())
                } else {
                    Color.clear.frame(height: 20)
                }
                Text(price)
                    .font(.system(size: 26, weight: .black))
                    .foregroundColor(sel ? .accent : .primary)
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(sel ? .accent : .secondary)
                Text(note)
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(
                RoundedRectangle(cornerRadius: 18)
                    .fill(sel ? Color.accent.opacity(0.08) : Color(.systemGray6))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18)
                            .strokeBorder(sel ? Color.accent.opacity(0.75) : Color.clear, lineWidth: 2)
                    )
            )
            .animation(.spring(response: 0.28, dampingFraction: 0.72), value: sel)
        }
        .buttonStyle(PressStyle())
    }
}

// MARK: - Settings Tab

private let settingsSections: [(title: String, ids: [String])] = [
    ("Account",     ["account"]),
    ("Generation",  ["model", "quality"]),
    ("App",         ["about"]),
]

struct SettingsTabView: View {
    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 22) {
                CreditsProgressSection()

                AppearanceSettingsSection()

                ForEach(settingsSections, id: \.title) { section in
                    let rows = settingsRows.filter { section.ids.contains($0.id) }
                    VStack(alignment: .leading, spacing: 8) {
                        Text(section.title.uppercased())
                            .font(.system(size: 11, weight: .semibold))
                            .kerning(1.6)
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 4)

                        VStack(spacing: 0) {
                            ForEach(Array(rows.enumerated()), id: \.element.id) { i, row in
                                HStack(spacing: 12) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(row.label)
                                            .font(.system(size: 15, weight: .semibold))
                                        Text(row.hint)
                                            .font(.system(size: 12))
                                            .foregroundColor(.secondary)
                                    }
                                    Spacer()
                                    Text(row.value)
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundColor(.accentDark)
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundColor(.secondary.opacity(0.6))
                                }
                                .padding(.horizontal, 18)
                                .padding(.vertical, 14)
                                .frame(minHeight: 56)
                                .accessibilityElement(children: .combine)
                                .accessibilityLabel("\(row.label), \(row.value). \(row.hint)")
                                .accessibilityAddTraits(.isButton)

                                if i < rows.count - 1 {
                                    Divider().padding(.horizontal, 18)
                                }
                            }
                        }
                        .background(Color(.systemGray6))
                        .clipShape(RoundedRectangle(cornerRadius: 18))
                    }
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 10)
            .padding(.bottom, 24)
        }
    }
}

struct AppearanceSettingsSection: View {
    @AppStorage("appTheme") private var appTheme: String = "system"

    private let options: [(id: String, label: String, icon: String)] = [
        ("system", "System", "circle.righthalf.filled"),
        ("light",  "Light",  "sun.max.fill"),
        ("dark",   "Dark",   "moon.fill")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("APPEARANCE")
                .font(.system(size: 11, weight: .semibold))
                .kerning(1.6)
                .foregroundColor(.secondary)
                .padding(.horizontal, 4)

            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Theme Mode")
                            .font(.system(size: 15, weight: .semibold))
                        Text("System default, Light or Dark")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                }

                HStack(spacing: 8) {
                    ForEach(options, id: \.id) { option in
                        let isSelected = appTheme == option.id
                        Button {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.75)) {
                                appTheme = option.id
                                HapticEngine.impact(.light)
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: option.icon)
                                    .font(.system(size: 13, weight: .semibold))
                                Text(option.label)
                                    .font(.system(size: 13, weight: .semibold))
                            }
                            .foregroundColor(isSelected ? .white : .primary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(
                                ZStack {
                                    if isSelected {
                                        LinearGradient(
                                            colors: [.accent, .accentDark],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                        .clipShape(RoundedRectangle(cornerRadius: 12))
                                        .shadow(color: Color.accent.opacity(0.35), radius: 6, y: 3)
                                    } else {
                                        Color(.systemBackground).opacity(0.6)
                                            .clipShape(RoundedRectangle(cornerRadius: 12))
                                    }
                                }
                            )
                        }
                        .buttonStyle(PressStyle())
                    }
                }
            }
            .padding(16)
            .background(Color(.systemGray6))
            .clipShape(RoundedRectangle(cornerRadius: 18))
        }
    }
}

struct CreditsProgressSection: View {
    private let remaining = 128
    private let total     = 200
    private var fraction: Double { Double(remaining) / Double(total) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("MONTHLY CREDITS")
                        .font(.system(size: 10, weight: .semibold))
                        .kerning(1.8)
                        .foregroundColor(.secondary)
                    HStack(alignment: .lastTextBaseline, spacing: 5) {
                        Text("\(remaining)")
                            .font(.system(size: 30, weight: .black))
                        Text("/ \(total) remaining")
                            .font(.system(size: 13))
                            .foregroundColor(.secondary)
                    }
                    Text("Resets in 8 days")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary.opacity(0.7))
                }
                Spacer()
                CreditsArcBadge(credits: remaining, total: total)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color.accent.opacity(0.15))
                        .frame(height: 7)
                    RoundedRectangle(cornerRadius: 4)
                        .fill(LinearGradient(colors: [.accent, .accentDark], startPoint: .leading, endPoint: .trailing))
                        .frame(width: geo.size.width * fraction, height: 7)
                }
            }
            .frame(height: 7)
        }
        .padding(18)
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }
}

// MARK: - Camera Tab (placeholder)

struct CameraTabView: View {
    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "camera.fill")
                .font(.system(size: 60))
                .foregroundColor(.accent.opacity(0.35))
            Text("Camera")
                .font(.system(size: 22, weight: .bold))
                .foregroundColor(.secondary)
            Text("Coming soon")
                .font(.system(size: 15))
                .foregroundColor(.secondary.opacity(0.55))
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Favorites Tab (placeholder)

struct FavoritesTabView: View {
    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "heart.fill")
                .font(.system(size: 60))
                .foregroundColor(.accent.opacity(0.35))
            Text("Favorites")
                .font(.system(size: 22, weight: .bold))
                .foregroundColor(.secondary)
            Text("Kaydettiğin stiller burada görünür")
                .font(.system(size: 15))
                .foregroundColor(.secondary.opacity(0.55))
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Custom Tab Bar (Liquid Glass · single pill · 5 tabs · inset centre circle)

struct CustomTabBar: View {
    @Binding var selectedTab: AppTab

    // Centre circle size — drives pill height
    private let circleSize: CGFloat = 52

    var body: some View {
        // safeAreaInset in HomeView positions us above the home indicator automatically.
        // Background is clear so no opaque band appears between content and the glass pill.
        HStack(alignment: .center, spacing: 0) {
            tabBtn(.generate,  icon: "figure.dress.line.vertical.figure",  filled: "figure.dress.line.vertical.figure",  label: "Bridal")
            tabBtn(.explore,   icon: "person.2.circle",                    filled: "person.2.circle.fill",               label: "Couples")
            centreBtn()
            tabBtn(.favorites, icon: "sparkles.rectangle.stack",           filled: "sparkles.rectangle.stack.fill",      label: "Memories")
            tabBtn(.settings,  icon: "mustache",                           filled: "mustache.fill",                      label: "Groom")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .modifier(GlassTabBarBackground())
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
        .background(Color.clear)
    }

    // Centre Studio button — solid circle inset within the pill, no text
    @ViewBuilder
    private func centreBtn() -> some View {
        let sel = selectedTab == .camera
        Button {
            HapticEngine.impact(.medium)
            withAnimation(.spring(response: 0.32, dampingFraction: 0.72)) { selectedTab = .camera }
        } label: {
            ZStack {
                Circle()
                    .fill(
                        sel
                            ? LinearGradient(colors: [.accent, .accentDark], startPoint: .topLeading, endPoint: .bottomTrailing)
                            : LinearGradient(colors: [Color(.systemGray5), Color(.systemGray4)], startPoint: .topLeading, endPoint: .bottomTrailing)
                    )
                    .frame(width: circleSize, height: circleSize)
                    .shadow(
                        color: sel ? Color.accent.opacity(0.45) : .black.opacity(0.14),
                        radius: sel ? 14 : 6, y: 4
                    )
                Image(systemName: "wand.and.stars")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundColor(sel ? .white : Color(.label))
                    .scaleEffect(sel ? 1.10 : 1.0)
            }
            .animation(.spring(response: 0.28, dampingFraction: 0.65), value: sel)
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
        .accessibilityLabel("Studio")
    }

    @ViewBuilder
    private func tabBtn(_ tab: AppTab, icon: String, filled: String, label: String) -> some View {
        let sel = selectedTab == tab
        Button {
            HapticEngine.impact(.soft)
            withAnimation(.spring(response: 0.32, dampingFraction: 0.72)) { selectedTab = tab }
        } label: {
            VStack(spacing: 4) {
                Image(systemName: sel ? filled : icon)
                    .font(.system(size: 21, weight: sel ? .semibold : .regular))
                    .foregroundColor(sel ? .accent : Color(.secondaryLabel))
                    .scaleEffect(sel ? 1.08 : 1.0)
                    .animation(.spring(response: 0.24, dampingFraction: 0.42), value: sel)
                Text(label)
                    .font(.system(size: 10, weight: sel ? .semibold : .regular))
                    .foregroundColor(sel ? .accent : Color(.tertiaryLabel))
            }
            // Height matches the centre circle so items are vertically centred in the pill
            .frame(maxWidth: .infinity, minHeight: circleSize)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

// Liquid Glass on iOS 26+, ultraThinMaterial on older OS
private struct GlassTabBarBackground: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .glassEffect(.regular, in: .rect(cornerRadius: 30))
        } else {
            content
                .background(.ultraThinMaterial, in: .rect(cornerRadius: 30))
                .shadow(color: .black.opacity(0.10), radius: 24, y: -4)
        }
    }
}

// MARK: - Detail / Generator View

struct DetailView: View {
    let item: StyleItem
    let categoryItems: [StyleItem]
    let onBack: () -> Void

    @State private var selectedStyleItem: StyleItem
    @State private var phase: GenerationPhase = .idle
    @State private var showImagePicker = false
    @State private var selectedPhoto: UIImage? = nil
    @State private var generatePulse = false
    @State private var showSparkle = false
    @State private var generatedImages: [UIImage] = []
    @State private var errorMessage: String? = nil
    @State private var blurAmount: CGFloat = 0
    @State private var glowOpacity: CGFloat = 0
    @State private var scanToggle = false
    @State private var resultVisible = false

    init(item: StyleItem, categoryItems: [StyleItem], onBack: @escaping () -> Void) {
        self.item = item
        self.categoryItems = categoryItems
        self.onBack = onBack
        self._selectedStyleItem = State(initialValue: item)
    }

    private var generateLabel: String {
        switch phase {
        case .idle:    return "GENERATE"
        case .running: return "GENERATING…"
        case .done:    return "REGENERATE"
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Nav header
            HStack(spacing: 10) {
                Button(action: onBack) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.primary)
                        .frame(width: 44, height: 44)
                        .background(Color(.systemGray6))
                        .clipShape(Circle())
                }
                .accessibilityLabel("Back")
                Text(item.name.uppercased())
                    .font(.system(size: 22, weight: .black))
                    .kerning(0.4)
                Spacer()
            }
            .padding(.horizontal, 18)
            .padding(.top, 6)
            .padding(.bottom, 14)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {

                    // === Unified photo area ===
                    unifiedPhotoArea
                        .padding(.horizontal, 18)

                    // === Style selector strip ===
                    Text("STİL SEÇ")
                        .font(.system(size: 11, weight: .bold))
                        .kerning(2.0)
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 18)
                        .padding(.top, 18)
                        .padding(.bottom, 10)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(categoryItems) { styleItem in
                                StyleStripCard(
                                    item: styleItem,
                                    isSelected: selectedStyleItem.id == styleItem.id
                                ) {
                                    withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) {
                                        selectedStyleItem = styleItem
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 18)
                        .padding(.vertical, 8)
                    }
                    .frame(height: 150)
                }
                .padding(.bottom, 120)
            }

            // Sticky Generate button
            VStack(spacing: 0) {
                if let error = errorMessage {
                    Text(error)
                        .font(.system(size: 13))
                        .foregroundColor(.white)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 9)
                        .background(Color.red.opacity(0.85))
                        .clipShape(Capsule())
                        .padding(.bottom, 10)
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                }

                Button(action: handleGenerate) {
                    HStack(spacing: 9) {
                        Image(systemName: phase == .running ? "hourglass" : "sparkles")
                            .font(.system(size: 17))
                        Text(generateLabel)
                            .font(.system(size: 17, weight: .semibold))
                            .kerning(1.2)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .foregroundColor(.white)
                    .background(phase == .running ? Color.accent.opacity(0.60) : Color.accent)
                    .clipShape(Capsule())
                    .shadow(color: Color.accent.opacity(0.42), radius: 13, y: 6)
                    .scaleEffect(generatePulse ? 1.016 : 1.0)
                    .animation(
                        phase == .running
                            ? .easeInOut(duration: 0.88).repeatForever(autoreverses: true)
                            : .spring(response: 0.35, dampingFraction: 0.7),
                        value: generatePulse
                    )
                }
                .disabled(phase == .running)
                .onChange(of: phase) { _, newPhase in
                    generatePulse = (newPhase == .running)
                    if newPhase == .done {
                        withAnimation { showSparkle = true }
                        Task {
                            try? await Task.sleep(for: .milliseconds(1400))
                            withAnimation { showSparkle = false }
                        }
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 14)
            .padding(.bottom, 26)
            .background(
                LinearGradient(
                    colors: [Color(.systemBackground), Color(.systemBackground).opacity(0)],
                    startPoint: .bottom, endPoint: .top
                )
            )
        }
        .background(Color(.systemBackground))
        .overlay(alignment: .top) {
            if showSparkle {
                SparkleOverlay()
                    .transition(.opacity)
                    .allowsHitTesting(false)
            }
        }
        .sheet(isPresented: $showImagePicker) {
            ImagePickerView(image: $selectedPhoto)
        }
    }

    // MARK: Unified photo/result/generating area

    @ViewBuilder
    private var unifiedPhotoArea: some View {
        GeometryReader { geo in
            let h = geo.size.width * (4.0 / 3.0)
            ZStack {
                RoundedRectangle(cornerRadius: 20)
                    .fill(Color(.systemGray6))

                // Empty state
                if selectedPhoto == nil {
                    VStack(spacing: 10) {
                        Image(systemName: "person.crop.rectangle.badge.plus")
                            .font(.system(size: 38))
                            .foregroundColor(Color.accent.opacity(0.55))
                        Text("Fotoğraf seç")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(Color.accent.opacity(0.75))
                        Text("Kırparak yükle — yüzün net görünsün")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.horizontal, 24)
                }

                // Result image
                if phase == .done, let result = generatedImages.first {
                    Image(uiImage: result)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.width, height: h)
                        .clipShape(RoundedRectangle(cornerRadius: 20))
                        .opacity(resultVisible ? 1 : 0)
                } else if let photo = selectedPhoto {
                    // User photo (blurred during generation)
                    Image(uiImage: photo)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.width, height: h)
                        .clipShape(RoundedRectangle(cornerRadius: 20))
                        .blur(radius: blurAmount)

                    // AI animation overlay (only while running)
                    if phase == .running {
                        ZStack {
                            // Purple scanning gradient
                            LinearGradient(
                                colors: [
                                    Color.accent.opacity(0.30),
                                    Color(red: 0.68, green: 0.50, blue: 1.0).opacity(0.20)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                            .opacity(glowOpacity)

                            // Moving scan line
                            Rectangle()
                                .fill(
                                    LinearGradient(
                                        colors: [.clear, Color.accent.opacity(0.9), .clear],
                                        startPoint: .leading, endPoint: .trailing
                                    )
                                )
                                .frame(height: 3)
                                .blur(radius: 2)
                                .offset(y: scanToggle ? h * 0.42 : -h * 0.42)
                                .animation(.linear(duration: 1.3).repeatForever(autoreverses: true), value: scanToggle)

                            // Center label
                            VStack(spacing: 14) {
                                ZStack {
                                    Circle()
                                        .fill(Color.accent.opacity(0.25))
                                        .frame(width: 72, height: 72)
                                        .scaleEffect(generatePulse ? 1.18 : 0.92)
                                        .animation(.easeInOut(duration: 0.85).repeatForever(autoreverses: true), value: generatePulse)
                                    Image(systemName: "sparkles")
                                        .font(.system(size: 28, weight: .semibold))
                                        .foregroundColor(.white)
                                }
                                Text("AI dönüştürüyor…")
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundColor(.white)
                                    .shadow(color: .black.opacity(0.4), radius: 4)
                                Text("Stil uygulanıyor, lütfen bekleyin")
                                    .font(.system(size: 12))
                                    .foregroundColor(.white.opacity(0.75))
                                    .shadow(color: .black.opacity(0.3), radius: 3)
                            }
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 20))
                    }
                }

                // Tap to pick (idle/done only)
                if phase != .running {
                    RoundedRectangle(cornerRadius: 20)
                        .fill(Color.clear)
                        .contentShape(RoundedRectangle(cornerRadius: 20))
                        .onTapGesture { showImagePicker = true }
                }
            }
            .frame(width: geo.size.width, height: h)
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .shadow(color: .black.opacity(0.08), radius: 10, y: 4)
        }
        .aspectRatio(3.0 / 4.0, contentMode: .fit)
    }

    private func handleGenerate() {
        guard phase != .running else { return }
        guard selectedPhoto != nil else {
            withAnimation { errorMessage = "Lütfen önce bir fotoğraf seçin" }
            return
        }

        if AdMobManager.shared.isPro {
            startTransformationProcess()
        } else {
            AdMobManager.shared.showRewardedAd {
                self.startTransformationProcess()
            } onFailed: {
                withAnimation { self.errorMessage = "Reklam yüklenemedi. Lütfen tekrar deneyin." }
            }
        }
    }

    private func startTransformationProcess() {
        guard let photo = selectedPhoto else { return }
        phase = .running
        errorMessage = nil
        generatedImages = []
        resultVisible = false

        // Blur + glow onset
        withAnimation(.easeInOut(duration: 0.55)) {
            blurAmount = 16
            glowOpacity = 1
        }
        // Scan line starts bouncing
        scanToggle = false
        withAnimation(.linear(duration: 1.3).repeatForever(autoreverses: true)) {
            scanToggle = true
        }
        generatePulse = true

        let stylePrompt = selectedStyleItem.prompt.isEmpty ? selectedStyleItem.note : selectedStyleItem.prompt
        Task {
            do {
                let result = try await ReplicateManager.shared.generate(
                    styleImageURL: selectedStyleItem.imageUrl,
                    userPhoto: photo,
                    prompt: stylePrompt
                )
                generatedImages = [result]
                // Reset animations
                withAnimation(.easeOut(duration: 0.4)) {
                    blurAmount = 0
                    glowOpacity = 0
                    scanToggle = false
                }
                generatePulse = false
                phase = .done
                // Reveal result
                withAnimation(.easeOut(duration: 0.6).delay(0.1)) {
                    resultVisible = true
                }
                HapticEngine.notify(.success)
            } catch {
                withAnimation(.easeOut(duration: 0.3)) {
                    blurAmount = 0
                    glowOpacity = 0
                }
                generatePulse = false
                phase = .idle
                withAnimation { errorMessage = error.localizedDescription }
                HapticEngine.notify(.error)
            }
        }
    }
}

// MARK: - Image Picker (UIImagePickerController with crop)

struct ImagePickerView: UIViewControllerRepresentable {
    @Binding var image: UIImage?
    @Environment(\.dismiss) private var dismiss

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .photoLibrary
        picker.allowsEditing = true
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        let parent: ImagePickerView
        init(_ parent: ImagePickerView) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            parent.image = (info[.editedImage] as? UIImage) ?? (info[.originalImage] as? UIImage)
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}

// MARK: - Style Strip Card

struct StyleStripCard: View {
    let item: StyleItem
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            ZStack(alignment: .bottom) {
                // Image or gradient background
                let validURL = (item.imageUrl?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
                    ? item.imageUrl! : ""

                if let url = URL(string: validURL) {
                    AsyncImage(url: url) { phase in
                        switch phase {
                        case .success(let image):
                            image
                                .resizable()
                                .scaledToFill()
                                .frame(width: 90, height: 120)
                                .clipped()
                        default:
                            LinearGradient(
                                colors: [item.gradientTop, item.gradientBot],
                                startPoint: .topLeading, endPoint: .bottomTrailing
                            )
                            .frame(width: 90, height: 120)
                        }
                    }
                } else {
                    LinearGradient(
                        colors: [item.gradientTop, item.gradientBot],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    )
                    .frame(width: 90, height: 120)
                }

                // Bottom scrim + name
                LinearGradient(
                    colors: [.black.opacity(0.75), .clear],
                    startPoint: .bottom, endPoint: .center
                )

                Text(item.name.uppercased())
                    .font(.system(size: 9, weight: .black))
                    .kerning(0.3)
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .padding(.horizontal, 6)
                    .padding(.bottom, 6)
            }
            .frame(width: 90, height: 120)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(
                        isSelected ? Color.accent : Color.white.opacity(0.15),
                        lineWidth: isSelected ? 2.5 : 1
                    )
            )
            .shadow(
                color: isSelected ? Color.accent.opacity(0.45) : .black.opacity(0.12),
                radius: isSelected ? 10 : 4,
                y: isSelected ? 4 : 2
            )
            .scaleEffect(isSelected ? 1.05 : 1.0)
        }
        .buttonStyle(PressStyle())
    }
}

// MARK: - Generating View

struct GeneratingView: View {
    @State private var rotation: Double = 0
    @State private var pulse: Bool = false

    var body: some View {
        VStack(spacing: 24) {
            ZStack {
                Circle()
                    .stroke(Color.accent.opacity(0.12), lineWidth: 6)
                    .frame(width: 96, height: 96)

                AngularGradient(
                    gradient: Gradient(colors: [Color.accent, Color(red: 0.68, green: 0.50, blue: 1.0), .clear]),
                    center: .center
                )
                .mask(
                    Circle()
                        .stroke(style: StrokeStyle(lineWidth: 6, lineCap: .round))
                        .frame(width: 96, height: 96)
                )
                .rotationEffect(.degrees(rotation))
                .onAppear {
                    withAnimation(.linear(duration: 1.0).repeatForever(autoreverses: false)) {
                        rotation = 360
                    }
                }

                Image(systemName: "sparkles")
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [.accent, Color(red: 0.68, green: 0.50, blue: 1.0)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .scaleEffect(pulse ? 1.15 : 0.92)
                    .onAppear {
                        withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
                            pulse = true
                        }
                    }
            }

            VStack(spacing: 6) {
                Text("Stil oluşturuluyor…")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(.primary)
                Text("Yapay zeka fotoğrafınıza stil uyguluyor")
                    .font(.system(size: 13))
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 48)
        .padding(.top, 20)
    }
}

// MARK: - Results Grid

struct ResultsGridView: View {
    let images: [UIImage]
    @State private var appeared = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("SONUÇ")
                    .font(.system(size: 14, weight: .bold))
                    .kerning(1.4)
                    .foregroundColor(.secondary)
                Spacer()
                Text("1 render")
                    .font(.system(size: 11, weight: .semibold))
                    .kerning(1.4)
                    .foregroundColor(.accentDark)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 4)
                    .background(Color.accent.opacity(0.14))
                    .clipShape(Capsule())
            }
            .padding(.top, 30)

            if let image = images.first {
                ZStack(alignment: .topTrailing) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 22))
                        .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(.white.opacity(0.2), lineWidth: 1))
                        .shadow(color: .black.opacity(0.14), radius: 10, y: 5)
                        .opacity(appeared ? 1 : 0)
                        .scaleEffect(appeared ? 1 : 0.92)

                    Button {
                        UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil)
                        HapticEngine.impact(.medium)
                    } label: {
                        Image(systemName: "arrow.down.circle.fill")
                            .font(.system(size: 26))
                            .foregroundStyle(.white.opacity(0.88))
                            .shadow(color: .black.opacity(0.28), radius: 4, y: 2)
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(PressStyle())
                    .accessibilityLabel("Kaydet")
                    .padding(4)
                    .opacity(appeared ? 1 : 0)
                }

                Button {
                    UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil)
                    HapticEngine.notify(.success)
                } label: {
                    Label("Fotoğraflara Kaydet", systemImage: "square.and.arrow.down")
                        .font(.system(size: 14, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .foregroundColor(.white)
                        .background(Color.accent)
                        .clipShape(Capsule())
                }
                .buttonStyle(PressStyle())
                .padding(.top, 6)
                .opacity(appeared ? 1 : 0)
                .animation(.spring(response: 0.40, dampingFraction: 0.78).delay(0.3), value: appeared)
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.48, dampingFraction: 0.72).delay(0.1)) {
                appeared = true
            }
        }
    }
}

// MARK: - Shimmer

struct ShimmerView: View {
    @State private var phase: CGFloat = -1

    var body: some View {
        GeometryReader { geo in
            LinearGradient(
                colors: [.clear, .white.opacity(0.25), .clear],
                startPoint: .leading, endPoint: .trailing
            )
            .frame(width: geo.size.width * 2)
            .offset(x: phase * geo.size.width * 2)
            .onAppear {
                withAnimation(.linear(duration: 1.15).repeatForever(autoreverses: false)) {
                    phase = 1
                }
            }
        }
        .clipped()
    }
}

// MARK: - Step Header

struct StepHeader: View {
    let number: String
    let title: String

    var body: some View {
        HStack(spacing: 8) {
            Text(number)
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.white)
                .frame(width: 22, height: 22)
                .background(Color.accent)
                .clipShape(Circle())
            Text(title)
                .font(.system(size: 16, weight: .semibold))
                .kerning(0.5)
        }
    }
}

// MARK: - Pill Segmented Picker

struct PillSegmentedPicker: View {
    let options: [String]
    @Binding var selected: String
    @Namespace private var pickerNS

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.self) { option in
                Button(action: {
                    withAnimation(.spring(response: 0.30, dampingFraction: 0.68)) {
                        selected = option
                    }
                    HapticEngine.impact(.light)
                }) {
                    Text(option)
                        .font(.system(size: 14, weight: selected == option ? .semibold : .regular))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .foregroundColor(selected == option ? .white : .primary)
                        .background {
                            if selected == option {
                                Capsule()
                                    .fill(Color.accent)
                                    .matchedGeometryEffect(id: "pill-bg", in: pickerNS)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(Color(.systemGray5))
        .clipShape(Capsule())
    }
}

// MARK: - Credits Arc Badge

struct CreditsArcBadge: View {
    let credits: Int
    let total: Int
    private var fraction: Double { min(Double(credits) / Double(total), 1.0) }
    @State private var animatedFraction: Double = 0
    @State private var animatedCredits: Int = 0

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.accent.opacity(0.18), lineWidth: 3)
            Circle()
                .trim(from: 0, to: animatedFraction)
                .stroke(Color.accent, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Image(systemName: "sparkles")
                    .font(.system(size: 9, weight: .semibold))
                Text("\(animatedCredits)")
                    .font(.system(size: 12, weight: .bold))
                    .contentTransition(.numericText())
            }
            .foregroundColor(.accentDark)
        }
        .frame(width: 50, height: 50)
        .accessibilityLabel("\(credits) of \(total) credits remaining")
        .accessibilityAddTraits(.isSummaryElement)
        .onAppear {
            withAnimation(.easeOut(duration: 1.1).delay(0.2)) {
                animatedFraction = fraction
                animatedCredits = credits
            }
        }
        .onChange(of: credits) { _, newVal in
            withAnimation(.spring(response: 0.50, dampingFraction: 0.72)) {
                animatedFraction = fraction
                animatedCredits = newVal
            }
        }
    }
}

// MARK: - Aspect Ratio Visual Picker

struct AspectRatioVisualPicker: View {
    @Binding var selected: String

    private let options: [(label: String, w: CGFloat, h: CGFloat)] = [
        ("1:1",  24, 24),
        ("3:4",  18, 24),
        ("9:16", 14, 24),
    ]

    var body: some View {
        HStack(spacing: 10) {
            ForEach(options, id: \.label) { opt in
                let sel = selected == opt.label
                Button {
                    withAnimation(.spring(response: 0.30, dampingFraction: 0.70)) {
                        selected = opt.label
                    }
                    HapticEngine.impact(.light)
                } label: {
                    VStack(spacing: 8) {
                        RoundedRectangle(cornerRadius: 3)
                            .stroke(
                                sel ? Color.accent : Color.secondary.opacity(0.4),
                                lineWidth: 1.5
                            )
                            .background(
                                RoundedRectangle(cornerRadius: 3)
                                    .fill(sel ? Color.accent.opacity(0.12) : Color.clear)
                            )
                            .frame(width: opt.w, height: opt.h)
                            .animation(.spring(response: 0.28, dampingFraction: 0.70), value: sel)
                        Text(opt.label)
                            .font(.system(size: 11, weight: sel ? .semibold : .regular))
                            .foregroundColor(sel ? .accent : .secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(sel ? Color.accent.opacity(0.08) : Color(.systemGray6))
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .strokeBorder(sel ? Color.accent.opacity(0.5) : .clear, lineWidth: 1.5)
                    )
                    .animation(.spring(response: 0.30, dampingFraction: 0.70), value: sel)
                }
                .buttonStyle(PressStyle())
            }
        }
    }
}

// MARK: - Skeleton Loading

struct SkeletonCard: View {
    @State private var shimmerX: CGFloat = -1.5

    var body: some View {
        RoundedRectangle(cornerRadius: 22)
            .fill(Color(.systemGray5))
            .overlay(
                GeometryReader { geo in
                    LinearGradient(
                        colors: [.clear, Color.white.opacity(0.45), .clear],
                        startPoint: .leading, endPoint: .trailing
                    )
                    .frame(width: geo.size.width * 0.55)
                    .offset(x: shimmerX * geo.size.width)
                }
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: 22))
            )
            .onAppear {
                shimmerX = -1.5
                withAnimation(.linear(duration: 1.3).repeatForever(autoreverses: false)) {
                    shimmerX = 1.5
                }
            }
    }
}

struct SkeletonGenerateView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SkeletonCard()
                .aspectRatio(5/4, contentMode: .fill)
                .padding(.horizontal, 22)

            ForEach(0..<2, id: \.self) { _ in
                VStack(alignment: .leading, spacing: 14) {
                    SkeletonCard()
                        .frame(width: 130, height: 18)
                        .padding(.horizontal, 22)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 15) {
                            ForEach(0..<3, id: \.self) { _ in
                                SkeletonCard()
                                    .frame(width: 180)
                                    .aspectRatio(3/4, contentMode: .fill)
                            }
                        }
                        .padding(.horizontal, 22)
                    }
                    .disabled(true)
                }
                .padding(.top, 22)
            }
        }
    }
}

// MARK: - Sparkle Overlay

struct SparkleParticle: Identifiable {
    let id: Int
    let xFraction: CGFloat
    let yFraction: CGFloat
    let dropY: CGFloat
    let size: CGFloat
    let color: Color
    let delay: Double
    let rotation: Double
    let useSparkle: Bool
}

struct SparkleOverlay: View {
    @State private var particles: [SparkleParticle] = []
    @State private var fired = false

    var body: some View {
        GeometryReader { geo in
            ForEach(particles) { p in
                Image(systemName: p.useSparkle ? "sparkle" : "star.fill")
                    .font(.system(size: p.size, weight: .bold))
                    .foregroundColor(p.color)
                    .rotationEffect(.degrees(p.rotation + (fired ? 120 : 0)))
                    .position(x: p.xFraction * geo.size.width, y: p.yFraction * geo.size.height)
                    .offset(y: fired ? p.dropY : 0)
                    .opacity(fired ? 0 : 1)
                    .scaleEffect(fired ? 0.15 : 1.0)
                    .animation(.easeOut(duration: 0.85).delay(p.delay), value: fired)
            }
        }
        .allowsHitTesting(false)
        .onAppear {
            let colors: [Color] = [
                .accent, .accentDark,
                Color(red: 1.0, green: 0.85, blue: 0.0),
                Color(red: 1.0, green: 0.50, blue: 0.80),
                .orange, .white
            ]
            particles = (0..<26).map { i in
                SparkleParticle(
                    id: i,
                    xFraction: CGFloat.random(in: 0.08...0.92),
                    yFraction: CGFloat.random(in: 0.05...0.55),
                    dropY: CGFloat.random(in: 70...200),
                    size: CGFloat.random(in: 9...20),
                    color: colors[i % colors.count],
                    delay: Double(i) * 0.038,
                    rotation: Double.random(in: -50...50),
                    useSparkle: i % 3 != 0
                )
            }
            Task {
                try? await Task.sleep(for: .milliseconds(180))
                fired = true
            }
        }
    }
}

#Preview {
    ContentView()
}
