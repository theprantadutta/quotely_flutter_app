import Flutter
import UIKit

/// The end of the launch: the sun leaves the book in the logo and comes up
/// over the app's lake (the moon, at night), then the page dissolves into the
/// app.
///
/// First: the sun, then the far ridge, the near ones and the trees.
/// Drives it: Flutter's first frame, so it never plays over an app that is
/// not ready. Ends: the layers settle, and all of it fades.
///
/// Before `play` it is exactly the still LaunchScreen storyboard, so it can
/// take over from it unseen. Drawn from shapes: sharp on every screen, no
/// bitmaps. android/.../LaunchScene.kt draws the same scene: keep the two
/// alike.
final class LaunchScene: UIView {
  private static let rise: CFTimeInterval = 0.76
  private static let dissolve: CFTimeInterval = 0.26
  private static let settle = CAMediaTimingFunction(controlPoints: 0.16, 0.84, 0.3, 1)
  /// The logo's 100-unit box: 112pt for its 72, as in LaunchImage.
  private static let unit: CGFloat = 112 / 72

  private let sky = CAGradientLayer()
  private let sun = CAShapeLayer()
  private let valley = CALayer()
  private let ridges = (0..<3).map { _ in CAShapeLayer() }
  private let lake = CAGradientLayer()
  private let glint = CALayer()
  private let trees = (0..<2).map { _ in CAShapeLayer() }
  private let book = CALayer()
  private let pages = (0..<2).map { _ in CAShapeLayer() }
  private let spine = CALayer()
  private var playing = false

  override init(frame: CGRect) {
    super.init(frame: frame)
    isUserInteractionEnabled = false
    isAccessibilityElement = false
    accessibilityElementsHidden = true
    clipsToBounds = true
    valley.masksToBounds = true
    ridges.forEach(valley.addSublayer)
    pages.forEach(book.addSublayer)
    book.addSublayer(spine)
    [sky, sun, valley, lake, glint].forEach(layer.addSublayer)
    trees.forEach(layer.addSublayer)
    layer.addSublayer(book)
    [sky, valley, lake, glint].forEach { $0.opacity = 0 }
    trees.forEach { $0.opacity = 0 }
  }

  required init?(coder: NSCoder) {
    fatalError("LaunchScene is created in code")
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    guard !playing, bounds.width > 0, bounds.height > 0 else { return }
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    arrange()
    CATransaction.commit()
  }

  override func traitCollectionDidChange(_ previous: UITraitCollection?) {
    super.traitCollectionDidChange(previous)
    setNeedsLayout()
  }

  /// Plays the scene, fades it out and removes it. With Reduce Motion it is
  /// only a short fade.
  func play() {
    guard !playing else { return }
    layoutIfNeeded()
    playing = true
    let still = UIAccessibility.isReduceMotionEnabled
    if !still { animateScene() }
    UIView.animate(
      withDuration: still ? 0.15 : Self.dissolve,
      delay: still ? 0 : Self.rise - 0.08,
      options: [.curveEaseInOut],
      animations: { self.alpha = 0 },
      completion: { _ in self.removeFromSuperview() }
    )
  }

  // MARK: - Motion

  /// Animates `layer` from `from` to where it rests, inside a window of the
  /// whole rise, easing out.
  private func animate(
    _ layer: CALayer, _ keyPath: String, from: Any, to: Any,
    start: Double, end: Double
  ) {
    let motion = CABasicAnimation(keyPath: keyPath)
    motion.fromValue = from
    motion.toValue = to
    motion.beginTime = CACurrentMediaTime() + start * Self.rise
    motion.duration = (end - start) * Self.rise
    motion.timingFunction = Self.settle
    motion.fillMode = .both
    motion.isRemovedOnCompletion = false
    layer.add(motion, forKey: keyPath)
  }

