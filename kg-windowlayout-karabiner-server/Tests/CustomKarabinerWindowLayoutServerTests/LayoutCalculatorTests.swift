import CoreGraphics
import XCTest

@testable import CustomKarabinerWindowLayoutServer

final class LayoutCalculatorTests: XCTestCase {
  func testBuildsFrameFromFractionalAndPointInsets() {
    let layout = makeLayout(
      left: .init(fraction: 0.1, points: 10),
      top: .init(fraction: 0.05, points: 5),
      right: .init(fraction: 0.1, points: 10),
      bottom: .init(fraction: 0.05, points: 5))

    XCTAssertEqual(
      LayoutCalculator.frame(
        layout: layout,
        currentFrame: CGRect(x: 100, y: 100, width: 800, height: 600),
        screen: laptopScreen,
        screenFrame: .visible),
      CGRect(x: 183, y: 92, width: 1362, height: 966))
  }

  func testSupportsFullScreenReferenceFrameAndSizeConstraints() {
    let layout = makeLayout(
      left: .init(fraction: 0.1, points: 0),
      right: .init(fraction: 0.1, points: 0),
      minimumWidth: 1500,
      maximumHeight: 800)

    XCTAssertEqual(
      LayoutCalculator.frame(
        layout: layout,
        currentFrame: CGRect(x: 100, y: 100, width: 800, height: 600),
        screen: laptopScreen,
        screenFrame: .full),
      CGRect(x: 114, y: 159, width: 1500, height: 800))
  }

  func testPushDownPreservesHorizontalExtentAndUsesBottomHalf() {
    let layout = makeLayout(
      top: .init(fraction: 0.5, points: 0),
      preserveCurrent: .horizontal)
    let currentFrame = CGRect(x: 300, y: 200, width: 700, height: 500)

    XCTAssertEqual(
      LayoutCalculator.frame(
        layout: layout,
        currentFrame: currentFrame,
        screen: laptopScreen,
        screenFrame: .visible),
      CGRect(x: 300, y: 575, width: 700, height: 542))
  }

  func testPushRightPreservesVerticalExtentAndUsesRightHalf() {
    let layout = makeLayout(
      left: .init(fraction: 0.5, points: 0),
      preserveCurrent: .vertical)
    let currentFrame = CGRect(x: 100, y: 200, width: 900, height: 400)

    XCTAssertEqual(
      LayoutCalculator.frame(
        layout: layout,
        currentFrame: currentFrame,
        screen: laptopScreen,
        screenFrame: .visible),
      CGRect(x: 864, y: 200, width: 864, height: 400))
  }

  func testPushDownClampsPartialHorizontalExtentToVisibleFrame() {
    let layout = makeLayout(
      top: .init(fraction: 0.5, points: 0),
      preserveCurrent: .horizontal)
    let currentFrame = CGRect(x: -100, y: 200, width: 500, height: 400)

    XCTAssertEqual(
      LayoutCalculator.frame(
        layout: layout,
        currentFrame: currentFrame,
        screen: laptopScreen,
        screenFrame: .visible),
      CGRect(x: 0, y: 575, width: 500, height: 542))
  }

  func testPushRightClampsPartialVerticalExtentToVisibleFrame() {
    let layout = makeLayout(
      left: .init(fraction: 0.5, points: 0),
      preserveCurrent: .vertical)
    let currentFrame = CGRect(x: 100, y: 1000, width: 900, height: 200)

    XCTAssertEqual(
      LayoutCalculator.frame(
        layout: layout,
        currentFrame: currentFrame,
        screen: laptopScreen,
        screenFrame: .visible),
      CGRect(x: 864, y: 917, width: 864, height: 200))
  }

  func testPreservedExtentLargerThanReferenceFrameIsClamped() {
    let layout = makeLayout(
      top: .init(fraction: 0.5, points: 0),
      preserveCurrent: .horizontal)
    let currentFrame = CGRect(x: -50, y: 200, width: 2000, height: 400)

    XCTAssertEqual(
      LayoutCalculator.frame(
        layout: layout,
        currentFrame: currentFrame,
        screen: laptopScreen,
        screenFrame: .visible),
      CGRect(x: 0, y: 575, width: 1728, height: 542))
  }

