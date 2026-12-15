import AppKit
import ShowAndAskCore
import ShowAndAskMac
import Testing

@MainActor final class Clipboard {
  let pasteboard = NSPasteboard(name: NSPasteboard.Name("showandask-test-\(UUID().uuidString)"))
  let directory = FileManager.default.temporaryDirectory.appending(path: "showandask-test-\(UUID().uuidString)")
  let frozen = RenderTestImages.noisyDisplay(width: 400, height: 300, scale: 2)

  deinit { try? FileManager.default.removeItem(at: directory) }

  func copy(prompt: String, settings: AppSettings = AppSettings()) throws -> ExportedShot {
    let shot = Shot(displayID: 1, scale: 2, selection: Rect(x: 10, y: 10, width: 100, height: 80), prompt: prompt)
    return try #require(ShotOutput(directory: directory).send(shot, from: frozen, settings: settings, pasteboard: pasteboard))
  }

  static func image(_ item: NSPasteboardItem) -> PixelImage? {
    item.data(forType: .png).flatMap(PixelImage.init(png:))
  }

  static func fileURL(_ item: NSPasteboardItem) -> URL? {
    item.string(forType: .fileURL).flatMap(URL.init(string:))
  }

  @Test func oneItemWithPngTextAndFile() throws {
    let exported = try copy(prompt: "1. Make this bigger")
    let items = try #require(pasteboard.pasteboardItems)
    #expect(items.count == 1)
    let item = try #require(items.first)
    #expect(item.types == [.png, .string, .fileURL])
    #expect(item.string(forType: .string) == "1. Make this bigger")

    let png = try #require(Self.image(item))
    #expect(png.width == 200)
    #expect(png.height > 160, "the caption bar is burned in by default")

    let fileURL = try #require(Self.fileURL(item))
    #expect(fileURL == exported.fileURL)
    #expect(fileURL.lastPathComponent.hasPrefix("ShowAndAsk "))
    #expect(PixelImage(png: try Data(contentsOf: fileURL))?.bytes == png.bytes)
    pasteboard.releaseGlobally()
  }

  @Test func anEmptyPromptAddsNoText() throws {
    _ = try copy(prompt: "")
    let item = try #require(pasteboard.pasteboardItems?.first)
    #expect(item.types == [.png, .fileURL])
    let png = try #require(Self.image(item))
    #expect(png.height == 160, "no caption bar either")
    pasteboard.releaseGlobally()
  }

  @Test func settingsTurnOffTheTextAndTheBar() throws {
    var settings = AppSettings()
    settings.copyPromptText = false
    settings.burnPrompt = false
    _ = try copy(prompt: "Make this bigger", settings: settings)
    let item = try #require(pasteboard.pasteboardItems?.first)
    #expect(item.types == [.png, .fileURL])
    #expect(Self.image(item)?.height == 160)
    pasteboard.releaseGlobally()
  }

  @Test func dragOutWritesTheRenderAndLeavesTheClipboardAlone() throws {
    pasteboard.clearContents()
    let before = pasteboard.changeCount
    let shot = Shot(displayID: 1, scale: 2, selection: Rect(x: 10, y: 10, width: 100, height: 80))
    let exported = try #require(ShotOutput(directory: directory).export(shot, from: frozen, settings: AppSettings()))
    let file = try #require(PixelImage(png: try Data(contentsOf: exported.fileURL)))
    #expect(file.width == 200 && file.height == 160)
    #expect(exported.fileURL.lastPathComponent.hasPrefix("ShowAndAsk "))
    #expect(pasteboard.changeCount == before)
    pasteboard.releaseGlobally()
  }

  @Test func awaitingThePNGFindsTheFileWritten() async throws {
    let exported = try copy(prompt: "")
    let png = try #require(await exported.png())
    #expect(try Data(contentsOf: exported.fileURL) == png)
    pasteboard.releaseGlobally()
  }

