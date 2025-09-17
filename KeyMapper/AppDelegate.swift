//
//  AppDelegate.swift
//  KeyMapper
//
//  Created by Eliott on 2025-09-16.
//

import Cocoa
import ServiceManagement
import SwiftUI

class AppDelegate: NSObject, NSApplicationDelegate {
  var interceptor: KeyInterceptor?
  var statusItem: NSStatusItem?

  func applicationDidFinishLaunching(_ notification: Notification) {
    interceptor = KeyInterceptor()
    interceptor?.start()
    print("Started interceptor")

  }

  func applicationWillTerminate(_ notification: Notification) {
    print("Terminating")
  }

  func isLaunchAtLoginEnabled() -> Bool {
    return SMAppService.mainApp.status == .enabled
  }
}

@main
struct SampleApp: App {
  @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

  @State private var launchAtLogin = SMAppService.mainApp.status == .enabled

  func enableLaunchAtLogin(_ enabled: Bool) {
    if enabled {
      do {
        try SMAppService.mainApp.register()
        print("✅ Launch at login enabled")
      } catch {
        print("❌ Failed to enable launch at login:", error)
      }
    } else {
      do {
        try SMAppService.mainApp.unregister()
        print("🚫 Launch at login disabled")
      } catch {
        print("❌ Failed to disable launch at login:", error)
      }
    }
  }

  var body: some Scene {
    MenuBarExtra("KM", systemImage: "keyboard") {
      Toggle("Launch at Login", isOn: $launchAtLogin)

      Divider()

      Button("Quit KeyMapper") {
        print("Quit App")
        NSApp.terminate(nil)
      }
      .keyboardShortcut("q", modifiers: [.command])
    }
    .onChange(of: launchAtLogin) { _, newValue in
      print("launchAtLogin=\(launchAtLogin)")
      enableLaunchAtLogin(newValue)
    }
    Settings {}
  }
}
