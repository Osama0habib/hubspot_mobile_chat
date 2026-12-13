package com.debuggersight.hubspot_mobile_chat

import android.app.Activity
import android.app.Application
import android.graphics.Color
import android.os.Bundle
import android.view.View
import android.view.ViewGroup
import android.webkit.WebView
import androidx.core.view.WindowCompat
import androidx.webkit.WebSettingsCompat
import androidx.webkit.WebViewCompat
import androidx.webkit.WebViewFeature
import com.hubspot.mobilesdk.HubspotWebActivity
import org.json.JSONArray

/**
 * Applies an app-supplied stylesheet to HubSpot's chat page.
 *
 * HubSpot's SDK owns `HubspotWebActivity` and its WebView and offers no theming
 * API (its widget loader pins the chat to `color-scheme: light`). So this
 * listens for that Activity once, finds the WebView, and injects the CSS into
 * every frame (the chat UI lives in a same-origin iframe). Only used when the
 * app passes a theme; unregisters itself when the chat closes.
 */
internal class ChatThemeInjector(
    private val app: Application,
    private val theme: ChatThemePayload,
) : Application.ActivityLifecycleCallbacks {

    private var applied = false

    fun register() = app.registerActivityLifecycleCallbacks(this)

    override fun onActivityResumed(activity: Activity) {
        if (applied || activity !is HubspotWebActivity) return
        applied = true
        styleWindow(activity)
        findWebView(activity.window.decorView)?.let(::install)
    }

    override fun onActivityDestroyed(activity: Activity) {
        if (activity is HubspotWebActivity) app.unregisterActivityLifecycleCallbacks(this)
    }

    /** Paints the window behind the page and sets system-bar icon contrast. */
    private fun styleWindow(activity: Activity) {
        theme.background?.let { argb ->
            val color = argb.toInt()
            activity.window.decorView.setBackgroundColor(color)
            (activity.findViewById<ViewGroup>(android.R.id.content)
                .getChildAt(0))?.setBackgroundColor(color)
        }
        theme.dark?.let { dark ->
            WindowCompat.getInsetsController(activity.window, activity.window.decorView).apply {
                isAppearanceLightStatusBars = !dark
                isAppearanceLightNavigationBars = !dark
            }
        }
    }

    private fun install(webView: WebView) {
        theme.background?.let { webView.setBackgroundColor(it.toInt()) }
            ?: webView.setBackgroundColor(Color.TRANSPARENT)
        // The page brings its own dark styles; stop Chromium darkening it again.
        if (theme.dark == true &&
            WebViewFeature.isFeatureSupported(WebViewFeature.ALGORITHMIC_DARKENING)
        ) {
            WebSettingsCompat.setAlgorithmicDarkeningAllowed(webView.settings, false)
        }
        val script = styleScript(theme.css)
        if (WebViewFeature.isFeatureSupported(WebViewFeature.DOCUMENT_START_SCRIPT)) {
            // Every future document in every frame (the chat iframe loads later).
            WebViewCompat.addDocumentStartJavaScript(webView, script, setOf("*"))
        }
        // The main page is already loading: apply there now, and reach the
        // same-origin chat iframe from it (also the fallback on old WebViews).
        webView.evaluateJavascript(frameWalker(script), null)
    }

    private fun findWebView(view: View): WebView? {
        if (view is WebView) return view
        if (view is ViewGroup) {
            for (i in 0 until view.childCount) findWebView(view.getChildAt(i))?.let { return it }
        }
        return null
    }

    override fun onActivityCreated(activity: Activity, savedInstanceState: Bundle?) {}
    override fun onActivityStarted(activity: Activity) {}
    override fun onActivityPaused(activity: Activity) {}
    override fun onActivityStopped(activity: Activity) {}
    override fun onActivitySaveInstanceState(activity: Activity, outState: Bundle) {}

    private companion object {
        /** JS that adds a <style> with [css] once per document, waiting for <head>. */
        fun styleScript(css: String): String {
            val literal = JSONArray(listOf(css)).toString().let { it.substring(1, it.length - 1) }
            return """
                (function () {
                  var css = $literal;
                  function apply(doc) {
                    try {
                      if (!doc || !doc.head || doc.getElementById('hs-app-theme')) return !!(doc && doc.head);
                      var s = doc.createElement('style');
                      s.id = 'hs-app-theme';
                      s.textContent = css;
                      doc.head.appendChild(s);
                      return true;
                    } catch (e) { return true; }
                  }
                  window.__hsApplyTheme = apply;
                  if (!apply(document)) {
                    document.addEventListener('DOMContentLoaded', function () { apply(document); });
                  }
                })();
            """.trimIndent()
        }

        /** Runs [script] in the main frame, then keeps styling same-origin iframes for a while. */
        fun frameWalker(script: String) = """
            $script
            (function () {
              var n = 0;
              var t = setInterval(function () {
                document.querySelectorAll('iframe').forEach(function (f) {
                  try { window.__hsApplyTheme(f.contentDocument); } catch (e) {}
                });
                if (++n > 60) clearInterval(t);
              }, 500);
            })();
        """.trimIndent()
    }
}
