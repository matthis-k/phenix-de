import QtQuick
import QtQuick.Controls.Basic
import QtTest
import ".." as Shell

Item {
    id: scene
    width: 320
    height: 240

    TestCase {
        name: "OverflowScrollPolicy"
        when: windowShown

        Component {
            id: flickableFixture
            Flickable {
                id: flick
                width: 200
                height: 120
                contentWidth: width
                contentHeight: height
                clip: true
                // Fix test physics, not production's platform-specific defaults.
                flickDeceleration: 1600
                maximumFlickVelocity: 2500
                property alias scrollingAllowed: policy.scrollingAllowed
                property alias direction: policy.direction

                Shell.OverflowScrollPolicy {
                    id: policy
                    viewport: flick
                }
            }
        }

        Component {
            id: scrollViewFixture
            ScrollView {
                id: scrollView
                width: 200
                height: 120
                contentWidth: availableWidth
                contentHeight: naturalHeight
                property real naturalHeight: 80
                ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                ScrollBar.vertical.policy: policy.canScroll ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff

                readonly property Shell.OverflowScrollPolicy policy: Shell.OverflowScrollPolicy {
                    viewport: scrollView.contentItem as Flickable
                }

                Item {
                    implicitWidth: scrollView.availableWidth
                    implicitHeight: scrollView.naturalHeight
                }
            }
        }

        function test_fitThresholdAndWheel() {
            const view = createTemporaryObject(flickableFixture, scene, { contentHeight: 80 })
            verify(view !== null)
            tryCompare(view, "interactive", false)
            compare(view.boundsBehavior, Flickable.StopAtBounds)
            mouseWheel(view, 60, 60, 0, -120, Qt.NoButton)
            wait(150)
            compare(view.contentY, view.originY)

            view.contentHeight = view.height
            tryCompare(view, "interactive", false)
            view.contentHeight = view.height + 1
            tryCompare(view, "interactive", true)
            view.contentHeight = 1200
            mouseWheel(view, 60, 60, 0, -120, Qt.NoButton)
            tryVerify(() => view.contentY > view.originY)
            view.height = 1200
            tryCompare(view, "interactive", false)
            tryCompare(view, "contentY", view.originY)
            tryCompare(view, "moving", false)
            view.height = 120
            tryCompare(view, "interactive", true)
        }

        function test_scrollViewContentItem() {
            const scroll = createTemporaryObject(scrollViewFixture, scene)
            verify(scroll !== null)
            const view = scroll.contentItem
            tryCompare(view, "interactive", false)
            compare(scroll.ScrollBar.vertical.policy, ScrollBar.AlwaysOff)
            scroll.naturalHeight = 900
            tryCompare(view, "interactive", true)
            compare(scroll.ScrollBar.vertical.policy, ScrollBar.AsNeeded)
            mouseWheel(view, 60, 60, 0, -120, Qt.NoButton)
            tryVerify(() => view.contentY > view.originY)
            scroll.naturalHeight = 80
            tryCompare(view, "interactive", false)
            tryCompare(view, "contentY", view.originY)
            compare(scroll.ScrollBar.vertical.policy, ScrollBar.AlwaysOff)
        }

        function test_horizontalOverflow() {
            const view = createTemporaryObject(flickableFixture, scene, {
                direction: Flickable.HorizontalFlick,
                contentWidth: 120
            })
            verify(view !== null)
            tryCompare(view, "interactive", false)
            view.contentWidth = 1000
            tryCompare(view, "interactive", true)
            mouseWheel(view, 60, 60, -120, 0, Qt.NoButton)
            tryVerify(() => view.contentX > view.originX)
            view.contentWidth = view.width
            tryCompare(view, "interactive", false)
            tryCompare(view, "contentX", view.originX)
        }

        function test_nativeMomentumIsVelocityDependent() {
            const view = createTemporaryObject(flickableFixture, scene, { contentHeight: 4000 })
            verify(view !== null)
            tryCompare(view, "interactive", true)
            view.contentY = 200
            view.flick(0, -300)
            tryVerify(() => view.contentY > 200)
            tryCompare(view, "moving", false, 2000)
            const slowDistance = view.contentY - 200
            verify(slowDistance > 0)

            view.contentY = 200
            view.flick(0, -1200)
            tryVerify(() => view.contentY > 200 + slowDistance)
            verify(view.flicking)
            const duringFlick = view.contentY
            tryVerify(() => view.contentY > duringFlick)
            tryCompare(view, "moving", false, 2500)
            verify(view.contentY - 200 > slowDistance)
        }

        function test_interruptAndResizeWhileFlicking() {
            const view = createTemporaryObject(flickableFixture, scene, { contentHeight: 4000 })
            verify(view !== null)
            tryCompare(view, "interactive", true)
            view.contentY = 300
            view.flick(0, -1200)
            tryVerify(() => view.contentY > 300)
            verify(view.flicking)
            mousePress(view, 60, 60)
            tryCompare(view, "flicking", false)
            const captured = view.contentY
            wait(100)
            verify(Math.abs(view.contentY - captured) <= 1)
            mouseRelease(view, 60, 60)
            view.flick(0, -1200)
            tryVerify(() => view.contentY > captured)
            view.contentHeight = view.height
            tryCompare(view, "interactive", false)
            tryCompare(view, "moving", false)
            tryCompare(view, "contentY", view.originY)
        }

        function test_disabledByHost() {
            const view = createTemporaryObject(flickableFixture, scene, { contentHeight: 1000 })
            verify(view !== null)
            tryCompare(view, "interactive", true)
            view.scrollingAllowed = false
            tryCompare(view, "interactive", false)
            mouseWheel(view, 60, 60, 0, -120, Qt.NoButton)
            wait(150)
            compare(view.contentY, view.originY)
            view.scrollingAllowed = true
            tryCompare(view, "interactive", true)
        }
    }
}
