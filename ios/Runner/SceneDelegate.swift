import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {}

/// Defers the iOS bottom home-indicator gesture so rapid flipper and plunger
/// taps near the lower edge require a second swipe before leaving or pausing
/// the game.
@objc(PinballViewController)
final class PinballViewController: FlutterViewController {
  override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge {
    [.bottom]
  }

  override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    setNeedsUpdateOfScreenEdgesDeferringSystemGestures()
  }
}
