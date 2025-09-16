//
//  AppDelegate.swift
//  KeyMapper
//
//  Created by Eliott on 2025-09-16.
//

import Cocoa
import SwiftUI

class AppDelegate: NSObject, NSApplicationDelegate {
    var interceptor: KeyInterceptor?
    var statusItem: NSStatusItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        interceptor = KeyInterceptor()
        interceptor?.start()
        print("Started interceptor")
        
        // Create menu bar item
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem?.button?.title = "KM"

        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "Quit KeyMapper", action: #selector(quitApp), keyEquivalent: "q"))
        statusItem?.menu = menu
    }

    func applicationWillTerminate(_ notification: Notification) {
        print("Terminating")
    }
    
    @objc func quitApp() {
        print("Quit App")
        NSApp.terminate(nil)
    }
}

@main
struct SampleApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings {}
    }
}
