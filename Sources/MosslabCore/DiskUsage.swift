import Foundation

public struct DiskSize: Sendable, Hashable {
  public let bytes: Int64
  public let isComplete: Bool

  public static let zero = DiskSize(bytes: 0, isComplete: true)

  public static func + (left: DiskSize, right: DiskSize) -> DiskSize {
    DiskSize(bytes: left.bytes + right.bytes, isComplete: left.isComplete && right.isComplete)
  }
}

enum DiskUsage {
  private static let keys: Set<URLResourceKey> = [.totalFileAllocatedSizeKey]

  static func size(of url: URL) -> DiskSize {
    let isDirectory = (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true
    guard isDirectory else { return DiskSize(bytes: allocated(url), isComplete: true) }

    var isComplete = true
    let children = FileManager.default.enumerator(
      at: url,
      includingPropertiesForKeys: Array(keys)
    ) { _, _ in
      isComplete = false
      return true
    }
    var total = allocated(url)
    while let child = children?.nextObject() as? URL {
      total += allocated(child)
    }
    return DiskSize(bytes: total, isComplete: isComplete)
  }

  private static func allocated(_ url: URL) -> Int64 {
    let values = try? url.resourceValues(forKeys: keys)
    return Int64(values?.totalFileAllocatedSize ?? 0)
  }
}
