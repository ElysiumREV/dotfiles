pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Local per-date tasks/reminders shown in SidebarCalendar.
// Stored in the state directory (calendar-tasks.json), outside dotfiles.
Singleton {
    id: root

    property var tasksByDate: ({})
    property int nextId: 1
    // Bumped on every mutation or load so QML bindings re-evaluate cleanly.
    property int revision: 0

    function dateKey(date): string {
        if (!date)
            return "";
        const y = date.getFullYear();
        const m = String(date.getMonth() + 1).padStart(2, "0");
        const d = String(date.getDate()).padStart(2, "0");
        return y + "-" + m + "-" + d;
    }

    function tasksForKey(key) {
        void revision;
        if (!key)
            return [];
        const list = tasksByDate[key];
        return Array.isArray(list) ? list : [];
    }

    function tasksFor(date) {
        return tasksForKey(dateKey(date));
    }

    function totalCountFor(date): int {
        return tasksFor(date).length;
    }

    function pendingCountFor(date): int {
        const list = tasksFor(date);
        let count = 0;
        for (let i = 0; i < list.length; i++) {
            if (!list[i].done)
                count++;
        }
        return count;
    }

    function commit(nextMap): void {
        tasksByDate = nextMap;
        revision++;
        tasksState.items = nextMap;
    }

    function addTask(date, text): bool {
        const key = dateKey(date);
        const clean = String(text || "").trim();
        if (!key || !clean)
            return false;

        const nextMap = Object.assign({}, tasksByDate);
        const existing = Array.isArray(nextMap[key]) ? nextMap[key].slice() : [];
        existing.push({
            id: nextId++,
            text: clean,
            done: false
        });
        nextMap[key] = existing;
        commit(nextMap);
        return true;
    }

    function toggleTask(date, id): void {
        const key = dateKey(date);
        const existing = tasksByDate[key];
        if (!Array.isArray(existing))
            return;

        const nextMap = Object.assign({}, tasksByDate);
        nextMap[key] = existing.map(item =>
            item.id === id ? { id: item.id, text: item.text, done: !item.done } : item
        );
        commit(nextMap);
    }

    function removeTask(date, id): void {
        const key = dateKey(date);
        const existing = tasksByDate[key];
        if (!Array.isArray(existing))
            return;

        const filtered = existing.filter(item => item.id !== id);
        const nextMap = Object.assign({}, tasksByDate);
        if (filtered.length > 0)
            nextMap[key] = filtered;
        else
            delete nextMap[key];
        commit(nextMap);
    }

    function loadFromState(raw): void {
        if (!raw || typeof raw !== "object" || Array.isArray(raw))
            return;
        const normalized = {};
        let maxId = 0;
        const keys = Object.keys(raw);
        for (let i = 0; i < keys.length; i++) {
            const key = keys[i];
            if (!/^\d{4}-\d{2}-\d{2}$/.test(key) || !Array.isArray(raw[key]))
                continue;
            const cleaned = [];
            for (let j = 0; j < raw[key].length; j++) {
                const entry = raw[key][j];
                if (!entry || typeof entry.text !== "string")
                    continue;
                const text = entry.text.trim();
                if (!text)
                    continue;
                const id = Number(entry.id) > 0 ? Math.floor(Number(entry.id)) : ++maxId;
                if (id > maxId)
                    maxId = id;
                cleaned.push({ id: id, text: text, done: Boolean(entry.done) });
            }
            if (cleaned.length > 0)
                normalized[key] = cleaned;
        }
        nextId = Math.max(nextId, maxId + 1);
        tasksByDate = normalized;
        revision++;
    }

    FileView {
        id: tasksFile
        path: Quickshell.statePath("calendar-tasks.json")
        printErrors: false
        onAdapterUpdated: writeAdapter()
        onLoaded: root.loadFromState(tasksState.items)
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound)
                writeAdapter();
        }

        JsonAdapter {
            id: tasksState
            property var items: ({})
        }
    }
}
