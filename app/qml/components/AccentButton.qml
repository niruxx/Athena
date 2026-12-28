import io.github.niruxx.athena

// The main action, filled with the accent color.
PushButton {
    // Without the fill, it's an ordinary button of the same size.
    property bool filled: true

    kind: filled ? "primary" : "normal"
}
