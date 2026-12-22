pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import ".." as Config

Singleton {
    id: root

    readonly property string helperScript: Quickshell.shellPath("scripts/ai-chat.py")
    readonly property alias messagesModel: chatModel
    readonly property int messageCount: chatModel.count
    readonly property int maxMessages: 60
    readonly property int maxContextMessages: 24

    property bool detecting: false
    property bool detectedOnce: false
    property bool streaming: false
    property bool savingSecret: false
    property bool sidebarExpanded: false

    property bool ollamaRunning: false
    property var ollamaModels: []
    property var detectedClis: []
    property var apiKeysConfigured: ({
        gemini_api: false,
        openai: false,
        openrouter: false,
        anthropic: false,
        custom: false
    })

    property string cliSessionId: ""
    property string lastError: ""
    property bool lastErrorInBubble: false
    property string secretNotice: ""

    property int activeAssistantIndex: -1
    property string pendingChatPayload: ""
    property string pendingSecretPayload: ""
    property string detectBuffer: ""

    readonly property var providerCatalog: [
        { id: "ollama", label: "Ollama", kind: "local" },
        { id: "agy", label: "Antigravity CLI", kind: "cli" },
        { id: "claude", label: "Claude Code", kind: "cli" },
        { id: "codex", label: "Codex CLI", kind: "cli" },
        { id: "gemini_cli", label: "Gemini CLI", kind: "cli" },
        { id: "opencode", label: "OpenCode", kind: "cli" },
        { id: "gemini_api", label: "Gemini API", kind: "api" },
        { id: "openai", label: "OpenAI API", kind: "api" },
        { id: "openrouter", label: "OpenRouter", kind: "api" },
        { id: "anthropic", label: "Anthropic API", kind: "api" },
        { id: "custom", label: "Custom OpenAI API", kind: "api" }
    ]

    readonly property var defaultApiModels: ({
        gemini_api: ["gemini-2.5-flash", "gemini-2.5-pro", "gemini-2.0-flash"],
        openai: ["gpt-4.1-mini", "gpt-4.1", "o4-mini"],
        openrouter: [
            "google/gemini-2.5-flash",
            "anthropic/claude-sonnet-4",
            "openai/gpt-4.1-mini",
            "deepseek/deepseek-chat-v3-0324"
        ],
        anthropic: ["claude-sonnet-4-5", "claude-haiku-4-5", "claude-opus-4-1"],
        custom: []
    })

    function cliInfo(id) {
        for (let i = 0; i < detectedClis.length; i++) {
            if (detectedClis[i].id === id)
                return detectedClis[i];
        }
        return null;
    }

    function isProviderAvailable(id): bool {
        if (id === "ollama")
            return ollamaRunning && ollamaModels.length > 0;
        if (id === "custom")
            return String(Config.Preferences.ai.customBaseUrl || "").trim().length > 0;
        if (apiKeysConfigured && Object.prototype.hasOwnProperty.call(apiKeysConfigured, id))
            return Boolean(apiKeysConfigured[id]);
        const cli = cliInfo(id);
        return Boolean(cli && cli.available);
    }

    function providerDetail(id): string {
        if (id === "ollama") {
            if (!ollamaRunning)
                return "Not running";
            if (ollamaModels.length === 0)
                return "Running (no models)";
            return ollamaModels.length + (ollamaModels.length === 1 ? " model" : " models");
        }
        if (id === "custom") {
            const url = String(Config.Preferences.ai.customBaseUrl || "").trim();
            return url ? url : "Set base URL";
        }
        if (apiKeysConfigured && Object.prototype.hasOwnProperty.call(apiKeysConfigured, id))
            return apiKeysConfigured[id] ? "API key saved" : "No API key";
        const cli = cliInfo(id);
        if (cli && cli.available) {
            const count = Array.isArray(cli.models) ? cli.models.length : 0;
            return count > 0
                ? ("Installed · " + count + (count === 1 ? " model" : " models"))
                : "Installed";
        }
        return "Not installed";
    }

    function providerLabel(id): string {
        if (id === "auto")
            return "Auto";
        for (let i = 0; i < providerCatalog.length; i++) {
            if (providerCatalog[i].id === id)
                return providerCatalog[i].label;
        }
        return id || "Unknown";
    }

    readonly property string configuredProvider: Config.Preferences.ai.provider || "auto"

    readonly property string effectiveProvider: {
        // Explicit references so QML tracks changes when detection finishes.
        const _r = ollamaRunning;
        const _m = ollamaModels.length;
        const _c = detectedClis.length;
        const _k = apiKeysConfigured;
        const _u = Config.Preferences.ai.customBaseUrl;
        void(_r); void(_m); void(_c); void(_k); void(_u);

        if (configuredProvider !== "auto")
            return configuredProvider;

        const priority = [
            "ollama",
            "gemini_api",
            "openrouter",
            "openai",
            "anthropic",
            "custom",
            "agy",
            "claude",
            "gemini_cli",
            "codex",
            "opencode"
        ];
        for (let i = 0; i < priority.length; i++) {
            if (isProviderAvailable(priority[i]))
                return priority[i];
        }
        return "";
    }

    readonly property string activeDisplayLabel: {
        if (!effectiveProvider)
            return "No backend ready";
        const base = providerLabel(effectiveProvider);
        const mdl = activeModelName;
        return mdl ? (base + " · " + mdl) : base;
    }

    readonly property string activeModelName: {
        const chosen = String(Config.Preferences.ai.model || "").trim();
        if (chosen)
            return chosen;
        if (effectiveProvider === "ollama")
            return ollamaModels.length > 0 ? ollamaModels[0] : "";
        const defaults = defaultApiModels[effectiveProvider];
        return defaults && defaults.length > 0 ? defaults[0] : "";
    }

    readonly property var providers: {
        const _r = ollamaRunning;
        const _m = ollamaModels.length;
        const _c = detectedClis.length;
        const _k = apiKeysConfigured;
        const _u = Config.Preferences.ai.customBaseUrl;
        void(_r); void(_m); void(_c); void(_k); void(_u);

        return providerCatalog.map(entry => ({
            id: entry.id,
            label: entry.label,
            kind: entry.kind,
            available: isProviderAvailable(entry.id),
            detail: providerDetail(entry.id)
        }));
    }

    readonly property var quickProviders: {
        const list = [{
            id: "auto",
            label: effectiveProvider && configuredProvider === "auto"
                ? ("Auto (" + providerLabel(effectiveProvider) + ")")
                : "Auto",
            available: Boolean(effectiveProvider)
        }];
        for (let i = 0; i < providers.length; i++) {
            const p = providers[i];
            if (p.available || p.id === configuredProvider) {
                list.push({
                    id: p.id,
                    label: p.available ? p.label : (p.label + " (unavailable)"),
                    available: p.available
                });
            }
        }
        return list;
    }

    function suggestedModelsFor(providerId) {
        if (providerId === "ollama")
            return ollamaModels;
        const cli = cliInfo(providerId);
        if (cli && Array.isArray(cli.models) && cli.models.length > 0)
            return cli.models;
        return defaultApiModels[providerId] || [];
    }

    function selectProvider(providerId): void {
        if (!providerId || Config.Preferences.ai.provider === providerId)
            return;
        Config.Preferences.ai.provider = providerId;
        cliSessionId = "";
        lastError = "";
        lastErrorInBubble = false;

        // Clear incompatible model overrides when switching backends.
        const currentModel = String(Config.Preferences.ai.model || "").trim();
        if (currentModel) {
            const nextSuggestions = suggestedModelsFor(
                providerId === "auto" ? effectiveProvider : providerId
            );
            if (nextSuggestions.length === 0 || nextSuggestions.indexOf(currentModel) < 0)
                Config.Preferences.ai.model = "";
        }
    }

    function selectModel(modelName): void {
        const trimmed = String(modelName || "").trim();
        if (Config.Preferences.ai.model !== trimmed) {
            Config.Preferences.ai.model = trimmed;
            cliSessionId = "";
        }
    }

    function refreshDetection(): void {
        if (detectProcess.running)
            return;
        detecting = true;
        detectBuffer = "";
        const url = String(Config.Preferences.ai.ollamaUrl || "http://127.0.0.1:11434").trim();
        detectProcess.command = ["python3", helperScript, "detect", "--ollama-url", url];
        detectProcess.running = true;
    }

    function saveApiKey(providerId, keyValue): void {
        if (secretProcess.running)
            return;
        savingSecret = true;
        secretNotice = "";
        pendingSecretPayload = JSON.stringify({
            provider: String(providerId || ""),
            key: String(keyValue || "").trim()
        });
        secretProcess.command = ["python3", helperScript, "set-secret"];
        secretProcess.running = true;
    }

    function latestClipboardText(): string {
        const entries = ClipboardHistory.entries || [];
        for (let i = 0; i < entries.length; i++) {
            if (entries[i] && entries[i].kind !== "image" && entries[i].text)
                return String(entries[i].text);
        }
        return "";
    }

    function copyText(text): void {
        if (typeof text === "string" && text.length > 0)
            Quickshell.clipboardText = text;
    }

    function openUrl(url): void {
        const trimmed = String(url || "").trim();
        if (!/^https?:\/\/\S+$/i.test(trimmed))
            return;
        Quickshell.execDetached(["xdg-open", trimmed]);
    }

    function formatNow(): string {
        const now = new Date();
        const hh = String(now.getHours()).padStart(2, "0");
        const mm = String(now.getMinutes()).padStart(2, "0");
        return hh + ":" + mm;
    }

    function trimHistory(): void {
        while (chatModel.count > maxMessages)
            chatModel.remove(0);
    }

    function startBackendTurn(): bool {
        const targetProvider = effectiveProvider;
        if (!targetProvider) {
            lastErrorInBubble = false;
            lastError = "No AI backend available. Start Ollama, install a CLI (agy/claude/codex/gemini/opencode), or add an API key in Settings → AI.";
            return false;
        }

        const history = [];
        for (let i = 0; i < chatModel.count; i++) {
            const item = chatModel.get(i);
            if (!item.error && item.content) {
                history.push({
                    role: item.role,
                    content: item.content
                });
            }
        }
        const boundedHistory = history.length > maxContextMessages
            ? history.slice(history.length - maxContextMessages)
            : history;

        const modelName = activeModelName;
        const badge = modelName
            ? (providerLabel(targetProvider) + " · " + modelName)
            : providerLabel(targetProvider);

        chatModel.append({
            role: "assistant",
            content: "",
            error: false,
            provider: badge,
            timestamp: formatNow()
        });
        trimHistory();
        activeAssistantIndex = chatModel.count - 1;
        streaming = true;

        pendingChatPayload = JSON.stringify({
            provider: targetProvider,
            model: String(Config.Preferences.ai.model || "").trim(),
            systemPrompt: String(Config.Preferences.ai.systemPrompt || "").trim(),
            ollamaUrl: String(Config.Preferences.ai.ollamaUrl || "http://127.0.0.1:11434").trim(),
            customBaseUrl: String(Config.Preferences.ai.customBaseUrl || "").trim(),
            cliSessionId: cliSessionId,
            messages: boundedHistory
        });

        chatProcess.command = ["python3", helperScript, "chat"];
        chatProcess.running = true;
        return true;
    }

    function regenerateLast(): bool {
        if (streaming || chatModel.count < 2)
            return false;
        const last = chatModel.get(chatModel.count - 1);
        if (last.role !== "assistant")
            return false;
        chatModel.remove(chatModel.count - 1);
        // Reset CLI session so the regenerated turn does not include the discarded reply.
        cliSessionId = "";
        lastError = "";
        lastErrorInBubble = false;
        return startBackendTurn();
    }

    function clearConversation(): void {
        if (streaming)
            stopGeneration();
        chatModel.clear();
        cliSessionId = "";
        lastError = "";
        lastErrorInBubble = false;
        activeAssistantIndex = -1;
    }

    function stopGeneration(): void {
        if (!chatProcess.running) {
            streaming = false;
            return;
        }
        chatProcess.running = false;
        streaming = false;
        if (activeAssistantIndex >= 0 && activeAssistantIndex < chatModel.count) {
            const existing = chatModel.get(activeAssistantIndex).content;
            if (!existing)
                chatModel.setProperty(activeAssistantIndex, "content", "(Stopped)");
        }
        activeAssistantIndex = -1;
    }

    function sendMessage(rawText): bool {
        const text = String(rawText || "").trim();
        if (!text || streaming)
            return false;

        if (!effectiveProvider) {
            lastErrorInBubble = false;
            lastError = "No AI backend available. Start Ollama, install a CLI (agy/claude/codex/gemini/opencode), or add an API key in Settings → AI.";
            return false;
        }

        lastError = "";
        lastErrorInBubble = false;
        chatModel.append({
            role: "user",
            content: text,
            error: false,
            provider: "",
            timestamp: formatNow()
        });
        trimHistory();
        return startBackendTurn();
    }

    function handleChatEvent(line): void {
        const trimmed = String(line || "").trim();
        if (!trimmed)
            return;
        let ev;
        try {
            ev = JSON.parse(trimmed);
        } catch (err) {
            return;
        }
        if (!ev || typeof ev !== "object")
            return;

        if (ev.type === "session" && ev.id) {
            cliSessionId = String(ev.id);
            return;
        }

        if (activeAssistantIndex < 0 || activeAssistantIndex >= chatModel.count)
            return;

        if (ev.type === "delta" && typeof ev.text === "string") {
            const prev = chatModel.get(activeAssistantIndex).content || "";
            chatModel.setProperty(activeAssistantIndex, "content", prev + ev.text);
        } else if (ev.type === "replace" && typeof ev.text === "string") {
            chatModel.setProperty(activeAssistantIndex, "content", ev.text);
        } else if (ev.type === "error") {
            const msg = String(ev.message || "Request failed.");
            lastErrorInBubble = true;
            lastError = msg;
            chatModel.setProperty(activeAssistantIndex, "content", msg);
            chatModel.setProperty(activeAssistantIndex, "error", true);
            streaming = false;
            activeAssistantIndex = -1;
        } else if (ev.type === "done") {
            const cur = chatModel.get(activeAssistantIndex).content || "";
            if (!cur.trim()) {
                chatModel.setProperty(activeAssistantIndex, "content", "(Empty response)");
                chatModel.setProperty(activeAssistantIndex, "error", true);
            }
            streaming = false;
            activeAssistantIndex = -1;
        }
    }

    ListModel {
        id: chatModel
    }

    Process {
        id: detectProcess
        stdout: SplitParser {
            onRead: data => root.detectBuffer += data
        }
        onExited: exitCode => {
            root.detecting = false;
            root.detectedOnce = true;
            if (exitCode !== 0 || !root.detectBuffer.trim())
                return;
            try {
                const parsed = JSON.parse(root.detectBuffer.trim());
                root.ollamaRunning = Boolean(parsed.ollama?.running);
                root.ollamaModels = Array.isArray(parsed.ollama?.models) ? parsed.ollama.models : [];
                root.detectedClis = Array.isArray(parsed.clis) ? parsed.clis : [];
                root.apiKeysConfigured = parsed.apiKeys || root.apiKeysConfigured;
            } catch (err) {
                console.warn("AiChat: failed to parse detect output:", err);
            }
        }
    }

    Process {
        id: secretProcess
        stdinEnabled: true
        property string responseBuffer: ""

        onStarted: {
            responseBuffer = "";
            secretProcess.write(root.pendingSecretPayload + "\n");
            root.pendingSecretPayload = "";
        }
        stdout: SplitParser {
            onRead: data => secretProcess.responseBuffer += data
        }
        onExited: exitCode => {
            root.savingSecret = false;
            try {
                const res = JSON.parse(secretProcess.responseBuffer.trim());
                if (res && res.ok) {
                    root.secretNotice = res.hasKey
                        ? (root.providerLabel(res.provider) + " API key saved.")
                        : (root.providerLabel(res.provider) + " API key cleared.");
                    root.refreshDetection();
                    return;
                }
                root.secretNotice = res?.error || "Failed to save API key.";
            } catch (err) {
                root.secretNotice = exitCode === 0 ? "API key updated." : "Failed to save API key.";
                root.refreshDetection();
            }
        }
    }

    Process {
        id: chatProcess
        stdinEnabled: true

        onStarted: {
            chatProcess.write(root.pendingChatPayload + "\n");
            root.pendingChatPayload = "";
        }
        stdout: SplitParser {
            onRead: line => root.handleChatEvent(line)
        }
        stderr: SplitParser {
            onRead: line => {
                if (line && line.trim())
                    console.warn("AiChat stderr:", line.trim());
            }
        }
        onExited: exitCode => {
            if (!root.streaming)
                return;
            root.streaming = false;
            if (root.activeAssistantIndex >= 0 && root.activeAssistantIndex < chatModel.count) {
                const cur = chatModel.get(root.activeAssistantIndex).content || "";
                if (!cur.trim()) {
                    const msg = exitCode === 0
                        ? "(Empty response)"
                        : ("Backend exited with code " + exitCode + ".");
                    chatModel.setProperty(root.activeAssistantIndex, "content", msg);
                    chatModel.setProperty(root.activeAssistantIndex, "error", true);
                    root.lastErrorInBubble = true;
                    root.lastError = msg;
                }
            }
            root.activeAssistantIndex = -1;
        }
    }
}
