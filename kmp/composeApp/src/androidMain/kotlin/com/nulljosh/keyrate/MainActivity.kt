package com.nulljosh.keyrate

import android.content.Context
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.OnBackPressedCallback
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URI
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/** Best scores live in this app's own SharedPreferences and nowhere else. */
class AndroidStore(context: Context) : Store {
    private val prefs = context.getSharedPreferences("keyrate", Context.MODE_PRIVATE)
    override fun get(key: String): String? = prefs.getString(key, null)
    override fun put(key: String, value: String) = prefs.edit().putString(key, value).apply()
}

/** The text at [url], or null when it cannot be read. Main.kt has the same one. Needs the INTERNET permission, which is not in the manifest while leaderboards are off. */
private suspend fun fetchText(url: String): String? = withContext(Dispatchers.IO) {
    try {
        val c = URI(url).toURL().openConnection() as HttpURLConnection
        c.connectTimeout = 10_000
        c.readTimeout = 10_000
        c.setRequestProperty("User-Agent", "Keyrate")
        if (c.responseCode == 200) c.inputStream.bufferedReader().use { it.readText() } else null
    } catch (e: IOException) { null }
}

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        enableEdgeToEdge()
        super.onCreate(savedInstanceState)
        val store = AndroidStore(this)
        setContent { KeyrateApp(store, ::fetchText) }
        // Back sends the app behind, the way Android 12 and later treat a launcher activity, so a run in progress is
        // still there on return (Android 8 to 11 would otherwise destroy it). Rotation is kept by configChanges.
        onBackPressedDispatcher.addCallback(this, object : OnBackPressedCallback(true) {
            override fun handleOnBackPressed() { moveTaskToBack(true) }
        })
    }
}
