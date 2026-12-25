import Darwin
import Foundation

/// Read-only dynamic loader for Apple's `IOHIDEventSystemClient` query APIs.
/// Exposes strictly read-only matching and event copy calls (F-6.1).
final class IOHIDEventBridge {
    typealias ClientRef = CFTypeRef
    typealias ServiceRef = CFTypeRef
    typealias EventRef = CFTypeRef

    private typealias FnCreateClient = @convention(c) (CFAllocator?) -> Unmanaged<ClientRef>?
    private typealias FnSetMatching = @convention(c) (ClientRef, CFDictionary?) -> Void
    private typealias FnCopyServices = @convention(c) (ClientRef) -> Unmanaged<CFArray>?
    private typealias FnCopyEvent = @convention(c) (ServiceRef, Int64, Int32, Int64) -> Unmanaged<EventRef>?
    private typealias FnGetFloatValue = @convention(c) (EventRef, Int32) -> Double

    private let handle: UnsafeMutableRawPointer?
    private let createClient: FnCreateClient?
    private let setMatching: FnSetMatching?
    private let copyServices: FnCopyServices?
    private let copyEvent: FnCopyEvent?
    private let getFloatValue: FnGetFloatValue?

    init() {
        let handle = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_NOW)
        self.handle = handle
        self.createClient = Self.loadSymbol("IOHIDEventSystemClientCreate", from: handle, as: FnCreateClient.self)
        self.setMatching = Self.loadSymbol("IOHIDEventSystemClientSetMatching", from: handle, as: FnSetMatching.self)
        self.copyServices = Self.loadSymbol("IOHIDEventSystemClientCopyServices", from: handle, as: FnCopyServices.self)
        self.copyEvent = Self.loadSymbol("IOHIDServiceClientCopyEvent", from: handle, as: FnCopyEvent.self)
        self.getFloatValue = Self.loadSymbol("IOHIDEventGetFloatValue", from: handle, as: FnGetFloatValue.self)
    }

    deinit {
        if let handle {
            dlclose(handle)
        }
    }

    func makeMatchingClient(usagePage: Int, usage: Int) -> ClientRef? {
        guard let createClient, let setMatching,
              let client = createClient(kCFAllocatorDefault)?.takeRetainedValue() else {
            return nil
        }
        let matching: [String: Any] = [
            "PrimaryUsagePage": usagePage,
            "PrimaryUsage": usage
        ]
        setMatching(client, matching as CFDictionary)
        return client
    }

    func scalarReadings(from client: ClientRef, eventType: Int64) -> [Double] {
        guard let copyServices, let copyEvent, let getFloatValue,
              let services = copyServices(client)?.takeRetainedValue() as? [ServiceRef] else {
            return []
        }

        let field = Int32(eventType << 16)
        var readings: [Double] = []
        readings.reserveCapacity(services.count)
        for service in services {
            if let event = copyEvent(service, eventType, 0, 0)?.takeRetainedValue() {
                readings.append(getFloatValue(event, field))
            }
        }
        return readings
    }

    func vector3Reading(from client: ClientRef, eventType: Int64) -> (Double, Double, Double)? {
        guard let copyServices, let copyEvent, let getFloatValue,
              let services = copyServices(client)?.takeRetainedValue() as? [ServiceRef] else {
            return nil
        }

        let baseField = Int32(eventType << 16)
        for service in services {
            if let event = copyEvent(service, eventType, 0, 0)?.takeRetainedValue() {
                let x = getFloatValue(event, baseField)
                let y = getFloatValue(event, baseField | 1)
                let z = getFloatValue(event, baseField | 2)
                if x.isFinite, y.isFinite, z.isFinite {
                    return (x, y, z)
                }
            }
        }
        return nil
    }

    private static func loadSymbol<T>(_ name: String, from handle: UnsafeMutableRawPointer?, as type: T.Type) -> T? {
        guard let handle, let symbol = dlsym(handle, name) else {
            return nil
        }
        return unsafeBitCast(symbol, to: T.self)
    }
}
