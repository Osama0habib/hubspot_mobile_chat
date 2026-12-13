## Unreleased

* Optional chat theming: `openChat(theme: HubspotChatTheme(...))`. Each app
  passes its own colors (background, surface, text, secondary text, border,
  accent, on-accent, link), an optional `brightness`, and optional extra CSS.
  Without a theme the chat is unchanged.
* HubSpot's SDKs have no theming API, so the plugin injects CSS into the chat
  page (iOS: `WKUserScript` on all frames; Android: `addDocumentStartJavaScript`).
  It targets HubSpot's markup, which can change: re-check after SDK updates.
* Android: adds `androidx.webkit:webkit:1.11.0`.

## 0.0.1

Initial release.

* Federated Flutter plugin wrapping HubSpot's native Mobile Chat SDKs (Android & iOS).
* Type-safe platform channels generated with Pigeon.
* Public API: `configure`, `setUserIdentity`, `setChatProperties`, `openChat`,
  `registerPushToken`, `onMessagePush` stream, and `logout`.
* Uniform error contract: `HubspotConfigError` for configuration failures and
  `UnsupportedError` on unsupported platforms.
* Android via `com.hubspot.mobilechatsdk:mobile-chat-sdk-android` (1.0.8, minSdk 26).
* iOS via the `HubspotMobileSDK` Swift Package (1.0.7, iOS 15+, Flutter SPM).
* Example app demonstrating every feature.
