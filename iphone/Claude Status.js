// Variables used by Scriptable.
// These must be at the very top of the file. Do not edit.
// icon-color: deep-brown; icon-glyph: robot;

// ─────────────────────────────────────────────────────────────
// Claude Status widget for Scriptable (iPhone home screen)
//
// Sizes:   Small (2×2) · Medium (2×4) · Large (4×4)
// Tall:    stack two Small widgets on top of each other and set
//          their Parameter to  top  and  bottom  (= a tall 4×2 widget)
// Lock screen: rectangular size shows a one-line status
// Demo:    set Parameter to  demo  to see sample data
// ─────────────────────────────────────────────────────────────

const FILE_NAME = "claude-status.json"
const BOOKMARK = "ClaudeWidget" // optional: bookmark to iCloud Drive/ClaudeWidget

const C = {
  bg: Color.dynamic(new Color("#F7F4EE"), new Color("#1C1917")),
  card: Color.dynamic(new Color("#EDE8DF"), new Color("#292524")),
  text: Color.dynamic(new Color("#1C1917"), new Color("#F5F5F4")),
  dim: Color.dynamic(new Color("#78716C"), new Color("#A8A29E")),
  track: Color.dynamic(new Color("#DDD6CA"), new Color("#3A3532")),
  accent: new Color("#D97757"),
  working: new Color("#D97757"),
  permission: new Color("#FF453A"),
  waiting: new Color("#0A84FF"),
  idle: new Color("#30D158"),
  offline: new Color("#8E8E93"),
}

const STATUS = {
  working: { label: "Working", symbol: "bolt.fill" },
  permission: { label: "Needs permission", symbol: "hand.raised.fill" },
  waiting: { label: "Waiting for you", symbol: "bubble.left.fill" },
  idle: { label: "Done", symbol: "checkmark.circle.fill" },
  offline: { label: "No session", symbol: "moon.zzz.fill" },
}

// ── data ─────────────────────────────────────────────────────
async function loadData(param) {
  if (param === "demo") return demoData()
  const fm = FileManager.iCloud()
  const paths = [fm.joinPath(fm.documentsDirectory(), FILE_NAME)]
  try {
    if (fm.bookmarkExists(BOOKMARK)) paths.push(fm.joinPath(fm.bookmarkedPath(BOOKMARK), FILE_NAME))
  } catch (e) {}
  for (const p of paths) {
    try {
      if (!fm.fileExists(p)) continue
      await fm.downloadFileFromiCloud(p)
      return JSON.parse(fm.readString(p))
    } catch (e) {}
  }
  return config.runsInApp ? demoData() : null
}

function demoData() {
  const t = Date.now() / 1000
  return {
    updated: t - 20,
    active_count: 2,
    today: { in: 182400, out: 46300, cache: 2400000 },
    limits: { five_hour: { used: 38, resets_at: t + 2.2 * 3600 }, seven_day: { used: 61, resets_at: t + 3 * 86400 } },
    sessions: [
      {
        project: "claude wiget", status: "permission",
        activity: "Running: Install widget hooks",
        permission: "Running: Install widget hooks",
        prompt: "Make an iPhone widget that shows my usage, tokens left, permissions and what Claude is doing",
        work_summary: "3 edits, 4 commands, 2 reads",
        steps: ["Reading settings.json", "Writing claude_widget_hook.py", "Writing Claude Status.js", "Running: Install widget hooks"],
        task_started: t - 9 * 60 - 14, updated: t - 20, model: "Opus 5.5",
        context_used: 58000, context_max: 200000, context_left_pct: 71, tokens_out: 21400,
      },
      { project: "Island", status: "idle", activity: "Finished", prompt: "Fix the notch animation", work_summary: "2 edits", task_started: t - 3600, task_ended: t - 3300, updated: t - 3300, context_left_pct: 88 },
    ],
  }
}