  @Test func savingOnlyWritesThePNGToTheFolderAndLeavesTheClipboardAlone() async throws {
    pasteboard.clearContents()
    pasteboard.setString("kept", forType: .string)
    let saved = directory.appending(path: "Pictures")
    let shot = Shot(displayID: 1, scale: 2, selection: Rect(x: 10, y: 10, width: 100, height: 80), prompt: "Hi")
    let exported = try #require(
      ShotOutput(directory: directory, savedDirectory: saved).send(
        shot, from: frozen, settings: AppSettings(), delivery: .save, pasteboard: pasteboard))
    let file = try #require(await exported.savedFile())
    #expect(file.deletingLastPathComponent().standardizedFileURL == saved.standardizedFileURL)
    #expect(file.lastPathComponent.hasPrefix("ShowAndAsk ") && file.pathExtension == "png")
    #expect(try Data(contentsOf: file) == (await exported.png()))
    #expect(exported.promptCopied == false)
    #expect(pasteboard.string(forType: .string) == "kept")
    pasteboard.releaseGlobally()
  }

  @Test func aCopyAloneSavesNoFile() async throws {
    let exported = try copy(prompt: "Hi")
    #expect(await exported.savedFile() == nil)
    pasteboard.releaseGlobally()
  }

  @Test func aSecondSaveInTheSameSecondIsNumberedAndNothingIsOverwritten() throws {
    let saved = directory.appending(path: "Pictures")
    let date = Date(timeIntervalSince1970: 1_800_000_000)
    let first = try #require(ShotOutput.save(Data([1]), in: saved, at: date))
    let second = try #require(ShotOutput.save(Data([2]), in: saved, at: date))
    #expect(second.lastPathComponent == ShotFileName.make(for: date, number: 2))
    #expect(try Data(contentsOf: first) == Data([1]))
    #expect(try Data(contentsOf: second) == Data([2]))
  }

  @Test func aShotWithNoPixelsLeavesTheClipboardAlone() {
    pasteboard.clearContents()
    pasteboard.setString("kept", forType: .string)
    let flat = Shot(displayID: 1, scale: 2, selection: Rect(x: 10, y: 10, width: 60, height: 0))
    #expect(ShotOutput(directory: directory).send(flat, from: frozen, settings: AppSettings(), pasteboard: pasteboard) == nil)
    #expect(pasteboard.string(forType: .string) == "kept")
    pasteboard.releaseGlobally()
  }

  @Test func flushLeavesEveryTypeReadable() throws {
    let output = ShotOutput(directory: directory)
    let shot = Shot(displayID: 1, scale: 2, selection: Rect(x: 10, y: 10, width: 100, height: 80), prompt: "Hi")
    output.send(shot, from: frozen, settings: AppSettings(), pasteboard: pasteboard)
    output.flush()
    let item = try #require(pasteboard.pasteboardItems?.first)
    #expect(item.types == [.png, .string, .fileURL])
    #expect(item.data(forType: .png) != nil)
    let fileURL = try #require(Self.fileURL(item))
    #expect(FileManager.default.fileExists(atPath: fileURL.path))
    pasteboard.releaseGlobally()
  }

  @Test func oldTemporaryFilesAreDeleted() throws {
    let files = FileManager.default
    let old = directory.appending(path: "old"), fresh = directory.appending(path: "fresh")
    for folder in [old, fresh] { try files.createDirectory(at: folder, withIntermediateDirectories: true) }
    try files.setAttributes([.modificationDate: Date(timeIntervalSinceNow: -25 * 60 * 60)], ofItemAtPath: old.path)
    ShotOutput(directory: directory).cleanTemporaryFiles()
    #expect(files.fileExists(atPath: old.path) == false)
    #expect(files.fileExists(atPath: fresh.path))
  }

  @Test func eachShotDeletesTemporaryFilesPastTheirLifetime() throws {
    let files = FileManager.default
    let old = directory.appending(path: "old")
    try files.createDirectory(at: old, withIntermediateDirectories: true)
    try files.setAttributes([.modificationDate: Date(timeIntervalSinceNow: -25 * 60 * 60)], ofItemAtPath: old.path)
    _ = try copy(prompt: "")
    #expect(files.fileExists(atPath: old.path) == false, "a login item can run for weeks, so launch alone never sweeps")
    pasteboard.releaseGlobally()
  }

  @Test func copyReturnsWithinTheBudget() throws {
    let frozen = RenderTestImages.flatDisplay(width: 3024, height: 1964, scale: 2)
    let output = ShotOutput(directory: directory)
    let shot = Shot(displayID: 1, scale: 2, selection: Rect(x: 0, y: 0, width: 1512, height: 982), prompt: "1. Make this bigger")
    let clock = ContinuousClock()
    let durations = (0..<40).map { _ in
      clock.measure { output.send(shot, from: frozen, settings: AppSettings(), pasteboard: pasteboard) }
    }.sorted()
    let p95 = durations[Int(Double(durations.count) * 0.95) - 1]
    #expect(p95 < .milliseconds(150), "copy() return time over \(durations.count) runs: p50 \(durations[durations.count / 2]), p95 \(p95)")
    output.flush()
    pasteboard.releaseGlobally()
  }
}
