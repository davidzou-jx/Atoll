/*
 * Atoll (DynamicIsland)
 * Copyright (C) 2024-2026 Atoll Contributors
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 */

import Foundation

/// Shows Traditional Chinese in the media player in Simplified characters.
///
/// Only what is displayed is converted. Lookups keep the player's own text:
/// lyrics services, the Music library and the lyrics disk cache all know a
/// track by the name its player reports.
///
/// The conversion is the system's own ICU "Hant-Hans" transform, which goes
/// character by character with a few phrase rules (著名 stays, 著急 becomes
/// 着急). It needs no dictionary shipped with the app.
///
/// Japanese is left alone. Its kanji overlap with Traditional characters, so
/// 愛してる would otherwise come out as 爱してる. Text that contains kana is
/// taken to be Japanese, and so is a whole song -- every field of its
/// metadata, or every line of its lyrics -- when any part of it does.
enum ChineseScriptConversion {
    private static let transform = StringTransform("Hant-Hans")

    // Playback updates arrive several times a second with the same metadata.
    private static let cache: NSCache<NSString, NSString> = {
        let cache = NSCache<NSString, NSString>()
        cache.countLimit = 256
        return cache
    }()

    /// Title, artist and album as displayed. They are judged together: a
    /// Japanese song's title can be all kanji while its artist's name is not.
    static func simplifiedMetadata(
        title: String,
        artist: String,
        album: String
    ) -> (title: String, artist: String, album: String) {
        let fields = [title, artist, album]
        guard fields.contains(where: containsHan), !fields.contains(where: containsKana) else {
            return (title, artist, album)
        }
        return (convert(title), convert(artist), convert(album))
    }

    /// Lyric lines as displayed, word timing kept.
    static func simplified(_ lines: [LyricLine]) -> [LyricLine] {
        let hasHan = lines.contains { containsHan($0.text) || ($0.words ?? []).contains { containsHan($0.text) } }
        let hasKana = lines.contains { containsKana($0.text) || ($0.words ?? []).contains { containsKana($0.text) } }
        guard hasHan, !hasKana else { return lines }

        return lines.map { line in
            LyricLine(
                timestamp: line.timestamp,
                text: convert(line.text),
                isTimed: line.isTimed,
                words: line.words.map(simplified(words:))
            )
        }
    }

    /// Converts a line's words as the one phrase they are sung as, so a phrase
    /// rule spanning two words (著 + 名) reads as it does in the line's text.
    /// The result is cut back into the same words by length; should the
    /// transform ever change the length, each word is converted by itself.
    private static func simplified(words: [LyricWord]) -> [LyricWord] {
        let joined = words.map(\.text).joined()
        guard containsHan(joined) else { return words }
        let converted = Array(convert(joined))
        let lengths = words.map(\.text.count)

        guard converted.count == lengths.reduce(0, +) else {
            return words.map { LyricWord(text: convert($0.text), start: $0.start, end: $0.end) }
        }

        var offset = 0
        return zip(words, lengths).map { word, length in
            defer { offset += length }
            return LyricWord(text: String(converted[offset..<offset + length]), start: word.start, end: word.end)
        }
    }

    private static func convert(_ text: String) -> String {
        guard containsHan(text) else { return text }
        let key = text as NSString
        if let cached = cache.object(forKey: key) {
            return cached as String
        }
        let converted = text.applyingTransform(transform, reverse: false) ?? text
        cache.setObject(converted as NSString, forKey: key)
        return converted
    }

    static func containsHan(_ text: String) -> Bool {
        text.unicodeScalars.contains { scalar in
            switch scalar.value {
            case 0x3400...0x4DBF,   // CJK Unified Ideographs Extension A
                 0x4E00...0x9FFF,   // CJK Unified Ideographs
                 0xF900...0xFAFF,   // CJK Compatibility Ideographs
                 0x20000...0x3FFFF: // Extensions B and beyond
                return true
            default:
                return false
            }
        }
    }

    static func containsKana(_ text: String) -> Bool {
        text.unicodeScalars.contains { scalar in
            switch scalar.value {
            case 0x3041...0x309F,   // Hiragana (not U+3040, unassigned)
                 0x30A1...0x30FA,   // Katakana, without the ・ and ー shared with Chinese text
                 0x31F0...0x31FF,   // Katakana Phonetic Extensions
                 0xFF66...0xFF9D:   // Halfwidth Katakana
                return true
            default:
                return false
            }
        }
    }
}
