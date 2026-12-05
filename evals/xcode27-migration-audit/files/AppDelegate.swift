import UIKit
import SwiftUI

@main
class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?
    private var packRequest: NSBundleResourceRequest?

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        window = UIWindow(frame: UIScreen.main.bounds)
        window?.rootViewController = UIHostingController(rootView: RootView())
        window?.makeKeyAndVisible()
        preloadStickerPack()
        return true
    }

    func applicationDidBecomeActive(_ application: UIApplication) {
        SyncService.shared.refresh()
    }

    func applicationDidEnterBackground(_ application: UIApplication) {
        SyncService.shared.flush()
    }

    func application(_ application: UIApplication,
                     supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        UIDevice.current.userInterfaceIdiom == .pad ? .all : .portrait
    }

    func openInMaps(_ address: String) {
        let url = URL(string: "comgooglemaps://?q=\(address)")!
        if UIApplication.shared.canOpenURL(url) {
            UIApplication.shared.open(url)
        } else {
            UIApplication.shared.open(URL(string: "https://maps.apple.com/?q=\(address)")!)
        }
    }

    private func preloadStickerPack() {
        let request = NSBundleResourceRequest(tags: ["stickers-2026"])
        packRequest = request
        request.beginAccessingResources { error in
            if let error { print("ODR failed: \(error)") }
        }
    }
}

final class SyncService {
    static let shared = SyncService()
    func refresh() {}
    func flush() {}
}
