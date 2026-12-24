import ArgumentParser
import Foundation
import MosslabCore

@main
struct Mosslab: ParsableCommand {
  static let configuration = CommandConfiguration(
    abstract: "Uninstall Mac apps along with the files they leave behind.",
    subcommands: [ListCommand.self, ScanCommand.self, RemoveCommand.self]
  )
}

struct LookupError: Error, CustomStringConvertible {
  let description: String

  init(_ description: String) {
    self.description = description
  }
}

func findApp(_ query: String, in apps: [InstalledApp]) throws -> InstalledApp {
  switch AppFinder.standard.lookUp(query, in: apps) {
  case .found(let app):
    guard !app.isApple else {
      throw LookupError("\(app.name) is made by Apple, so mosslab leaves it alone.")
    }
    return app
  case .ambiguous(let matches):
    let choices = matches.map { "  \($0.name)  \($0.bundleID)" }.joined(separator: "\n")
    throw LookupError("\"\(query)\" matches more than one app:\n\(choices)")
  case .missing:
    throw LookupError("No app found for \"\(query)\". Try: mosslab list")
  }
}

func printJSON(_ value: some Encodable) throws {
  let encoder = JSONEncoder()
  encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
  print(String(decoding: try encoder.encode(value), as: UTF8.self))
}
