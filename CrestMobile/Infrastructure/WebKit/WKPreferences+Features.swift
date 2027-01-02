import WebKit

extension WKPreferences {
    // MARK: - Types

    private typealias FeatureSetter = @convention(c) (AnyObject, Selector, Bool, AnyObject) -> Void

    // MARK: - Static Variables

    private static let featuresSelector = NSSelectorFromString("_features")
    private static let setEnabledSelector = NSSelectorFromString("_setEnabled:forFeature:")

    /// WebKit's switch for the solid strip it paints under a browser's bars, or
    /// nil for a WebKit that has none.
    static let edgeFill = feature("ContentInsetBackgroundFillEnabled")

    /// WebKit's switch for zooming every page with two fingers, one that asks
    /// not to be zoomed included, or nil for a WebKit that has none.
    static let zoomByHand = feature("ForceAlwaysUserScalable")

    private static func feature(_ key: String) -> NSObject? {
        let preferences = WKPreferences.self as AnyObject
        guard preferences.responds(to: featuresSelector),
            let features = preferences.perform(featuresSelector)?.takeUnretainedValue() as? [NSObject]
        else { return nil }
        return features.first {
            $0.responds(to: NSSelectorFromString("key")) && $0.value(forKey: "key") as? String == key
        }
    }

    // MARK: - Actions

    /// Keeps the page in sight under the floating bar. Where a fixed or sticky
    /// part of a page reaches the edge a bar covers, WebKit paints that edge a
    /// solid colour, which cuts the page off in a straight line above the bar.
    func showPagesUnderBars() {
        set(Self.edgeFill, enabled: false)
    }

    /// Lets the person zoom every page with two fingers, or only the pages
    /// that allow it. False for a WebKit that has no such switch.
    @discardableResult
    func zoomEveryPageByHand(_ isOn: Bool) -> Bool {
        set(Self.zoomByHand, enabled: isOn)
    }

    @discardableResult
    private func set(_ feature: NSObject?, enabled: Bool) -> Bool {
        guard let feature, responds(to: Self.setEnabledSelector) else { return false }
        let setter = unsafeBitCast(method(for: Self.setEnabledSelector), to: FeatureSetter.self)
        setter(self, Self.setEnabledSelector, enabled, feature)
        return true
    }
}
