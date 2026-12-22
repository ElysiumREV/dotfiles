#!/usr/bin/env python3
"""Multi-backend AI chat helper for Quickshell's LeftSidebar.

Subcommands:
  detect [--ollama-url URL]
      Emits one JSON object describing Ollama status/models, installed CLIs,
      and which API providers have a saved key in XDG_DATA_HOME.
  set-secret
      Reads one JSON line from stdin: {"provider": "...", "key": "..."}
      Stores (or deletes when empty) the key in ~/.local/share/quickshell/ai_secrets.json
      with 0600 permissions (kept outside dotfiles and backups).
  chat
      Reads one JSON line from stdin with conversation/provider details and
      streams NDJSON events to stdout:
        {"type": "session", "id": "..."}
        {"type": "delta", "text": "..."}
        {"type": "replace", "text": "..."}
        {"type": "done"}
        {"type": "error", "message": "..."}
"""

import argparse
import json
import os
import shutil
import signal
import subprocess
import sys
import threading
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

ACTIVE_CHILD = None

CLI_SPECS = [
    ("agy", "Antigravity CLI", "agy"),
    ("claude", "Claude Code", "claude"),
    ("codex", "Codex CLI", "codex"),
    ("gemini_cli", "Gemini CLI", "gemini"),
    ("opencode", "OpenCode", "opencode"),
]

API_PROVIDERS = ("gemini_api", "openai", "openrouter", "anthropic", "custom")


def emit(event: dict) -> None:
    sys.stdout.write(json.dumps(event, ensure_ascii=False) + "\n")
    sys.stdout.flush()


def secrets_path() -> Path:
    data_home = os.environ.get("XDG_DATA_HOME") or os.path.join(
        os.path.expanduser("~"), ".local", "share"
    )
    return Path(data_home) / "quickshell" / "ai_secrets.json"


def load_secrets() -> dict:
    path = secrets_path()
    try:
        with path.open("r", encoding="utf-8") as fh:
            data = json.load(fh)
            return data if isinstance(data, dict) else {}
    except (FileNotFoundError, json.JSONDecodeError, OSError):
        return {}


def save_secrets(data: dict) -> None:
    path = secrets_path()
    path.parent.mkdir(parents=True, exist_ok=True)
    try:
        os.chmod(path.parent, 0o700)
    except OSError:
        pass
    tmp = path.with_suffix(".json.tmp")
    fd = os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as fh:
            json.dump(data, fh, indent=2, sort_keys=True)
            fh.write("\n")
        os.replace(tmp, path)
        try:
            os.chmod(path, 0o600)
        except OSError:
            pass
    except Exception:
        try:
            tmp.unlink(missing_ok=True)
        except OSError:
            pass
        raise


def extended_path() -> str:
    extra = [
        os.path.expanduser("~/.local/bin"),
        os.path.expanduser("~/.npm-global/bin"),
        "/usr/local/bin",
        "/usr/bin",
    ]
    current = os.environ.get("PATH", "")
    parts = [p for p in current.split(os.pathsep) if p]
    for candidate in extra:
        if candidate not in parts and os.path.isdir(candidate):
            parts.append(candidate)
    return os.pathsep.join(parts)


def find_cli(binary: str) -> str:
    return shutil.which(binary, path=extended_path()) or ""


def detect_ollama(base_url: str) -> dict:
    url = (base_url or "http://127.0.0.1:11434").rstrip("/")
    req = urllib.request.Request(f"{url}/api/tags", method="GET")
    try:
        with urllib.request.urlopen(req, timeout=1.2) as resp:
            body = json.loads(resp.read().decode("utf-8", errors="replace"))
            models = []
            for item in body.get("models") or []:
                name = item.get("name") or item.get("model")
                if name:
                    models.append(str(name))
            return {"running": True, "url": url, "models": models}
    except Exception:
        return {"running": False, "url": url, "models": []}


