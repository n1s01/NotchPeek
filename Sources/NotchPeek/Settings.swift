import Foundation

enum Settings {
    enum IconSize: Int, CaseIterable {
        case small, normal, large

        var factor: CGFloat {
            switch self {
            case .small: return 0.8
            case .normal: return 1
            case .large: return 1.2
            }
        }
    }

    /// What makes the drop flow out of the notch.
    enum Trigger: Int {
        case click, hover
    }

    /// When icons are shown on full-screen desktops.
    enum FullScreen: Int {
        case likeMenuBar, always, whileSwitching
    }

    private static let store = UserDefaults.standard

    /// Also show the desktop two swipes away.
    static var showsSecondStep: Bool {
        get { store.object(forKey: "showsSecondStep") as? Bool ?? true }
        set { store.set(newValue, forKey: "showsSecondStep") }
    }

    static var trigger: Trigger {
        get { (store.object(forKey: "trigger") as? Int).flatMap(Trigger.init) ?? .click }
        set { store.set(newValue.rawValue, forKey: "trigger") }
    }

    static var fullScreen: FullScreen {
        get { (store.object(forKey: "fullScreen") as? Int).flatMap(FullScreen.init) ?? .likeMenuBar }
        set { store.set(newValue.rawValue, forKey: "fullScreen") }
    }

    /// Whether icons stay on full-screen desktops all the time.
    static var staysInFullScreen: Bool {
        switch fullScreen {
        // The macOS setting “Automatically hide and show the menu bar”.
        // Without a value the menu bar hides in full screen.
        case .likeMenuBar: return store.bool(forKey: "AppleMenuBarVisibleInFullscreen")
        case .always: return true
        case .whileSwitching: return false
        }
    }

    static var iconSize: IconSize {
        get { (store.object(forKey: "iconSize") as? Int).flatMap(IconSize.init) ?? .normal }
        set { store.set(newValue.rawValue, forKey: "iconSize") }
    }
}
