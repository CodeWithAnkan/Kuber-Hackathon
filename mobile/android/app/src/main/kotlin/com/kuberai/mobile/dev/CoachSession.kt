package com.kuberai.mobile.dev

import android.app.Activity
import android.content.pm.PackageManager
import android.view.ViewGroup
import android.webkit.*
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject

// A fresh, local-only browser context for each SDK call. Flutter owns the UI.
class CoachSession(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "kuberai/coach")
    private val origin = "https://appassets.androidplatform.net"
    private var browser: WebView? = null

    init {
        channel.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "start" -> start(JSONObject(call.arguments as Map<*, *>))
                    "stop" -> stop()
                    "mute" -> {
                        val page = browser
                        val muted = call.arguments as? Boolean
                        if (page == null || muted == null) {
                            result.error("coach", "Call inactive", null)
                        } else {
                            page.evaluateJavascript("window.setCoachMuted?.($muted)") { value ->
                                if (browser === page && value == muted.toString()) result.success(muted)
                                else result.error("coach", "Microphone control unavailable", null)
                            }
                        }
                        return@setMethodCallHandler
                    }
                    else -> return@setMethodCallHandler result.notImplemented()
                }
                result.success(null)
            } catch (_: Exception) {
                stop()
                result.error("coach", "Call unavailable", null)
            }
        }
    }

    private fun start(ticket: JSONObject) {
        stop()
        val view = WebView(activity)
        browser = view
        view.settings.apply {
            allowContentAccess = false
            allowFileAccess = false
            cacheMode = WebSettings.LOAD_NO_CACHE
            mediaPlaybackRequiresUserGesture = false
            javaScriptEnabled = true
        }
        view.webChromeClient = object : WebChromeClient() {
            override fun onConsoleMessage(message: ConsoleMessage) = true
            override fun onPermissionRequest(request: PermissionRequest) {
                if (view === browser && request.origin.toString().trimEnd('/') == origin &&
                    request.resources.contentEquals(arrayOf(PermissionRequest.RESOURCE_AUDIO_CAPTURE)) &&
                    activity.checkSelfPermission(android.Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED) {
                    request.grant(request.resources)
                } else request.deny()
            }
        }
        view.webViewClient = object : WebViewClient() {
            override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest) = true
            override fun onPageFinished(page: WebView, url: String) {
                if (browser === page && url == "$origin/") {
                    page.evaluateJavascript("startCoach($ticket)", null)
                }
            }
        }
        view.addJavascriptInterface(object {
            @JavascriptInterface
            fun event(type: String, text: String) {
                if (text.length > 1200) return
                activity.runOnUiThread {
                    if (browser === view) channel.invokeMethod(type, text)
                }
            }
        }, "Kuber")
        fun asset(name: String) = activity.assets.open(name).bufferedReader().use { it.readText() }
        val html = """<meta http-equiv="Content-Security-Policy"
            content="default-src 'none'; script-src 'unsafe-inline' blob:; worker-src blob:; connect-src wss://*.sarvam.ai">
            <script>${asset("coach-sdk.js")}</script><script>${asset("coach.js")}</script>"""
        activity.addContentView(view, ViewGroup.LayoutParams(1, 1))
        view.loadDataWithBaseURL("$origin/", html, "text/html", "utf-8", null)
    }

    fun stop() {
        val view = browser ?: return
        browser = null
        view.removeJavascriptInterface("Kuber")
        // Give the SDK a chance to close its socket and input track first.
        var disposed = false
        fun release() {
            if (disposed) return
            disposed = true
            (view.parent as? ViewGroup)?.removeView(view)
            view.destroy()
        }
        view.postDelayed({ release() }, 500)
        view.evaluateJavascript("window.stopCoach?.()", { view.post { release() } })
    }
}
