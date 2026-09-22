import Foundation
import GoogleMobileAds
import AppTrackingTransparency

@MainActor
final class AdMobManager: ObservableObject {
    static let shared = AdMobManager()
    
    @Published var isInitialized = false
    
    private init() {}
    
    func requestATTAndInitialize() {
        if #available(iOS 14.0, *) {
            ATTrackingManager.requestTrackingAuthorization { status in
                DispatchQueue.main.async {
                    // Initialize regardless of ATT status, but after requesting
                    self.initializeMobileAds()
                }
            }
        } else {
            initializeMobileAds()
        }
    }
    
    private func initializeMobileAds() {
        guard !isInitialized else { return }
        MobileAds.shared.start { status in
            self.isInitialized = true
        }
    }
}
