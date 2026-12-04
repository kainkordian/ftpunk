import Testing
import FTPunkDomain

@Test func theWideLargeLayoutPutsTheSceneWithWhatIsComingOnTheLeftAndTilesOnTheRight() {
    func layout(_ kind: CockpitKind, width: Double = 1200, visual: RideVisualPlacement = .hero, regular: Bool = true, accessibility: Bool = false) -> CockpitLayout {
        .make(phase: .riding, accessibilitySize: accessibility, rideVisual: visual, containerWidth: width, regularWidthClass: regular, kind: kind)
    }
    #expect(layout(.ftpTest).leftColumn == [.scene, .progress] && layout(.ftpTest).rightColumn == [.tiles, .notes])
    #expect(layout(.workout).leftColumn == [.scene, .progress] && layout(.workout).rightColumn == [.tiles, .controls, .notes])
    // A ride with nothing coming up keeps its adjustments under the scene, so the left column is not empty.
    #expect(layout(.freeRide).leftColumn == [.scene, .controls] && layout(.freeRide).rightColumn == [.tiles, .notes])
    // Every block appears exactly once.
    for kind in [CockpitKind.ftpTest, .workout, .freeRide] {
        let blocks = layout(kind).leftColumn + layout(kind).rightColumn
        #expect(Set(blocks).count == blocks.count && blocks.contains(.scene) && blocks.contains(.tiles) && blocks.contains(.notes))
    }
    // Narrow windows, the strip, accessibility sizes and compact width classes stay in one column.
    for single in [layout(.workout, width: 899), layout(.workout, visual: .strip), layout(.workout, regular: false), layout(.workout, accessibility: true)] {
        #expect(!single.sideBySide && single.leftColumn.isEmpty && single.rightColumn.isEmpty)
    }
}

@Test func theLargeSceneIsNotCappedAtASingleColumnWidth() {
    #expect(CockpitLayout.make(phase: .riding, accessibilitySize: false, rideVisual: .hero, containerWidth: 430, regularWidthClass: false).maximumContentWidth == 1400)
    #expect(CockpitLayout.make(phase: .riding, accessibilitySize: false, rideVisual: .strip, containerWidth: 430).maximumContentWidth == 760)
    #expect(CockpitLayout.make(phase: .riding, accessibilitySize: true, rideVisual: .hero, containerWidth: 430).maximumContentWidth == 760) // falls back to the strip
}