// ── helpers ──────────────────────────────────────────────────
function fmtTokens(n) {
  n = n || 0
  if (n >= 1e6) return (n / 1e6).toFixed(n >= 1e7 ? 0 : 1) + "M"
  if (n >= 1e3) return (n / 1e3).toFixed(n >= 1e4 ? 0 : 1) + "k"
  return String(n)
}
function fmtDuration(sec) {
  sec = Math.max(0, Math.round(sec))
  const h = Math.floor(sec / 3600), m = Math.floor((sec % 3600) / 60), s = sec % 60
  if (h) return `${h}h ${m}m`
  if (m) return `${m}m ${s}s`
  return `${s}s`
}
function fmtReset(epoch) {
  if (!epoch) return ""
  const ms = epoch > 1e12 ? epoch : epoch * 1000
  const d = new Date(ms)
  const df = new DateFormatter()
  df.dateFormat = ms - Date.now() > 20 * 3600 * 1000 ? "EEE" : "h:mma"
  return "resets " + df.string(d).toLowerCase()
}
function statusOf(s, data) {
  if (!s) return "offline"
  return s.status in STATUS ? s.status : "idle"
}
function colorOf(st) { return C[st] || C.dim }

function addText(stack, str, size, opts = {}) {
  const t = stack.addText(String(str ?? ""))
  t.font = opts.weight === "bold" ? Font.boldRoundedSystemFont(size)
    : opts.weight === "semibold" ? Font.semiboldRoundedSystemFont(size)
    : opts.weight === "medium" ? Font.mediumRoundedSystemFont(size)
    : Font.regularRoundedSystemFont(size)
  t.textColor = opts.color || C.text
  t.lineLimit = opts.lines || 1
  t.minimumScaleFactor = opts.scale || 0.75
  return t
}
function symbol(stack, name, size, color) {
  const sf = SFSymbol.named(name)
  sf.applyFont(Font.boldSystemFont(size))
  const img = stack.addImage(sf.image)
  img.imageSize = new Size(size, size)
  img.tintColor = color
  return img
}
function bar(stack, pct, width, color, height = 6) {
  const ctx = new DrawContext()
  ctx.size = new Size(width, height)
  ctx.opaque = false
  ctx.respectScreenScale = true
  const track = new Path()
  track.addRoundedRect(new Rect(0, 0, width, height), height / 2, height / 2)
  ctx.addPath(track); ctx.setFillColor(C.track); ctx.fillPath()
  const w = Math.max(height, (width * Math.min(100, Math.max(0, pct || 0))) / 100)
  const fill = new Path()
  fill.addRoundedRect(new Rect(0, 0, w, height), height / 2, height / 2)
  ctx.addPath(fill); ctx.setFillColor(color); ctx.fillPath()
  const img = stack.addImage(ctx.getImage())
  img.imageSize = new Size(width, height)
}
function pill(stack, st, size = 11) {
  const p = stack.addStack()
  p.backgroundColor = new Color(colorOf(st).hex, 0.18)
  p.cornerRadius = 8
  p.setPadding(3, 6, 3, 7)
  p.centerAlignContent()
  symbol(p, STATUS[st].symbol, size - 1, colorOf(st))
  p.addSpacer(4)
  addText(p, STATUS[st].label, size, { weight: "semibold", color: colorOf(st) })
}
// live ticking timer, or "took 4m" when finished
function elapsed(stack, s, size, color = C.dim) {
  if (!s || !s.task_started) return
  const st = s.status
  if ((st === "working" || st === "permission") && !s.task_ended) {
    const row = stack.addStack(); row.centerAlignContent()
    symbol(row, "timer", size - 1, color); row.addSpacer(3)
    const d = row.addDate(new Date(s.task_started * 1000))
    d.applyTimerStyle(); d.font = Font.mediumMonospacedSystemFont(size); d.textColor = color
    d.lineLimit = 1
  } else if (s.task_ended) {
    const row = stack.addStack(); row.centerAlignContent()
    symbol(row, "timer", size - 1, color); row.addSpacer(3)
    addText(row, "took " + fmtDuration(s.task_ended - s.task_started), size, { color, weight: "medium" })
  }
}
function staleNote(stack, data, size = 9) {
  if (!data) return
  const age = Date.now() / 1000 - data.updated
  const row = stack.addStack(); row.centerAlignContent()
  addText(row, age > 900 ? "Mac last seen " : "updated ", size, { color: C.dim })
  const d = row.addDate(new Date(data.updated * 1000))
  d.applyRelativeStyle(); d.font = Font.regularRoundedSystemFont(size); d.textColor = C.dim
}
function summaryText(s) {
  if (!s) return "Nothing running. Start a Claude Code session on your Mac."
  const ask = s.prompt ? `“${s.prompt}”` : "No request yet"
  return s.work_summary ? `${ask} — ${s.work_summary} so far.` : ask
}
function usageRow(stack, label, pct, right, width, color, size = 10) {
  const v = stack.addStack(); v.layoutVertically()
  const top = v.addStack(); top.centerAlignContent()
  addText(top, label, size, { color: C.dim, weight: "medium" })
  top.addSpacer()
  addText(top, right, size, { color: C.text, weight: "semibold" })
  v.addSpacer(3)
  bar(v, pct, width, color)
}
function limitColor(leftPct) {
  return leftPct < 15 ? C.permission : leftPct < 35 ? new Color("#FF9F0A") : C.accent
}
function usageBlock(stack, data, s, width, opts = {}) {
  const ctxLeft = s && s.context_left_pct != null ? s.context_left_pct : null
  const five = data?.limits?.five_hour
  const week = data?.limits?.seven_day
  let rows = 0
  if (five) {
    const left = Math.max(0, 100 - five.used)
    usageRow(stack, "5-hr limit left", left, `${Math.round(left)}%`, width, limitColor(left), opts.size)
    rows++
    if (opts.resets) { addText(stack, fmtReset(five.resets_at), 8, { color: C.dim }) }
    stack.addSpacer(opts.gap ?? 6)
  }
  if (week && opts.week !== false) {
    const left = Math.max(0, 100 - week.used)
    usageRow(stack, "Weekly left", left, `${Math.round(left)}%`, width, limitColor(left), opts.size)
    stack.addSpacer(opts.gap ?? 6)
    rows++
  }
  if (ctxLeft != null) {
    usageRow(stack, "Context left", ctxLeft, `${ctxLeft}%`, width, limitColor(ctxLeft), opts.size)
    rows++
  }
  if (opts.today !== false) {
    stack.addSpacer(opts.gap ?? 6)
    const row = stack.addStack(); row.centerAlignContent()
    addText(row, "Today", opts.size || 10, { color: C.dim, weight: "medium" })
    row.addSpacer()
    const t = data?.today || {}
    addText(row, `${fmtTokens((t.in || 0) + (t.out || 0))} tokens`, opts.size || 10, { weight: "semibold" })
  }
  return rows
}
function header(stack, data, compact) {
  const h = stack.addStack(); h.centerAlignContent()
  symbol(h, "sparkle", compact ? 12 : 13, C.accent); h.addSpacer(4)
  addText(h, "Claude", compact ? 12 : 13, { weight: "bold" })
  h.addSpacer()
  if (data && data.active_count > 1 && !compact) {
    addText(h, `${data.active_count} active`, 10, { color: C.dim, weight: "medium" })
  }
}
function permissionBanner(stack, s, size = 11, lines = 2) {
  const b = stack.addStack(); b.layoutHorizontally(); b.centerAlignContent()
  b.backgroundColor = new Color(C.permission.hex, 0.16); b.cornerRadius = 10
  b.setPadding(6, 8, 6, 8)
  symbol(b, "hand.raised.fill", size + 2, C.permission); b.addSpacer(6)
  const v = b.addStack(); v.layoutVertically()
  addText(v, "Approve on your Mac", size, { weight: "bold", color: C.permission })
  addText(v, s.permission || s.activity, size - 1, { color: C.text, lines })
  b.addSpacer()
}

