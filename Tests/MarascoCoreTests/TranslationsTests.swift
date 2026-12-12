import Foundation
import Testing
@testable import MarascoCore

@Test(arguments: [
    (["tr-TR", "en-TR"], "tr"), (["de_AT"], "de"), (["fr-FR", "ru-RU"], "ru"), (["fr-FR"], "en"), ([], "en"),
])
func picksTranslation(preferences: [String], expected: String) throws {
    let resources = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../Resources").standardizedFileURL
    let folder = try #require(Translations.pick(in: resources, preferences: preferences))
    #expect(folder.lastPathComponent == "\(expected).lproj")
    #expect(Translations.pick(in: resources.appending(path: "yok"), preferences: preferences) == nil)
}
