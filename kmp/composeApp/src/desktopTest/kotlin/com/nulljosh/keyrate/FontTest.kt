package com.nulljosh.keyrate

import org.jetbrains.skia.FontMgr
import org.jetbrains.skia.FontStyle
import kotlin.test.Test
import kotlin.test.assertEquals

/** The app ships no font, so this system must have one for every character it can show, or the words draw as boxes. */
class FontTest {
    @Test fun systemFontsCoverEveryCharacter() {
        val shown = ('!'..'~').toSet() + (WORDS + QUOTES + missedLine(listOf("a" to 1, "b" to 1))).flatMap { it.toList() } - ' '
        val missing = shown.filter { FontMgr.default.matchFamilyStyleCharacter(null, FontStyle.NORMAL, null, it.code) == null }
        assertEquals(emptyList<Char>(), missing)
    }
}