def detect_opencode_models(exe: str) -> list:
    if not exe:
        return []
    env = os.environ.copy()
    env["PATH"] = extended_path()
    env.setdefault("NO_COLOR", "1")
    env.setdefault("TERM", "dumb")
    try:
        res = subprocess.run(
            [exe, "models"],
            stdin=subprocess.DEVNULL,
            capture_output=True,
            text=True,
            timeout=5,
            cwd=os.path.expanduser("~"),
            env=env,
        )
        if res.returncode != 0:
            return []
        models = []
        seen = set()
        for raw in res.stdout.splitlines():
            line = raw.strip()
            if not line or " " in line or "/" not in line:
                continue
            if line not in seen:
                seen.add(line)
                models.append(line)
        # Put built-in opencode/* (free) models first, then other providers alphabetically.
        models.sort(key=lambda m: (0 if m.startswith("opencode/") else 1, m))
        return models
    except Exception:
        return []


def cmd_detect(ollama_url: str) -> int:
    secrets = load_secrets()
    clis = []
    for cid, label, binary in CLI_SPECS:
        found = find_cli(binary)
        models = detect_opencode_models(found) if cid == "opencode" and found else []
        clis.append(
            {
                "id": cid,
                "name": label,
                "binary": binary,
                "available": bool(found),
                "path": found,
                "models": models,
            }
        )

    api_keys = {
        pid: bool(str(secrets.get(pid, "")).strip()) for pid in API_PROVIDERS
    }
    emit(
        {
            "ollama": detect_ollama(ollama_url),
            "clis": clis,
            "apiKeys": api_keys,
        }
    )
    return 0


def cmd_set_secret() -> int:
    raw = sys.stdin.readline()
    if not raw.strip():
        emit({"ok": False, "error": "Missing payload"})
        return 1
    try:
        payload = json.loads(raw)
    except json.JSONDecodeError as exc:
        emit({"ok": False, "error": f"Invalid JSON: {exc}"})
        return 1

    provider = str(payload.get("provider") or "").strip()
    if provider not in API_PROVIDERS:
        emit({"ok": False, "error": f"Unknown API provider: {provider}"})
        return 1

    key = str(payload.get("key") or "").strip()
    secrets = load_secrets()
    if key:
        secrets[provider] = key
    else:
        secrets.pop(provider, None)
    save_secrets(secrets)
    emit({"ok": True, "provider": provider, "hasKey": bool(key)})
    return 0


def extract_http_error(exc: urllib.error.HTTPError) -> str:
    try:
        raw = exc.read().decode("utf-8", errors="replace").strip()
    except Exception:
        raw = ""
    if raw:
        try:
            obj = json.loads(raw)
            if isinstance(obj, dict):
                err = obj.get("error")
                if isinstance(err, dict) and err.get("message"):
                    return f"HTTP {exc.code}: {err['message']}"
                if isinstance(err, str) and err:
                    return f"HTTP {exc.code}: {err}"
                if obj.get("message"):
                    return f"HTTP {exc.code}: {obj['message']}"
        except json.JSONDecodeError:
            pass
        return f"HTTP {exc.code}: {raw[:240]}"
    return f"HTTP {exc.code}: {exc.reason}"


def build_openai_messages(messages: list, system_prompt: str) -> list:
    out = []
    if system_prompt:
        out.append({"role": "system", "content": system_prompt})
    for msg in messages:
        role = msg.get("role")
        content = str(msg.get("content") or "")
        if role in ("user", "assistant") and content:
            out.append({"role": role, "content": content})
    return out


