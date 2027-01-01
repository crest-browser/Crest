#if CREST_CHROMIUM_HOST
    import SwiftUI

    /// Chromium owns the disclosure lifetime. Keep its flyout in the same
    /// window as the page so it cannot activate a different Space.
    @MainActor
    enum ChromiumFullscreenNotice {
        private struct Card: View {
            let origin: String
            let isNestedRequest: Bool

            var body: some View {
                HStack(spacing: CrestSpacing.large) {
                    Image(
                        systemName: isNestedRequest
                            ? "exclamationmark.triangle.fill" : "arrow.up.left.and.arrow.down.right"
                    )
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(isNestedRequest ? CrestColor.warning : CrestBrandTheme.accentText)
                    .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: CrestSpacing.extraExtraSmall) {
                        if isNestedRequest {
                            Text("Already in Full Screen").font(.headline)
                        } else {
                            Text("Full Screen").font(.headline)
                        }
                        Text(verbatim: origin)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .frame(maxWidth: 260, alignment: .leading)
                    }
                    Divider()
                    HStack(spacing: CrestSpacing.small) {
                        CrestKeyCaps(caps: [KeyCap(text: nil, name: .escape)])
                        if isNestedRequest {
                            Text("Exit and try again")
                        } else {
                            Text("Exit Full Screen")
                        }
                    }
                    .font(.callout)
                    .fixedSize()
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(CrestSpacing.large)
                .crestFloatingFlyoutStyle(in: .rect(cornerRadius: CrestRadius.panel))
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("fullscreen-notice")
            }
        }

        private final class Host: NSHostingView<Card>, CrestFullscreenNotice {
            override func hitTest(_ point: NSPoint) -> NSView? { nil }

            func dismiss(animated: Bool) {
                if animated, window?.isOnActiveSpace == true {
                    slide(entering: false)
                } else {
                    removeFromSuperview()
                }
            }

            func slide(entering: Bool) {
                guard let layer, let parent = superview, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
                else {
                    if !entering { removeFromSuperview() }
                    return
                }
                // Travel past the top edge, including the safe area. Reverse
                // the small overshoot on the way out for a brief anticipation.
                let upwardSign: CGFloat = parent.isFlipped ? -1 : 1
                let distanceToTop = parent.isFlipped ? frame.maxY : parent.bounds.height - frame.minY
                let overshoot = -5 * upwardSign
                let animation = CAKeyframeAnimation(keyPath: "transform.translation.y")
                animation.values =
                    entering ? [distanceToTop * upwardSign, overshoot, 0] : [0, overshoot, distanceToTop * upwardSign]
                animation.keyTimes = entering ? [0, 0.68, 1] : [0, 0.32, 1]
                animation.timingFunctions = [
                    CAMediaTimingFunction(name: entering ? .easeOut : .easeInEaseOut),
                    CAMediaTimingFunction(name: entering ? .easeInEaseOut : .easeIn),
                ]
                animation.duration = entering ? 0.38 : 0.28
                CATransaction.begin()
                if !entering {
                    animation.isRemovedOnCompletion = false
                    animation.fillMode = .forwards
                    CATransaction.setCompletionBlock { [weak self] in
                        MainActor.assumeIsolated { self?.removeFromSuperview() }
                    }
                }
                layer.add(animation, forKey: "fullscreenNotice")
                CATransaction.commit()
            }
        }

        static func show(on parent: NSView, origin: String, nested: Bool) -> any CrestFullscreenNotice {
            let host = Host(rootView: Card(origin: origin, isNestedRequest: nested))
            host.wantsLayer = true
            host.translatesAutoresizingMaskIntoConstraints = false
            parent.addSubview(host)
            let inset = BrowserRootMetrics.noticeInset
            NSLayoutConstraint.activate([
                host.centerXAnchor.constraint(equalTo: parent.centerXAnchor),
                host.topAnchor.constraint(equalTo: parent.safeAreaLayoutGuide.topAnchor, constant: inset),
                host.widthAnchor.constraint(lessThanOrEqualTo: parent.widthAnchor, constant: -2 * inset),
            ])
            parent.layoutSubtreeIfNeeded()
            host.slide(entering: true)
            return host
        }
    }
#endif
