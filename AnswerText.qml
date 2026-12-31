import QtQuick

TextEdit {
    id: root
    required property string answer
    property bool revealing: false
    property int shown: 0
    property color linkTint: "#8dbbff"
    signal linkRequested(string url)
    // Qt's Markdown renderer can fetch image URLs. Break image and HTML syntax
    // before it reaches the document, including during the reveal.
    function safeMarkdown(s) {
        const clean = s.replace(/!(?=\[)/g, "!\u200b").replace(/<(?=[a-z\x2f!?])/gi, "<\u200b");
        const tint = root.linkTint.toString();
        function escapeLabel(t) {
            return t.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
        }
        // Leave code spans and fenced code blocks readable.
        const parts = clean.split(/(\x60\x60\x60[\s\S]*?(?:\x60\x60\x60|$)|\x60[^\x60\n]*(?:\x60|$))/g);
        return parts.map(function(part, index) {
            if (index % 2) return part;
            return part.replace(/\[([^\]\n]+)\]\((https?:\/\/[^\s)]+)\)|(https?:\/\/[^\s<>\[\]()\x60]+)/gi,
                function(match, label, target, bare) {
                    let url = target || bare;
                    let suffix = "";
                    if (bare) {
                        const trailing = url.match(/[.,;:!?]+$/);
                        if (trailing) { suffix = trailing[0]; url = url.slice(0, -suffix.length); }
                    }
                    const display = escapeLabel(label || url);
                    return '[<font color="' + tint + '">' + display + '</font>](' + url + ')' + suffix;
                });
        }).join("");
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