def stream_ollama(payload: dict) -> None:
    url = (payload.get("ollamaUrl") or "http://127.0.0.1:11434").rstrip("/")
    model = str(payload.get("model") or "").strip()
    if not model:
        info = detect_ollama(url)
        if not info["running"]:
            emit({"type": "error", "message": f"Ollama is not reachable at {url}."})
            return
        if not info["models"]:
            emit({"type": "error", "message": "Ollama is running, but no local models are installed."})
            return
        model = info["models"][0]

    body = {
        "model": model,
        "messages": build_openai_messages(
            payload.get("messages") or [], str(payload.get("systemPrompt") or "").strip()
        ),
        "stream": True,
    }
    req = urllib.request.Request(
        f"{url}/api/chat",
        data=json.dumps(body).encode("utf-8"),
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=180) as resp:
        for raw_line in resp:
            line = raw_line.decode("utf-8", errors="replace").strip()
            if not line:
                continue
            try:
                obj = json.loads(line)
            except json.JSONDecodeError:
                continue
            if obj.get("error"):
                emit({"type": "error", "message": str(obj["error"])})
                return
            chunk = (obj.get("message") or {}).get("content") or ""
            if chunk:
                emit({"type": "delta", "text": chunk})
            if obj.get("done"):
                break
    emit({"type": "done"})


def stream_openai_compat(payload: dict, provider: str, api_key: str) -> None:
    if provider == "openai":
        base_url = "https://api.openai.com/v1"
        default_model = "gpt-4.1-mini"
    elif provider == "openrouter":
        base_url = "https://openrouter.ai/api/v1"
        default_model = "google/gemini-2.5-flash"
    else:
        base_url = str(payload.get("customBaseUrl") or "").strip().rstrip("/")
        default_model = ""
        if not base_url:
            emit(
                {
                    "type": "error",
                    "message": "Set a Custom Base URL in Settings → AI before using Custom API.",
                }
            )
            return

    if provider in ("openai", "openrouter") and not api_key:
        emit(
            {
                "type": "error",
                "message": f"No API key configured for {provider}. Add one in Settings → AI.",
            }
        )
        return

    model = str(payload.get("model") or "").strip() or default_model
    if not model:
        emit(
            {
                "type": "error",
                "message": "Specify a model name for Custom API in Settings → AI.",
            }
        )
        return

    endpoint = (
        base_url
        if base_url.endswith("/chat/completions")
        else f"{base_url}/chat/completions"
    )
    headers = {"Content-Type": "application/json"}
    if api_key:
        headers["Authorization"] = f"Bearer {api_key}"
    if provider == "openrouter":
        headers["HTTP-Referer"] = "https://quickshell.local"
        headers["X-Title"] = "Quickshell AI"

    body = {
        "model": model,
        "messages": build_openai_messages(
            payload.get("messages") or [], str(payload.get("systemPrompt") or "").strip()
        ),
        "stream": True,
    }
    req = urllib.request.Request(
        endpoint,
        data=json.dumps(body).encode("utf-8"),
        headers=headers,
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=180) as resp:
        for raw_line in resp:
            line = raw_line.decode("utf-8", errors="replace").strip()
            if not line or not line.startswith("data:"):
                continue
            data = line[5:].strip()
            if data == "[DONE]":
                break
            try:
                obj = json.loads(data)
            except json.JSONDecodeError:
                continue
            if obj.get("error"):
                err = obj["error"]
                msg = err.get("message") if isinstance(err, dict) else str(err)
                emit({"type": "error", "message": msg or "API error"})
                return
            choices = obj.get("choices") or []
            if choices:
                delta = choices[0].get("delta") or {}
                text = delta.get("content") or ""
                if text:
                    emit({"type": "delta", "text": text})
    emit({"type": "done"})