// ── layouts ──────────────────────────────────────────────────
function small(w, data, s) {
  const st = statusOf(s)
  header(w, data, true)
  w.addSpacer(6)
  pill(w, st, 10)
  w.addSpacer(6)
  addText(w, s ? s.project : "Claude Code", 11, { color: C.dim, weight: "medium" })
  addText(w, st === "permission" ? (s.permission || s.activity) : (s ? s.activity : "Idle on your Mac"), 13, { weight: "semibold", lines: 2, scale: 0.8 })
  w.addSpacer()
  elapsed(w, s, 10)
  w.addSpacer(4)
  const five = data?.limits?.five_hour
  if (five) usageRow(w, "5-hr left", 100 - five.used, `${Math.round(100 - five.used)}%`, 126, limitColor(100 - five.used), 9)
  else if (s && s.context_left_pct != null) usageRow(w, "Context left", s.context_left_pct, `${s.context_left_pct}%`, 126, limitColor(s.context_left_pct), 9)
}

function medium(w, data, s) {
  const st = statusOf(s)
  const row = w.addStack()
  // left: status
  const L = row.addStack(); L.layoutVertically(); L.size = new Size(170, 0)
  header(L, data, true)
  L.addSpacer(6)
  pill(L, st, 10)
  L.addSpacer(5)
  addText(L, s ? s.project : "Claude Code", 10, { color: C.dim, weight: "medium" })
  addText(L, st === "permission" ? (s.permission || s.activity) : (s ? s.activity : "Idle on your Mac"), 13, { weight: "semibold", lines: 2 })
  L.addSpacer(3)
  addText(L, summaryText(s), 9, { color: C.dim, lines: 2 })
  L.addSpacer()
  elapsed(L, s, 10)
  row.addSpacer(12)
  // right: usage card
  const R = row.addStack(); R.layoutVertically()
  R.backgroundColor = C.card; R.cornerRadius = 12; R.setPadding(8, 9, 8, 9)
  R.size = new Size(0, 0)
  addText(R, "USAGE", 8, { color: C.dim, weight: "bold" })
  R.addSpacer(5)
  usageBlock(R, data, s, 118, { size: 9, gap: 5, week: !!(data?.limits?.seven_day) })
  R.addSpacer()
}

