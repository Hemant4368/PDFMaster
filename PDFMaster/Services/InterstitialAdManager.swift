import Foundation
import GoogleMobileAds
import SwiftUI

@MainActor
final class InterstitialAdManager: NSObject, ObservableObject, FullScreenContentDelegate {
    static let shared = InterstitialAdManager()
    
    private var interstitialAd: InterstitialAd?
    private var onDismissCompletion: (() -> Void)?
    
    let adUnitID = "ca-app-pub-9330394861858238/4890087412"
    
    private override init() {
        super.init()
        loadAd()
    }
    
    func loadAd() {
        let request = Request()
        InterstitialAd.load(with: adUnitID, request: request) { [weak self] ad, error in
            guard let self = self else { return }
            if let error = error {
                print("Failed to load interstitial ad: \(error.localizedDescription)")
                return
            }
            self.interstitialAd = ad
            self.interstitialAd?.fullScreenContentDelegate = self
        }
    }
    
    func showAd(onDismiss: (() -> Void)? = nil) {
        self.onDismissCompletion = onDismiss
        
        guard let rootViewController = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .flatMap({ $0.windows })
            .first(where: { $0.isKeyWindow })?.rootViewController,
              let ad = interstitialAd else {
            // Ad not ready or view controller not found, just proceed
            onDismissCompletion?()
            onDismissCompletion = nil
            return
        }
        
        ad.present(from: rootViewController)
    }
    
    // MARK: - FullScreenContentDelegate
    
    func adDidDismissFullScreenContent(_ ad: FullScreenPresentingAd) {
        interstitialAd = nil
        onDismissCompletion?()
        onDismissCompletion = nil
        loadAd() // Preload next one
    }
    
    func ad(_ ad: FullScreenPresentingAd, didFailToPresentFullScreenContentWithError error: Error) {
        interstitialAd = nil
        onDismissCompletion?()
        onDismissCompletion = nil
        loadAd()
    }
}