def stream_gemini_api(payload: dict, api_key: str) -> None:
    if not api_key:
        emit(
            {
                "type": "error",
                "message": "No Gemini API key configured. Add one in Settings → AI.",
            }
        )
        return
    model = str(payload.get("model") or "").strip() or "gemini-2.5-flash"
    encoded_model = urllib.parse.quote(model, safe="-_.")
    endpoint = (
        f"https://generativelanguage.googleapis.com/v1beta/models/"
        f"{encoded_model}:streamGenerateContent?alt=sse"
    )
    contents = []
    for msg in payload.get("messages") or []:
        role = msg.get("role")
        text = str(msg.get("content") or "")
        if not text:
            continue
        contents.append(
            {
                "role": "model" if role == "assistant" else "user",
                "parts": [{"text": text}],
            }
        )
    body = {"contents": contents}
    sys_prompt = str(payload.get("systemPrompt") or "").strip()
    if sys_prompt:
        body["systemInstruction"] = {"parts": [{"text": sys_prompt}]}

    req = urllib.request.Request(
        endpoint,
        data=json.dumps(body).encode("utf-8"),
        headers={
            "Content-Type": "application/json",
            "x-goog-api-key": api_key,
        },
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=180) as resp:
        for raw_line in resp:
            line = raw_line.decode("utf-8", errors="replace").strip()
            if not line or not line.startswith("data:"):
                continue
            data = line[5:].strip()
            if not data or data == "[DONE]":
                continue
            try:
                obj = json.loads(data)
            except json.JSONDecodeError:
                continue
            candidates = obj.get("candidates") or []
            if not candidates:
                continue
            parts = ((candidates[0].get("content") or {}).get("parts")) or []
            for part in parts:
                text = part.get("text") or ""
                if text:
                    emit({"type": "delta", "text": text})
    emit({"type": "done"})


def stream_anthropic(payload: dict, api_key: str) -> None:
    if not api_key:
        emit(
            {
                "type": "error",
                "message": "No Anthropic API key configured. Add one in Settings → AI.",
            }
        )
        return
    model = str(payload.get("model") or "").strip() or "claude-sonnet-4-5"
    msgs = []
    for msg in payload.get("messages") or []:
        role = msg.get("role")
        text = str(msg.get("content") or "")
        if role in ("user", "assistant") and text:
            msgs.append({"role": role, "content": text})
    body = {
        "model": model,
        "max_tokens": 4096,
        "stream": True,
        "messages": msgs,
    }
    sys_prompt = str(payload.get("systemPrompt") or "").strip()
    if sys_prompt:
        body["system"] = sys_prompt

    req = urllib.request.Request(
        "https://api.anthropic.com/v1/messages",
        data=json.dumps(body).encode("utf-8"),
        headers={
            "Content-Type": "application/json",
            "x-api-key": api_key,
            "anthropic-version": "2023-06-01",
        },
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=180) as resp:
        for raw_line in resp:
            line = raw_line.decode("utf-8", errors="replace").strip()
            if not line or not line.startswith("data:"):
                continue
            data = line[5:].strip()
            if not data:
                continue
            try:
                obj = json.loads(data)
            except json.JSONDecodeError:
                continue
            if obj.get("type") == "error":
                err = obj.get("error") or {}
                emit({"type": "error", "message": err.get("message") or "Anthropic API error"})
                return
            if obj.get("type") == "content_block_delta":
                delta = obj.get("delta") or {}
                text = delta.get("text") or ""
                if text:
                    emit({"type": "delta", "text": text})
    emit({"type": "done"})


def format_prompt_for_cli(messages: list, system_prompt: str, has_session: bool) -> str:
    clean = [
        m
        for m in messages
        if m.get("role") in ("user", "assistant") and str(m.get("content") or "").strip()
    ]
    if not clean:
        return ""
    if has_session:
        return str(clean[-1]["content"])

    if len(clean) == 1 and not system_prompt:
        return str(clean[0]["content"])

    parts = []
    if system_prompt:
        parts.append(f"System instructions:\n{system_prompt}")
    if len(clean) == 1:
        parts.append(str(clean[0]["content"]))
    else:
        history = []
        for msg in clean[:-1]:
            label = "User" if msg["role"] == "user" else "Assistant"
            history.append(f"{label}: {msg['content']}")
        parts.append("Conversation so far:\n" + "\n\n".join(history))
        parts.append(f"User: {clean[-1]['content']}")
    return "\n\n".join(parts)


def extract_content_blocks(content) -> str:
    if isinstance(content, str):
        return content
    if isinstance(content, list):
        chunks = []
        for block in content:
            if isinstance(block, dict) and block.get("type") == "text":
                chunks.append(str(block.get("text") or ""))
        return "".join(chunks)
    return ""


