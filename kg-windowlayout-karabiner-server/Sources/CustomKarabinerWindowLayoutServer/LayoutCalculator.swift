import CoreGraphics

struct ScreenGeometry: Sendable {
  let frame: CGRect
  let visibleFrame: CGRect

  func referenceFrame(_ screenFrame: ScreenFrame) -> CGRect {
    switch screenFrame {
    case .visible: visibleFrame
    case .full: frame
    }
  }
}

struct LayoutCalculator {
  static func frame(
    layout: WindowLayout,
    currentFrame: CGRect,
    screen: ScreenGeometry,
    screenFrame: ScreenFrame
  ) -> CGRect {
    let referenceFrame = screen.referenceFrame(screenFrame)
    let left = resolve(layout.insets.left, referenceLength: referenceFrame.width)
    let top = resolve(layout.insets.top, referenceLength: referenceFrame.height)
    let right = resolve(layout.insets.right, referenceLength: referenceFrame.width)
    let bottom = resolve(layout.insets.bottom, referenceLength: referenceFrame.height)
    let availableWidth = max(0, referenceFrame.width - left - right)
    let availableHeight = max(0, referenceFrame.height - top - bottom)
    let width = clamp(
      minimum: min(CGFloat(layout.minimumWidth ?? 0), referenceFrame.width),
      value: layout.preserveCurrent == .horizontal ? currentFrame.width : availableWidth,
      maximum: min(CGFloat(layout.maximumWidth ?? .greatestFiniteMagnitude), referenceFrame.width))
    let height = clamp(
      minimum: min(CGFloat(layout.minimumHeight ?? 0), referenceFrame.height),
      value: layout.preserveCurrent == .vertical ? currentFrame.height : availableHeight,
      maximum: min(
        CGFloat(layout.maximumHeight ?? .greatestFiniteMagnitude), referenceFrame.height))
    let roundedSize = CGSize(width: width.rounded(), height: height.rounded())
    let targetFrame = CGRect(
      x: referenceFrame.minX + left,
      y: referenceFrame.minY + top,
      width: availableWidth,
      height: availableHeight)

    let anchored = anchoredOrigin(
      targetFrame: targetFrame,
      actualSize: roundedSize,
      anchor: layout.resizeAnchor)
    let origin: CGPoint
    switch layout.preserveCurrent {
    case .horizontal:
      origin = CGPoint(
        x: clamp(
          minimum: referenceFrame.minX,
          value: currentFrame.minX,
          maximum: referenceFrame.maxX - roundedSize.width),
        y: anchored.y)
    case .vertical:
      origin = CGPoint(
        x: anchored.x,
        y: clamp(
          minimum: referenceFrame.minY,
          value: currentFrame.minY,
          maximum: referenceFrame.maxY - roundedSize.height))
    case nil:
      origin = anchored
    }
    return CGRect(origin: origin, size: roundedSize)
  }

  /// Computes `count` cascaded frames starting from `baseFrame` (index 0).
  /// Each subsequent window steps by `offset` within the reference frame;
  /// when stepping on an axis would cross an edge, `.bounce` reverses that axis
  /// so windows keep fanning out, while `.clamp` pins them to the edge.
  static func cascadeFrames(
    baseFrame: CGRect,
    count: Int,
    offset: CascadeOffset,
    screen: ScreenGeometry,
    screenFrame: ScreenFrame,
    edgeBehavior: CascadeEdgeBehavior = .bounce
  ) -> [CGRect] {
    guard count > 0 else { return [] }
    let referenceFrame = screen.referenceFrame(screenFrame)
    let minX = referenceFrame.minX
    let maxX = max(minX, referenceFrame.maxX - baseFrame.width)
    let minY = referenceFrame.minY
    let maxY = max(minY, referenceFrame.maxY - baseFrame.height)

    var frames: [CGRect] = [baseFrame]
    guard count > 1 else { return frames }

    var x = clamp(minimum: minX, value: baseFrame.minX, maximum: maxX)
    var y = clamp(minimum: minY, value: baseFrame.minY, maximum: maxY)
    var dx = CGFloat(offset.x)
    var dy = CGFloat(offset.y)

    for _ in 1..<count {
      x = stepAxis(
        current: x, delta: &dx, minimum: minX, maximum: maxX, edgeBehavior: edgeBehavior)
      y = stepAxis(
        current: y, delta: &dy, minimum: minY, maximum: maxY, edgeBehavior: edgeBehavior)
      frames.append(CGRect(origin: CGPoint(x: x.rounded(), y: y.rounded()), size: baseFrame.size))
    }
    return frames
  }

