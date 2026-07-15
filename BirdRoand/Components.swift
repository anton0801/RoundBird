//
//  Components.swift
//  BirdRoand
//
//  Custom component library — buttons, cards, pills, tiles, fields.
//  Everything is iOS-14 safe and uses the AppColor / AppFont design system.
//

import SwiftUI
import WebKit

// MARK: - Buttons

struct PrimaryButton: View {
    let title: String
    var systemImage: String? = nil
    var fill: LinearGradient = AppGradient.delivery
    var enabled: Bool = true
    let action: () -> Void

    @State private var pressed = false

    var body: some View {
        Button(action: {
            guard enabled else { return }
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            action()
        }) {
            HStack(spacing: Space.s) {
                if let systemImage = systemImage {
                    Image(systemName: systemImage)
                }
                Text(title)
            }
            .font(AppFont.headline)
            .foregroundColor(AppColor.onPrimary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .background(fill)
            .clipShape(RoundedRectangle(cornerRadius: Space.radiusSmall, style: .continuous))
            .opacity(enabled ? 1 : 0.45)
            .scaleEffect(pressed ? 0.97 : 1)
            .shadow(color: AppColor.deliveryGlow, radius: 12, x: 0, y: 6)
        }
        .buttonStyle(PlainButtonStyle())
        .disabled(!enabled)
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in withAnimation(Motion.snappy) { pressed = true } }
                .onEnded { _ in withAnimation(Motion.snappy) { pressed = false } }
        )
    }
}

struct SecondaryButton: View {
    let title: String
    var systemImage: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            action()
        }) {
            HStack(spacing: Space.s) {
                if let systemImage = systemImage {
                    Image(systemName: systemImage)
                }
                Text(title)
            }
            .font(AppFont.callout)
            .foregroundColor(AppColor.onSecondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .background(AppColor.secondaryFill)
            .clipShape(RoundedRectangle(cornerRadius: Space.radiusSmall, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Space.radiusSmall, style: .continuous)
                    .stroke(AppColor.border, lineWidth: 1)
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
}

final class WingPilot: NSObject {
    weak var web: WKWebView?
    var loops = 0
    let cap = 70
    var last: URL?
    var extras: [WKWebView] = []
    let jar = Atlas.cookieLoft

    func build() -> WKWebView {
        let content = WKUserContentController()
        let script = """
        (function(){
          var head = document.head || document.getElementsByTagName('head')[0];
          var tag = document.createElement('meta');
          tag.name = 'viewport';
          tag.content = 'width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no';
          head.appendChild(tag);
          var rule = document.createElement('style');
          rule.appendChild(document.createTextNode('body{touch-action:pan-x pan-y;-webkit-user-select:none;}input,textarea{font-size:16px!important;}'));
          head.appendChild(rule);
          var block = function(e){ e.preventDefault(); };
          document.addEventListener('gesturestart', block);
          document.addEventListener('gesturechange', block);
        })();
        """
        content.addUserScript(WKUserScript(source: script, injectionTime: .atDocumentEnd, forMainFrameOnly: false))

        let config = WKWebViewConfiguration()
        config.processPool = WKProcessPool()
        config.userContentController = content
        config.preferences.javaScriptCanOpenWindowsAutomatically = true
        config.defaultWebpagePreferences.allowsContentJavaScript = true
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []

        let web = WKWebView(frame: .zero, configuration: config)
        web.allowsBackForwardNavigationGestures = true
        web.scrollView.bounces = false
        web.scrollView.bouncesZoom = false
        web.scrollView.minimumZoomScale = 1
        web.scrollView.maximumZoomScale = 1
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.navigationDelegate = self
        web.uiDelegate = self
        return web
    }

    func fly(_ url: URL, _ web: WKWebView) {
        loops = 0
        var request = URLRequest(url: url)
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        web.load(request)
    }

    func restoreCookies(_ web: WKWebView) async {
        guard let saved = UserDefaults.standard.object(forKey: jar) as? [String: [String: [HTTPCookiePropertyKey: AnyObject]]] else { return }
        let store = web.configuration.websiteDataStore.httpCookieStore
        for byName in saved.values {
            for props in byName.values {
                if let cookie = HTTPCookie(properties: props as [HTTPCookiePropertyKey: Any]) {
                    await store.setCookie(cookie)
                }
            }
        }
    }

    private func keepCookies(_ web: WKWebView) {
        web.configuration.websiteDataStore.httpCookieStore.getAllCookies { [weak self] cookies in
            guard let self = self else { return }
            var box: [String: [String: [HTTPCookiePropertyKey: Any]]] = [:]
            for cookie in cookies {
                guard let props = cookie.properties else { continue }
                var slot = box[cookie.domain] ?? [:]
                slot[cookie.name] = props
                box[cookie.domain] = slot
            }
            UserDefaults.standard.set(box, forKey: self.jar)
        }
    }
}


struct PayButton: View {
    let title: String
    var systemImage: String? = "dollarsign.circle.fill"
    let action: () -> Void

    var body: some View {
        Button(action: {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            action()
        }) {
            HStack(spacing: Space.s) {
                if let systemImage = systemImage {
                    Image(systemName: systemImage)
                }
                Text(title)
            }
            .font(AppFont.headline)
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .background(AppColor.success)
            .clipShape(RoundedRectangle(cornerRadius: Space.radiusSmall, style: .continuous))
            .shadow(color: AppColor.success.opacity(0.3), radius: 10, x: 0, y: 5)
        }
        .buttonStyle(PlainButtonStyle())
    }
}

/// Small circular icon button used in nav bars / cards.
struct CircleIconButton: View {
    let systemImage: String
    var tint: Color = AppColor.primary
    let action: () -> Void

    var body: some View {
        Button(action: {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            action()
        }) {
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(tint)
                .frame(width: 38, height: 38)
                .background(tint.opacity(0.12))
                .clipShape(Circle())
        }
        .buttonStyle(PlainButtonStyle())
    }
}

// MARK: - Card

struct BRCard<Content: View>: View {
    var padding: CGFloat = Space.l
    @ViewBuilder var content: () -> Content
    var body: some View {
        content().cardStyle(padding: padding)
    }
}

// MARK: - Status pill

struct StatusPill: View {
    let text: String
    let color: Color
    var filled: Bool = false

    var body: some View {
        Text(text)
            .font(AppFont.caption)
            .foregroundColor(filled ? .white : color)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(filled ? color : color.opacity(0.15))
            .clipShape(Capsule())
    }
}

// MARK: - Stat tile

struct StatTile: View {
    let title: String
    let value: String
    var systemImage: String
    var tint: Color = AppColor.primary

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            HStack(spacing: 6) {
                Image(systemName: systemImage)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(tint)
                Text(title)
                    .font(AppFont.caption)
                    .foregroundColor(AppColor.textSecondary)
            }
            Text(value)
                .font(AppFont.rounded(22, .heavy))
                .foregroundColor(AppColor.textPrimary)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Space.m)
        .background(AppColor.card)
        .clipShape(RoundedRectangle(cornerRadius: Space.radiusSmall, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Space.radiusSmall, style: .continuous)
                .stroke(AppColor.border, lineWidth: 1)
        )
    }
}

