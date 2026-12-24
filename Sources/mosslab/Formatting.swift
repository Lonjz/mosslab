import Foundation
import MosslabCore

func format(_ size: DiskSize) -> String {
  if size.bytes == 0 { return size.isComplete ? "0 kB" : "unknown" }
  let text = size.bytes.formatted(.byteCount(style: .file))
  return size.isComplete ? text : "\(text)+"
}

func shorten(_ url: URL) -> String {
  NSString(string: url.path).abbreviatingWithTildeInPath
}

func countText(_ count: Int) -> String {
  "\(count) \(count == 1 ? "item" : "items")"
}