  private func animateScene() {
    let u = min(bounds.width, bounds.height)
    let unit = Self.unit

    animate(sun, "transform.translation.y", from: 0, to: -44 * unit, start: 0, end: 0.9)
    animate(sun, "transform.scale", from: 1, to: 1.3, start: 0, end: 0.9)
    for layer in [sky, lake] as [CALayer] {
      animate(layer, "opacity", from: 0, to: 1, start: 0, end: 0.55)
    }
    valley.opacity = 1
    for (i, ridge) in ridges.enumerated() {
      let d = Double(i) * 0.07
      animate(ridge, "transform.translation.y", from: u * 0.36, to: 0, start: 0.06 + d, end: 0.76 + d)
    }
    animate(glint, "opacity", from: 0, to: 1, start: 0.3, end: 1)
    animate(glint, "transform.scale.x", from: 0.01, to: 1, start: 0.3, end: 1)
    let below = bounds.height - horizon
    for (i, tree) in trees.enumerated() {
      let d = Double(i) * 0.06
      tree.opacity = 1
      animate(
        tree, "transform.translation.y",
        from: below * (1.5 + CGFloat(i) * 0.3), to: 0, start: 0.14 + d, end: 0.94 + d)
    }
  }

  // MARK: - Drawing

  private var horizon: CGFloat { bounds.height * 0.7 }

  private func arrange() {
    let w = bounds.width
    let h = bounds.height
    let u = min(w, h)
    let unit = Self.unit
    let night = traitCollection.userInterfaceStyle == .dark
    let page = Self.color(night ? 0x171623 : 0xFAF6F0)
    let disc = Self.color(night ? 0xFFE9C7 : 0xED6143)
    let ridgeColors = night ? [0x946781, 0x62527C, 0x40395C] : [0xE28D72, 0xAF6264, 0x754860]
    let treeColors = night ? [0x282842, 0x11101B] : [0x463E59, 0x272034]
    backgroundColor = page

    sky.frame = CGRect(x: 0, y: 0, width: w, height: horizon)
    sky.colors = [
      page.withAlphaComponent(0).cgColor,
      Self.color(night ? 0x393359 : 0xFFE1BD).cgColor,
      Self.color(night ? 0x9A6684 : 0xFDB992).cgColor,
    ]
    let top = 0.3 / 0.7
    sky.locations = [top, top + (1 - top) * 0.55, 1] as [NSNumber]
    lake.frame = CGRect(x: 0, y: horizon, width: w, height: h - horizon)
    lake.colors = [Self.color(night ? 0x53416B : 0x89B8B2).cgColor, page.cgColor]

    let r = 17 * unit
    sun.bounds = CGRect(x: 0, y: 0, width: r * 2, height: r * 2)
    sun.position = CGPoint(x: w / 2, y: h / 2 - 12 * unit)
    sun.path = UIBezierPath(ovalIn: sun.bounds).cgPath
    sun.fillColor = disc.cgColor

    valley.frame = sky.frame
    for (i, ridge) in ridges.enumerated() {
      ridge.frame = valley.bounds
      ridge.path = ridgePath(i, width: w, u: u)
      ridge.fillColor = Self.color(ridgeColors[i]).cgColor
    }
    for (i, tree) in trees.enumerated() {
      tree.frame = bounds
      tree.path = treePath(i, width: w, u: u)
      tree.fillColor = Self.color(treeColors[i]).cgColor
    }

    // The sun's reflection, in strokes that thin out towards the shore.
    glint.sublayers?.forEach { $0.removeFromSuperlayer() }
    glint.bounds = CGRect(x: 0, y: 0, width: u * 0.3, height: u * 0.3)
    glint.position = CGPoint(x: w / 2, y: horizon + u * 0.15)
    for n in 0..<16 {
      let k = CGFloat(n)
      let half = u * (0.02 + 0.055 * abs(sin(k * 7.3)))
      let line = CALayer()
      line.frame = CGRect(
        x: u * 0.15 + u * 0.035 * sin(k * 3.1) - half, y: u * (0.018 + k * 0.0165),
        width: half * 2, height: u * 0.0032)
      line.backgroundColor = disc.withAlphaComponent(0.86 * (1 - k / 18)).cgColor
      glint.addSublayer(line)
    }

    book.position = CGPoint(x: w / 2, y: h / 2)
    let scale = CGAffineTransform(scaleX: unit, y: unit)
    let pageColors = night ? [0xFCF5EC, 0x958E9D] : [0x272034, 0x52364C]
    for (i, leaf) in pages.enumerated() {
      let path = bookPage(side: i == 0 ? -1 : 1)
      path.apply(scale)
      leaf.path = path.cgPath
      leaf.fillColor = Self.color(pageColors[i]).cgColor
    }
    spine.frame = CGRect(x: -0.8 * unit, y: -3 * unit, width: 1.6 * unit, height: 32 * unit)
    spine.backgroundColor = page.cgColor
  }