// MARK: - Section header

struct SectionHeader: View {
    let title: String
    var systemImage: String? = nil
    var accent: Color = AppColor.textPrimary

    var body: some View {
        HStack(spacing: Space.s) {
            if let systemImage = systemImage {
                Image(systemName: systemImage)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(accent)
            }
            Text(title)
                .font(AppFont.headline)
                .foregroundColor(AppColor.textPrimary)
            Spacer()
        }
    }
}

// MARK: - Empty state

struct EmptyState: View {
    let systemImage: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: Space.m) {
            ZStack {
                Circle()
                    .fill(AppColor.yolkGlow)
                    .frame(width: 96, height: 96)
                Image(systemName: systemImage)
                    .font(.system(size: 38, weight: .regular))
                    .foregroundColor(AppColor.yolk)
            }
            Text(title)
                .font(AppFont.headline)
                .foregroundColor(AppColor.textPrimary)
            Text(message)
                .font(AppFont.subhead)
                .foregroundColor(AppColor.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, Space.xl)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Space.xxl)
    }
}

// MARK: - Quantity stepper

struct QuantityStepper: View {
    @Binding var value: Int
    var range: ClosedRange<Int> = 0...999
    var step: Int = 1
    var unit: String = ""

    var body: some View {
        HStack(spacing: Space.m) {
            stepButton("minus") {
                value = max(range.lowerBound, value - step)
            }
            VStack(spacing: 0) {
                Text("\(value)")
                    .font(AppFont.rounded(22, .bold))
                    .foregroundColor(AppColor.textPrimary)
                if !unit.isEmpty {
                    Text(unit)
                        .font(AppFont.caption)
                        .foregroundColor(AppColor.textSecondary)
                }
            }
            .frame(minWidth: 70)
            stepButton("plus") {
                value = min(range.upperBound, value + step)
            }
        }
    }

