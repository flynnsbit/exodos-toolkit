#!/usr/bin/env swift
import Foundation

// Verification & Benchmark harness for eXoDOS Toolkit Swift optimizations:
//   1. Precomputed search fields & memoized filtering across all 7,666 real eXoDOS games
//   2. In-memory AI ANSI slug set vs per-redraw FileManager.fileExists (300 games x 100 redraws)
//   3. Slug parity with Python ansi_studio._game_slug
//   4. Bounded NSCache eviction (countLimit = 40 across 300 inserts)

struct BenchGame {
    let title: String
    let dosname: String
    let genres: [String]
    let searchTitleLower: String
    let searchDosnameLower: String
    let searchGenresLower: [String]
    let aiCacheSlug: String

    init(title: String, dosname: String, genres: [String]) {
        self.title = title
        self.dosname = dosname
        self.genres = genres
        self.searchTitleLower = title.lowercased()
        self.searchDosnameLower = dosname.lowercased()
        self.searchGenresLower = genres.map { $0.lowercased() }
        self.aiCacheSlug = Self.computeAiCacheSlug(title: title, dosname: dosname)
    }

    static func computeAiCacheSlug(title: String, dosname: String) -> String {
        let rawBase = (dosname.isEmpty ? title : dosname)
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        var slug = ""
        slug.reserveCapacity(min(rawBase.count, 64))
        var prevWasUnderscore = false
        for scalar in rawBase.unicodeScalars {
            let isAsciiAlnum = (scalar.value >= 48 && scalar.value <= 57) || (scalar.value >= 97 && scalar.value <= 122)
            if isAsciiAlnum {
                slug.unicodeScalars.append(scalar)
                prevWasUnderscore = false
            } else if !prevWasUnderscore && !slug.isEmpty {
                slug.append("_")
                prevWasUnderscore = true
            }
        }
        while slug.hasSuffix("_") { slug.removeLast() }
        if slug.isEmpty { slug = "game" }
        if slug.count > 64 { slug = String(slug.prefix(64)) }
        return slug
    }
}

func check(_ cond: Bool, _ msg: String) {
    if !cond {
        fputs("FAIL: \(msg)\n", stderr)
        exit(1)
    }
}

let csvPath = "/Users/flynnsbit/Projects/ExoDOSConverter/data/eXoDOSv6.csv"
guard let text = try? String(contentsOfFile: csvPath, encoding: .utf8) else {
    fputs("FAIL: could not read \(csvPath)\n", stderr)
    exit(1)
}

var games: [BenchGame] = []
games.reserveCapacity(8000)
for line in text.split(whereSeparator: \.isNewline) {
    let raw = line.trimmingCharacters(in: .whitespaces)
    if raw.isEmpty || raw.hasPrefix("#") { continue }
    guard let semi = raw.firstIndex(of: ";") else { continue }
    let title = String(raw[..<semi].trimmingCharacters(in: .whitespaces))
    let dosname = String(raw[raw.index(after: semi)...].trimmingCharacters(in: .whitespaces))
    if !title.isEmpty {
        games.append(BenchGame(title: title, dosname: dosname, genres: ["Action", "Adventure"]))
    }
}
check(games.count > 7000, "Expected >7000 catalog games, got \(games.count)")

// 1. Verify AI slug edge cases match Python ansi_studio._game_slug
check(BenchGame.computeAiCacheSlug(title: "DOOM (1993)", dosname: "DOOM") == "doom", "slug DOOM")
check(BenchGame.computeAiCacheSlug(title: "King's Quest II", dosname: "") == "king_s_quest_ii", "slug King's Quest")
check(BenchGame.computeAiCacheSlug(title: "!!!", dosname: "") == "game", "slug fallback")
check(BenchGame.computeAiCacheSlug(title: String(repeating: "a", count: 80), dosname: "").count == 64, "slug 64-char cap")