  static func cascadeFrame(
    _ frame: CGRect,
    index: Int,
    offset: CascadeOffset,
    screen: ScreenGeometry,
    screenFrame: ScreenFrame,
    edgeBehavior: CascadeEdgeBehavior = .bounce
  ) -> CGRect {
    guard index > 0 else { return frame }
    return cascadeFrames(
      baseFrame: frame,
      count: index + 1,
      offset: offset,
      screen: screen,
      screenFrame: screenFrame,
      edgeBehavior: edgeBehavior)[index]
  }

  static func anchoredOrigin(
    targetFrame: CGRect,
    actualSize: CGSize,
    anchor: WindowLayout.ResizeAnchor
  ) -> CGPoint {
    let x: CGFloat
    switch anchor.horizontal {
    case .left: x = targetFrame.minX
    case .center: x = targetFrame.midX - actualSize.width / 2
    case .right: x = targetFrame.maxX - actualSize.width
    }

    let y: CGFloat
    switch anchor.vertical {
    case .top: y = targetFrame.minY
    case .center: y = targetFrame.midY - actualSize.height / 2
    case .bottom: y = targetFrame.maxY - actualSize.height
    }

    return CGPoint(x: x.rounded(), y: y.rounded())
  }

  /// Apps may enforce a different size, so keep the re-anchored frame on its screen.
  static func constrainedAnchoredOrigin(
    targetFrame: CGRect,
    actualSize: CGSize,
    anchor: WindowLayout.ResizeAnchor,
    referenceFrame: CGRect
  ) -> CGPoint {
    let origin = anchoredOrigin(
      targetFrame: targetFrame,
      actualSize: actualSize,
      anchor: anchor)
    return CGPoint(
      x: clamp(
        minimum: referenceFrame.minX,
        value: origin.x,
        maximum: referenceFrame.maxX - actualSize.width),
      y: clamp(
        minimum: referenceFrame.minY,
        value: origin.y,
        maximum: referenceFrame.maxY - actualSize.height))
  }

  private static func resolve(_ length: RelativeLength, referenceLength: CGFloat) -> CGFloat {
    referenceLength * CGFloat(length.fraction) + CGFloat(length.points)
  }

  private static func stepAxis(
    current: CGFloat,
    delta: inout CGFloat,
    minimum: CGFloat,
    maximum: CGFloat,
    edgeBehavior: CascadeEdgeBehavior
  ) -> CGFloat {
    guard minimum < maximum else { return minimum }
    guard delta != 0 else { return clamp(minimum: minimum, value: current, maximum: maximum) }
    let next = current + delta
    if next >= minimum && next <= maximum {
      return next
    }
    switch edgeBehavior {
    case .bounce:
      delta = -delta
      return clamp(minimum: minimum, value: current + delta, maximum: maximum)
    case .clamp:
      return clamp(minimum: minimum, value: next, maximum: maximum)
    }
  }

  /// Inverted bounds mean the window is oversized, so pin its leading edge.
  private static func clamp(minimum: CGFloat, value: CGFloat, maximum: CGFloat) -> CGFloat {
    guard minimum <= maximum else { return minimum }
    return min(max(value, minimum), maximum)
  }
}
