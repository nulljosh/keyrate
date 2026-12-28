package com.nulljosh.keyrate

import org.jetbrains.skia.FontMgr
import org.jetbrains.skia.FontStyle
import kotlin.test.Test
import kotlin.test.assertEquals

/** The app ships no font, so this system must have one for every character it can show, or the words draw as boxes. */
class FontTest {
    @Test fun systemFontsCoverEveryCharacter() {
        // Every language's words and quotes. Punctuation mode capitalises words, so É and Ü show too; the best line has a "·".
        val words = Lang.entries.flatMap { WordList(it).pool + it.label + WordList(it).quotes } + MORE_WORDS
        val lines = words + words.map { it.uppercase() } + missedLine(listOf("a" to 1, "b" to 1)) + "·"
        val shown = ('!'..'~').toSet() + lines.flatMap { it.toList() } - ' '
        val missing = shown.filter { FontMgr.default.matchFamilyStyleCharacter(null, FontStyle.NORMAL, null, it.code) == null }
        assertEquals(emptyList<Char>(), missing)
    }
}
