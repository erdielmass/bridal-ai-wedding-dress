# Baby Name Find With Partner — Code Instructions

## Product

**Baby Name Find With Partner** is a minimalist, beautifully animated SwiftUI-based iOS application that helps couples find baby names together through a Tinder-style swiping and real-time partner matching mechanism.

Key features:
1. **Swipe Deck**: Swipe right to Like or left to Pass on curated baby names filtered by gender and country.
2. **Partner Connection**: Pair with your partner using a 6-character invitation code via Firebase Firestore.
3. **Mutual Matches**: Instant real-time notifications and list view when both partners like the same baby name.
4. **My Likes**: Personal history of all baby names liked by the user.

---

## Architecture

- **Pattern**: Single-State with SwiftUI Observation.
- **State**: [AppState.swift](file:///Users/askim/Documents/Git/Baby%20Name%20Find%20With%20Partner/Baby%20Name%20Find%20With%20Partner/AppState.swift) is marked with `@Observable` and injected into the root environment. It maintains navigation tab, deck queue, Firestore match listeners, subscription status, and overlays.
- **Views**: Read/write from the global `appState` via `@Environment(AppState.self)`.
- **Navigation**: Custom 4-button tab bar (`BabyNamesTabBar`) swapping content areas in `ContentView`.
- **Overlays**: Modals for Paywall, Settings, Language Selector, Toast alerts, and Real-time Match Overlay (`MatchOverlayView`) layered in [ContentView.swift](file:///Users/askim/Documents/Git/Baby%20Name%20Find%20With%20Partner/Baby%20Name%20Find%20With%20Partner/ContentView.swift).

---

## Tab Structure

| Tab | View | Purpose |
|-----|------|---------|
| İsimler | [SwipeDeckView.swift](file:///Users/askim/Documents/Git/Baby%20Name%20Find%20With%20Partner/Baby%20Name%20Find%20With%20Partner/SwipeDeckView.swift) | Tinder-like card stack of baby names (`CardDeckView`). Swipe left to Pass, right to Like. |
| Partner | [PartnerConnectView.swift](file:///Users/askim/Documents/Git/Baby%20Name%20Find%20With%20Partner/Baby%20Name%20Find%20With%20Partner/PartnerConnectView.swift) | Invitation code display, copy/share, and input field to pair with partner. |
| Eşleşmeler | [MutualMatchesView.swift](file:///Users/askim/Documents/Git/Baby%20Name%20Find%20With%20Partner/Baby%20Name%20Find%20With%20Partner/MutualMatchesView.swift) | Real-time list of baby names liked by both partners. |
| Beğeniler | [LikesView.swift](file:///Users/askim/Documents/Git/Baby%20Name%20Find%20With%20Partner/Baby%20Name%20Find%20With%20Partner/LikesView.swift) | List of baby names liked by the user. |

---

## Critical Files

### Entry & Root
- [Baby_Name_Find_With_PartnerApp.swift](file:///Users/askim/Documents/Git/Baby%20Name%20Find%20With%20Partner/Baby%20Name%20Find%20With%20Partner/Baby_Name_Find_With_PartnerApp.swift) — App entry point.
- [ContentView.swift](file:///Users/askim/Documents/Git/Baby%20Name%20Find%20With%20Partner/Baby%20Name%20Find%20With%20Partner/ContentView.swift) — Main view controller managing tab bar navigation and animated overlays.

### Core Managers & Views
- [AppState.swift](file:///Users/askim/Documents/Git/Baby%20Name%20Find%20With%20Partner/Baby%20Name%20Find%20With%20Partner/AppState.swift) — Global `@Observable` state container.
- [FirestoreManager.swift](file:///Users/askim/Documents/Git/Baby%20Name%20Find%20With%20Partner/Baby%20Name%20Find%20With%20Partner/FirestoreManager.swift) — Firebase Firestore manager for partner sync & match listening.
- [NamesDatabase.swift](file:///Users/askim/Documents/Git/Baby%20Name%20Find%20With%20Partner/Baby%20Name%20Find%20With%20Partner/NamesDatabase.swift) — Database of multi-country baby names, meanings, and origins.
- [StoreManager.swift](file:///Users/askim/Documents/Git/Baby%20Name%20Find%20With%20Partner/Baby%20Name%20Find%20With%20Partner/StoreManager.swift) — RevenueCat in-app purchase manager.

---

## Design System Reference

### Typography
- Serif styling uses **Georgia** font via custom extension helper:
```swift
Font.newsreader(size, weight: .regular)
```

### Color Palette (Hex Codes)
- **Girl Theme Background / Accent**: `#FFF0F5` (Lavender Blush) / `#D85A7D` (Rose Pink) / `#7D3249` (Maroon Text)
- **Boy Theme Background / Accent**: `#F0F8FF` (Alice Blue) / `#4682B4` (Steel Blue) / `#1D3C5C` (Navy Text)
- **Neutral Backgrounds**: `#ffffff` (White), `#fafafa` (Light gray)
- **Borders & Dividers**: `#ececec` / `#f0f0f0` / `#f1f1f2`
- **Secondary Text / Icons**: `#8a8a8e` / `#9a9a9e` / `#bcbcc0`

---

## Code Style Rules

- **Swift Concurrency**: Prefer `async/await` and task bindings over legacy closures/Combine.
- **No Force Unwrapping**: Use optional binding (`if let`, `guard let`) or default values.
- **Strict Domain Naming**: Maintain clear domain terminology (Deck, Partner, Matches, Likes).
