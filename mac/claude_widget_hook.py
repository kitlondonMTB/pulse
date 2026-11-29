#!/usr/bin/env python3
"""Claude Code hook -> writes claude-status.json for the iPhone widget.

Runs on every Claude Code hook event (and as the status line, with --statusline).
Keeps a small state file on this Mac and copies a widget-friendly JSON into
iCloud Drive so the Scriptable widget on the iPhone can read it.
Never blocks Claude: every error is swallowed and nothing is printed for hooks.
"""
import fcntl
import json
import os
import sys
import time
from datetime import datetime

HOME = os.path.expanduser("~")
STATE_DIR = os.path.join(HOME, ".claude-widget")
STATE_FILE = os.path.join(STATE_DIR, "state.json")
LOCK_FILE = os.path.join(STATE_DIR, ".lock")
MOBILE_DOCS = os.path.join(HOME, "Library", "Mobile Documents")
OUTPUTS = [
    # Read by the status server for the iPhone app
    os.path.join(STATE_DIR, "status.json"),
    # Scriptable's own iCloud folder (exists once Scriptable is installed on a device using this Apple ID)
    os.path.join(MOBILE_DOCS, "iCloud~dk~simonbs~Scriptable", "Documents", "claude-status.json"),
    # Plain iCloud Drive fallback: iCloud Drive/ClaudeWidget/claude-status.json
    os.path.join(MOBILE_DOCS, "com~apple~CloudDocs", "ClaudeWidget", "claude-status.json"),
]
MAX_STEPS = 8
STALE_SECONDS = 12 * 3600


def now():
    return time.time()


def short(text, n=90):
    text = " ".join(str(text or "").split())
    return text if len(text) <= n else text[: n - 1] + "…"


def base(path):
    p = str(path or "").strip().rstrip("/")
    return os.path.basename(p) or p


def describe_tool(name, inp):
    inp = inp if isinstance(inp, dict) else {}
    if name == "Bash":
        return "Running: " + short(inp.get("description") or inp.get("command"), 60), "command"
    if name in ("Edit", "MultiEdit", "NotebookEdit"):
        return "Editing " + base(inp.get("file_path") or inp.get("notebook_path")), "edit"
    if name == "Write":
        return "Writing " + base(inp.get("file_path")), "edit"
    if name == "Read":
        return "Reading " + base(inp.get("file_path")), "read"
    if name in ("Grep", "Glob"):
        return "Searching for " + short(inp.get("pattern"), 40), "read"
    if name == "WebSearch":
        return "Searching the web: " + short(inp.get("query"), 50), "web"
    if name == "WebFetch":
        return "Reading web page", "web"
    if name in ("Task", "Agent"):
        return "Subagent: " + short(inp.get("description") or inp.get("prompt"), 50), "agent"
    if name.startswith("mcp__"):
        parts = name.split("__")
        tool = parts[-1].replace("_", " ")
        return "Using " + short(tool, 50), "other"
    return "Using " + name, "other"


def load_state():
    try:
        with open(STATE_FILE) as f:
            return json.load(f)
    except Exception:
        return {"sessions": {}, "daily": {}, "limits": {}}


def save_atomic(path, data):
    tmp = path + ".tmp"
    with open(tmp, "w") as f:
        json.dump(data, f, indent=1)
    os.replace(tmp, path)


def scan_transcript(sess, path):
    """Incrementally read new transcript lines and add token usage."""
    if not path or not os.path.exists(path):
        return {}
    added = {}
    offset = sess.get("t_offset", 0)
    if offset > os.path.getsize(path):
        offset = 0
    seen = sess.get("t_seen", [])
    with open(path, "rb") as f:
        f.seek(offset)
        chunk = f.read()
    end = chunk.rfind(b"\n")
    if end < 0:
        return {}
    for raw in chunk[: end + 1].splitlines():
        try:
            row = json.loads(raw)
        except Exception:
            continue
        if row.get("type") != "assistant":
            continue
        msg = row.get("message") or {}
        usage = msg.get("usage")
        mid = msg.get("id")
        if not usage or mid in seen:
            continue
        seen.append(mid)
        fresh = (usage.get("input_tokens") or 0) + (usage.get("cache_creation_input_tokens") or 0)
        cache = usage.get("cache_read_input_tokens") or 0
        out = usage.get("output_tokens") or 0
        sess["tok_in"] = sess.get("tok_in", 0) + fresh
        sess["tok_out"] = sess.get("tok_out", 0) + out
        sess["tok_cache"] = sess.get("tok_cache", 0) + cache
        sess["context_used"] = fresh + cache + out
        if msg.get("model"):
            sess["model"] = msg["model"]
        try:
            day = datetime.fromisoformat(row["timestamp"].replace("Z", "+00:00")).astimezone().strftime("%Y-%m-%d")
        except Exception:
            day = datetime.now().strftime("%Y-%m-%d")
        d = added.setdefault(day, {"in": 0, "out": 0, "cache": 0})
        d["in"] += fresh
        d["out"] += out
        d["cache"] += cache
    sess["t_offset"] = offset + end + 1
    sess["t_seen"] = seen[-60:]
    return added


