import CoreGraphics
import Foundation

// Private WindowServer API; works with SIP enabled. Only our own windows are
// moved between spaces, everything else is read or brought to the front.

typealias ConnectionID = Int32
typealias SpaceID = Int

@_silgen_name("CGSMainConnectionID")
func CGSMainConnectionID() -> ConnectionID

@_silgen_name("CGSCopyManagedDisplaySpaces")
func CGSCopyManagedDisplaySpaces(_ cid: ConnectionID) -> CFArray?

@_silgen_name("CGSCopyWindowsWithOptionsAndTags")
func CGSCopyWindowsWithOptionsAndTags(
    _ cid: ConnectionID, _ owner: UInt32, _ spaces: CFArray, _ options: UInt32,
    _ setTags: UnsafeMutablePointer<UInt64>, _ clearTags: UnsafeMutablePointer<UInt64>
) -> CFArray?

@_silgen_name("CGSSpaceCreate")
func CGSSpaceCreate(_ cid: ConnectionID, _ flag: Int, _ options: CFDictionary?) -> SpaceID

@_silgen_name("CGSSpaceDestroy")
func CGSSpaceDestroy(_ cid: ConnectionID, _ space: SpaceID)

@_silgen_name("CGSSpaceSetAbsoluteLevel")
func CGSSpaceSetAbsoluteLevel(_ cid: ConnectionID, _ space: SpaceID, _ level: Int32)

@_silgen_name("CGSShowSpaces")
func CGSShowSpaces(_ cid: ConnectionID, _ spaces: CFArray)

@_silgen_name("CGSHideSpaces")
func CGSHideSpaces(_ cid: ConnectionID, _ spaces: CFArray)

@_silgen_name("CGSAddWindowsToSpaces")
func CGSAddWindowsToSpaces(_ cid: ConnectionID, _ windows: CFArray, _ spaces: CFArray)

@_silgen_name("CGSRemoveWindowsFromSpaces")
func CGSRemoveWindowsFromSpaces(_ cid: ConnectionID, _ windows: CFArray, _ spaces: CFArray)

struct ProcessSerial {
    var high: UInt32 = 0
    var low: UInt32 = 0
}

@_silgen_name("GetProcessForPID")
func GetProcessForPID(_ pid: pid_t, _ psn: UnsafeMutablePointer<ProcessSerial>) -> Int32

/// Brings one window of an app to the front rather than all of them.
@_silgen_name("_SLPSSetFrontProcessWithOptions") @discardableResult
func _SLPSSetFrontProcessWithOptions(_ psn: UnsafeMutablePointer<ProcessSerial>, _ window: CGWindowID, _ options: UInt32) -> Int32

@_silgen_name("CGSSetWindowTransform") @discardableResult
func CGSSetWindowTransform(_ cid: ConnectionID, _ window: CGWindowID, _ transform: CGAffineTransform) -> Int32

@_silgen_name("CGSSetWindowAlpha") @discardableResult
func CGSSetWindowAlpha(_ cid: ConnectionID, _ window: CGWindowID, _ alpha: Float) -> Int32

/// A private space drawn above every user space. Its windows stay put while
/// desktops slide underneath and remain visible over full-screen apps.
final class OverlaySpace {
    private let cid = CGSMainConnectionID()
    private let id: SpaceID

    init(level: Int32 = 100) {
        id = CGSSpaceCreate(cid, 1, nil)
        CGSSpaceSetAbsoluteLevel(cid, id, level)
        CGSShowSpaces(cid, [id] as CFArray)
    }

    func add(windowNumber: Int) {
        CGSAddWindowsToSpaces(cid, [windowNumber] as CFArray, [id] as CFArray)
    }

    func destroy() {
        CGSHideSpaces(cid, [id] as CFArray)
        CGSSpaceDestroy(cid, id)
    }
}
