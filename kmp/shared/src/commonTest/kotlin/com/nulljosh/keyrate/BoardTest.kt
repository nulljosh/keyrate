package com.nulljosh.keyrate

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

class BoardTest {
    // The modes worker/index.js knows; any other gets a 400.
    @Test fun everyModeHasALeaderboard() {
        val ids = listOf("time:15", "time:30", "time:60", "words:25", "words:50", "quote:1")
        assertEquals(ids.map { "https://keyrate.jaybulb.com/board?span=day&mode=$it" }, MODES.map { boardUrl(it, week = false) })
        assertEquals("https://keyrate.jaybulb.com/board?span=week&mode=time:60", boardUrl(MODES[2], week = true))
    }

    @Test fun readsTheAnswer() {
        val json = """{"top":[{"wpm":92,"acc":98,"you":false},{"wpm":80,"acc":100,"you":false}],"rank":null,"ends":1798502400000}"""
        assertEquals(listOf(BoardRow(92, 98), BoardRow(80, 100)), boardRows(json))
        assertEquals(emptyList(), boardRows("""{"top":[],"rank":null,"ends":1798502400000}"""))
        assertNull(boardRows("<!doctype html>"))
    }
}
