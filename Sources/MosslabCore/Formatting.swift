import Foundation

extension DiskSize {
  public var text: String {
    if bytes == 0 { return isComplete ? "0 kB" : "unknown" }
    let size = bytes.formatted(.byteCount(style: .file))
    return isComplete ? size : "\(size)+"
  }
}

extension URL {
  public var shortPath: String {
    NSString(string: path).abbreviatingWithTildeInPath
  }
}

extension Match {
  public var text: String {
    guard !sharedWith.isEmpty else { return reason.text }
    return "\(reason.text) · shared with \(sharedWith.formatted(.list(type: .and)))"
  }
}

public func countText(_ count: Int, _ noun: String = "item") -> String {
  "\(count) \(noun)\(count == 1 ? "" : "s")"
}
