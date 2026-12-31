import QtQuick

TextEdit {
    id: root
    required property string answer
    property bool reveal: false
    property int shown: 0
    readonly property bool complete: shown >= answer.length
    text: complete ? answer : answer.slice(0, shown)
    textFormat: complete ? TextEdit.MarkdownText : TextEdit.PlainText
    readOnly: true
    selectByMouse: true
    wrapMode: TextEdit.Wrap
    onAnswerChanged: shown = reveal ? 0 : answer.length
    onRevealChanged: if (!reveal) shown = answer.length
    Component.onCompleted: shown = reveal ? 0 : answer.length
    Timer {
        interval: 28
        repeat: true
        running: root.reveal && !root.complete
        onTriggered: {
            // Reveal a word at a time.
            const rest = root.answer.slice(root.shown);
            const match = rest.match(/^\s*\S+\s*/);
            root.shown += match ? match[0].length : rest.length;
        }
    }
}
