/*
 * Atoll (DynamicIsland)
 * Copyright (C) 2024-2026 Atoll Contributors
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 */

import XCTest
@testable import Atoll

final class ChineseScriptConversionTests: XCTestCase {

    func testMetadataIsShownInSimplifiedCharacters() {
        let shown = ChineseScriptConversion.simplifiedMetadata(
            title: "愛情轉移", artist: "陳奕迅", album: "認了吧"
        )

        XCTAssertEqual(shown.title, "爱情转移")
        XCTAssertEqual(shown.artist, "陈奕迅")
        XCTAssertEqual(shown.album, "认了吧")
    }

    func testTextWithoutTraditionalCharactersIsUnchanged() {
        let shown = ChineseScriptConversion.simplifiedMetadata(
            title: "Hello (Live)", artist: "后来", album: ""
        )

        XCTAssertEqual(shown.title, "Hello (Live)")
        XCTAssertEqual(shown.artist, "后来")
        XCTAssertEqual(shown.album, "")
    }

    func testJapaneseMetadataIsLeftAloneWhenAnyFieldHasKana() {
        // The title alone is all kanji; the album's kana says it is Japanese.
        let shown = ChineseScriptConversion.simplifiedMetadata(
            title: "愛", artist: "宇多田光", album: "ぼくらの歌"
        )

        XCTAssertEqual(shown.title, "愛")
        XCTAssertEqual(shown.artist, "宇多田光")
    }

    func testLyricLinesKeepTheirTiming() {
        let lines = [
            LyricLine(timestamp: 1.5, text: "後來 我總算學會了"),
            LyricLine(timestamp: 0, text: "如何去愛", isTimed: false),
        ]

        let shown = ChineseScriptConversion.simplified(lines)

        XCTAssertEqual(shown.map(\.text), ["后来 我总算学会了", "如何去爱"])
        XCTAssertEqual(shown.map(\.timestamp), [1.5, 0])
        XCTAssertEqual(shown.map(\.isTimed), [true, false])
    }

    func testWordsAreConvertedAsTheirLineReads() {
        // 著 alone becomes 着, but 著名 stays: the words convert as one phrase.
        let words = [
            LyricWord(text: "著", start: 0, end: 0.4),
            LyricWord(text: "名", start: 0.4, end: 0.8),
            LyricWord(text: "歌手們", start: 0.8, end: 1.2),
        ]
        let line = LyricLine(timestamp: 0, text: "著名歌手們", words: words)

        let shown = ChineseScriptConversion.simplified([line])

        XCTAssertEqual(shown.first?.text, "著名歌手们")
        XCTAssertEqual(shown.first?.words?.map(\.text), ["著", "名", "歌手们"])
        XCTAssertEqual(shown.first?.words?.map(\.start), [0, 0.4, 0.8])
        XCTAssertEqual(shown.first?.words?.map(\.end), [0.4, 0.8, 1.2])
    }

    func testJapaneseLyricsAreLeftAloneWhenAnyLineHasKana() {
        let lines = [
            LyricLine(timestamp: 0, text: "愛"),
            LyricLine(timestamp: 2, text: "愛してる"),
        ]

        XCTAssertEqual(ChineseScriptConversion.simplified(lines), lines)
    }
}