// 2. Benchmark unmemoized 5x-per-redraw filtering vs memoized O(1) read (100 simulated SwiftUI redraws)
let needle = "monkey"
let tOld0 = CFAbsoluteTimeGetCurrent()
var oldTotal = 0
for _ in 0..<100 {
    // Previously ContentView read `model.filtered` 5x per body redraw!
    for _ in 0..<5 {
        let matched = games.filter { g in
            g.title.lowercased().contains(needle)
                || g.dosname.lowercased().contains(needle)
                || g.genres.contains { $0.lowercased().contains(needle) }
        }
        oldTotal += matched.count
    }
}
let tOldFilter = CFAbsoluteTimeGetCurrent() - tOld0

let tNew0 = CFAbsoluteTimeGetCurrent()
let cachedFiltered = games.filter { g in
    g.searchTitleLower.contains(needle)
        || g.searchDosnameLower.contains(needle)
        || g.searchGenresLower.contains { $0.contains(needle) }
}
var newTotal = 0
for _ in 0..<100 {
    for _ in 0..<5 {
        newTotal += cachedFiltered.count
    }
}
let tNewFilter = CFAbsoluteTimeGetCurrent() - tNew0
check(oldTotal == newTotal && cachedFiltered.count > 0, "Filtered counts must match exactly")
let filterSpeedup = tOldFilter / max(tNewFilter, 1e-9)
print(String(format: "PASS [UI Filter 100 redraws x 5 reads on %d games]: old=%.1f ms  new=%.2f ms  speedup=%.0fx",
             games.count, tOldFilter * 1000, tNewFilter * 1000, filterSpeedup))
check(filterSpeedup > 50.0, "Expected >50x filter speedup, got \(filterSpeedup)x")

// 3. Benchmark 300-game FileManager.fileExists storm vs in-memory Set (100 SwiftUI redraws)
let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("mdp-perf-\(UUID().uuidString)")
try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: tmpDir) }

let selected300 = Array(games.prefix(300))
for g in selected300.prefix(120) {
    FileManager.default.createFile(atPath: tmpDir.appendingPathComponent("\(g.aiCacheSlug).ans").path, contents: Data("OK".utf8))
}

let tStat0 = CFAbsoluteTimeGetCurrent()
var oldNeed = 0
for _ in 0..<100 {
    oldNeed = selected300.filter { g in
        !FileManager.default.fileExists(atPath: tmpDir.appendingPathComponent("\(g.aiCacheSlug).ans").path)
    }.count
}
let tOldStat = CFAbsoluteTimeGetCurrent() - tStat0

let tSet0 = CFAbsoluteTimeGetCurrent()
var slugs = Set<String>()
if let items = try? FileManager.default.contentsOfDirectory(atPath: tmpDir.path) {
    for item in items where item.hasSuffix(".ans") {
        slugs.insert(String(item.dropLast(4)))
    }
}
var newNeed = 0
for _ in 0..<100 {
    var c = 0
    for g in selected300 where !slugs.contains(g.aiCacheSlug) { c += 1 }
    newNeed = c
}
let tNewStat = CFAbsoluteTimeGetCurrent() - tSet0
check(oldNeed == newNeed && newNeed == 180, "Need count mismatch: old=\(oldNeed) new=\(newNeed)")
let statSpeedup = tOldStat / max(tNewStat, 1e-9)
print(String(format: "PASS [AI Cache Check 100 redraws x 300 games]: old=%.1f ms  new=%.2f ms  speedup=%.0fx",
             tOldStat * 1000, tNewStat * 1000, statSpeedup))
check(statSpeedup > 10.0, "Expected >10x disk-cache check speedup, got \(statSpeedup)x")

// 4. Verify bounded NSCache countLimit = 40
final class DummyEntry { let id: Int; init(_ id: Int) { self.id = id } }
let cache = NSCache<NSString, DummyEntry>()
cache.countLimit = 40
for i in 0..<300 {
    cache.setObject(DummyEntry(i), forKey: "key-\(i)" as NSString)
}
var present = 0
for i in 0..<300 where cache.object(forKey: "key-\(i)" as NSString) != nil {
    present += 1
}
check(present <= 40 && present > 0, "Expected <=40 cached items, got \(present)")
print("PASS [Bounded NSCache]: \(present)/300 entries retained (countLimit=40)")
print("ALL SWIFT VERIFICATION & BENCHMARK CHECKS PASSED!")
