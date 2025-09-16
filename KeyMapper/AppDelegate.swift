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
    
    }

    func applicationWillTerminate(_ notification: Notification) {
        print("Terminating")
    }
}

@main
struct SampleApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        MenuBarExtra("KM", systemImage: "characters.uppercase") {
            Button("Quit KeyMapper") {
                print("Quit App")
                NSApp.terminate(nil)
            }
            .keyboardShortcut("q", modifiers: [.command])
        }
        Settings {}
    }
}
