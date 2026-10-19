import Flutter
import UIKit
import XCTest

@testable import revfox_ios

/// The native side of the plugin is exercised end to end by the example app;
/// this only checks the iOS package builds and links into the app.
class RunnerTests: XCTestCase {

  func testPluginIsLinked() {
    XCTAssertNotNil(RevFoxFlutterPlugin.self)
  }

}
