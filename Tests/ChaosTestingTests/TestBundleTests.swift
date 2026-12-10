// -=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-
//  Created by Sam Deane on 02/09/2024.
//  Copyright © 2024 Elegant Chaos Limited. All rights reserved.
// -=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-

import ChaosTesting
import Foundation
import Testing

/// Checks that the test bundle, its build folder and tools are found.
struct TestBundleTests {
  #if os(macOS)
    /// A tool that is not in the build folder is found in the system path.
    @Test func toolsOutsideTheBuildFolderComeFromThePath() {
      #expect(TestBundle.tool(named: "ls").path == "/bin/ls")
    }
  #endif

  /// The bundle is found and named after the package or test target.
  @Test func bundleIsFound() throws {
    let url = try #require(TestBundle.url)
    // SwiftPM names the bundle after the package or, in newer toolchains, the test target.
    #expect(["ChaosTestingPackageTests", "ChaosTestingTests"].contains(url.lastPathComponent))
  }

  /// The build folder is the configuration folder that holds the bundle.
  @Test func buildFolderIsTheConfigurationFolder() throws {
    let url = try #require(TestBundle.buildFolder)
    // Newer toolchains capitalise the configuration folder, and Xcode adds the platform to it
    // for devices and simulators, as in `Debug-iphonesimulator`.
    let configuration = url.lastPathComponent.lowercased().split(separator: "-").first
    #if DEBUG
      #expect(configuration == "debug")
    #else
      #expect(configuration == "release")
    #endif
  }
}
