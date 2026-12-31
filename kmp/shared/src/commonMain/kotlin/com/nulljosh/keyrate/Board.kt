package com.nulljosh.keyrate

/**
 * Daily and weekly leaderboards per mode, read from worker/index.js. It only reads: nothing about your runs is sent,
 * and adding one takes an account, which the Android and desktop apps do not have.
 * Switched off until the privacy policy covers leaderboards: see docs/LEADERBOARDS-PRIVACY-DRAFT.md.
 */
const val LEADERBOARDS_ON = false

data class BoardRow(val wpm: Int, val acc: Int)

fun boardUrl(mode: Mode, week: Boolean): String {
    val id = if (mode.kind == Kind.Quote) "quote:1" else "${mode.kind.name.lowercase()}:${mode.n}"
    return "https://keyrate.jaybulb.com/board?span=${if (week) "week" else "day"}&mode=$id"
}

private val ROW = Regex("\"wpm\":(\\d+),\"acc\":(\\d+)")

/** The runs in the server's answer, fastest first. Null for anything that is not a leaderboard. */
fun boardRows(json: String): List<BoardRow>? {
    if (!json.startsWith("{\"top\":[")) return null
    return ROW.findAll(json).map { BoardRow(it.groupValues[1].toInt(), it.groupValues[2].toInt()) }.toList()
}