function large(w, data, s) {
  const st = statusOf(s)
  header(w, data, false)
  w.addSpacer(8)
  // status row
  const sr = w.addStack(); sr.centerAlignContent()
  pill(sr, st, 12)
  sr.addSpacer()
  elapsed(sr, s, 12, C.text)
  w.addSpacer(8)
  if (st === "permission") { permissionBanner(w, s, 12); w.addSpacer(8) }
  // now doing
  addText(w, (s ? s.project : "Claude Code") + (s && s.model ? " · " + s.model : ""), 11, { color: C.dim, weight: "medium" })
  addText(w, s ? s.activity : "Idle on your Mac", 16, { weight: "bold", lines: 1 })
  w.addSpacer(8)
  // summary card
  const sum = w.addStack(); sum.layoutVertically()
  sum.backgroundColor = C.card; sum.cornerRadius = 12; sum.setPadding(8, 10, 8, 10)
  const sh = sum.addStack(); sh.centerAlignContent()
  addText(sh, "WHAT YOU'RE DOING", 8, { color: C.dim, weight: "bold" }); sh.addSpacer()
  sum.addSpacer(3)
  addText(sum, summaryText(s), 11, { lines: 3, scale: 0.85 })
  const steps = (s && s.steps) || []
  if (steps.length) {
    sum.addSpacer(5)
    for (const step of steps.slice(-3)) {
      const r = sum.addStack(); r.centerAlignContent()
      symbol(r, "chevron.right", 7, C.dim); r.addSpacer(4)
      addText(r, step, 9, { color: C.dim })
    }
  }
  sum.addSpacer(0)
  w.addSpacer(8)
  // usage
  const u = w.addStack(); u.layoutVertically()
  usageBlock(u, data, s, 306, { size: 10, gap: 6, resets: false })
  // other sessions
  const others = (data?.sessions || []).slice(1, 3)
  if (others.length) {
    w.addSpacer(6)
    for (const o of others) {
      const r = w.addStack(); r.centerAlignContent()
      const dot = r.addStack(); dot.size = new Size(6, 6); dot.cornerRadius = 3; dot.backgroundColor = colorOf(statusOf(o))
      r.addSpacer(5)
      addText(r, `${o.project}: ${o.status === "permission" ? "needs permission" : o.activity}`, 9, { color: C.dim })
    }
  }
  w.addSpacer()
  staleNote(w, data)
}