def new_session(sid, ev):
    return {
        "id": sid,
        "project": base(ev.get("cwd")) or "Claude",
        "status": "idle",
        "activity": "Ready",
        "session_started": now(),
        "updated": now(),
        "steps": [],
        "counts": {},
    }


def handle_hook(state, ev):
    sid = ev.get("session_id") or "unknown"
    name = ev.get("hook_event_name") or ""
    sessions = state.setdefault("sessions", {})
    sess = sessions.get(sid) or new_session(sid, ev)
    sessions[sid] = sess
    if ev.get("cwd"):
        sess["project"] = base(ev["cwd"])
    sess["updated"] = now()

    pending_task = False
    if name == "SessionStart":
        sess.update(status="idle", activity="Session started")
    elif name == "UserPromptSubmit":
        sess.update(
            status="working",
            activity="Thinking…",
            prompt=short(ev.get("prompt"), 220),
            task_started=now(),
            task_ended=None,
            task_tok_start=sess.get("tok_in", 0) + sess.get("tok_out", 0),
            permission=None,
            steps=[],
            counts={},
        )
    elif name == "PreToolUse":
        text, kind = describe_tool(ev.get("tool_name") or "", ev.get("tool_input"))
        sess.update(status="working", activity=text)
        if not sess.get("task_started"):
            sess["task_started"] = now()
        counts = sess.setdefault("counts", {})
        counts[kind] = counts.get(kind, 0) + 1
        steps = sess.setdefault("steps", [])
        steps.append(text)
        del steps[:-MAX_STEPS]
    elif name == "PermissionRequest":
        text, _ = describe_tool(ev.get("tool_name") or "", ev.get("tool_input"))
        sess.update(status="permission", permission=text)
    elif name == "PostToolUse":
        if sess.get("status") == "permission":
            sess["status"] = "working"
        sess["permission"] = None
    elif name == "Notification":
        msg = ev.get("message") or ""
        ntype = ev.get("notification_type") or ""
        if ntype == "permission_prompt" or "permission" in msg.lower():
            sess["status"] = "permission"
            if not sess.get("permission"):
                sess["permission"] = short(msg, 80)
        elif ntype == "idle_prompt" or "waiting for your input" in msg.lower():
            sess.update(status="waiting", activity="Waiting for your reply")
    elif name == "Stop":
        was_running = sess.get("task_started") and not sess.get("task_ended")
        sess.update(status="idle", activity="Finished", permission=None, task_ended=now())
        pending_task = bool(was_running)
    elif name == "SessionEnd":
        sessions.pop(sid, None)
        return

    added = scan_transcript(sess, ev.get("transcript_path"))
    daily = state.setdefault("daily", {})
    for day, d in added.items():
        tot = daily.setdefault(day, {"in": 0, "out": 0, "cache": 0})
        for k in d:
            tot[k] = tot.get(k, 0) + d[k]

    if name == "Stop" and pending_task:
        c = sess.get("counts", {})
        secs = sess["task_ended"] - sess["task_started"]
        tokens = sess.get("tok_in", 0) + sess.get("tok_out", 0) - sess.get("task_tok_start", 0)
        tasks = state.setdefault("tasks", [])
        tasks.append({
            "project": sess.get("project"),
            "prompt": sess.get("prompt"),
            "started": sess["task_started"],
            "ended": sess["task_ended"],
            "edits": c.get("edit", 0),
            "commands": c.get("command", 0),
            "reads": c.get("read", 0),
            "tokens": max(0, tokens),
        })
        del tasks[:-40]
        tot = daily.setdefault(datetime.now().strftime("%Y-%m-%d"), {"in": 0, "out": 0, "cache": 0})
        tot["tasks"] = tot.get("tasks", 0) + 1
        tot["edits"] = tot.get("edits", 0) + c.get("edit", 0)
        tot["commands"] = tot.get("commands", 0) + c.get("command", 0)
        tot["seconds"] = tot.get("seconds", 0) + secs


