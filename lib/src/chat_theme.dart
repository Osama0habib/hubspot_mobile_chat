import 'dart:ui' show Brightness, Color;

import 'messages.g.dart' show ChatThemePayload;

/// Optional look for the HubSpot chat page, passed to
/// `HubspotMobileChat.openChat(theme: ...)`.
///
/// HubSpot's SDKs have no theming API and pin the chat to a light look, so the
/// plugin restyles the page by injecting CSS built from these colors. Every
/// field is optional: a null color keeps HubSpot's own value for that part.
///
/// This targets HubSpot's chat markup, which HubSpot can change at any time.
/// Re-check the chat after updating the plugin or HubSpot's SDKs.
class HubspotChatTheme {
  const HubspotChatTheme({
    this.brightness,
    this.background,
    this.surface,
    this.text,
    this.secondaryText,
    this.border,
    this.accent,
    this.onAccent,
    this.link,
    this.customCss,
  });

  /// Forces the chat window (native chrome, keyboard, scroll indicators) to
  /// light or dark. Null follows the device.
  final Brightness? brightness;

  /// Page and composer background.
  final Color? background;

  /// Agent message bubbles and tooltips.
  final Color? surface;

  /// Body text, message text and typed text.
  final Color? text;

  /// Muted text and composer icons.
  final Color? secondaryText;

  /// Composer outline and tooltip border.
  final Color? border;

  /// Header and primary buttons. Null keeps the chatflow's HubSpot color.
  final Color? accent;

  /// Text and icons on [accent].
  final Color? onAccent;

  /// Links. Defaults to [accent] when null.
  final Color? link;

  /// Extra CSS appended after the generated rules, for anything not covered.
  final String? customCss;

  /// The generated stylesheet. Exposed for debugging and tests.
  String toCss() {
    final b = StringBuffer();
    void rule(String selectors, Map<String, Color?> props) {
      final decls = [
        for (final e in props.entries)
          if (e.value != null) '${e.key}:${_css(e.value!)} !important',
      ];
      if (decls.isEmpty) return;
      b.write('$selectors{${decls.join(';')}}');
    }

    if (brightness != null) {
      b.write(':root{color-scheme:${brightness == Brightness.dark ? 'dark' : 'light'}}');
    }
    rule('html,body', {'background-color': background});
    rule(
      '.chat-widget,'
      '${_c('VisitorWidgetStyleWrapper__WidgetContentStyleWrapper')},'
      '${_c('VisitorWidget__WidgetBodyDiv')},'
      '${_c('MessageComposer__Composer')}',
      {'background-color': background, 'color': text},
    );
    rule(
      '${_c('ContentText__')},${_c('ConsentPromptV2__ConsentText')},'
      '.widget-textarea,${_c('MessageComposer__InputWrapper')}',
      {'color': text},
    );
    rule(_c('MessageComposer__Composer'), {'border-color': border});
    rule(
      _c('PrimaryMessageContent__PrimaryMessageContentWrapper'),
      {'background-color': surface, 'color': text},
    );
    rule(
      '${_c('VizExTooltipBody')},${_c('VizExTooltipArrow')}',
      {'background-color': surface, 'color': text, 'border-color': border},
    );
    rule(
      '${_c('MessageComposer__Disclaimer')},${_c('VizExIconButton')}',
      {'color': secondaryText},
    );
    rule('.widget-textarea::placeholder', {'color': secondaryText});
    rule(
      'header${_c('WidgetHeaderStyleWrapper__BackgroundPanelContent')},'
      '${_c('consentPromptButtons__BaseConsentButton')}',
      {'background-color': accent},
    );
    rule(
      '${_c('WidgetHeader__WidgetHeaderTopLevel')},'
      '${_c('consentPromptButtons__BaseConsentButton')}',
      {'color': onAccent},
    );
    rule('a', {'color': link ?? accent});
    if (customCss != null) b.write(customCss);
    return b.toString();
  }

  /// Pigeon payload, or null when nothing would change.
  ChatThemePayload? toPayload() {
    final css = toCss();
    if (css.isEmpty && brightness == null) return null;
    return ChatThemePayload(
      css: css,
      dark: brightness == null ? null : brightness == Brightness.dark,
      background: background?.toARGB32(),
    );
  }

  /// Matches HubSpot's styled-components class by its stable display-name
  /// prefix (the hashed suffix changes between HubSpot builds).
  static String _c(String prefix) => '[class*="$prefix"]';

  static String _css(Color c) {
    int ch(double v) => (v * 255).round().clamp(0, 255);
    return 'rgba(${ch(c.r)},${ch(c.g)},${ch(c.b)},${c.a.toStringAsFixed(3)})';
  }
}
