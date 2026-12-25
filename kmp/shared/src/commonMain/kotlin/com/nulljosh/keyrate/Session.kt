package com.nulljosh.keyrate

import kotlin.math.ceil
import kotlin.math.max
import kotlin.math.min
import kotlin.random.Random

enum class Kind { Time, Words, Quote }

data class Mode(val kind: Kind, val n: Int = 0) {
    val label: String get() = when (kind) {
        Kind.Time -> "$n"
        Kind.Words -> "$n words"
        Kind.Quote -> "quote"
    }
    val key: String get() = "best:${kind.name.lowercase()}:$n"
}

val MODES = listOf(
    Mode(Kind.Time, 15), Mode(Kind.Time, 30), Mode(Kind.Time, 60),
    Mode(Kind.Words, 25), Mode(Kind.Words, 50), Mode(Kind.Quote),
)

/** The languages you can type in, as on the web (web/lang.js). */
enum class Lang(val label: String) {
    En("English"), Es("Español"), Fr("Français"), De("Deutsch"), Pt("Português");
    val code: String get() = name.lowercase()
}

/** The words a test draws from: a language, and how many of its most common words. */
data class WordList(val lang: Lang = Lang.En, val size: Int = 1000) {
    /** The sizes this language has. Only English has 5,000 words. */
    val sizes: List<Int> get() = if (lang == Lang.En) listOf(1000, 5000, 200) else listOf(1000, 200)
    val sizeLabel: String get() = if (size >= 1000) "${size / 1000}k" else "$size"
    val label: String get() = "${lang.label} $sizeLabel"

    val pool: List<String> get() = when (lang) {
        Lang.En -> if (size == 5000) WORDS + MORE_WORDS else WORDS
        Lang.Es -> ES_WORDS
        Lang.Fr -> FR_WORDS
        Lang.De -> DE_WORDS
        Lang.Pt -> PT_WORDS
    }.take(size)
    val quotes: List<String> get() = when (lang) {
        Lang.En -> QUOTES
        Lang.Es -> ES_QUOTES
        Lang.Fr -> FR_QUOTES
        Lang.De -> DE_QUOTES
        Lang.Pt -> PT_QUOTES
    }

    /** Every list and language keeps its own best. The English 1k list keeps the keys it always had. */
    fun key(mode: Mode): String =
        mode.key + (if (mode.kind != Kind.Quote && size != 1000) ":$size" else "") + (if (lang == Lang.En) "" else ":${lang.code}")

    /** The next size, and the next language (keeping the size where that language has it). */
    fun nextSize() = copy(size = sizes[(sizes.indexOf(size) + 1) % sizes.size])
    fun nextLang(): WordList = from("${Lang.entries[(lang.ordinal + 1) % Lang.entries.size].code}:$size")

    /** The choice as the store keeps it under "list", like "es:200". */
    val saved: String get() = "${lang.code}:$size"

    companion object {
        /** Anything it cannot read is the English 1k list. */
        fun from(saved: String?): WordList {
            val p = (saved ?: "").split(":")
            val list = WordList(Lang.entries.firstOrNull { it.code == p[0] } ?: Lang.En)
            val size = p.getOrNull(1)?.toIntOrNull() ?: return list
            return if (size in list.sizes) list.copy(size = size) else list
        }
    }
}

/** True when [new] only adds a dead key still waiting for its letter: ´ then e makes é, and the ´ is not a miss. */
fun deadKey(new: String, old: String): Boolean = new.length == old.length + 1 && new.startsWith(old) && new.last() in "´`^¨~"

/** The paste rule: one input that adds more than this many characters is a paste, not typing (session.js PASTE_MAX). */
const val PASTE_MAX = 20

/** One test, same rules as app/index.html. The UI feeds it text and clock readings, so it needs no timers of its own. */
class Session(val mode: Mode, private val punct: Boolean = false, private val random: Random = Random, avoid: String? = null, val list: WordList = WordList()) {
    private val pool = list.pool // before target, which draws from it
    val target: MutableList<String> = when (mode.kind) {
        Kind.Quote -> list.quotes.filter { it != avoid }.let { it[random.nextInt(it.size)] }.split(" ").toMutableList() // never the quote just typed
        Kind.Words -> pick(mode.n)
        Kind.Time -> pick(120)
    }
    val typed = mutableListOf("")
    var done = false
        private set
    var result: Stats? = null
        private set

    private var startMs = 0L

    /** Every character that arrived, judged when it arrived (keystroke accuracy). */
    var keys = 0
        private set
    var hits = 0
        private set

    private val perSec = mutableMapOf<Int, Int>() // keys that arrived in each second of the run
    /** How even the keys per second were, 0 to 100 (score.js consistency). */
    var consistency = 100
        private set

    /** Key to the times it should have been pressed and was not (score.js missedKey). */
    val misses = mutableMapOf<String, Int>()

    /** Wpm at the end of each whole second. */
    val curve = mutableListOf<Int>()

    /** A burst of more than [PASTE_MAX] characters in one input: the run cannot set a best. */
    var pasted = false
        private set

    /** What the finished run is scored on, shown in the counter once it is over. */
    var scoredSeconds = 0.0
        private set
    val elapsed: String get() = if (mode.kind == Kind.Time) "${kotlin.math.round(scoredSeconds).toInt()}s" else "${kotlin.math.round(scoredSeconds * 10) / 10}s"

    /** Words to finish in word and quote mode, seconds in timed mode. */
    val total: Int get() = if (mode.kind == Kind.Quote) target.size else mode.n
    val started: Boolean get() = startMs != 0L
    val current: String get() = typed.last()

    fun remaining(nowMs: Long): Int = if (!started) mode.n else max(0, ceil(mode.n - (nowMs - startMs) / 1000.0).toInt())

