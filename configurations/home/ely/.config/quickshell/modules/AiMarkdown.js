.pragma library

function escapeHtml(str) {
    return String(str || "")
        .replace(/&/g, "&amp;")
        .replace(/</g, "&lt;")
        .replace(/>/g, "&gt;")
        .replace(/"/g, "&quot;");
}

function safeHref(url) {
    const trimmed = String(url || "").trim();
    if (/^https?:\/\/[^\s"'<>]+$/i.test(trimmed))
        return trimmed;
    return "";
}

function renderInline(raw, accentColor, codeBgColor, codeFgColor, monoFont) {
    const placeholders = [];
    function stash(html) {
        const idx = placeholders.length;
        placeholders.push(html);
        return "\u0000P" + idx + "\u0000";
    }

    let text = escapeHtml(raw);

    // 1. Inline code spans first so their contents stay literal.
    text = text.replace(/`([^`\n]+)`/g, (_, inner) => {
        return stash(
            "<span style=\"font-family:'" + monoFont
            + "'; background-color:" + codeBgColor
            + "; color:" + codeFgColor
            + ";\">&nbsp;" + inner + "&nbsp;</span>"
        );
    });

    // 2. Markdown links: [label](https://...)
    text = text.replace(/\[([^\]\n]+)\]\(([^)\s]+)\)/g, (match, label, url) => {
        const href = safeHref(url.replace(/&amp;/g, "&"));
        if (!href)
            return match;
        return stash(
            "<a href=\"" + escapeHtml(href)
            + "\" style=\"color:" + accentColor
            + "; text-decoration:underline;\">" + label + "</a>"
        );
    });

    // 3. Bare http(s) URLs (trimming trailing punctuation).
    text = text.replace(/(https?:\/\/[^\s<]+)/g, (match) => {
        let url = match;
        let suffix = "";
        while (url.length > 0 && /[.,;:!?)]$/.test(url)) {
            suffix = url.slice(-1) + suffix;
            url = url.slice(0, -1);
        }
        const href = safeHref(url.replace(/&amp;/g, "&"));
        if (!href)
            return match;
        return stash(
            "<a href=\"" + escapeHtml(href)
            + "\" style=\"color:" + accentColor
            + "; text-decoration:underline;\">" + url + "</a>"
        ) + suffix;
    });

    // 4. Bold, italic, strikethrough.
    text = text.replace(/\*\*([^*\n]+)\*\*/g, "<b>$1</b>");
    text = text.replace(/__([^_\n]+)__/g, "<b>$1</b>");
    text = text.replace(/~~([^~\n]+)~~/g, "<s>$1</s>");
    text = text.replace(/(^|[^*\w])\*([^*\n]+)\*(?!\*)/g, "$1<i>$2</i>");

    // 5. Restore stashed inline code and links.
    text = text.replace(/\u0000P(\d+)\u0000/g, (_, idx) => placeholders[Number(idx)] || "");
    return text;
}

function markdownTextToHtml(raw, theme) {
    const accent = theme.accent || "#8ab4f8";
    const muted = theme.muted || "#9aa0a6";
    const codeBg = theme.codeBg || "#202124";
    const codeFg = theme.codeFg || accent;
    const monoFont = theme.monoFont || "JetBrainsMono Nerd Font";

    const lines = String(raw || "").replace(/\r\n/g, "\n").split("\n");
    const blocks = [];
    let paraLines = [];

    function flushPara() {
        if (paraLines.length === 0)
            return;
        const rendered = paraLines
            .map(l => renderInline(l, accent, codeBg, codeFg, monoFont))
            .join("<br/>");
        blocks.push("<p style=\"margin:0 0 6px 0; line-height:138%;\">" + rendered + "</p>");
        paraLines = [];
    }

    for (let i = 0; i < lines.length; i++) {
        const line = lines[i];
        const trimmed = line.trim();

        if (!trimmed) {
            flushPara();
            continue;
        }

        // Horizontal rule
        if (/^([-*_])\1{2,}$/.test(trimmed)) {
            flushPara();
            blocks.push("<hr/>");
            continue;
        }

        // Headings
        const headingMatch = trimmed.match(/^(#{1,4})\s+(.+)$/);
        if (headingMatch) {
            flushPara();
            const level = headingMatch[1].length;
            const sizePct = level === 1 ? "122%" : (level === 2 ? "112%" : "104%");
            const body = renderInline(headingMatch[2], accent, codeBg, codeFg, monoFont);
            blocks.push(
                "<p style=\"margin:6px 0 4px 0; font-size:" + sizePct
                + "; font-weight:600; line-height:130%;\">" + body + "</p>"
            );
            continue;
        }

        // Blockquote
        const quoteMatch = line.match(/^\s*>\s?(.*)$/);
        if (quoteMatch) {
            flushPara();
            const body = renderInline(quoteMatch[1], accent, codeBg, codeFg, monoFont);
            blocks.push(
                "<p style=\"margin:2px 0 6px 10px; color:" + muted
                + "; font-style:italic; line-height:135%;\">" + body + "</p>"
            );
            continue;
        }

        // Unordered list item
        const ulMatch = line.match(/^(\s*)[-*+]\s+(.+)$/);
        if (ulMatch) {
            flushPara();
            const indent = Math.min(3, Math.floor(ulMatch[1].length / 2)) * 12;
            const body = renderInline(ulMatch[2], accent, codeBg, codeFg, monoFont);
            blocks.push(
                "<p style=\"margin:0 0 4px " + (8 + indent)
                + "px; line-height:138%;\"><span style=\"color:" + accent
                + ";\">•</span>&nbsp;&nbsp;" + body + "</p>"
            );
            continue;
        }

        // Ordered list item
        const olMatch = line.match(/^(\s*)(\d+)\.\s+(.+)$/);
        if (olMatch) {
            flushPara();
            const indent = Math.min(3, Math.floor(olMatch[1].length / 2)) * 12;
            const body = renderInline(olMatch[3], accent, codeBg, codeFg, monoFont);
            blocks.push(
                "<p style=\"margin:0 0 4px " + (8 + indent)
                + "px; line-height:138%;\"><span style=\"color:" + accent
                + "; font-weight:600;\">" + olMatch[2] + ".</span>&nbsp;" + body + "</p>"
            );
            continue;
        }

        paraLines.push(line);
    }

    flushPara();

    // Trim trailing bottom margin on the final block for clean card padding.
    if (blocks.length > 0) {
        blocks[blocks.length - 1] = blocks[blocks.length - 1].replace(
            /margin:([^;"]*?)0 \d+px/,
            "margin:$10 0"
        );
    }
    return blocks.join("");
}

// Splits a markdown string into ordered { kind: "text", html } and
// { kind: "code", lang, code } segments. Handles unclosed code fences
// gracefully so code cards render immediately while streaming.
function parseSegments(raw, theme) {
    const src = String(raw || "").replace(/\r\n/g, "\n");
    if (!src.trim())
        return [];

    const lines = src.split("\n");
    const segments = [];
    let textBuf = [];
    let codeBuf = [];
    let inCode = false;
    let codeLang = "";

    function pushText() {
        const joined = textBuf.join("\n").trim();
        textBuf = [];
        if (!joined)
            return;
        segments.push({
            kind: "text",
            raw: joined,
            html: markdownTextToHtml(joined, theme || {})
        });
    }

    function pushCode() {
        // Trim only a single trailing blank line if present.
        let code = codeBuf.join("\n");
        if (code.endsWith("\n"))
            code = code.slice(0, -1);
        codeBuf = [];
        segments.push({
            kind: "code",
            lang: codeLang || "code",
            code: code
        });
    }

    for (let i = 0; i < lines.length; i++) {
        const line = lines[i];
        const fence = line.match(/^\s*```([^\s`]*)\s*$/);
        if (fence) {
            if (!inCode) {
                pushText();
                inCode = true;
                codeLang = (fence[1] || "").trim();
            } else {
                pushCode();
                inCode = false;
                codeLang = "";
            }
            continue;
        }
        if (inCode)
            codeBuf.push(line);
        else
            textBuf.push(line);
    }

    if (inCode)
        pushCode();
    else
        pushText();

    return segments;
}
