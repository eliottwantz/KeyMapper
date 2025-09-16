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

    // Dual-role state
    private var isControlDown = false
    private var holdTimer: DispatchWorkItem?
    private var isHold = false
    private var controlSyntheticDown = false

    // Threshold to decide tap vs hold
    private let tapThreshold: DispatchTimeInterval = .milliseconds(200)

    // Keep track of previous flags to detect press/release
    private var previousFlags: CGEventFlags = []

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

        // Only apply to right Control (keyCode 62)
        guard keyCode == 62 else {
            return Unmanaged.passRetained(event)
        }
        
        let controlPressed = flags.contains(.maskControl)
        let controlPrev = previousFlags.contains(.maskControl)
        
        print("Right Control pressed? \(controlPressed), prev? \(controlPrev)")

        // Detect Control press/release
        if type == .flagsChanged {
            // Press
            if controlPressed && !controlPrev {
                isControlDown = true
                isHold = false

                // Schedule hold detection
                let task = DispatchWorkItem { [weak self] in
                    guard let self = self, self.isControlDown else { return }
                    self.isHold = true
                    // Post synthetic Control down to system
                    self.sendControlDown()
                    self.controlSyntheticDown = true
                }
                holdTimer = task
                DispatchQueue.main.asyncAfter(deadline: .now() + tapThreshold, execute: task)

                previousFlags = flags
                return nil // suppress original Control
            }

            // Release
            else if !controlPressed && controlPrev {
                if isHold {
                    // Release synthetic Control
                    if controlSyntheticDown {
                        self.sendControlUp()
                        controlSyntheticDown = false
                    }
                } else {
                    // Tap → send F18
                    holdTimer?.cancel()
                    sendTap(keyCode: 79) // F18
                }
                isControlDown = false

                previousFlags = flags
                return nil // suppress original Control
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

    private func sendControlDown() {
        if let e = CGEvent(keyboardEventSource: nil, virtualKey: 59, keyDown: true) {
            e.flags = .maskControl
            e.post(tap: .cghidEventTap)
        }
    }

    private func sendControlUp() {
        if let e = CGEvent(keyboardEventSource: nil, virtualKey: 59, keyDown: false) {
            e.flags = []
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
