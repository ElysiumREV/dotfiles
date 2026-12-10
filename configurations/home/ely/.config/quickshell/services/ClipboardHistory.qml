pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property var entries: []
    property int nextId: 1
    readonly property int maxEntries: 50
    readonly property int maxUnpinnedImages: 15
    readonly property int maxEntryChars: 32768
    readonly property int maxTotalChars: 524288
    readonly property string pinnedImagesDir: (Quickshell.env("XDG_STATE_HOME")
        || Quickshell.env("HOME") + "/.local/state") + "/quickshell/clipboard-pins"
    readonly property int pinnedCount: entries.filter(entry => entry.pinned === true).length
    readonly property int unpinnedCount: entries.length - pinnedCount

    function fileNameOf(path): string {
        return String(path || "").split("/").pop();
    }

    function pinnedImagePath(entry): string {
        const ext = fileNameOf(entry.path).split(".").pop() || "png";
        return pinnedImagesDir + "/" + entry.hash + "." + ext;
    }

    function removeFilePaths(paths): void {
        const unique = paths.filter(p => typeof p === "string" && p.length > 0);
        if (unique.length === 0)
            return;
        Quickshell.execDetached(["rm", "-f", "--"].concat(unique));
    }

    function sortAndBound(list) {
        const pinned = list.filter(entry => entry.pinned === true)
            .sort((a, b) => (b.timestamp ?? 0) - (a.timestamp ?? 0));
        const unpinned = list.filter(entry => entry.pinned !== true)
            .sort((a, b) => (b.timestamp ?? 0) - (a.timestamp ?? 0));

        const kept = [];
        const evicted = [];
        let totalChars = 0;
        let unpinnedImages = 0;

        for (const entry of pinned.concat(unpinned)) {
            if (!entry.pinned) {
                if (kept.length >= maxEntries) {
                    evicted.push(entry);
                    continue;
                }
                if (entry.kind === "image") {
                    if (unpinnedImages >= maxUnpinnedImages) {
                        evicted.push(entry);
                        continue;
                    }
                    unpinnedImages++;
                } else {
                    if (totalChars + entry.text.length > maxTotalChars) {
                        evicted.push(entry);
                        continue;
                    }
                    totalChars += entry.text.length;
                }
            } else if (entry.kind !== "image") {
                totalChars += entry.text.length;
            }
            kept.push(entry);
        }

        const evictedFiles = evicted
            .filter(entry => entry.kind === "image" && entry.path)
            .map(entry => entry.path);
        removeFilePaths(evictedFiles);

        return kept;
    }

    function savePins(): void {
        const pins = entries.filter(entry => entry.pinned === true).map(entry => {
            if (entry.kind === "image") {
                return {
                    kind: "image",
                    hash: entry.hash,
                    path: pinnedImagePath(entry),
                    mime: entry.mime,
                    size: entry.size,
                    width: entry.width,
                    height: entry.height,
                    timestamp: entry.timestamp
                };
            }
            return {
                kind: "text",
                text: entry.text,
                timestamp: entry.timestamp
            };
        });
        pinsState.items = pins;
    }

    function loadPins(items): void {
        if (!Array.isArray(items) || items.length === 0)
            return;
        const existingTexts = new Set(
            entries.filter(entry => entry.kind !== "image").map(entry => entry.text)
        );
        const existingHashes = new Set(
            entries.filter(entry => entry.kind === "image").map(entry => entry.hash)
        );
        const restored = [];
        for (const item of items) {
            if (!item)
                continue;
            if (item.kind === "image") {
                if (typeof item.path !== "string" || !item.path || typeof item.hash !== "string" || !item.hash)
                    continue;
                if (existingHashes.has(item.hash))
                    continue;
                existingHashes.add(item.hash);
                restored.push({
                    id: nextId++,
                    kind: "image",
                    hash: item.hash,
                    path: item.path,
                    mime: String(item.mime || "image/png"),
                    size: Number(item.size) || 0,
                    width: Number(item.width) || 0,
                    height: Number(item.height) || 0,
                    text: "",
                    timestamp: Number(item.timestamp) || Date.now(),
                    pinned: true
                });
            } else {
                if (typeof item.text !== "string" || item.text.trim().length === 0)
                    continue;
                if (item.text.length > maxEntryChars || existingTexts.has(item.text))
                    continue;
                existingTexts.add(item.text);
                restored.push({
                    id: nextId++,
                    kind: "text",
                    text: item.text,
                    timestamp: Number(item.timestamp) || Date.now(),
                    pinned: true
                });
            }
        }
        if (restored.length > 0)
            entries = sortAndBound(restored.concat(entries));
    }

    function acceptCapture(line): void {
        let value;
        try {
            value = JSON.parse(line);
        } catch (error) {
            return;
        }
        if (typeof value !== "string" || value.length === 0
                || value.length > maxEntryChars || value.trim().length === 0)
            return;

        const existing = entries.find(entry => entry.kind !== "image" && entry.text === value);
        const keepPinned = Boolean(existing?.pinned);
        const updated = [{
            id: nextId++,
            kind: "text",
            text: value,
            timestamp: Date.now(),
            pinned: keepPinned
        }].concat(entries.filter(entry => entry.kind === "image" || entry.text !== value));
        entries = sortAndBound(updated);
        if (keepPinned)
            savePins();
    }

    function acceptImageCapture(line): void {
        let payload;
        try {
            payload = JSON.parse(line);
        } catch (error) {
            return;
        }
        if (!payload || payload.kind !== "image" || !payload.path || !payload.hash)
            return;

        const existing = entries.find(entry => entry.kind === "image" && entry.hash === payload.hash);
        const keepPinned = Boolean(existing?.pinned);
        const pathToUse = (keepPinned && existing?.path) ? existing.path : String(payload.path);
        const updated = [{
            id: nextId++,
            kind: "image",
            hash: String(payload.hash),
            path: pathToUse,
            mime: String(payload.mime || "image/png"),
            size: Number(payload.size) || 0,
            width: Number(payload.width) || 0,
            height: Number(payload.height) || 0,
            text: "",
            timestamp: Date.now(),
            pinned: keepPinned
        }].concat(entries.filter(entry => !(entry.kind === "image" && entry.hash === payload.hash)));

        // If we already keep a persistent pinned copy, drop the duplicate runtime file.
        if (keepPinned && existing?.path && existing.path !== String(payload.path))
            removeFilePaths([String(payload.path)]);

        entries = sortAndBound(updated);
        if (keepPinned)
            savePins();
    }

    function copyEntry(entry): void {
        if (!entry)
            return;
        if (entry.kind === "image") {
            if (!entry.path)
                return;
            Quickshell.execDetached([
                "sh", "-c", 'exec wl-copy --type "$1" < "$2"',
                "clipboard-copy-image", entry.mime || "image/png", entry.path
            ]);
        } else {
            Quickshell.clipboardText = entry.text;
        }
    }

    function togglePin(id): void {
        let target = null;
        const updated = entries.map(entry => {
            if (entry.id !== id)
                return entry;
            target = Object.assign({}, entry, { pinned: !entry.pinned });
            return target;
        });
        if (!target)
            return;

        if (target.kind === "image") {
            const dest = pinnedImagePath(target);
            if (target.pinned) {
                Quickshell.execDetached([
                    "sh", "-c", 'mkdir -p "$2" && cp -f -- "$1" "$3"',
                    "clipboard-pin-image", target.path, pinnedImagesDir, dest
                ]);
            } else if (dest !== target.path) {
                removeFilePaths([dest]);
            }
        }

        entries = sortAndBound(updated);
        savePins();
    }

    function remove(id): void {
        const target = entries.find(entry => entry.id === id);
        if (!target)
            return;
        const wasNewest = entries.length > 0 && entries[0].id === id;
        if (target.kind === "image") {
            if (wasNewest)
                Quickshell.execDetached(["wl-copy", "--clear"]);
            const paths = [target.path];
            if (target.pinned)
                paths.push(pinnedImagePath(target));
            removeFilePaths(paths);
        } else if (Quickshell.clipboardText === target.text) {
            Quickshell.clipboardText = "";
        }
        entries = entries.filter(entry => entry.id !== id);
        if (target.pinned)
            savePins();
    }

    // Clears all unpinned entries while keeping pinned snippets intact.
    function clear(): void {
        const currentClip = Quickshell.clipboardText;
        const kept = entries.filter(entry => entry.pinned === true);
        const removed = entries.filter(entry => entry.pinned !== true);
        if (currentClip && !kept.some(entry => entry.kind !== "image" && entry.text === currentClip)
                && removed.some(entry => entry.kind !== "image" && entry.text === currentClip)) {
            Quickshell.clipboardText = "";
        }
        const removedImagePaths = removed
            .filter(entry => entry.kind === "image" && entry.path)
            .map(entry => entry.path);
        removeFilePaths(removedImagePaths);
        entries = kept;
    }

    function formatBytes(bytes): string {
        const n = Number(bytes) || 0;
        if (n < 1024)
            return n + " B";
        if (n < 1024 * 1024)
            return Math.round(n / 1024) + " KB";
        return (n / (1024 * 1024)).toFixed(1) + " MB";
    }

    function imageLabel(entry): string {
        const fmt = String(entry.mime || "image/png").split("/").pop().toUpperCase();
        const parts = [fmt];
        if (entry.width > 0 && entry.height > 0)
            parts.push(entry.width + "×" + entry.height);
        if (entry.size > 0)
            parts.push(formatBytes(entry.size));
        return parts.join(" · ");
    }

    function formatRelativeTime(timestamp, nowMs): string {
        const diff = Math.max(0, (nowMs || Date.now()) - (Number(timestamp) || 0));
        if (diff < 10000)
            return "Just now";
        if (diff < 60000)
            return Math.floor(diff / 1000) + "s ago";
        if (diff < 3600000)
            return Math.floor(diff / 60000) + "m ago";
        if (diff < 86400000)
            return Math.floor(diff / 3600000) + "h ago";
        return Math.floor(diff / 86400000) + "d ago";
    }

    // Only explicitly pinned snippets are persisted (in state dir, outside dotfiles).
    // Regular clipboard history remains strictly in memory/tmpfs for privacy.
    FileView {
        id: pinsFile
        path: Quickshell.statePath("clipboard-pins.json")
        printErrors: false
        onAdapterUpdated: writeAdapter()
        onLoaded: root.loadPins(pinsState.items)
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound)
                writeAdapter();
        }

        JsonAdapter {
            id: pinsState
            property var items: []
        }
    }

    Process {
        id: watcher
        command: ["wl-paste", "--type", "text", "--watch", "python3",
                  Quickshell.shellDir + "/scripts/clipboard-capture.py"]
        running: true

        stdout: SplitParser {
            splitMarker: "\n"
            onRead: data => root.acceptCapture(data)
        }

        // wl-paste exits when the Wayland connection goes away (e.g. compositor
        // restart); without a restart the history would silently stop recording.
        onExited: (code, status) => {
            console.warn("[ClipboardHistory] Text watcher exited with code", code, "- restarting in",
                restartTimer.interval / 1000, "s");
            restartTimer.restart();
        }
    }

    Process {
        id: imageWatcher
        command: ["wl-paste", "--type", "image", "--watch", "python3",
                  Quickshell.shellDir + "/scripts/clipboard-image-capture.py"]
        running: true

        stdout: SplitParser {
            splitMarker: "\n"
            onRead: data => root.acceptImageCapture(data)
        }

        onExited: (code, status) => {
            console.warn("[ClipboardHistory] Image watcher exited with code", code, "- restarting in",
                imageRestartTimer.interval / 1000, "s");
            imageRestartTimer.restart();
        }
    }

    // Backs off up to 30 s so a missing wl-paste does not spin.
    Timer {
        id: restartTimer
        interval: 2000
        repeat: false
        onTriggered: {
            watcher.running = true;
            interval = Math.min(interval * 2, 30000);
        }
    }

    Timer {
        id: imageRestartTimer
        interval: 2000
        repeat: false
        onTriggered: {
            imageWatcher.running = true;
            interval = Math.min(interval * 2, 30000);
        }
    }

    // Watchers that stay up for a minute reset their backoff.
    Timer {
        interval: 60000
        running: watcher.running
        repeat: false
        onTriggered: restartTimer.interval = 2000
    }

    Timer {
        interval: 60000
        running: imageWatcher.running
        repeat: false
        onTriggered: imageRestartTimer.interval = 2000
    }
}
