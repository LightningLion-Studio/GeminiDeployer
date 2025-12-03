// Main.swift
import SwiftUI

@main
struct WebsiteManagerApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(WebsiteStore())
        }
    }
}

class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        // 创建必要的目录
        let websitesDir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("websites")
        
        if !FileManager.default.fileExists(atPath: websitesDir.path) {
            try? FileManager.default.createDirectory(at: websitesDir, withIntermediateDirectories: true)
        }
        
        return true
    }
}
