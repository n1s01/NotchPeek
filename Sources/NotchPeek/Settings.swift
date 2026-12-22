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

    private static let store = UserDefaults.standard

    /// Also show the desktop two swipes away.
    static var showsSecondStep: Bool {
        get { store.object(forKey: "showsSecondStep") as? Bool ?? true }
        set { store.set(newValue, forKey: "showsSecondStep") }
    }

    static var iconSize: IconSize {
        get { (store.object(forKey: "iconSize") as? Int).flatMap(IconSize.init) ?? .normal }
        set { store.set(newValue.rawValue, forKey: "iconSize") }
    }
}