  func testPreservedExtentRespectsSizeConstraints() {
    let layout = makeLayout(
      minimumWidth: 600,
      maximumWidth: 650,
      preserveCurrent: .horizontal)
    let currentFrame = CGRect(x: 300, y: 200, width: 700, height: 400)

    XCTAssertEqual(
      LayoutCalculator.frame(
        layout: layout,
        currentFrame: currentFrame,
        screen: laptopScreen,
        screenFrame: .visible).size.width,
      650)
  }

  func testOffsetsCascadedWindowsWithinReferenceFrame() {
    let frame = CGRect(x: 100, y: 100, width: 1500, height: 900)
    let offset = CascadeOffset(x: 48, y: 24)

    XCTAssertEqual(
      LayoutCalculator.cascadeFrame(
        frame, index: 1, offset: offset, screen: laptopScreen, screenFrame: .visible),
      CGRect(x: 148, y: 124, width: 1500, height: 900))
    // After hitting the right edge (maxX = 228), x reverses direction instead of piling up.
    XCTAssertEqual(
      LayoutCalculator.cascadeFrame(
        frame, index: 3, offset: offset, screen: laptopScreen, screenFrame: .visible),
      CGRect(x: 148, y: 172, width: 1500, height: 900))
  }

  func testCascadeFramesBounceOffDisplayEdges() {
    // visibleFrame = (0, 33, 1728, 1084) -> minX=0, maxX=248, minY=33, maxY=217
    let baseFrame = CGRect(x: 200, y: 60, width: 1480, height: 900)
    let frames = LayoutCalculator.cascadeFrames(
      baseFrame: baseFrame,
      count: 5,
      offset: CascadeOffset(x: 20, y: -20),
      screen: laptopScreen,
      screenFrame: .visible)

    XCTAssertEqual(
      frames,
      [
        CGRect(x: 200, y: 60, width: 1480, height: 900),
        CGRect(x: 220, y: 40, width: 1480, height: 900),
        CGRect(x: 240, y: 60, width: 1480, height: 900),
        CGRect(x: 220, y: 80, width: 1480, height: 900),
        CGRect(x: 200, y: 100, width: 1480, height: 900),
      ])
  }

  func testCascadeFramesStartingAtTopEdgeImmediatelyStepDownRight() {
    let baseFrame = CGRect(x: 100, y: 33, width: 1400, height: 900)
    let frames = LayoutCalculator.cascadeFrames(
      baseFrame: baseFrame,
      count: 3,
      offset: CascadeOffset(x: 20, y: -20),
      screen: laptopScreen,
      screenFrame: .visible)

    XCTAssertEqual(
      frames,
      [
        CGRect(x: 100, y: 33, width: 1400, height: 900),
        CGRect(x: 120, y: 53, width: 1400, height: 900),
        CGRect(x: 140, y: 73, width: 1400, height: 900),
      ])
  }

  func testCascadeFramesClampEdgeBehaviorPinsAtScreenEdge() {
    let frame = CGRect(x: 100, y: 100, width: 1500, height: 900)
    let offset = CascadeOffset(x: 48, y: 24)

    XCTAssertEqual(
      LayoutCalculator.cascadeFrame(
        frame,
        index: 10,
        offset: offset,
        screen: laptopScreen,
        screenFrame: .visible,
        edgeBehavior: .clamp),
      CGRect(x: 228, y: 217, width: 1500, height: 900))
  }

  func testCascadesDoNotOverflowReferenceFrameWhenWindowWiderThanScreen() {
    // Regression: when the frame is wider than the reference frame,
    // `referenceFrame.maxX - frame.width` falls below `referenceFrame.minX`,
    // inverting the clamp bounds. The origin must pin to the reference frame's
    // leading edge rather than being pushed off the left side.
    let wideFrame = CGRect(x: 100, y: 100, width: 2000, height: 900)
    let offset = CascadeOffset(x: 48, y: 24)

    let cascaded = LayoutCalculator.cascadeFrame(
      wideFrame, index: 3, offset: offset, screen: laptopScreen, screenFrame: .visible)
    XCTAssertEqual(cascaded.origin.x, laptopScreen.visibleFrame.minX)
    XCTAssertEqual(cascaded.size, wideFrame.size)
  }