    /** Every word typed so far, joined by spaces. This is what the hidden input holds. */
    val text: String get() = typed.joinToString(" ")

    /**
     * The hidden input now holds [text]. Taking the whole text, not one keystroke, means batched or
     * pasted input lands the same as slow typing. Returns false when the edit is refused (a finished
     * word was changed, or a space was deleted to reopen a correct word); put [text] back in the input.
     */
    fun setText(text: String, nowMs: Long): Boolean {
        if (done) return false
        val p = text.split(' ')
        val c = min(p.size, typed.size) - 1 // words that must be untouched
        val ok = (p.size <= target.size || (p.size == target.size + 1 && p.last().isEmpty())) && p.take(c) == typed.take(c) && when {
            p.size >= typed.size -> p.subList(c, p.size - 1).all { it.isNotEmpty() } // new commits are real words
            p.size == typed.size - 1 -> typed.last().isEmpty() && typed[c] != target[c] && p.last() == typed[c] // step back, wrong words only
            else -> false
        }
        if (!ok) return false
        if (!started && text.isNotEmpty()) startMs = nowMs
        sample(nowMs)
        val before = this.text
        typed.clear()
        p.take(if (mode.kind == Kind.Time) p.size else total + 1).forEachIndexed { i, w -> typed.add(w.take((target.getOrNull(i)?.length ?: 0) + 8)) }
        val k0 = keys
        tally(before)
        if (started) { val s = ((nowMs - startMs) / 1000).toInt(); perSec[s] = (perSec[s] ?: 0) + keys - k0 }
        // Word and quote mode end on the last character of a correct last word; a wrong one still needs the space.
        val lastRight = typed.size == total && total > 0 && typed[total - 1] == target[total - 1]
        if (mode.kind != Kind.Time && (typed.size > total || lastRight)) finish(nowMs)
        else if (mode.kind == Kind.Time && typed.size > target.size - 30) target += pick(60)
        return true
    }

    /**
     * Keystroke accuracy: each character added since the last text counts once, right or wrong when it landed,
     * so a typo you later fix still counts here (the final-text accuracy in stats() forgives it). session.js is the twin.
     */
    private fun tally(before: String) {
        val after = text
        var i = 0
        while (i < before.length && i < after.length && before[i] == after[i]) i++
        if (after.length - i > PASTE_MAX) pasted = true
        var start = 0
        typed.forEachIndexed { wi, w ->
            val t = target.getOrNull(wi) ?: ""
            var c = maxOf(0, i - start)
            while (c <= w.length && start + c < after.length) {
                keys++
                if (if (c < w.length) c < t.length && w[c] == t[c] else w == t) hits++
                missedKey(w, t, c)?.let { misses[it] = (misses[it] ?: 0) + 1 }
                c++
            }
            start += w.length + 1
        }
    }

    val keyAccuracy: Int get() = if (keys > 0) kotlin.math.round(hits * 100.0 / keys).toInt() else 100

    /** One wpm reading per whole second, taken before the keystroke that arrives after it. */
    private fun sample(nowMs: Long) {
        if (!started) return
        val s = ((nowMs - startMs) / 1000).toInt()
        val end = if (mode.kind == Kind.Time) min(s, mode.n) else s
        while (curve.size < end) curve += stats(typed, target, curve.size + 1.0).wpm
    }

    fun tick(nowMs: Long) {
        sample(nowMs)
        if (!done && started && mode.kind == Kind.Time && nowMs - startMs >= mode.n * 1000L) finish(nowMs)
    }

    private fun finish(nowMs: Long) {
        sample(nowMs)
        done = true
        // timed runs stop at n seconds; a late tick must not shave the wpm
        val secs = (nowMs - startMs) / 1000.0
        val seconds = if (mode.kind == Kind.Time) minOf(secs, mode.n.toDouble()) else secs
        scoredSeconds = seconds
        consistency = consistencyScore(List(seconds.toInt()) { perSec[it] ?: 0 }) // whole seconds only
        result = stats(typed.filterIndexed { i, w -> w.isNotEmpty() || i < typed.size - 1 }, target, seconds)
    }

    private fun pick(k: Int): MutableList<String> =
        MutableList(k) { pool[random.nextInt(pool.size)] }.also { if (punct) it.replaceAll(::decorate) }

    private fun decorate(word: String): String {
        val r = random.nextDouble()
        if (r < .04) return random.nextInt(1000).toString() // numbers stay rare
        val w = if (r < .16) word.replaceFirstChar { it.uppercase() } else word
        val e = random.nextDouble()
        if (e < .04 && list.lang == Lang.En) return w + "'s" // English only
        if (e < .07) return w + "-" + pool[random.nextInt(pool.size)]
        return w + when {
            e < .17 -> "."
            e < .27 -> ","
            e < .30 -> "?"
            e < .32 -> "!"
            else -> ""
        }
    }
}

/** Saves a finished run and returns the best wpm for its mode and word list. Keeps the last 30 runs for the sparkline. */
fun recordRun(store: Store, mode: Mode, wpm: Int, list: WordList = WordList()): Int {
    val key = list.key(mode)
    val best = max(store.get(key)?.toIntOrNull() ?: 0, wpm)
    store.put(key, best.toString())
    store.put("runs", (runs(store) + wpm).takeLast(30).joinToString(","))
    return best
}

fun runs(store: Store): List<Int> = store.get("runs")?.split(",")?.mapNotNull { it.toIntOrNull() } ?: emptyList()

/** Per-device key/value storage. Android uses SharedPreferences, desktop uses java.util.prefs. */
interface Store {
    fun get(key: String): String?
    fun put(key: String, value: String)
}
