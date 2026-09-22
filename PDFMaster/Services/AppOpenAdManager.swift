import Foundation
import GoogleMobileAds
import SwiftUI

@MainActor
final class AppOpenAdManager: NSObject, ObservableObject, FullScreenContentDelegate {
    static let shared = AppOpenAdManager()
    
    private var appOpenAd: AppOpenAd?
    private var isLoadingAd = false
    private var isShowingAd = false
    private var loadTime: Date?
    
    let adUnitID = "ca-app-pub-9330394861858238/5288423101"
    
    private override init() {
        super.init()
    }
    
    func loadAd() {
        if isLoadingAd || isAdAvailable() {
            return
        }
        
        isLoadingAd = true
        let request = Request()
        
        AppOpenAd.load(with: adUnitID,
                          request: request) { [weak self] ad, error in
                          
            guard let self = self else { return }
            self.isLoadingAd = false
            
            if let error = error {
                print("Failed to load app open ad: \(error.localizedDescription)")
                return
            }
            
            self.appOpenAd = ad
            self.appOpenAd?.fullScreenContentDelegate = self
            self.loadTime = Date()
        }
    }
    
    func showAdIfAvailable() {
        guard let rootViewController = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .flatMap({ $0.windows })
            .first(where: { $0.isKeyWindow })?.rootViewController else {
            return
        }
        
        // Don't show if already showing or ad isn't loaded
        if isShowingAd { return }
        
        if !isAdAvailable() {
            loadAd()
            return
        }
        
        if let ad = appOpenAd {
            isShowingAd = true
            ad.present(from: rootViewController)
        }
    }
    
    private func isAdAvailable() -> Bool {
        guard let appOpenAd = appOpenAd else { return false }
        // Ads are valid for 4 hours
        guard let loadTime = loadTime else { return false }
        return Date().timeIntervalSince(loadTime) < 3600 * 4
    }
    
    // MARK: - FullScreenContentDelegate
    
    func adWillPresentFullScreenContent(_ ad: FullScreenPresentingAd) {
        isShowingAd = true
    }
    
    func adDidDismissFullScreenContent(_ ad: FullScreenPresentingAd) {
        appOpenAd = nil
        isShowingAd = false
        loadAd() // Preload next one
    }
    
    func ad(_ ad: FullScreenPresentingAd, didFailToPresentFullScreenContentWithError error: Error) {
        appOpenAd = nil
        isShowingAd = false
        loadAd()
    }
}