  func testCascadesDoNotOverflowReferenceFrameWhenWindowTallerThanScreen() {
    // Same regression on the vertical axis: a window taller than the reference
    // frame must pin to the bottom edge, not invert upward.
    let tallFrame = CGRect(x: 100, y: 100, width: 1500, height: 1200)
    let offset = CascadeOffset(x: 48, y: 24)

    let cascaded = LayoutCalculator.cascadeFrame(
      tallFrame, index: 5, offset: offset, screen: laptopScreen, screenFrame: .visible)
    XCTAssertEqual(cascaded.origin.y, laptopScreen.visibleFrame.minY)
    XCTAssertEqual(cascaded.size, tallFrame.size)
  }

  func testAnchorsWindowAfterApplicationAdjustsRequestedSize() {
    let target = CGRect(x: 254, y: 213, width: 2500, height: 1296)
    let actualSize = CGSize(width: 2525, height: 1220)

    XCTAssertEqual(
      LayoutCalculator.anchoredOrigin(
        targetFrame: target,
        actualSize: actualSize,
        anchor: .init(horizontal: .center, vertical: .center)),
      CGPoint(x: 242, y: 251))
    XCTAssertEqual(
      LayoutCalculator.anchoredOrigin(
        targetFrame: target,
        actualSize: actualSize,
        anchor: .init(horizontal: .right, vertical: .bottom)),
      CGPoint(x: 229, y: 289))
  }

  func testCenterAnchorPinsOnlyOversizedAxisToReferenceFrame() {
    let referenceFrame = CGRect(x: 100, y: 50, width: 1000, height: 800)
    let targetFrame = CGRect(x: 200, y: 150, width: 600, height: 400)

    XCTAssertEqual(
      LayoutCalculator.constrainedAnchoredOrigin(
        targetFrame: targetFrame,
        actualSize: CGSize(width: 1200, height: 300),
        anchor: .init(horizontal: .center, vertical: .center),
        referenceFrame: referenceFrame),
      CGPoint(x: 100, y: 200))
  }

  func testRightBottomAnchorPinsOversizedAxesToReferenceFrame() {
    let referenceFrame = CGRect(x: 100, y: 50, width: 1000, height: 800)
    let targetFrame = CGRect(x: 200, y: 150, width: 600, height: 400)

    XCTAssertEqual(
      LayoutCalculator.constrainedAnchoredOrigin(
        targetFrame: targetFrame,
        actualSize: CGSize(width: 1200, height: 900),
        anchor: .init(horizontal: .right, vertical: .bottom),
        referenceFrame: referenceFrame),
      referenceFrame.origin)
  }

  func testConstrainedAnchorPreservesPlacementWhenActualSizeFits() {
    let referenceFrame = CGRect(x: 100, y: 50, width: 1000, height: 800)
    let targetFrame = CGRect(x: 200, y: 150, width: 600, height: 400)

    XCTAssertEqual(
      LayoutCalculator.constrainedAnchoredOrigin(
        targetFrame: targetFrame,
        actualSize: CGSize(width: 500, height: 300),
        anchor: .init(horizontal: .right, vertical: .bottom),
        referenceFrame: referenceFrame),
      CGPoint(x: 300, y: 250))
  }

  private func makeLayout(
    left: RelativeLength = .init(fraction: 0, points: 0),
    top: RelativeLength = .init(fraction: 0, points: 0),
    right: RelativeLength = .init(fraction: 0, points: 0),
    bottom: RelativeLength = .init(fraction: 0, points: 0),
    minimumWidth: Double? = nil,
    minimumHeight: Double? = nil,
    maximumWidth: Double? = nil,
    maximumHeight: Double? = nil,
    preserveCurrent: PreservedAxis? = nil
  ) -> WindowLayout {
    WindowLayout(
      insets: .init(left: left, top: top, right: right, bottom: bottom),
      resizeAnchor: .init(horizontal: .center, vertical: .center),
      minimumWidth: minimumWidth,
      minimumHeight: minimumHeight,
      maximumWidth: maximumWidth,
      maximumHeight: maximumHeight,
      preserveCurrent: preserveCurrent)
  }

  private let laptopScreen = ScreenGeometry(
    frame: CGRect(x: 0, y: 0, width: 1728, height: 1117),
    visibleFrame: CGRect(x: 0, y: 33, width: 1728, height: 1084))
}