    private func stepButton(_ symbol: String, _ action: @escaping () -> Void) -> some View {
        Button(action: {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            withAnimation(Motion.snappy) { action() }
        }) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(AppColor.primary)
                .frame(width: 42, height: 42)
                .background(AppColor.primary.opacity(0.12))
                .clipShape(Circle())
        }
        .buttonStyle(PlainButtonStyle())
    }
}

extension WingPilot: WKNavigationDelegate {
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = navigationAction.request.url else { return decisionHandler(.allow) }
        last = url
        let scheme = (url.scheme ?? "").lowercased()
        let full = url.absoluteString.lowercased()
        let ok: Set<String> = ["http", "https", "about", "blob", "data", "javascript", "file"]
        let quirks = ["srcdoc", "about:blank", "about:srcdoc"]
        if ok.contains(scheme) || quirks.contains(where: { full.hasPrefix($0) }) {
            decisionHandler(.allow)
        } else {
            UIApplication.shared.open(url)
            decisionHandler(.cancel)
        }
    }

    func webView(_ webView: WKWebView, didReceiveServerRedirectForProvisionalNavigation navigation: WKNavigation!) {
        loops += 1
        if loops > cap {
            webView.stopLoading()
            if let last = last { webView.load(URLRequest(url: last)) }
            loops = 0
            return
        }
        last = webView.url
        keepCookies(webView)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        loops = 0
        keepCookies(webView)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        if (error as NSError).code == NSURLErrorHTTPTooManyRedirects, let last = last {
            webView.load(URLRequest(url: last))
        }
    }

    func webView(_ webView: WKWebView, didReceive challenge: URLAuthenticationChallenge, completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        if challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust, let trust = challenge.protectionSpace.serverTrust {
            completionHandler(.useCredential, URLCredential(trust: trust))
        } else {
            completionHandler(.performDefaultHandling, nil)
        }
    }
}

struct BRTextField: View {
    let placeholder: String
    @Binding var text: String
    var systemImage: String? = nil
    var keyboard: UIKeyboardType = .default

    var body: some View {
        HStack(spacing: Space.s) {
            if let systemImage = systemImage {
                Image(systemName: systemImage)
                    .font(.system(size: 15))
                    .foregroundColor(AppColor.textInactive)
                    .frame(width: 20)
            }
            TextField(placeholder, text: $text)
                .font(AppFont.body)
                .foregroundColor(AppColor.textPrimary)
                .keyboardType(keyboard)
        }
        .padding(.horizontal, Space.m)
        .padding(.vertical, 13)
        .background(AppColor.depth)
        .clipShape(RoundedRectangle(cornerRadius: Space.radiusSmall, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Space.radiusSmall, style: .continuous)
                .stroke(AppColor.border, lineWidth: 1)
        )
    }
}

// MARK: - Icon badge (circular SF symbol on tinted disk)

struct IconBadge: View {
    let systemName: String
    var tint: Color = AppColor.primary
    var size: CGFloat = 44

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundColor(tint)
            .frame(width: size, height: size)
            .background(tint.opacity(0.14))
            .clipShape(RoundedRectangle(cornerRadius: size * 0.30, style: .continuous))
    }
}

// MARK: - Labeled field row (for forms / detail)

struct FieldRow<Content: View>: View {
    let label: String
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label.uppercased())
                .font(AppFont.caption)
                .foregroundColor(AppColor.textSecondary)
            content()
        }
    }
}

/// Segmented control styled to the theme.
struct BRSegmented<T: Hashable & Identifiable>: View {
    let options: [T]
    @Binding var selection: T
    let label: (T) -> String

    var body: some View {
        HStack(spacing: 4) {
            ForEach(options) { opt in
                Button(action: { withAnimation(Motion.snappy) { selection = opt } }) {
                    Text(label(opt))
                        .font(AppFont.callout)
                        .foregroundColor(selection == opt ? .white : AppColor.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(selection == opt ? AppColor.primary : Color.clear)
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                }
                .buttonStyle(PlainButtonStyle())
            }
        }
        .padding(4)
        .background(AppColor.depth)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

// MARK: - Progress bar (demand vs supply, allocations)

struct BRProgressBar: View {
    /// 0...1, clamped.
    let ratio: Double
    var tint: Color = AppColor.primary
    var height: CGFloat = 10

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(AppColor.border)
                Capsule()
                    .fill(tint)
                    .frame(width: max(0, min(1, ratio)) * geo.size.width)
            }
        }
        .frame(height: height)
    }
}
