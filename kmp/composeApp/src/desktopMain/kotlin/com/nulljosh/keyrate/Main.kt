package com.nulljosh.keyrate

import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.input.key.KeyShortcut
import androidx.compose.ui.window.MenuBar
import androidx.compose.ui.window.Window
import androidx.compose.ui.window.WindowPosition
import androidx.compose.ui.window.application
import androidx.compose.ui.window.rememberWindowState
import java.awt.event.ComponentAdapter
import java.awt.event.ComponentEvent
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URI
import java.util.prefs.Preferences
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/** Windows, Mac and Linux: java.util.prefs keeps the best scores in the user's own profile. */
class DesktopStore(private val node: Preferences = Preferences.userRoot().node("com/nulljosh/keyrate")) : Store {
    override fun get(key: String): String? = node.get(key, null)
    override fun put(key: String, value: String) = node.put(key, value)
}

/** The text at [url], or null when it cannot be read. MainActivity.kt has the same one. */
private suspend fun fetchText(url: String): String? = withContext(Dispatchers.IO) {
    try {
        val c = URI(url).toURL().openConnection() as HttpURLConnection
        c.connectTimeout = 10_000
        c.readTimeout = 10_000
        c.setRequestProperty("User-Agent", "Keyrate")
        if (c.responseCode == 200) c.inputStream.bufferedReader().use { it.readText() } else null
    } catch (e: IOException) { null }
}

fun main() = application {
    val store = remember { DesktopStore() }
    // The window opens where it was left, at the size it was left (Bounds.kt); the first run centres at 980 by 720.
    val saved = remember { Bounds.read(store.get("window")) }
    val state = rememberWindowState(
        position = saved?.let { WindowPosition(it.x.dp, it.y.dp) } ?: WindowPosition.PlatformDefault,
        size = saved?.let { DpSize(it.width.dp, it.height.dp) } ?: DpSize(980.dp, 720.dp),
    )
    val remote = remember { Remote() }
    val mac = System.getProperty("os.name").startsWith("Mac")
    Window(onCloseRequest = ::exitApplication, title = "Keyrate", state = state) {
        MenuBar {
            Menu("Test") {
                Item("New Test", shortcut = KeyShortcut(Key.N, meta = mac, ctrl = !mac), onClick = { remote.restarts++ })
                Separator()
                MODES.forEachIndexed { i, m ->
                    Item(if (m.kind == Kind.Time) "${m.n} seconds" else m.label, shortcut = KeyShortcut(Key(Key.One.keyCode + i), meta = mac, ctrl = !mac), onClick = { remote.mode = m })
                }
            }
        }
        // Read off the real window: WindowState keeps a platform-default position until the window is dragged.
        DisposableEffect(window) {
            val w = window
            val save = object : ComponentAdapter() {
                override fun componentMoved(e: ComponentEvent) = put()
                override fun componentResized(e: ComponentEvent) = put()
                fun put() = store.put("window", Bounds(w.x.toFloat(), w.y.toFloat(), w.width.toFloat(), w.height.toFloat()).save())
            }
            w.addComponentListener(save)
            save.put()
            onDispose { w.removeComponentListener(save) }
        }
        KeyrateApp(store, ::fetchText, remote)
    }
}
