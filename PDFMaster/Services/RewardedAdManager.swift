import Foundation
import GoogleMobileAds
import SwiftUI

@MainActor
final class RewardedAdManager: NSObject, ObservableObject, FullScreenContentDelegate {
    static let shared = RewardedAdManager()
    
    private var rewardedAd: RewardedAd?
    private var onRewardCompletion: (() -> Void)?
    private var isAdReady: Bool { rewardedAd != nil }
    
    let adUnitID = "ca-app-pub-9330394861858238/1372422800"
    
    private override init() {
        super.init()
        loadAd()
    }
    
    func loadAd() {
        let request = Request()
        RewardedAd.load(with: adUnitID, request: request) { [weak self] ad, error in
            guard let self = self else { return }
            if let error = error {
                print("Failed to load rewarded ad: \(error.localizedDescription)")
                return
            }
            self.rewardedAd = ad
            self.rewardedAd?.fullScreenContentDelegate = self
        }
    }
    
    func showAd(onReward: @escaping () -> Void) {
        self.onRewardCompletion = onReward
        
        guard let rootViewController = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .flatMap({ $0.windows })
            .first(where: { $0.isKeyWindow })?.rootViewController,
              let ad = rewardedAd else {
            // Ad not ready, perhaps show an alert to the user or just grant access?
            // Usually, you might show a loading spinner or alert that ad isn't ready.
            // For now, we'll try to load and fail gracefully (or let them through).
            // Let's grant it if ad failed to load so we don't block them permanently.
            print("Rewarded ad not ready, granting access anyway as fallback.")
            onRewardCompletion?()
            onRewardCompletion = nil
            return
        }
        
        ad.present(from: rootViewController) { [weak self] in
            // The user earned the reward.
            // Note: This closure is called when they finish watching.
            // But we actually trigger the completion in the dismiss delegate to ensure UI flow is smooth, 
            // or right here if preferred. Let's do it right here to guarantee they get it.
            print("Reward earned.")
            self?.onRewardCompletion?()
            self?.onRewardCompletion = nil
        }
    }
    
    // MARK: - FullScreenContentDelegate
    
    func adDidDismissFullScreenContent(_ ad: FullScreenPresentingAd) {
        rewardedAd = nil
        loadAd() // Preload next one
    }
    
    func ad(_ ad: FullScreenPresentingAd, didFailToPresentFullScreenContentWithError error: Error) {
        rewardedAd = nil
        // If it fails to present, we can either grant the reward as fallback or not.
        // Granting as fallback to not punish user for SDK errors.
        onRewardCompletion?()
        onRewardCompletion = nil
        loadAd()
    }
}