def stream_cli(payload: dict, provider: str) -> None:
    global ACTIVE_CHILD
    binary_map = {
        "agy": "agy",
        "claude": "claude",
        "codex": "codex",
        "gemini_cli": "gemini",
        "opencode": "opencode",
    }
    binary = binary_map[provider]
    exe = find_cli(binary)
    if not exe:
        emit({"type": "error", "message": f"CLI '{binary}' is not installed or not in PATH."})
        return

    model = str(payload.get("model") or "").strip()
    cli_session = str(payload.get("cliSessionId") or "").strip()
    messages = payload.get("messages") or []
    system_prompt = str(payload.get("systemPrompt") or "").strip()

    supports_session = provider in ("agy", "claude", "opencode")
    prompt = format_prompt_for_cli(
        messages, system_prompt, has_session=bool(supports_session and cli_session)
    )
    if not prompt:
        emit({"type": "error", "message": "Empty prompt."})
        return

    stream_json = False
    if provider == "agy":
        cmd = [exe, "--output-format", "stream-json", "--disable-slash-commands"]
        if model:
            cmd += ["--model", model]
        if cli_session:
            cmd += ["--conversation", cli_session]
        cmd.append(f"-p={prompt}")
        stream_json = True
    elif provider == "claude":
        cmd = [exe, "--output-format", "stream-json", "--verbose"]
        if model:
            cmd += ["--model", model]
        if cli_session:
            cmd += ["--resume", cli_session]
        cmd += ["-p", prompt]
        stream_json = True
    elif provider == "gemini_cli":
        cmd = [exe, "-p", prompt, "--output-format", "stream-json"]
        if model:
            cmd += ["--model", model]
        stream_json = True
    elif provider == "codex":
        cmd = [exe, "exec"]
        if model:
            cmd += ["-m", model]
        cmd.append(prompt)
    else:  # opencode
        cmd = [exe, "run", "--format", "json", "--archived"]
        if model:
            cmd += ["-m", model]
        if cli_session:
            cmd += ["--session", cli_session]
        cmd.append(prompt)
        stream_json = True

    env = os.environ.copy()
    env["PATH"] = extended_path()
    env.setdefault("NO_COLOR", "1")
    env.setdefault("TERM", "dumb")

    proc = subprocess.Popen(
        cmd,
        stdin=subprocess.DEVNULL,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
        bufsize=1,
        cwd=os.path.expanduser("~"),
        env=env,
    )
    ACTIVE_CHILD = proc

    # Drain stderr concurrently so verbose CLIs cannot deadlock on the pipe buffer.
    stderr_chunks = []
    stderr_bytes = 0
    stderr_cap = 65536

    def drain_stderr() -> None:
        nonlocal stderr_bytes
        if proc.stderr is None:
            return
        try:
            for chunk in proc.stderr:
                if stderr_bytes < stderr_cap:
                    stderr_chunks.append(chunk)
                    stderr_bytes += len(chunk)
        except Exception:
            pass

    stderr_thread = threading.Thread(target=drain_stderr, daemon=True)
    stderr_thread.start()

    emitted_any = False
    last_assistant_text = ""
    opencode_part_texts = {}

    try:
        assert proc.stdout is not None
        for raw_line in proc.stdout:
            if not stream_json:
                if raw_line:
                    emitted_any = True
                    emit({"type": "delta", "text": raw_line})
                continue

            line = raw_line.strip()
            if not line:
                continue
            try:
                obj = json.loads(line)
            except json.JSONDecodeError:
                emitted_any = True
                emit({"type": "delta", "text": raw_line})
                continue

            if not isinstance(obj, dict):
                continue

            step_upd = obj.get("step_update") if isinstance(obj.get("step_update"), dict) else {}
            res_obj = obj.get("result") if isinstance(obj.get("result"), dict) else {}
            sid = (
                obj.get("session_id")
                or obj.get("conversation_id")
                or obj.get("conversationId")
                or obj.get("sessionId")
                or obj.get("sessionID")
                or step_upd.get("conversation_id")
                or res_obj.get("conversation_id")
            )
            if sid and supports_session:
                emit({"type": "session", "id": str(sid)})

            # Antigravity CLI (agy) stream-json schema: {"event": "init"|"step_update"|"result", ...}
            agy_event = str(obj.get("event") or "")
            if agy_event == "step_update" and isinstance(obj.get("step_update"), dict):
                su = obj["step_update"]
                if su.get("step_type") == "agent_response":
                    delta_text = su.get("text_delta")
                    if isinstance(delta_text, str) and delta_text:
                        emitted_any = True
                        last_assistant_text += delta_text
                        emit({"type": "delta", "text": delta_text})
                continue

            if agy_event == "result" and isinstance(obj.get("result"), dict):
                res = obj["result"]
                status = str(res.get("status") or "").upper()
                if status and status != "SUCCESS":
                    err_msg = str(res.get("error") or res.get("message") or f"Antigravity CLI failed ({status}).")
                    emit({"type": "error", "message": err_msg})
                    return
                res_text = res.get("response")
                if isinstance(res_text, str) and res_text and not emitted_any:
                    emitted_any = True
                    emit({"type": "replace", "text": res_text})
                continue

            if agy_event == "error":
                err = obj.get("error") or obj.get("message") or "Antigravity CLI error"
                if isinstance(err, dict):
                    err = err.get("message") or str(err)
                emit({"type": "error", "message": str(err)})
                return

            ev_type = str(obj.get("type") or "")

            # Stream event wrapper (Anthropic / Claude / Agy style)
            if ev_type == "stream_event" and isinstance(obj.get("event"), dict):
                inner = obj["event"]
                if inner.get("type") == "content_block_delta":
                    text = (inner.get("delta") or {}).get("text") or ""
                    if text:
                        emitted_any = True
                        last_assistant_text += text
                        emit({"type": "delta", "text": text})
                continue

            if ev_type == "content_block_delta":
                text = (obj.get("delta") or {}).get("text") or ""
                if text:
                    emitted_any = True
                    last_assistant_text += text
                    emit({"type": "delta", "text": text})
                continue

            # Gemini CLI stream-json message chunks
            if ev_type == "message" and obj.get("role") == "assistant":
                text = extract_content_blocks(obj.get("content"))
                if text:
                    emitted_any = True
                    if obj.get("delta"):
                        last_assistant_text += text
                        emit({"type": "delta", "text": text})
                    else:
                        last_assistant_text = text
                        emit({"type": "replace", "text": text})
                continue

            # Claude / Agy assistant turn messages
            if ev_type == "assistant":
                msg = obj.get("message") or obj
                text = extract_content_blocks(msg.get("content"))
                if text:
                    emitted_any = True
                    if text.startswith(last_assistant_text) and len(text) > len(last_assistant_text):
                        delta = text[len(last_assistant_text):]
                        last_assistant_text = text
                        emit({"type": "delta", "text": delta})
                    elif text != last_assistant_text:
                        last_assistant_text = text
                        emit({"type": "replace", "text": text})
                continue

            # Direct text/delta events (including OpenCode --format json part.text)
            if ev_type in ("text", "delta", "assistant_delta"):
                part = obj.get("part") if isinstance(obj.get("part"), dict) else None
                if part is not None:
                    part_delta = part.get("delta")
                    if isinstance(part_delta, str) and part_delta:
                        emitted_any = True
                        last_assistant_text += part_delta
                        emit({"type": "delta", "text": part_delta})
                        continue
                    part_text = part.get("text")
                    if isinstance(part_text, str) and part_text:
                        part_id = str(part.get("id") or "default")
                        prev_part = opencode_part_texts.get(part_id, "")
                        if part_text.startswith(prev_part):
                            delta = part_text[len(prev_part):]
                        else:
                            delta = part_text
                        opencode_part_texts[part_id] = part_text
                        if delta:
                            emitted_any = True
                            last_assistant_text += delta
                            emit({"type": "delta", "text": delta})
                        continue
                text = str(obj.get("text") or obj.get("delta") or obj.get("content") or "")
                if text:
                    emitted_any = True
                    last_assistant_text += text
                    emit({"type": "delta", "text": text})
                continue

            # Final result fallback if no incremental text was emitted
            if ev_type == "result":
                if obj.get("is_error"):
                    err_text = str(obj.get("result") or obj.get("error") or "CLI returned an error.")
                    emit({"type": "error", "message": err_text})
                    return
                res_text = obj.get("result")
                if isinstance(res_text, str) and res_text and not emitted_any:
                    emitted_any = True
                    emit({"type": "replace", "text": res_text})
                continue

            if ev_type == "error":
                err = obj.get("error") or obj.get("message") or "CLI error"
                if isinstance(err, dict):
                    err = err.get("message") or str(err)
                emit({"type": "error", "message": str(err)})
                return

        ret = proc.wait()
        stderr_thread.join(timeout=1.0)
        stderr_text = "".join(stderr_chunks).strip()
        if ret != 0 and not emitted_any:
            msg = stderr_text.splitlines()[-1] if stderr_text else f"{binary} exited with status {ret}."
            emit({"type": "error", "message": msg})
            return
        emit({"type": "done"})
    finally:
        ACTIVE_CHILD = None
        if proc.poll() is None:
            try:
                proc.terminate()
                proc.wait(timeout=2.0)
            except Exception:
                try:
                    proc.kill()
                    proc.wait(timeout=2.0)
                except Exception:
                    pass
        for stream in (proc.stdout, proc.stderr):
            if stream is not None:
                try:
                    stream.close()
                except Exception:
                    pass
        stderr_thread.join(timeout=0.5)


