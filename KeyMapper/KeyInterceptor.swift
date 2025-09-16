//
//  KeyInterceptor.swift
//  KeyMapper
//
//  Created by Eliott on 2025-09-16.
//

import Cocoa

final class KeyInterceptor {
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?

    // Track previous flags for modifiers
    private var previousFlags: CGEventFlags = []

    // Double-tap detection
    private var lastControlPressTime: DispatchTime?
    private let doubleTapThreshold: DispatchTimeInterval = .milliseconds(300) // 300ms for double-tap

    // MARK: - Lifecycle

    func start() {
        print("Starting KeyInterceptor")

        let mask = (1 << CGEventType.keyDown.rawValue) |
                   (1 << CGEventType.keyUp.rawValue) |
                   (1 << CGEventType.flagsChanged.rawValue)

        let userInfo = UnsafeMutableRawPointer(Unmanaged.passUnretained(self).toOpaque())

        eventTap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(mask),
            callback: eventTapCallback,
            userInfo: userInfo
        )

        guard let eventTap = eventTap else {
            fatalError("Failed to create event tap. Grant Input Monitoring permission and disable App Sandbox.")
        }

        runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, eventTap, 0)
        CFRunLoopAddSource(CFRunLoopGetCurrent(), runLoopSource, .commonModes)
        CGEvent.tapEnable(tap: eventTap, enable: true)
    }

    func stop() {
        if let eventTap = eventTap {
            CGEvent.tapEnable(tap: eventTap, enable: false)
            CFMachPortInvalidate(eventTap)
        }
        if let runLoopSource = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetCurrent(), runLoopSource, .commonModes)
        }
        runLoopSource = nil
        eventTap = nil
    }

    deinit {
        stop()
    }

    // MARK: - Processing

    fileprivate func process(event: CGEvent, type: CGEventType) -> Unmanaged<CGEvent>? {
        let flags = event.flags
        let keyCode = event.getIntegerValueField(.keyboardEventKeycode)

        // Only handle right Control (62)
        guard keyCode == 62 else {
            return Unmanaged.passRetained(event)
        }

        let controlPressed = flags.contains(.maskControl)
        let controlPrev = previousFlags.contains(.maskControl)

        // Debug log
        // print("Right Control pressed? \(controlPressed), prev? \(controlPrev)")

        if type == .flagsChanged {
            // Press detected
            if controlPressed && !controlPrev {
                let now = DispatchTime.now()

                if let last = lastControlPressTime, now.uptimeNanoseconds - last.uptimeNanoseconds < 300_000_000 {
                    // Double-tap detected → send F18
                    sendTap(keyCode: 79) // F18
                    lastControlPressTime = nil
                    previousFlags = flags
                    return nil // suppress original Control down for this press
                } else {
                    // First press → normal Control behavior
                    lastControlPressTime = now
                }

                previousFlags = flags
                return Unmanaged.passRetained(event) // let system see Control down
            }

            // Release detected
            else if !controlPressed && controlPrev {
                previousFlags = flags
                return Unmanaged.passRetained(event) // let system see Control up
            }

            previousFlags = flags
        }

        return Unmanaged.passRetained(event)
    }

    // MARK: - Event injection helpers

    private func sendTap(keyCode: Int64) {
        sendKeyDown(keyCode: keyCode)
        sendKeyUp(keyCode: keyCode)
    }

    private func sendKeyDown(keyCode: Int64) {
        if let e = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(keyCode), keyDown: true) {
            e.post(tap: .cghidEventTap)
        }
    }

    private func sendKeyUp(keyCode: Int64) {
        if let e = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(keyCode), keyDown: false) {
            e.post(tap: .cghidEventTap)
        }
    }
}

// MARK: - C callback (non-capturing)

private func eventTapCallback(proxy: CGEventTapProxy, type: CGEventType, event: CGEvent, refcon: UnsafeMutableRawPointer?) -> Unmanaged<CGEvent>? {
    guard let refcon = refcon else {
        return Unmanaged.passRetained(event)
    }

    let interceptor = Unmanaged<KeyInterceptor>.fromOpaque(refcon).takeUnretainedValue()
    return interceptor.process(event: event, type: type)
}
