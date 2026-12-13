import UIKit
import WebKit

/// Applies an app-supplied stylesheet to HubSpot's chat page.
///
/// HubSpot's SDK builds the `WKWebView` itself and offers no theming API, and
/// its widget loader pins the chat to `color-scheme: light`. So, after the chat
/// is presented, this finds the web view inside the presented hierarchy and
/// injects the CSS into every frame (the chat UI lives in a same-origin
/// iframe). Only used when the app passes a theme.
@MainActor
final class ChatThemeInjector {
  private let css: String

  init(css: String) {
    self.css = css
  }

  /// Polls briefly for the SDK's web view (SwiftUI creates it on first
  /// render), then installs the style script on it.
  func attach(to root: UIView, attempt: Int = 0) {
    if let webView = Self.findWebView(in: root) {
      install(on: webView)
      return
    }
    guard attempt < 40 else { return }  // ~2 s; then leave HubSpot's look.
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
      self?.attach(to: root, attempt: attempt + 1)
    }
  }

  private func install(on webView: WKWebView) {
    // HubSpot pages paint before our CSS on slow loads; match the page
    // background so the gap does not flash white.
    webView.isOpaque = false
    webView.backgroundColor = .clear
    webView.scrollView.backgroundColor = .clear
    let script = Self.styleScript(css: css)
    // Every future document in every frame (the chat iframe loads later).
    webView.configuration.userContentController.addUserScript(
      WKUserScript(source: script, injectionTime: .atDocumentEnd, forMainFrameOnly: false))
    // The page may already be loading: apply to what is there now as well.
    webView.evaluateJavaScript(script, completionHandler: nil)
  }

  private static func findWebView(in view: UIView) -> WKWebView? {
    if let web = view as? WKWebView { return web }
    for sub in view.subviews {
      if let found = findWebView(in: sub) { return found }
    }
    return nil
  }

  /// JS that adds a <style> with [css] once per document.
  private static func styleScript(css: String) -> String {
    """
    (function () {
      try {
        if (!document.head || document.getElementById('hs-app-theme')) return;
        var s = document.createElement('style');
        s.id = 'hs-app-theme';
        s.textContent = \(jsStringLiteral(css));
        document.head.appendChild(s);
      } catch (e) {}
    })();
    """
  }

  private static func jsStringLiteral(_ s: String) -> String {
    let data = try? JSONSerialization.data(withJSONObject: [s])
    let json = data.flatMap { String(data: $0, encoding: .utf8) } ?? "[\"\"]"
    return String(json.dropFirst().dropLast())
  }
}