// Tall 4×2 = two Small widgets stacked (Parameter "top" and "bottom")
function tallTop(w, data, s) {
  const st = statusOf(s)
  header(w, data, true)
  w.addSpacer(6)
  pill(w, st, 10)
  w.addSpacer(6)
  if (st === "permission") {
    addText(w, "Approve on your Mac", 11, { weight: "bold", color: C.permission })
    addText(w, s.permission || s.activity, 12, { weight: "semibold", lines: 3 })
  } else {
    addText(w, s ? s.project : "Claude Code", 10, { color: C.dim, weight: "medium" })
    addText(w, s ? s.activity : "Idle on your Mac", 13, { weight: "semibold", lines: 3 })
  }
  w.addSpacer()
  elapsed(w, s, 12, C.text)
}
function tallBottom(w, data, s) {
  addText(w, "SUMMARY", 8, { color: C.dim, weight: "bold" })
  w.addSpacer(2)
  addText(w, summaryText(s), 10, { lines: 3, scale: 0.8 })
  w.addSpacer()
  usageBlock(w, data, s, 126, { size: 9, gap: 4, week: false, today: !(data?.limits?.five_hour) })
}

function accessory(w, data, s) {
  const st = statusOf(s)
  const r = w.addStack(); r.centerAlignContent()
  symbol(r, STATUS[st].symbol, 11, Color.white()); r.addSpacer(4)
  addText(r, STATUS[st].label, 12, { weight: "bold", color: Color.white() })
  addText(w, st === "permission" ? (s.permission || "") : (s ? s.activity : "Idle"), 11, { color: Color.white(), lines: 1 })
  const five = data?.limits?.five_hour
  const ctx = s?.context_left_pct
  addText(w, five ? `${Math.round(100 - five.used)}% of 5-hr limit left` : ctx != null ? `${ctx}% context left` : "", 10, { color: Color.white() })
}

// ── main ─────────────────────────────────────────────────────
const param = (args.widgetParameter || "").trim().toLowerCase()
const data = await loadData(param)
const s = data && data.sessions && data.sessions[0]
let family = config.widgetFamily
if (!config.runsInWidget) {
  // Preview inside the Scriptable app: pick a size
  const a = new Alert()
  a.title = "Preview size"
  ;["Small", "Medium", "Large"].forEach((x) => a.addAction(x))
  a.addCancelAction("Cancel")
  const i = await a.presentSheet()
  if (i < 0) { Script.complete(); return }
  family = ["small", "medium", "large"][i]
}
family = family || "large"

const w = new ListWidget()
w.backgroundColor = C.bg
w.setPadding(14, 14, 14, 14)
w.url = "claude://" // opens the Claude app if installed
w.refreshAfterDate = new Date(Date.now() + (s && s.status === "working" ? 60 : 300) * 1000)

if (!data && family !== "accessoryRectangular") {
  header(w, null, true)
  w.addSpacer()
  addText(w, "No data yet", 13, { weight: "bold" })
  addText(w, "Run install.sh on your Mac, then use Claude Code once.", 10, { color: C.dim, lines: 4 })
  w.addSpacer()
} else if (family.startsWith("accessory")) {
  w.setPadding(0, 0, 0, 0); w.backgroundColor = new Color("#000000", 0)
  accessory(w, data, s)
} else if (param === "top" || param === "tall-top") tallTop(w, data, s)
else if (param === "bottom" || param === "tall-bottom") tallBottom(w, data, s)
else if (family === "small") small(w, data, s)
else if (family === "medium") medium(w, data, s)
else large(w, data, s)

if (config.runsInWidget) {
  Script.setWidget(w)
} else if (family === "small") await w.presentSmall()
else if (family === "medium") await w.presentMedium()
else await w.presentLarge()
Script.complete()
