import SwiftUI
import UIKit
import Combine
#if canImport(GoogleMobileAds)
import GoogleMobileAds
#endif

/// Manages Google AdMob Rewarded Ads loading and presentation.
@MainActor
final class AdMobManager: NSObject, ObservableObject {
    static let shared = AdMobManager()

    // MARK: - AdMob Configuration IDs
    let appId = "ca-app-pub-6707466693104602~5624859165"

    #if DEBUG
    let rewardedAdUnitId = "ca-app-pub-3940256099942544/5224354917"
    #else
    let rewardedAdUnitId = "ca-app-pub-6707466693104602/8797817415"
    #endif

    @Published var isAdReady = false
    @Published var isLoading = false

    /// Set to true for PRO subscribers — rewarded ad will be skipped entirely.
    var isPro: Bool = false

    #if canImport(GoogleMobileAds)
    private var rewardedAd: RewardedAd?
    #endif

    private var rewardEarned = false
    private var onRewardEarnedCallback: (() -> Void)?
    private var onFailedCallback: (() -> Void)?

    override private init() {
        super.init()
    }

    /// Initializes Google Mobile Ads SDK
    func initializeSDK() {
        #if canImport(GoogleMobileAds)
        #if DEBUG
        MobileAds.shared.requestConfiguration.testDeviceIdentifiers = [
            "611a74f539dead683205436e836ea793",
        ]
        #endif
        MobileAds.shared.start { _ in
            Task { @MainActor in
                AdMobManager.shared.loadRewardedAd()
            }
        }
        #else
        print("⚠️ GoogleMobileAds SDK package reference is missing. Please add SPM package.")
        #endif
    }

    /// Preloads a Rewarded Ad
    func loadRewardedAd() {
        #if canImport(GoogleMobileAds)
        guard !isLoading else { return }
        isLoading = true

        let request = Request()
        RewardedAd.load(with: rewardedAdUnitId, request: request) { ad, error in
            Task { @MainActor in
                let manager = AdMobManager.shared
                manager.isLoading = false
                if let error = error {
                    print("❌ AdMob Rewarded Ad failed to load: \(error.localizedDescription)")
                    manager.isAdReady = false
                    manager.rewardedAd = nil
                    return
                }

                print("✅ AdMob Rewarded Ad loaded successfully.")
                manager.rewardedAd = ad
                manager.rewardedAd?.fullScreenContentDelegate = manager
                manager.isAdReady = true
            }
        }
        #endif
    }

    /// Shows the Rewarded Ad.
    /// - `onRewardEarned`: called only when the user watches the ad completely and earns the reward.
    /// - `onFailed`: called when the ad is not ready or fails to present — do NOT start generation.
    func showRewardedAd(onRewardEarned: @escaping () -> Void, onFailed: @escaping () -> Void) {
        #if canImport(GoogleMobileAds)
        guard let rewardedAd = rewardedAd,
              let rootViewController = UIApplication.shared.firstKeyWindowRootViewController else {
            print("⚠️ Rewarded Ad is not ready or root ViewController missing.")
            loadRewardedAd()
            onFailed()
            return
        }

        rewardEarned = false
        onRewardEarnedCallback = onRewardEarned
        onFailedCallback = onFailed

        rewardedAd.present(from: rootViewController) {
            Task { @MainActor in
                AdMobManager.shared.rewardEarned = true
                print("🎉 User earned reward by watching AdMob Rewarded Video!")
            }
        }
        #else
        print("⚠️ GoogleMobileAds SDK missing. Proceeding with photo generation.")
        onRewardEarned()
        #endif
    }
}

#if canImport(GoogleMobileAds)
extension AdMobManager: FullScreenContentDelegate {
    nonisolated func adDidDismissFullScreenContent(_ ad: FullScreenPresentingAd) {
        Task { @MainActor in
            print("ℹ️ Rewarded Ad dismissed.")
            self.isAdReady = false
            self.rewardedAd = nil
            if self.rewardEarned {
                self.onRewardEarnedCallback?()
            } else {
                self.onFailedCallback?()
            }
            self.onRewardEarnedCallback = nil
            self.onFailedCallback = nil
            self.loadRewardedAd()
        }
    }

    nonisolated func ad(_ ad: FullScreenPresentingAd, didFailToPresentFullScreenContentWithError error: Error) {
        Task { @MainActor in
            print("❌ Rewarded Ad failed to present: \(error.localizedDescription)")
            self.onFailedCallback?()
            self.onRewardEarnedCallback = nil
            self.onFailedCallback = nil
            self.loadRewardedAd()
        }
    }
}
#endif

// MARK: - Helper to find Key Window Root ViewController
extension UIApplication {
    var firstKeyWindowRootViewController: UIViewController? {
        connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first { $0.isKeyWindow }?
            .rootViewController
    }
}
