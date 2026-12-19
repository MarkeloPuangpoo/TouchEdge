import Foundation

final class Trackpad {
    private typealias Callback = @convention(c) (OpaquePointer, UnsafeRawPointer?, Int32, Double, Int32) -> Void
    private typealias Create = @convention(c) () -> OpaquePointer?
    private typealias SetCallback = @convention(c) (OpaquePointer, Callback) -> Void
    private typealias Start = @convention(c) (OpaquePointer, Int32) -> Int32
    private typealias Stop = @convention(c) (OpaquePointer) -> Int32
    private typealias Release = @convention(c) (OpaquePointer) -> Void

    private static let path = "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport"
    private static let callback: Callback = { _, data, count, time, _ in
        var activeCount = 0
        var sample: TouchSample?
        if let data, count > 0 {
            for index in 0..<Int(count) {
                // MultitouchSupport contact records on Apple silicon. Y increases upward.
                let record = data.advanced(by: index * 96)
                let state = record.load(fromByteOffset: 20, as: Int32.self)
                guard state == 3 || state == 4 else { continue }
                activeCount += 1
                sample = TouchSample(
                    id: record.load(fromByteOffset: 16, as: Int32.self),
                    x: Double(record.load(fromByteOffset: 32, as: Float.self)),
                    y: Double(record.load(fromByteOffset: 36, as: Float.self))
                )
            }
        }
        let frame = (sample, activeCount, time)
        DispatchQueue.main.async { handler?(frame.0, frame.1, frame.2) }
    }

    private static var handler: ((TouchSample?, Int, Double) -> Void)?
    private let library: UnsafeMutableRawPointer
    private let device: OpaquePointer
    private let unregister: SetCallback
    private let stopDevice: Stop
    private let release: Release

    init?(handler: @escaping (TouchSample?, Int, Double) -> Void) {
        guard let library = dlopen(Self.path, RTLD_NOW) else { return nil }
        guard let create = dlsym(library, "MTDeviceCreateDefault"),
              let register = dlsym(library, "MTRegisterContactFrameCallback"),
              let unregister = dlsym(library, "MTUnregisterContactFrameCallback"),
              let start = dlsym(library, "MTDeviceStart"),
              let stop = dlsym(library, "MTDeviceStop"),
              let release = dlsym(library, "MTDeviceRelease"),
              let device = unsafeBitCast(create, to: Create.self)() else {
            dlclose(library)
            return nil
        }
        self.library = library
        self.device = device
        self.unregister = unsafeBitCast(unregister, to: SetCallback.self)
        stopDevice = unsafeBitCast(stop, to: Stop.self)
        self.release = unsafeBitCast(release, to: Release.self)
        Self.handler = handler
        unsafeBitCast(register, to: SetCallback.self)(device, Self.callback)
        guard unsafeBitCast(start, to: Start.self)(device, 0) == 0 else { return nil }
    }

    deinit {
        Self.handler = nil
        unregister(device, Self.callback)
        _ = stopDevice(device)
        release(device)
        dlclose(library)
    }
}