def handle_statusline(state, data):
    sid = data.get("session_id")
    cw = data.get("context_window") or {}
    if sid and sid in state.get("sessions", {}):
        sess = state["sessions"][sid]
        if cw.get("context_window_size"):
            sess["context_max"] = cw["context_window_size"]
        model = (data.get("model") or {}).get("display_name")
        if model:
            sess["model_name"] = model
    rl = data.get("rate_limits") or {}
    if rl:
        lim = {}
        for key in ("five_hour", "seven_day"):
            v = rl.get(key) or {}
            if "used_percentage" in v:
                lim[key] = {"used": v.get("used_percentage"), "resets_at": v.get("resets_at")}
        if lim:
            lim["updated"] = now()
            state["limits"] = lim


def context_max(sess):
    if sess.get("context_max"):
        return sess["context_max"]
    model = str(sess.get("model", ""))
    return 1_000_000 if "1m" in model.lower() else 200_000


def build_output(state):
    t = now()
    sessions = state.get("sessions", {})
    for sid in [k for k, s in sessions.items() if t - s.get("updated", 0) > STALE_SECONDS]:
        sessions.pop(sid)
    rank = {"permission": 0, "working": 1, "waiting": 2, "idle": 3}
    ordered = sorted(sessions.values(), key=lambda s: (rank.get(s.get("status"), 4), -s.get("updated", 0)))
    out_sessions = []
    for s in ordered:
        cmax = context_max(s)
        used = s.get("context_used", 0)
        c = s.get("counts", {})
        bits = []
        for key, label in (("edit", "edit"), ("command", "command"), ("read", "read"), ("web", "web lookup"), ("agent", "subagent")):
            n = c.get(key, 0)
            if n:
                bits.append("%d %s%s" % (n, label, "" if n == 1 else "s"))
        out_sessions.append({
            "id": s["id"][:8],
            "project": s.get("project"),
            "status": s.get("status"),
            "activity": s.get("activity"),
            "permission": s.get("permission"),
            "prompt": s.get("prompt"),
            "work_summary": ", ".join(bits),
            "steps": s.get("steps", [])[-6:],
            "task_started": s.get("task_started"),
            "task_ended": s.get("task_ended"),
            "session_started": s.get("session_started"),
            "updated": s.get("updated"),
            "model": s.get("model_name") or s.get("model"),
            "context_used": used,
            "context_max": cmax,
            "context_left_pct": max(0, round(100 - used * 100.0 / cmax)) if cmax else None,
            "tokens_out": s.get("tok_out", 0),
            "tokens_in": s.get("tok_in", 0),
        })
    today = state.get("daily", {}).get(datetime.now().strftime("%Y-%m-%d"), {"in": 0, "out": 0, "cache": 0})
    # keep 14 days of history
    daily = state.get("daily", {})
    for day in sorted(daily)[:-14]:
        daily.pop(day)
    history = [dict(date=day, **{k: daily[day].get(k, 0) for k in ("in", "out", "cache", "tasks", "edits", "commands", "seconds")})
               for day in sorted(daily)[-7:]]
    return {
        "version": 2,
        "history": history,
        "tasks": list(reversed(state.get("tasks", [])))[:25],
        "updated": t,
        "sessions": out_sessions,
        "active_count": sum(1 for s in out_sessions if s["status"] in ("working", "permission", "waiting")),
        "today": today,
        "limits": state.get("limits", {}),
    }


def main():
    statusline = "--statusline" in sys.argv
    try:
        data = json.load(sys.stdin)
    except Exception:
        data = {}
    try:
        os.makedirs(STATE_DIR, exist_ok=True)
        with open(LOCK_FILE, "w") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            state = load_state()
            if statusline:
                handle_statusline(state, data)
            else:
                handle_hook(state, data)
            out = build_output(state)
            save_atomic(STATE_FILE, state)
            for path in OUTPUTS:
                folder = os.path.dirname(path)
                # Only create our own ClaudeWidget folder; never create Scriptable's container.
                if folder.endswith("ClaudeWidget"):
                    os.makedirs(folder, exist_ok=True)
                if os.path.isdir(folder):
                    save_atomic(path, out)
    except Exception as e:
        try:
            with open(os.path.join(STATE_DIR, "error.log"), "a") as f:
                f.write("%s %s\n" % (datetime.now().isoformat(), e))
        except Exception:
            pass
    if statusline:
        model = (data.get("model") or {}).get("display_name") or "Claude"
        cw = data.get("context_window") or {}
        left = cw.get("remaining_percentage")
        line = model if left is None else "%s · %d%% context left" % (model, round(left))
        print(line)


if __name__ == "__main__":
    main()