def cmd_chat() -> int:
    raw = sys.stdin.readline()
    if not raw.strip():
        emit({"type": "error", "message": "Empty request payload."})
        return 1
    try:
        payload = json.loads(raw)
    except json.JSONDecodeError as exc:
        emit({"type": "error", "message": f"Invalid JSON payload: {exc}"})
        return 1

    provider = str(payload.get("provider") or "").strip()
    secrets = load_secrets()

    try:
        if provider == "ollama":
            stream_ollama(payload)
        elif provider == "gemini_api":
            stream_gemini_api(payload, str(secrets.get("gemini_api", "")).strip())
        elif provider in ("openai", "openrouter", "custom"):
            stream_openai_compat(payload, provider, str(secrets.get(provider, "")).strip())
        elif provider == "anthropic":
            stream_anthropic(payload, str(secrets.get("anthropic", "")).strip())
        elif provider in ("agy", "claude", "codex", "gemini_cli", "opencode"):
            stream_cli(payload, provider)
        else:
            emit({"type": "error", "message": f"Unsupported provider: {provider}"})
            return 1
    except urllib.error.HTTPError as exc:
        emit({"type": "error", "message": extract_http_error(exc)})
        return 1
    except urllib.error.URLError as exc:
        emit({"type": "error", "message": f"Connection failed: {exc.reason}"})
        return 1
    except Exception as exc:
        emit({"type": "error", "message": str(exc)})
        return 1
    return 0


def handle_signal(_signum, _frame) -> None:
    if ACTIVE_CHILD is not None and ACTIVE_CHILD.poll() is None:
        try:
            ACTIVE_CHILD.terminate()
        except OSError:
            pass
    sys.exit(0)


def main() -> int:
    signal.signal(signal.SIGTERM, handle_signal)
    signal.signal(signal.SIGINT, handle_signal)

    parser = argparse.ArgumentParser(description="Quickshell multi-backend AI helper")
    sub = parser.add_subparsers(dest="cmd", required=True)

    p_detect = sub.add_parser("detect")
    p_detect.add_argument("--ollama-url", default="http://127.0.0.1:11434")

    sub.add_parser("set-secret")
    sub.add_parser("chat")

    args = parser.parse_args()
    if args.cmd == "detect":
        return cmd_detect(args.ollama_url)
    if args.cmd == "set-secret":
        return cmd_set_secret()
    if args.cmd == "chat":
        return cmd_chat()
    return 1


if __name__ == "__main__":
    sys.exit(main())
