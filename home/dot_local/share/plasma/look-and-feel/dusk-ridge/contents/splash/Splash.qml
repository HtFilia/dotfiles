// Dusk Ridge session splash: the boot splash's scene at rest, with the same
// thin progress line. KSplash sets `stage` from 1 to 6 as the session starts.
import QtQuick

Rectangle {
    id: root
    color: "#3A3350"
    property int stage

    Image {
        anchors.fill: parent
        source: "images/dusk-ridge.jpg"
        fillMode: Image.PreserveAspectCrop
        horizontalAlignment: Image.AlignLeft
        asynchronous: false
    }

    Rectangle {
        id: track
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * 0.86
        width: Math.min(parent.width * 0.3, 600)
        height: 6
        radius: 3
        color: Qt.rgba(0.97, 0.85, 0.80, 0.2)

        Rectangle {
            height: parent.height
            radius: parent.radius
            color: "#E6B7A6"
            width: parent.width * Math.min(root.stage, 6) / 6
            Behavior on width {
                NumberAnimation { duration: 400; easing.type: Easing.InOutQuad }
            }
        }
    }
}
