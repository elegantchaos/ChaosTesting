// -=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-
//  Created by Sam Deane on 02/09/2024.
//  Copyright © 2024 Elegant Chaos Limited. All rights reserved.
// -=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-

import ChaosTesting
import Foundation
import Testing

/// Checks that the test bundle, its build folder and tools are found.
struct TestBundleTests {
  /// A tool that is not in the build folder is found in the system path.
  @Test func toolsOutsideTheBuildFolderComeFromThePath() {
    #expect(TestBundle.tool(named: "ls").path == "/bin/ls")
  }

  /// The bundle is found and named after the package or test target.
  @Test func bundleIsFound() throws {
    let url = try #require(TestBundle.url)
    // SwiftPM names the bundle after the package or, in newer toolchains, the test target.
    #expect(["ChaosTestingPackageTests", "ChaosTestingTests"].contains(url.lastPathComponent))
  }

  /// The build folder is the configuration folder that holds the bundle.
  @Test func buildFolderIsTheConfigurationFolder() throws {
    let url = try #require(TestBundle.buildFolder)
    // Newer toolchains capitalise the configuration folder.
    #if DEBUG
      #expect(url.lastPathComponent.lowercased() == "debug")
    #else
      #expect(url.lastPathComponent.lowercased() == "release")
    #endif
  }
}
