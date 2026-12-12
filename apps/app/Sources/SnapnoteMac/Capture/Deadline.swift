import Foundation
import Synchronization

/// Waits for `work` up to `limit`. When `limit` passes first, cancels `work` and throws
/// `CaptureError.timedOut` at once, even if `work` ignores the cancel and never returns.
func withDeadline<T: Sendable>(_ limit: Duration, _ work: @escaping @Sendable () async throws -> T) async throws -> T {
  try await withCheckedThrowingContinuation { continuation in
    let waiting = Mutex<CheckedContinuation<T, any Error>?>(continuation)
    let finish: @Sendable (Result<T, any Error>) -> Bool = { result in
      guard let continuation = waiting.withLock({ $0.take() }) else { return false }
      continuation.resume(with: result)
      return true
    }
    let worker = Task {
      do { _ = finish(.success(try await work())) } catch { _ = finish(.failure(error)) }
    }
    Task {
      try? await Task.sleep(for: limit)
      if finish(.failure(CaptureError.timedOut)) { worker.cancel() }
    }
  }
}
