import QtQuick

TextEdit {
    id: root
    required property string answer
    property bool revealing: false
    property int shown: 0
    signal linkRequested(string url)
    // Qt's Markdown renderer can fetch image URLs. Break image and HTML syntax
    // before it reaches the document, including during the reveal.
    function safeMarkdown(s) {
        return s.replace(/!(?=\[)/g, "!\u200b").replace(/<(?=[a-z\x2f!?])/gi, "<\u200b");
    }
    function beginReveal(animate) {
        revealing = animate;
        shown = animate ? 0 : answer.length;
    }
    text: safeMarkdown(answer.slice(0, shown))
    textFormat: TextEdit.MarkdownText
    readOnly: true
    selectByMouse: true
    wrapMode: TextEdit.Wrap
    onAnswerChanged: shown = revealing ? 0 : answer.length
    onLinkActivated: url => {
        if (/^https?:\/\//i.test(url)) linkRequested(url);
    }
    Timer {
        interval: 28
        repeat: true
        running: root.revealing && root.shown < root.answer.length
        onTriggered: {
            const rest = root.answer.slice(root.shown);
            const match = rest.match(/^\s*\S+\s*/);
            root.shown += match ? match[0].length : rest.length;
            if (root.shown >= root.answer.length) root.revealing = false;
        }
    }
}