  /// One page of the logo about its centre; side -1 is the left.
  private func bookPage(side s: CGFloat) -> UIBezierPath {
    let path = UIBezierPath()
    path.move(to: CGPoint(x: 0, y: -3))
    path.addCurve(
      to: CGPoint(x: s * 36, y: -9),
      controlPoint1: CGPoint(x: s * 8, y: -12), controlPoint2: CGPoint(x: s * 23, y: -14))
    path.addLine(to: CGPoint(x: s * 36, y: 23))
    path.addCurve(
      to: CGPoint(x: 0, y: 29),
      controlPoint1: CGPoint(x: s * 23, y: 18), controlPoint2: CGPoint(x: s * 8, y: 20))
    path.close()
    return path
  }

  private func ridgePath(_ i: Int, width w: CGFloat, u: CGFloat) -> CGPath {
    let path = CGMutablePath()
    let step = u / 90
    let k = CGFloat(i)
    path.move(to: CGPoint(x: 0, y: horizon))
    var x: CGFloat = 0
    while x <= w + step {
      let d = (x - w / 2) / u
      let slope = 0.055 + (2 - k) * 0.05 + min(abs(d), 1) * 0.13
      let wave = 0.018 * sin(d * 11 + k * 2) + 0.011 * sin(d * 23 + k) + 0.005 * sin(d * 47)
      path.addLine(to: CGPoint(x: x, y: horizon - (slope + wave) * u))
      x += step
    }
    path.addLine(to: CGPoint(x: x, y: horizon))
    path.closeSubpath()
    return path
  }

  private func treePath(_ i: Int, width w: CGFloat, u: CGFloat) -> CGPath {
    let path = CGMutablePath()
    let middle = w / 2
    let top = horizon + (i == 0 ? 0.07 : 0.19) * u
    for side in [CGFloat(-1), 1] {
      let start: CGFloat = (i == 0 ? 0.17 : 0.33) + (side < 0 ? 0.02 : 0)
      path.move(to: CGPoint(x: middle + side * start * u, y: top))
      var d = start
      var n: CGFloat = 0
      while middle + d * u <= w + u * 0.1 {
        // A fixed, uneven rhythm: the same trees on every launch.
        let uneven = pow(abs(sin(n * 12.9898 + CGFloat(i) * 4)), 1.4)
        let near = min(1, (d - start) / 0.12 + 0.12)
        let tall = (0.028 + 0.05 * uneven) * near * u
        let x = middle + side * d * u
        let y = top - min(0.34 * (d - start), 0.22) * u
        path.addLine(to: CGPoint(x: x - side * tall * 0.02, y: y))
        path.addLine(to: CGPoint(x: x + side * tall * 0.20, y: y - tall))
        path.addLine(to: CGPoint(x: x + side * tall * 0.42, y: y))
        d += tall * 0.42 / u + 0.002
        n += 1
      }
      // The bank narrows to a point where it runs out into the lake.
      path.addLine(
        to: CGPoint(x: middle + side * d * u, y: top + (i == 0 ? 0.06 : 0.22) * u))
      path.addQuadCurve(
        to: CGPoint(x: middle + side * start * u, y: top),
        control: CGPoint(
          x: middle + side * (start + 0.16) * u, y: top + (i == 0 ? 0.035 : 0.07) * u))
      path.closeSubpath()
    }
    return path
  }

  private static func color(_ hex: Int) -> UIColor {
    UIColor(
      red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
      blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
  }
}

/// Main.storyboard's controller: holds the launch screen over Flutter until
/// its first frame, then plays the sunrise.
@objc(QuotelyViewController)
final class QuotelyViewController: FlutterViewController {
  override func viewDidLoad() {
    super.viewDidLoad()
    let scene = LaunchScene(frame: view.bounds)
    scene.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    view.addSubview(scene)
    setFlutterViewDidRenderCallback { [weak scene] in
      DispatchQueue.main.async { scene?.play() }
    }
  }
}
