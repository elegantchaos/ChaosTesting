// -=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-
//  Created by Sam Deane on 02/09/2024.
//  Copyright © 2024 Elegant Chaos Limited. All rights reserved.
// -=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-

import Foundation

/// Locates the running test bundle, the build folder that holds it, and tools built beside it.
///
/// The bundle is found from the process's arguments: the first one naming an `.xctest` bundle.
/// When there is none, as when tests run some other way, `url` and `buildFolder` are `nil`.
public enum TestBundle {
  /// The test bundle, without its `.xctest` extension, or `nil` if it cannot be found.
  public static let url: URL? = {
    for argument in ProcessInfo.processInfo.arguments where argument.contains(".xctest") {
      if let path = argument.split(separator: ".xctest").first {
        return URL(fileURLWithPath: String(path))
      }
    }
    return nil
  }()

  /// The build folder that holds the test bundle, which may also hold other build products,
  /// such as a command-line tool under test.
  public static var buildFolder: URL? {
    url?.deletingLastPathComponent()
  }

  /// The tool called `name`: the one in the build folder if it was built there, otherwise the
  /// first match in the system `PATH`, falling back to `/usr/local/bin`.
  public static func tool(named name: String) -> URL {
    if let local = buildFolder?.appending(path: name),
      FileManager.default.fileExists(atPath: local.path)
    {
      return local
    }
    return URL(inSystemPathWithName: name, fallback: "/usr/local/bin/\(name)")
  }
}
