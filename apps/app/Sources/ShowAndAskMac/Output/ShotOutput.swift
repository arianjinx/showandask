import AppKit
import Foundation
import ShowAndAskCore
import Synchronization

/// A shot that has been sent out: the temp PNG it is written to, its file name, and the saved copy.
public struct ExportedShot: Sendable {
  public let shot: Shot
  public let fileURL: URL
  public let delivery: ShotDelivery
  /// Whether the prompt went to the clipboard as text beside the image.
  public let promptCopied: Bool
  private let export: PendingExport
  private let saving: Task<URL?, Never>?

  init(shot: Shot, export: PendingExport, delivery: ShotDelivery, saving: Task<URL?, Never>?) {
    self.shot = shot
    self.fileURL = export.fileURL
    self.delivery = delivery
    self.promptCopied = delivery.copies && export.text != nil
    self.export = export
    self.saving = saving
  }

  /// The PNG once the background render has written it to `fileURL`, or nil when the render failed.
  public func png() async -> Data? {
    await export.readyPNG()
  }

  /// The file saved in Pictures › ShowAndAsk, or nil when the shot was not saved or saving failed. OUT-4.
  public func savedFile() async -> URL? {
    await saving?.value
  }
}

/// Writes a shot to the clipboard as section 10 says: one item with a lazy public.png, the prompt as
/// public.utf8-plain-text, and a temp PNG as public.file-url. Returns at once; the PNG renders on a
/// background queue, and a reader that asks first waits for it. OUT-1, T5.4. When the delivery saves,
/// the same PNG is also written to Pictures › ShowAndAsk, which is never swept. OUT-4.
@MainActor
public final class ShotOutput {
  public static let shared = ShotOutput()

  /// How long a temp PNG is kept. Section 10.
  public static let temporaryFileLifetime: TimeInterval = 24 * 60 * 60

  /// `~/Library/Caches/me.arianpradana.showandask/shots`, where temp PNGs live.
  public nonisolated static var defaultDirectory: URL {
    FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
      .appending(path: "me.arianpradana.showandask/shots", directoryHint: .isDirectory)
  }

  /// `~/Pictures/ShowAndAsk`, where saved shots go. OUT-4.
  public nonisolated static var defaultSavedDirectory: URL {
    FileManager.default.urls(for: .picturesDirectory, in: .userDomainMask)[0]
      .appending(path: "ShowAndAsk", directoryHint: .isDirectory)
  }

  private let directory: URL
  private let savedDirectory: URL
  private var pending: (export: PendingExport, pasteboard: NSPasteboard, changeCount: Int)?
  private var sweeper: Timer?

  public init(directory: URL = ShotOutput.defaultDirectory, savedDirectory: URL = ShotOutput.defaultSavedDirectory) {
    self.directory = directory
    self.savedDirectory = savedDirectory
  }

  /// Puts `shot` on `pasteboard`, saves it, or both, as `delivery` says, and returns before the image
  /// is rendered. The PNG and the temp file are made on a background queue; a reader that asks first
  /// waits for that same work. Returns nil and leaves `pasteboard` as it was when the shot is too small
  /// to render. A save-only delivery never touches `pasteboard`.
  @discardableResult
  public func send(
    _ shot: Shot, from frozen: FrozenDisplay, settings: AppSettings, delivery: ShotDelivery = .copy,
    pasteboard: NSPasteboard = .general
  ) -> ExportedShot? {
    let signpost = Signposts.begin(.returnToClipboard)
    defer { Signposts.end(.returnToClipboard, signpost) }
    guard ShotRenderer.pixelSize(of: shot, options: RenderOptions(settings)) != nil else { return nil }
    let fileURL = temporaryFileURL()
    let export = PendingExport(
      shot: shot, frozen: frozen, options: RenderOptions(settings), text: ClipboardText.text(for: shot.prompt, settings: settings),
      fileURL: fileURL)
    if delivery.copies {
      pasteboard.prepareForNewContents(with: .currentHostOnly)
      pasteboard.writeObjects([export.pasteboardItem()])
      pending = (export, pasteboard, pasteboard.changeCount)
    }
    let saving = delivery.saves ? Self.save(export, in: savedDirectory, at: Date()) : nil
    return ExportedShot(shot: shot, export: export, delivery: delivery, saving: saving)
  }

  private nonisolated static func save(_ export: PendingExport, in directory: URL, at date: Date) -> Task<URL?, Never> {
    Task(priority: .userInitiated) {
      guard let png = await export.readyPNG() else { return nil }
      return save(png, in: directory, at: date)
    }
  }

  /// Writes `png` into `directory` as `ShowAndAsk <date>.png`, numbered when that name is taken, and
  /// never over an existing file. Returns nil when the folder cannot be written. OUT-4.
  public nonisolated static func save(_ png: Data, in directory: URL, at date: Date) -> URL? {
    let files = FileManager.default
    guard (try? files.createDirectory(at: directory, withIntermediateDirectories: true)) != nil else { return nil }
    for number in 1...999 {
      let url = directory.appending(path: ShotFileName.make(for: date, number: number), directoryHint: .notDirectory)
      do {
        try png.write(to: url, options: .withoutOverwriting)
        return url
      } catch let error as CocoaError where error.code == .fileWriteFileExists {
        continue
      } catch {
        return nil
      }
    }
    return nil
  }

