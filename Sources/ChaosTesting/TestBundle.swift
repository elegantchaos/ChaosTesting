// -=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-
//  Created by Sam Deane on 02/09/2024.
//  Copyright © 2024 Elegant Chaos Limited. All rights reserved.
// -=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-

import Foundation

/// Locates the running test bundle, the build folder that holds it, and tools built beside it.
///
/// The bundle is the loaded `.xctest` bundle, found among the process's bundles, then from
/// Xcode's `XCTestBundlePath` variable, then from the first argument naming one. The arguments
/// matter for `swift test`, which loads the bundle without registering it; the bundles and the
/// variable matter on iOS, where a separate runner loads it. When none names a bundle, as when
/// tests run some other way, `url` and `buildFolder` are `nil`.
public enum TestBundle {
  /// The test bundle, without its `.xctest` extension, or `nil` if it cannot be found.
  public static let url: URL? = {
    if let bundle = Bundle.allBundles.first(where: { $0.bundleURL.pathExtension == "xctest" }) {
      return bundle.bundleURL.deletingPathExtension()
    }
    let environment = ProcessInfo.processInfo.environment["XCTestBundlePath"]
    for candidate in [environment].compactMap(\.self) + ProcessInfo.processInfo.arguments
    where candidate.contains(".xctest") {
      if let path = candidate.split(separator: ".xctest").first {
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