  /// Renders `shot` and writes it to a temp PNG now, leaving the clipboard alone. For Drag out. PRM-1.
  public func export(_ shot: Shot, from frozen: FrozenDisplay, settings: AppSettings) -> (fileURL: URL, image: CGImage)? {
    guard let image = ShotRenderer.render(shot, from: frozen, options: RenderOptions(settings)),
      let data = ShotRenderer.png(image)
    else { return nil }
    let fileURL = temporaryFileURL()
    do {
      try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
      try data.write(to: fileURL, options: .atomic)
    } catch {
      return nil
    }
    return (fileURL, image)
  }

  /// Writes any pending lazy PNG now. Call from applicationWillTerminate.
  public func flush() {
    guard let (export, pasteboard, changeCount) = pending else { return }
    pending = nil
    guard pasteboard.changeCount == changeCount, let item = export.eagerPasteboardItem() else { return }
    pasteboard.prepareForNewContents(with: .currentHostOnly)
    pasteboard.writeObjects([item])
  }

  /// Deletes temp PNGs past their lifetime now and every hour after, since a login item can run for
  /// weeks without a relaunch. Call at launch.
  public func keepTemporaryFilesFresh() {
    cleanTemporaryFiles()
    sweeper = Timer.scheduledTimer(withTimeInterval: 60 * 60, repeats: true) { [weak self] _ in
      MainActor.assumeIsolated { self?.cleanTemporaryFiles() }
    }
  }

  /// Deletes temp PNGs older than 24 h.
  public func cleanTemporaryFiles(now: Date = Date()) {
    let files = FileManager.default
    let keys: Set<URLResourceKey> = [.contentModificationDateKey]
    guard let entries = try? files.contentsOfDirectory(at: directory, includingPropertiesForKeys: Array(keys)) else { return }
    for entry in entries {
      let modified = (try? entry.resourceValues(forKeys: keys))?.contentModificationDate ?? .distantPast
      if now.timeIntervalSince(modified) > Self.temporaryFileLifetime { try? files.removeItem(at: entry) }
    }
  }

  /// A fresh folder per shot keeps the spec file name while two copies in one second stay apart.
  private func temporaryFileURL() -> URL {
    cleanTemporaryFiles()
    return directory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
      .appending(path: ShotFileName.make(for: Date()), directoryHint: .notDirectory)
  }
}

/// What goes on the clipboard as text: the prompt exactly as typed, when it has any content and the
/// setting allows it. OUT-1, SET-3.
enum ClipboardText {
  static func text(for prompt: String, settings: AppSettings) -> String? {
    guard settings.copyPromptText, !prompt.allSatisfy(\.isWhitespace) else { return nil }
    return prompt
  }
}

/// One shot's render, PNG encoding and temp file, started on a background queue at once. It also
/// provides the lazy pasteboard types, waiting for that work when a reader asks first.
final class PendingExport: NSObject, NSPasteboardItemDataProvider, Sendable {
  let fileURL: URL
  let text: String?
  private let done = DispatchGroup()
  private let png = Mutex<Data?>(nil)

  init(shot: Shot, frozen: FrozenDisplay, options: RenderOptions, text: String?, fileURL: URL) {
    self.fileURL = fileURL
    self.text = text
    super.init()
    done.enter()
    DispatchQueue.global(qos: .userInitiated).async { [self] in
      let data = ShotRenderer.render(shot, from: frozen, options: options).flatMap(ShotRenderer.png)
      if let data { Self.write(data, to: fileURL) }
      png.withLock { $0 = data }
      done.leave()
    }
  }

  /// The PNG once it is ready, after writing the temp file. Blocks until then.
  func waitForPNG() -> Data? {
    done.wait()
    return png.withLock { $0 }
  }

  /// The same PNG, awaited without holding a thread.
  func readyPNG() async -> Data? {
    await withCheckedContinuation { continuation in
      done.notify(queue: .global(qos: .userInitiated)) { [self] in
        continuation.resume(returning: png.withLock { $0 })
      }
    }
  }

  /// One item: public.png and public.file-url provided lazily, with the text between them.
  func pasteboardItem() -> NSPasteboardItem {
    let item = NSPasteboardItem()
    item.setDataProvider(self, forTypes: [.png])
    if let text { item.setString(text, forType: .string) }
    item.setDataProvider(self, forTypes: [.fileURL])
    return item
  }

  /// The same item with every type written now, for when the app quits before a reader asks.
  func eagerPasteboardItem() -> NSPasteboardItem? {
    guard let data = waitForPNG() else { return nil }
    let item = NSPasteboardItem()
    item.setData(data, forType: .png)
    if let text { item.setString(text, forType: .string) }
    item.setString(fileURL.absoluteString, forType: .fileURL)
    return item
  }

  func pasteboard(_ pasteboard: NSPasteboard?, item: NSPasteboardItem, provideDataForType type: NSPasteboard.PasteboardType) {
    guard let data = waitForPNG() else { return }
    switch type {
    case .png: item.setData(data, forType: .png)
    case .fileURL: item.setString(fileURL.absoluteString, forType: .fileURL)
    default: break
    }
  }

  private static func write(_ data: Data, to fileURL: URL) {
    try? FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
    try? data.write(to: fileURL, options: .atomic)
  }
}
