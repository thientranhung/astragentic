// astragentic-dispatch — the dispatch steps a dispatcher kept forgetting, done by the panes
// themselves.
//
// WHY A MOD. Three steps of a dispatch had no lock and were skipped in production on the same
// day: writing the dispatch record (a guessed tab id then closed a working Builder), arming the
// watcher (a hand-rolled `while true; sleep` loop instead), and typing the slash command into
// the pane (a peer message cannot invoke a `disable-model-invocation` skill, AST-112). Every
// one was a rule in prose read hours earlier. This module removes the steps instead of
// policing them:
//
//   - A pane whose tab label is `ticket:` / `spec:` / `qa:` / `resident:` writes its own tab and
//     pane ids into `.astraler/state/dispatch-record.json` at session start. The ids come from
//     herdr's environment, never from anyone's memory.
//   - A message from the dispatcher becomes a real user turn: a first line starting with `/`
//     runs through `$.command.run` with the rest of the brief as its arguments, anything else
//     through `$.prompt.submit`. The pane answers RECEIVED at once, so the dispatcher learns
//     delivery from the receiver. The sender's `isDelivered` is true even for a message the
//     receiver HELD (measured 2026-10-05), so it proves nothing.
//   - When a turn that a dispatcher message started ends, the pane sends TURN-END with its last
//     words. The dispatcher's copy of this module consumes it and wakes the dispatcher with a
//     prompt. This replaces the herdr watcher and its Monitor: measured under one second from
//     turn end to wake, against the 67 s gap of pane-state polling (AST-097, AST-107).
//
// The dispatcher side also draws one line above the prompt with each live dispatch, adds a note
// to the next prompt when a message was sent and never confirmed, and refuses `herdr tab|pane
// close` on a pane whose turn is still running.
//
// THE TRACKER AND THE TEARDOWN, the two other steps that were remembered sometimes. A brief is
// the one moment every dispatch passes through, so two checks sit on it. A ticket the project's
// `.astraler/project/tracker-state.sh` (or the declared reader) reports unclaimed (assignee `-`, or
// state `closed`, `done` or `unclaimed`) is not sent. Neither is any brief while a Builder ticket has reached the base with
// no ticket-done stamp: the base-push guard missed `gh pr merge` and merge-and-hold, which is
// where the write-back was forgotten (AST-057, AST-074). The merge result itself carries the
// note, so the reminder lands in the same turn as the merge. `git worktree remove` on a recorded,
// clean worktree whose agent is not mid-turn runs `release-worktree-resources.sh` first, the
// step the git guard refused when it was skipped. The record entry goes once the worktree and
// the tab are gone. The git guard and git hooks stay the gate; this only removes the steps.
//
// WHAT IT DOES NOT DO. It is a bell, not proof: TURN-END says a turn ended, never that the work
// is right, so verifying by artifact stays the dispatcher's job. It cannot report a pane whose
// process died, since the module dies with it; the workspace watchdog still covers that. A
// consumed message skips the receiver's crossSessionInbound hold, so a MARK message is consumed
// only when its key and pane match the record. Anything else takes the normal, held path.

import { atom, read, update } from 'claude-code'
import type { Register } from 'claude-code'

import type { BoardRow, Banner, Flow } from '../types'

const MARK = '[astragentic-dispatch]'

// The Builder flow, as the skill names the engine reports at `skill.prompt` (5.0.0: the
// harness's own `astra-*` skills; the built-in `code-review` arrives bare and is called from
// inside `astra-review`, so both keys land on the record). The record is the pane's own
// observation of the call, which a commit message cannot forge the way a `Pass:` line can
// (AST-055, AST-130). 8.0.0 removed the mandatory TDD RED-first and commit-time test-file gate.
const FLOW: ReadonlyArray<readonly [string, string]> = [
  ['astra-review', 'astra-review'],
  ['code-review', 'built-in code-review'],
]

// A record is a file anyone can edit; a `skills_run` that is not an object must read as empty,
// not throw (a throwing gate is a skipped gate).
function skillsRun(entry: Entry): Record<string, unknown> {
  const run = entry?.skills_run
  return run && typeof run === 'object' && !Array.isArray(run) ? run : {}
}

// What the station owes a ticket before merge, declared on its brief (`QA: walk|probe|verify`)
// and answered by a QA pane keyed `qa:<key>` that ended a turn AFTER the Builder's last one.
// Measured on the first adopter: 27 QA reports in a month but 4 markers at merge — the walk
// ran, and nothing at the merge could say for which ticket. 'none' and an undeclared brief owe
// nothing; a declared mode with no QA turn after the Builder's last is the gap named here.
function qaOwed(rec: Record<string, Entry>, key: string): string | null {
  const b = rec[key]
  const mode = typeof b?.qa_required === 'string' ? b.qa_required : null
  if (!mode || mode === 'none') return null
  const q = rec[`qa:${key}`]
  const qaEnd = Math.max(Number(q?.last_turn_end_at ?? 0), Number(b?.qa_last_turn_end_at ?? 0))
  const builderEnd = Number(b?.last_turn_end_at ?? 0)
  return qaEnd > 0 && qaEnd >= builderEnd ? null : mode
}

// EVERY SKILL CALL, IN ORDER (4.5.2). `skills_run` keeps the first call and `skills_last` the
// latest; neither can say whether tdd ran before or after the first content commit, which is
// the question the owner's ruling of 2026-10-26 asks (61 of 161 downstream tickets committed
// code first, 15 never called tdd). `skills_log` is the list, capped at the last 400 calls.
function skillsLog(entry: Entry): Array<{ skill: string; at: number }> {
  const log = entry?.skills_log
  return Array.isArray(log) ? log.filter(x => x && typeof x.skill === 'string' && typeof x.at === 'number') : []
}
// One Skill call on the record: `skills_run` keeps the first, `skills_last` the latest, `skills_log`
// the order. Called from skill.prompt and, when the engine withholds that event, from the Skill
// tool call (7.0.4).
async function recordSkillCall($: any, at: string, key: string, skill: string, ev: any): Promise<void> {
  await reclaimEntry($, at, key)
  const entry = ((await readRecord($, at)) ?? {})[key] ?? {}
  const prior = entry.skills_run ?? {}
  const now = await $.clock.now()
  const patch: Entry = { skills_last: { ...(entry.skills_last ?? {}), [skill]: now } }
  patch.skills_log = [...skillsLog(entry), { skill, at: now }].slice(-400)
  if (!(skill in prior)) {
    // Where the skill came from, beside when it ran (Claude Code 2.1.299 carries source,
    // plugin and path on the event). A field audit counted a skill at 0 because the pane
    // had read its SKILL.md instead of calling it; the source column tells those apart.
    const from = [ev?.source, ev?.pluginName, ev?.path].filter(Boolean).join(':')
    const sources = { ...(entry.skills_source ?? {}), ...(from ? { [skill]: from } : {}) }
    patch.skills_run = { ...prior, [skill]: now }; patch.skills_source = sources
  }
  await patchRecord($, at, key, patch)
  await refreshFlow($, at, key)
}

// The checkout a merge command runs in, when the command names one (`git -C <dir> merge`, or a `cd
// <dir>` before it), is another checkout than the base: true. No directory named: false (7.0.5).
async function mergesElsewhere($: any, root: string, cmd: string, mergeSeg: string): Promise<boolean> {
  const unq = (t: string) => t.replace(/^['"]|['"]$/g, '')
  let dir = mergeSeg.match(/^git\s+-C\s+(\S+)/)?.[1] ?? ''
  if (!dir) {
    const segs = simpleCommands(cmd)
    const at = segs.indexOf(mergeSeg)
    for (let i = (at < 0 ? segs.length : at) - 1; i >= 0 && !dir; i--) dir = segs[i]?.match(/^cd\s+(\S+)$/)?.[1] ?? ''
  }
  dir = unq(dir)
  if (!dir || /[$`~]/.test(dir)) return false
  const there = await run($, ['git', '-C', dir.startsWith('/') ? dir : `${root}/${dir}`, 'rev-parse', '--show-toplevel'])
  const here = await run($, ['git', '-C', root, 'rev-parse', '--show-toplevel'])
  return there.code === 0 && here.code === 0 && there.out !== here.out
}

function flowGaps(entry: Entry): string[] {
  const run = skillsRun(entry)
  return FLOW.filter(([name]) => !(name in run)).map(([, label]) => label)
}

// THE STEP IN PROGRESS (4.3.2). `skills_run` holds the FIRST call of each skill, which is what
// the gates and the TURN-END line read. The band needs the LATEST call: the step a Builder is
// at is the one it invoked most recently, and it stays there until the pane ends a turn with
// nothing live or invokes the next step. Measured downstream (one ticket, 2026-10-22): the
// built-in code-review went green at its invocation while its four review agents still ran,
// the step after it lit yellow as "next", and the owner read the pane as hung on that step.
// `skills_last` is written on every call; a record from before 4.3.2 falls back to the first.
function latestInvoked(entry: Entry): { name: string; at: number } | null {
  const steps = FLOW_BY_ROLE[String(entry?.role ?? '')] ?? []
  const first = skillsRun(entry)
  const lastRaw = entry?.skills_last
  const last: Record<string, unknown> = lastRaw && typeof lastRaw === 'object' && !Array.isArray(lastRaw) ? lastRaw : {}
  let best: { name: string; at: number } | null = null
  for (const [name] of steps) {
    const keys = name === 'codex-arm' ? ['codex-arm', 'codex-claude-arm', SPEC_LENS] : [name]
    for (const k of keys) {
      const at = Number(last[k] ?? first[k] ?? 0)
      // `>=`: two steps stamped in the same millisecond (measured downstream, 2026-10-22: the
      // 4.3.2 selftest on a fast box) resolve to the later one in flow order, which is the
      // one called second. A strict `>` left the earlier step lit.
      if (at > 0 && (!best || at >= best.at)) best = { name: k === SPEC_LENS ? SPEC_LENS : name, at }
    }
  }
  return best
}
const PANE = 'dispatch-board'
const RECORD = '.astraler/state/dispatch-record.json'

// The project's own rules live outside the payload, so a release never overwrites them.
// `overlays/<role>.md` joins the role's system prompt at every render (measured 2026-10-09 on
// 2.1.294: a `prompt.compose` section added here was read on the first turn), and
// `overlays/dispatch-brief.md` joins every brief this mod sends. Measured downstream before this
// existed: 64 payload files edited in place and re-applied after every upgrade.
const OVERLAYS = '.astraler/project/overlays'

async function overlayFile($: any, path: string): Promise<string> {
  try {
    return (await $.fs.read(path)).trim()
  } catch {
    return ''
  }
}

// A UI PROJECT DECLARES ITS DESIGN STANDARD (5.1.0). Two plugs under `.astraler/project/`, the
// project's answers at a path no release writes: `design-spine` lists the design philosophy
// files (one repo-relative path per line, each committed on the base), `anti-slop-skills` lists
// the skill names a Builder reads before UI code (one per line; at least one must resolve to a
// SKILL.md in the project's .claude/skills, .agents/skills, or the user's ~/.claude/skills).
// Measured before this existed (nizzy, 2026-10-28 → 11-01): the project's own rule told the
// Builder to call its anti-slop skill before UI code; the Shaper half of the same rule, which
// the mod reads, produced 98 Glance sections; the Builder half, which nothing read, ran on
// 1 of 14 UI merges. astra-ui's first finding on a project with no DESIGN.md is "no written
// standard" — and nothing refused the ticket. A UI brief is now refused until both plugs hold.
type UiStandard = { spine: string[]; antiSlop: string[]; spineMissing: string[]; antiSlopResolved: string[] }
function plugLines(text: string): string[] {
  return text.split('\n').map(l => l.trim()).filter(l => l && !l.startsWith('#'))
}
// THE PR GATE IS THE PROJECT'S CHOICE (7.0.0, owner 2026-11-27: option B, a trial before a
// default). `.astraler/project/review-gate` with a `pr` line turns it on, read from the main
// checkout (root); without it a Builder reviews its own change as in 6.1.29, minus simplify
// a QA turn's verdict line, bold or quoted ("**Verdict: PASS**", "> Verdict: CONCERNS")
const QA_VERDICT = /^[ \t>*]*Verdict:[ \t*]*(PASS|CONCERNS|FAIL)\b/im
async function reviewGateOn($: any, root: string): Promise<boolean> {
  return plugLines(await overlayFile($, `${root}/.astraler/project/review-gate`)).includes('pr')
}
async function skillResolves($: any, root: string, name: string): Promise<boolean> {
  if (!/^[A-Za-z0-9][A-Za-z0-9_.-]*$/.test(name)) return false
  const home = (await $.env.get('HOME')) ?? ''
  const dirs = [`${root}/.claude/skills`, `${root}/.agents/skills`, ...(home ? [`${home}/.claude/skills`] : [])]
  for (const d of dirs) if (await exists($, `${d}/${name}/SKILL.md`)) return true
  return false
}
async function uiStandard($: any, root: string): Promise<UiStandard> {
  const spine = plugLines(await overlayFile($, `${root}/.astraler/project/design-spine`))
  const antiSlop = plugLines(await overlayFile($, `${root}/.astraler/project/anti-slop-skills`))
  const spineMissing: string[] = []
  for (const p of spine) {
    if (p.startsWith('/')) { spineMissing.push(p); continue }
    const r = await run($, ['git', '-C', root, 'cat-file', '-e', `HEAD:${p}`])
    if (r.code !== 0) spineMissing.push(p)
  }
  const antiSlopResolved: string[] = []
  for (const n of antiSlop) if (await skillResolves($, root, n)) antiSlopResolved.push(n)
  return { spine, antiSlop, spineMissing, antiSlopResolved }
}

// THE ARM IS A ROW THE OWNER CAN TURN OFF (4.0.2). `orchestrator.md` § Cross-vendor arm carries
// one row per scope (ticket, spec, integration; `slice` before 7.0.0); `no` turns that scope's arm off for the project — a
// machine with no Codex, or a Builder the owner wants faster. The role that owns the scope reads
// it here, as a system-prompt section (measured 2026-10-09: a prompt.compose section is read on
// the first turn), its band drops the chip, and the handback says `Arm: off (orchestrator)`.
// Absent table, absent row, anything but `no`: the arm is on, as it always was.
const ARM_SCOPE_BY_ROLE: Record<string, string> = { builder: 'ticket', shaper: 'spec', thomas: 'integration' }
// Read at most once every few seconds: ui.render asks on every render, the file changes when the
// owner edits it, and a dispatch picks the change up at the next brief either way.
const armCache = new Map<string, { at: number; off: Set<string> }>()
async function armOff($: any, root: string): Promise<Set<string>> {
  const now = Date.now()
  const hit = armCache.get(root)
  if (hit && now - hit.at < 5_000) return hit.off
  const off = await armOffRead($, root)
  armCache.set(root, { at: now, off })
  return off
}
async function armOffRead($: any, root: string): Promise<Set<string>> {
  const orch = await overlayFile($, `${root}/.agents/orchestrator.md`)
  const sect = orch.match(/^##\s*Cross-vendor arm\s*$([\s\S]*?)(?=^##\s|(?![\s\S]))/m)
  const off = new Set<string>()
  if (!sect) return off
  // 6.1.23: an optional third column turns the Claude adversarial lens off at that scope
  // (`lens:<scope>`); absent, the lens runs. astra-review's three lenses never read it.
  // 7.0.0: the slice gate is the integration review; a table that still says `slice` means it.
  for (const m of sect[1].matchAll(/^\|\s*(ticket|spec|integration|slice)\s*\|\s*(\w+)\s*\|(?:\s*(\w+)\s*\|)?/gm)) {
    const scope = m[1] === 'slice' ? 'integration' : m[1]
    if (m[2].toLowerCase() === 'no') off.add(scope)
    if ((m[3] ?? '').toLowerCase() === 'no') off.add(`lens:${scope}`)
  }
  return off
}

function overlay($: any, root: string, name: string): Promise<string> {
  return overlayFile($, `${root}/${OVERLAYS}/${name}.md`)
}
const ACK_GRACE_MS = 90_000
// A held turn end (agents still running) that nobody has refreshed for this long is read as a
// stuck pane: eight code-review finders that never returned held a Builder's bell for four
// hours, and the owner noticed before the dispatcher did (measured downstream, 2026-10-13).
const HOLD_STALE_MS = 20 * 60_000
// True when dotted version `a` is newer than `b` (numeric per field; '' never is).
function isNewer(a: string, b: string): boolean {
  if (!a || !b) return false
  const x = a.split('.').map(n => parseInt(n, 10) || 0), y = b.split('.').map(n => parseInt(n, 10) || 0)
  for (let i = 0; i < Math.max(x.length, y.length); i++) { const d = (x[i] ?? 0) - (y[i] ?? 0); if (d !== 0) return d > 0 }
  return false
}

// The newest v-tag at the package remote, or '' when unreachable. One `git ls-remote` at the
// dispatcher's session start, so the band can say a newer release exists (3.3.0); the project's
// `.astraler/astragentic.sh update` is the same question answered in full.
async function latestRelease($: any): Promise<string> {
  const repo = (await $.env.get('ASTRAGENTIC_REPO')) || 'https://github.com/thientranhung/astragentic.git'
  const r = await run($, ['git', 'ls-remote', '--tags', '--refs', repo], 15_000)
  if (r.code !== 0) return ''
  let best = ''
  for (const line of r.out.split('\n')) {
    const v = line.match(/refs\/tags\/v(\d+(?:\.\d+)*)\s*$/)?.[1]
    if (v && (!best || isNewer(v, best))) best = v
  }
  return best
}

// Session names the dispatch record has held in this process; see refreshBoard.
const onceNamed = new Set<string>()
const TICKET = /^[A-Z][A-Z0-9]*-[0-9]+$/
// `resident:` is a long-lived pane the owner keeps (a deploy agent, a design partner): it gets
// no brief and reports no turn end, but it is recorded, shown on the board and protected from
// a close like any dispatched pane. Measured downstream: resident panes were invisible to the
// board and the one place a wrong close could not be refused.
const ROLE_BY_PREFIX: Record<string, string> = { ticket: 'builder', spec: 'shaper', qa: 'qa', review: 'pr-reviewer', resident: 'resident' }
// A QA pane and a PR Reviewer pane each work on a Builder's ticket, so their record entries are
// keyed `qa:<key>` / `review:<key>`: the bare key would overwrite the Builder's own entry.
function laneKey(role: string, key: string): string {
  return role === 'qa' ? `qa:${key}` : role === 'pr-reviewer' ? `review:${key}` : key
}
// 7.0.0 — WHAT MAY SIT ON TOP OF AN APPROVE without another round: commits that touch only the
// protocol's own evidence (the defaults check-simplify-markers.sh exempts, plus the project's
// marker-evidence-paths.txt), and clean merges of the base. Anything else is code no review read.
const EVIDENCE_DEFAULTS = ['.scratch/gates/*.md', '.scratch/qa/*.md', '.astraler/state/gate-history/*.md', '.astraler/state/qa-verified-clean.md']
function globRe(glob: string): RegExp {
  return new RegExp('^' + glob.split('**').map(p => p.split('*').map(s => s.replace(/[.+?^${}()|[\]\\]/g, '\\$&')).join('[^/]*')).join('.*') + '$')
}
async function onlyEvidenceSince($: any, root: string, from: string, to: string): Promise<boolean> {
  if (!/^[0-9a-f]{40}$/.test(from)) return false
  if ((await run($, ['git', '-C', root, 'merge-base', '--is-ancestor', from, to])).code !== 0) return false
  let globs = [...EVIDENCE_DEFAULTS]
  try { globs = globs.concat((await $.fs.read(`${root}/.astraler/project/marker-evidence-paths.txt`)).split('\n').map((l: string) => l.trim()).filter((l: string) => l && !l.startsWith('#'))) } catch {}
  const res = globs.map(globRe)
  const base = `origin/${await baseBranch($, root)}`
  // the branch's own line only (7.0.2): a clean merge of the base brings the base's commits into
  // from..to, and walking them judged a base merge as code after the approve (measured
  // downstream: 31 base commits behind one clean merge, a re-approve asked for no change)
  const list = await run($, ['git', '-C', root, 'rev-list', '--first-parent', '--parents', `${from}..${to}`])
  if (list.code !== 0) return false
  for (const line of list.out.split('\n').filter(Boolean)) {
    const [c, ...parents] = line.split(' ')
    if (parents.length === 2) {
      const mt = await run($, ['git', '-C', root, 'merge-tree', '--write-tree', parents[0]!, parents[1]!])
      const tree = (await run($, ['git', '-C', root, 'rev-parse', `${c}^{tree}`])).out
      if (mt.code !== 0 || mt.out.split('\n')[0]?.trim() !== tree) return false
      if ((await run($, ['git', '-C', root, 'merge-base', '--is-ancestor', parents[1]!, base])).code !== 0) return false
      continue
    }
    const files = (await run($, ['git', '-C', root, 'diff-tree', '--no-commit-id', '--name-only', '-r', c!])).out.split('\n').filter(Boolean)
    if (files.some(f => !res.some(r => r.test(f)))) return false
  }
  return true
}

// 8.0.0 — CROSS-VENDOR PR REVIEWER FALLBACK. When pr-reviewer runs on another runtime (Agy,
// Codex) without the Claude mod writing dispatch-record.json, the PR's submitted reviews on
// GitHub carry the verdict (`Verdict: approve|changes` + `Reviewed: <sha>`). Only submitted
// reviews count (discussion comments are ignored so a quoted verdict cannot override a review),
// and only the latest chronological verdict event counts.
type GhVerdict = { verdict: 'approve' | 'changes'; sha: string; at: number }
async function ghLatestVerdict($: any, root: string, target: string, branch: string): Promise<GhVerdict | null> {
  const fetchJson = async (argv: string[]): Promise<any> => {
    try {
      const r = await $.process.run(argv, { timeoutMs: 30_000, cwd: root })
      if (r.exitCode !== 0 || !String(r.stdout ?? '').trim()) return null
      return JSON.parse(String(r.stdout))
    } catch {
      return null
    }
  }
  const toPrObj = (raw: any): { reviews?: unknown[] } | null => {
    const obj = Array.isArray(raw) ? raw[0] : raw
    if (!obj || typeof obj !== 'object') return null
    if (!Array.isArray(obj.reviews)) return null
    return obj
  }
  let prObj: { reviews?: unknown[] } | null = null
  if (target) {
    prObj = toPrObj(await fetchJson(['gh', 'pr', 'view', target, '--json', 'reviews']))
  }
  if (!prObj && branch) {
    prObj = toPrObj(await fetchJson(['gh', 'pr', 'list', '--head', branch, '--state', 'open', '--limit', '1', '--json', 'reviews']))
  }
  if (!prObj || !Array.isArray(prObj.reviews)) return null
  const events: GhVerdict[] = []
  for (const item of prObj.reviews) {
    if (!item || typeof item !== 'object') continue
    const rec = item as Record<string, unknown>
    const body = typeof rec.body === 'string' ? rec.body : ''
    if (!body) continue
    const vMatch = body.match(/^[ \t>*-]*Verdict:[ \t*`]*(approve|changes)\b/im)
    const sMatch = body.match(/^[ \t>*-]*Reviewed:[ \t*`]*([0-9a-f]{7,40})\b/im)
    if (!vMatch || !sMatch) continue
    const at = Date.parse(String(rec.submittedAt ?? ''))
    if (!Number.isFinite(at)) continue
    events.push({ verdict: vMatch[1]!.toLowerCase() as 'approve' | 'changes', sha: sMatch[1]!.toLowerCase(), at })
  }
  if (events.length === 0) return null
  events.sort((a, b) => a.at - b.at || (a.verdict === b.verdict ? 0 : a.verdict === 'changes' ? 1 : -1))
  return events[events.length - 1] ?? null
}

// 8.0.0 — CROSS-RUNTIME QA VERDICT FILE FALLBACK. When QA runs outside Claude Code without the
// mod writing `dispatch-record.json`, its lane report lives at `.astraler/state/lanes/qa-<key>.md`
// (case-insensitive filename match on `<key>`). Returns its QA_VERDICT and file mtime in epoch ms.
async function qaLaneFileVerdict($: any, root: string, key: string): Promise<{ verdict: string; at: number } | null> {
  const lanesDir = `${root}/.astraler/state/lanes`
  const want = `qa-${key}.md`
  try {
    const r = await $.process.run([
      'python3', '-c',
      'import os, sys\nd, w = sys.argv[1], sys.argv[2].lower()\nif os.path.isdir(d):\n  for n in sorted(os.listdir(d)):\n    if n.lower() == w:\n      p = os.path.join(d, n)\n      if os.path.isfile(p):\n        print(int(os.stat(p).st_mtime * 1000))\n        print(p)\n        break\n',
      lanesDir, want,
    ], { timeoutMs: 10_000, cwd: root })
    if (r.exitCode !== 0) return null
    const [msLine = '', filePath = ''] = String(r.stdout ?? '').trim().split('\n')
    const at = Number(msLine)
    if (!Number.isFinite(at) || at <= 0 || !filePath) return null
    const text = await overlayFile($, filePath)
    const v = text.match(QA_VERDICT)?.[1]?.toUpperCase()
    return v ? { verdict: v, at } : null
  } catch {
    return null
  }
}

const board = atom({ plugin: 'astragentic-dispatch', key: 'board' } as const, [] as BoardRow[])
// The always-on band: branch and worktree of the dispatcher's checkout, plus one line the
// project composes (`.astraler/project/status-line.sh`: tracker counts, who holds the gate
// token, whatever it measured it needed on screen). Measured downstream: the tracker table was
// injected into context at session start and never shown, and two gate runs collided while
// nobody could see who held the token.
const banner = atom({ plugin: 'astragentic-dispatch', key: 'banner' } as const, { branch: '', extra: '', version: '', latest: '' } as Banner)
// The Builder pane's own band: which FLOW steps have run, read from the same record the gates
// read, so the person watching the pane sees the step the Builder is at without reading the
// transcript (owner's ask, 2026-10-09).
const flow = atom({ plugin: 'astragentic-dispatch', key: 'flow' } as const, { ran: [], earlier: [], latest: null, lastTurnEndAt: 0, tddNa: false, reviewNa: false, reviewGate: false, uxOwed: null, redRun: false, kind: null, refusals: 0, lastRefusal: null, qaMode: null } as Flow)

// One step list per dispatched role, in the order the contract names the phases, each step
// the skill name the engine reports at `skill.prompt`. Builder's is the gated flow with one
// optional step (ui: owed when the brief's FLOW names astra-ui, 4.5.3/5.0.0); Shaper's is its five phases. QA runs its plan in the product and calls no
// skill, so its band carries the role chip and the mode chip. The owner's ask (2026-10-10): see
// on every dispatched pane which step it is at, so a dropped step shows as a gap in the order.
type Step = readonly [string, string, boolean?]   // skill name, chip label, optional
// 6.1.22: with the spec arm off the Shaper's band shows the same-vendor read in the arm's place;
// the step lights from the Agent call, recorded in skills_run like a skill.
const SPEC_LENS = 'astra-adversarial-lens'
const FLOW_BY_ROLE: Record<string, ReadonlyArray<Step>> = {
  builder: [
    ['astra-implement-with-tdd', 'implement'],
    ['astra-ui', 'ui', true],
    ['astra-review', 'review'],
    ['codex-arm', 'arm'],
  ],
  shaper: [
    ['astra-grill-with-docs', 'align'],
    ['astra-to-spec', 'spec'],
    ['codex-arm', 'arm:spec'],
    ['test-design', 'test-design'],
    ['astra-to-tickets', 'tickets'],
  ],
  qa: [],
  'pr-reviewer': [],
}

// AN ENTRY WRITTEN OVER BY HAND IS TAKEN BACK BY ITS PANE (9.1.14). A dispatcher that assigned a whole
// entry after the pane had registered (`d[key] = {…}`) erased pane_id, session_id and the skills: the
// pane then read itself as retired and sent no TURN-END, and the merge gate, which skips an entry with
// no session_id, judged nothing (one downstream project, 2026-12-25: 2 of 4 live lanes in that state).
// Retired is another shape: the key is gone, or names another pane. An entry on this pane's branch
// with NO pane is this pane's own, so what it last held is put back under whatever was written since.
let own: { key: string; entry: Entry } | null = null
const OWN_TRANSIENT = new Set(['turn_end_pending', 'waiting_on', 'tab_closed_at', 'worktree_removed_at', 'pane_gone_at'])
async function reclaimEntry($: any, root: string, key: string): Promise<void> {
  if (own?.key !== key) return
  const entry = ((await readRecord($, root)) ?? {})[key]
  if (!entry) return
  // whole again, or whole still. A pane_id put back by hand without the session_id is not whole.
  if (entry.pane_id === own.entry.pane_id && entry.session_id) { own = { key, entry }; return }
  if ((entry.pane_id !== undefined && entry.pane_id !== own.entry.pane_id) || !entry.branch || entry.branch !== own.entry.branch) return
  const patch: Entry = {}
  for (const [k, v] of Object.entries(own.entry)) if (!(k in entry) && !OWN_TRANSIENT.has(k)) patch[k] = v
  if (Object.keys(patch).length === 0) return
  await patchRecord($, root, key, patch)
  $.ui.status(`${key}: its record entry had been written over; this pane put its own fields back`)
}

async function refreshFlow($: any, root: string, key: string): Promise<void> {
  await reclaimEntry($, root, key)
  const entry = ((await readRecord($, root)) ?? {})[key] ?? {}
  const since = Number(entry.skills_before ?? 0)
  const ranAt = (k: string) => Number(entry.skills_last?.[k] ?? skillsRun(entry)[k] ?? 0)
  const refusals = Array.isArray(entry.refusals) ? entry.refusals : []
  const last = refusals.length ? refusals[refusals.length - 1] : null
  await update($, flow, () => ({
    ran: Object.keys(skillsRun(entry)),
    earlier: Object.keys(skillsRun(entry)).filter(k => ranAt(k) < since),
    redRun: false,
    latest: latestInvoked(entry),
    lastTurnEndAt: Number(entry.last_turn_end_at ?? 0),
    tddNa: Boolean(entry.tdd_na),
    reviewNa: Boolean(entry.review_na),
    reviewGate: entry.review_gate === 'pr',
    kind: entry.kind === 'quick' || entry.kind === 'full' ? entry.kind : null,
    uxOwed: typeof entry.ux_owed === 'boolean' ? entry.ux_owed : null,
    refusals: refusals.length,
    lastRefusal: last && typeof last === 'object' ? { gate: String(last.gate ?? ''), at: Number(last.at ?? 0) } : null,
    qaMode: typeof entry.qa_mode === 'string' ? entry.qa_mode : null,
  }))
}

// A refusal is an event, and until 2.21.2 it left no trace: the first measured dispatch under
// the gates could say the steps ended up in order, not whether a gate had fired. Each refusal
// is appended to the record entry and to the machine's hook log, and the band shows it red for
// two minutes.
async function logRefusal($: any, root: string, key: string, gate: string, detail: string): Promise<void> {
  const at = await $.clock.now()
  const entry = ((await readRecord($, root)) ?? {})[key] ?? {}
  const prior = Array.isArray(entry.refusals) ? entry.refusals : []
  await patchRecord($, root, key, { refusals: [...prior, { at, gate, detail: detail.slice(0, 200) }] })
  // APPEND, never read-then-write. The earlier form read the whole log and wrote it back with
  // one line added; a read that failed (or raced another writer) wrote the file back as that
  // one line, and the shared log lost its history. nizzy-ecom measured the file starting on
  // 2026-10-15 on a box booted 10-05 (4.0.2). The shell's `>>` is the append the fs API lacks.
  // 6.1.8: the path is the machine's one hook log (hook-git-guard.py says why it left /tmp), and
  // HARNESS_HOOK_LOG overrides it here as in the Python writers. It was a literal /tmp path, so
  // selftest's fixture refusals went to the live file: 79,256 of its 79,459 REFUSED lines were
  // key=AB-N. One event is one line: a detail quoting a multi-line command is flattened.
  try {
    const line = `${new Date(at).toISOString()} astragentic-dispatch REFUSED ${gate} key=${key} ${detail.slice(0, 200)}`.replace(/[\r\n]+/g, ' ')
    const pinned = String((await $.env.get('HARNESS_HOOK_LOG').catch(() => '')) ?? '')
    await $.process.run(['sh', '-c', 'f="${2:-$HOME/.local/state/astragentic/harness-hook-events.log}"; mkdir -p "${f%/*}" && printf "%s\\n" "$1" >> "$f"', '_', line, pinned], { timeoutMs: 5_000 })
  } catch {}
  await refreshFlow($, root, key)
}

// Minimal shell reading for the gates: split on unquoted command separators, then tokens with
// quotes honoured. No expansion, no heredoc bodies dropped — a heredoc fed to `bash` is a
// command that runs, so its body is read like any other line (the 2.21.0 gate found the
// heredoc-stripping reader let `bash <<'EOF' … git commit … EOF` through).
function shellWords(segment: string): string[] {
  const out: string[] = []
  let cur = ''
  let q: string | null = null
  let has = false
  for (const ch of segment) {
    if (q) {
      if (ch === q) q = null
      else cur += ch
      continue
    }
    if (ch === '"' || ch === "'") { q = ch; has = true; continue }
    if (/\s/.test(ch)) {
      if (has) { out.push(cur); cur = ''; has = false }
      continue
    }
    cur += ch; has = true
  }
  if (has) out.push(cur)
  return out
}

function simpleCommands(command: string): string[] {
  const parts: string[] = []
  let cur = ''
  let q: string | null = null
  for (let i = 0; i < command.length; i++) {
    const ch = command[i] ?? ''
    if (q) { cur += ch; if (ch === q) q = null; continue }
    if (ch === '"' || ch === "'") { q = ch; cur += ch; continue }
    if (ch === '&' && (command[i + 1] === '>' || command[i - 1] === '>' || command[i - 1] === '<')) { cur += ch; continue }
    // a backslash before the newline continues the line (7.0.1: 14 commit refusals since 11-20 read
    // the next line of a `git add \` path list as a command of its own)
    if (ch === '\\' && command[i + 1] === '\n') { cur += ' '; i++; continue }
    if (ch === '\n' || ch === ';' || ch === '&' || ch === '|' || ch === '(' || ch === ')' || ch === '`') {
      if (cur.trim()) parts.push(cur.trim())
      cur = ''
      continue
    }
    if (ch === '$' && command[i + 1] === '(') { if (cur.trim()) parts.push(cur.trim()); cur = ''; i++; continue }
    cur += ch
  }
  if (cur.trim()) parts.push(cur.trim())
  return parts
}

function printable(text: string, max = 300): string {
  return text.replace(/\x1b\[[0-9;?]*[ -\/]*[@-~]/g, '').replace(/[\x00-\x09\x0b-\x1f\x7f]/g, '').trim().slice(0, max)
}


type Host = 'herdr' | 'orca'
type Me = { role: string; key: string; tab: string; pane: string; host: Host; terminal?: string; resumed?: boolean; stray?: string }
type Envelope = { from: string; fromName: string; inner: string }

// A session name as the dispatcher must type it when two sessions share a prefix: SendMessage
// refuses "builder-in-92" and demands "builder-in-92-32 [1c2d95]". The ack comes back with the
// bare name in `from-name`, so a send keyed by the typed string never matched its ack and the
// band read "not confirmed received" on 6 of 6 lanes (measured downstream, 2026-10-13).
function addressName(to: string): string {
  return to.replace(/\s*\[[0-9a-f]{4,}\]\s*$/i, '').trim()
}
type Entry = Record<string, any>

function parseEnvelope(text: string): Envelope | null {
  const m = text.match(/<cross-session-message\s+([^>]*)>\n?([\s\S]*?)\n?<\/cross-session-message>/)
  const attrs = m?.[1]
  if (attrs === undefined) return null
  const from = attrs.match(/\bfrom="([^"]*)"/)?.[1]
  if (!from) return null
  return { from, fromName: attrs.match(/\bfrom-name="([^"]*)"/)?.[1] ?? '', inner: (m?.[2] ?? '').trim() }
}

// 5.0.9 said "the pane is DEAD, redispatch". Measured on two projects, 2026-11-12 to 12-14: 83 of
// 86 errored turns went on in the same session (68 of 68 network drops and sleeps), and 0 of 88
// bells named the cause. The pane is open and keeps its context; only the turn was cut.
function cutNote(reason: string): string {
  if (reason === 'refusal') return ' The model refused the request; the pane is open and its session intact. Read its last words, then steer it.'
  return reason === 'error' ? ' Its model call failed and the turn was cut; the pane is open, its session intact, and it may already have gone on by itself. Read the "Stopped on:" line: a lost connection or a sleeping computer → steer the same pane to continue; a usage limit → steer it after the reset; a login or billing error → tell the owner. Do not redispatch over it.' : ''
}

function parseMark(inner: string): { kind: string; key: string; pane: string; reason: string; body: string } | null {
  const [head = '', ...rest] = inner.split('\n')
  const m = head.match(/^\[astragentic-dispatch\] (RECEIVED|TURN-END) key=(\S+) pane=(\S+)(?: reason=(\S+))?/)
  if (!m || !m[1] || !m[2] || !m[3]) return null
  return { kind: m[1], key: m[2], pane: m[3], reason: m[4] ?? '', body: rest.join('\n').trim() }
}

function ago(ms: number): string {
  const s = Math.max(0, Math.round(ms / 1000))
  return s < 90 ? `${s}s` : s < 5400 ? `${Math.round(s / 60)}m` : `${Math.round(s / 3600)}h`
}

async function herdrJson($: any, args: string[]): Promise<any | null> {
  const bin = (await $.env.get('HERDR_BIN_PATH')) ?? 'herdr'
  try {
    const r = await $.process.run([bin, ...args], { timeoutMs: 10_000 })
    return r.exitCode === 0 ? JSON.parse(r.stdout) : null
  } catch {
    return null
  }
}

// 6.1.0: the host is the environment this session was started in, read once, never a guess from
// the record. Orca is checked first: an Orca opened from a Herdr pane may inherit HERDR_* (chưa đo).
// Owner rule (2026-11-09): a session follows its own host's dispatch and never runs the other
// host's CLI, even though both CLIs answer from either pane (measured: `herdr` lists 8 workspaces
// from an Orca pane).
async function hostOf($: any): Promise<Host | null> {
  if (await $.env.get('ORCA_PANE_KEY')) return 'orca'
  if ((await $.env.get('HERDR_ENV')) === '1' || (await $.env.get('HERDR_TAB_ID'))) return 'herdr'
  return null
}

async function orcaJson($: any, args: string[]): Promise<any | null> {
  const dir = await $.env.get('ORCA_CLI_BIN_DIR')
  try {
    const r = await $.process.run([dir ? `${dir}/orca` : 'orca', ...args, '--json'], { timeoutMs: 10_000 })
    return r.exitCode === 0 ? JSON.parse(r.stdout) : null
  } catch {
    return null
  }
}

// 6.1.9 — a pane that is gone cannot be mid-turn. nizzy 2026-11-12: two Builders lost their
// identity at an Orca restart and never wrote a turn end; after they exited, `git worktree remove`
// was refused "mid-turn" with the terminal at `connected: false` (1 of 3 refusals), and the lanes
// kept counting against builder-target until the owner had the record edited by hand. Only Orca's
// own `connected: false` counts: a stale handle or a failed call answers null and stays refused.
async function orcaConnected($: any, entry: Entry): Promise<boolean | undefined> {
  if (entry?.host !== 'orca' || typeof entry.terminal !== 'string') return undefined
  const shown = await orcaJson($, ['terminal', 'show', '--terminal', entry.terminal])
  return shown?.result?.terminal?.connected
}
async function isOrcaPaneGone($: any, entry: Entry): Promise<boolean> {
  return (await orcaConnected($, entry)) === false
}

async function whoAmI($: any, root: string | null): Promise<Me | null> {
  const host = await hostOf($)
  if (host === 'orca') {
    // Orca rewrites a tab's title while the agent runs ("." became the brief's first words, with a
    // spinner glyph, 2026-11-09), so the role rides in the launch command's own environment:
    // `ASTRA_DISPATCH=ticket:KEY claude …` (dispatch-ticket § Orca). AST-084 is the same trap.
    const tab = await $.env.get('ORCA_TAB_ID')
    const pane = await $.env.get('ORCA_PANE_KEY')
    const m = String((await $.env.get('ASTRA_DISPATCH')) ?? '').match(/^(ticket|spec|qa|review|resident):(.+)$/)
    const role = ROLE_BY_PREFIX[m?.[1] ?? '']
    const key = m?.[2] ? (laneKey(role, m[2])) : undefined
    const terminal = await $.env.get('ORCA_TERMINAL_HANDLE')
    if (role && key && tab && pane) return { role, key, tab, pane, host, terminal }
    // 6.1.9 — Orca restores a pane after its own restart with a bare `claude --resume <id>`: the
    // launch line's ASTRA_DISPATCH is gone, ORCA_PANE_KEY and the session id are the same (nizzy
    // 2026-11-12, 2 of 2 Builders). With no identity the pane ran as a root session: 0 TURN-END
    // for 2 handbacks, 5 commits with no pane gate loaded, 3 skills off the record. The record entry
    // this pane wrote before the restart names it; both the pane key and the session id must
    // match, so a fresh `claude` typed into a dead Builder's pane stays a root session.
    if (!m && tab && pane) return byRecord($, root, host, tab, pane, terminal)
    return null
  }
  const tab = await $.env.get('HERDR_TAB_ID')
  const pane = await $.env.get('HERDR_PANE_ID')
  if (!tab || !pane) return null
  const got = await herdrJson($, ['tab', 'get', tab])
  const m = String(got?.result?.tab?.label ?? '').match(/^(ticket|spec|qa|review|resident):(.+)$/)
  const role = ROLE_BY_PREFIX[m?.[1] ?? '']
  // A QA pane walks a Builder's ticket, so its record entry is keyed `qa:<key>`: the same key as
  // the Builder's would overwrite the Builder's entry (role, pane, skills) at QA's session start.
  const key = m?.[2] ? (laneKey(role, m[2])) : undefined
  return role && key ? { role, key, tab, pane, host: 'herdr' } : byRecord($, root, 'herdr', tab, pane)
}

// 6.1.24 — THE SESSION ID ALONE NAMES A RESUMED PANE. 6.1.9 matched a bare `claude --resume <id>`
// by pane key AND session id, which covers an Orca restart and nothing else: a Builder dispatched
// on Herdr and resumed by the owner in an Orca pane (one downstream ticket, 2026-11-24) matched
// neither pane, ran as a root session, put none of its Skill calls on the record and rang no
// TURN-END, and the merge gate refused for a simplify that had run. A session id is unique and
// only `--resume <id>` brings one back, so it is enough; a fresh `claude` has a new id and stays
// a root session. The same resume was made from the base checkout: a branch that is not the
// entry's is refused an identity, so the pane neither re-keys the entry to the wrong checkout
// nor works there as the Builder, and its model is told how to resume where it belongs.
async function byRecord($: any, root: string | null, host: Host, tab: string, pane: string, terminal?: string): Promise<Me | null> {
  if (!root) return null
  const sid = await $.session.id().catch(() => null)
  if (!sid) return null
  for (const [k, entry] of Object.entries((await readRecord($, root)) ?? {})) {
    if (entry?.session_id !== sid || typeof entry.role !== 'string' || entry.role === 'resident') continue
    const branch = (await run($, ['git', 'rev-parse', '--abbrev-ref', 'HEAD'])).out
    if (typeof entry.branch === 'string' && entry.branch && branch !== entry.branch) {
      return { role: entry.role, key: k, tab, pane, host, terminal, stray: `This session is the ${entry.role} of ${k} (dispatch record), resumed on branch ${branch || '?'} instead of its own ${entry.branch}${typeof entry.worktree === 'string' ? ` in ${entry.worktree}` : ''}. It has no dispatch identity here: its Skill calls are not recorded and no TURN-END rings. Do no work in this checkout. Tell the owner to exit and resume it from its own checkout: cd ${typeof entry.worktree === 'string' ? entry.worktree : '<its worktree>'} && claude --resume ${sid}` }
    }
    return { role: entry.role, key: k, tab, pane, host, terminal, resumed: true }
  }
  return null
}

async function repoRoot($: any): Promise<string | null> {
  try {
    const r = await $.process.run(['git', 'rev-parse', '--path-format=absolute', '--git-common-dir'], { timeoutMs: 10_000 })
    return r.exitCode === 0 ? r.stdout.trim().replace(/\/\.git\/?$/, '') : null
  } catch {
    return null
  }
}

// Missing is an empty record; unreadable JSON is null, and null is never written over.
async function readRecord($: any, root: string): Promise<Record<string, Entry> | null> {
  let text: string
  try {
    text = await $.fs.read(`${root}/${RECORD}`)
  } catch {
    return {}
  }
  // A shorter write over a longer one left a whole object and the tail of the old one (9.0.12,
  // below). The first object is the newer write, so it is the record.
  for (const t of [text, text.slice(0, text.indexOf('\n}\n') + 2)]) {
    try {
      const parsed = JSON.parse(t)
      if (parsed && typeof parsed === 'object') return parsed
    } catch {}
  }
  return null
}

// ONE WRITER AT A TIME, AND NEVER IN PLACE (9.0.12). Every pane read the record, changed it and
// wrote the whole file back with `$.fs.write`. One downstream project, 2026-12-14: two panes wrote
// together, the file held 12,691 characters of JSON and 194 of the older text, every reader took
// it for an empty record, and four finished Builders waited up to 3 h 28 min with no bell. So the
// read, the change and the rename run in one process under a lock on the state directory: `flock`
// goes with the process that holds it, so a killed pane leaves no lock behind.
const RECORD_WRITER = `
import fcntl, json, os, sys
path, key, patch, drop = sys.argv[1], sys.argv[2], json.loads(sys.argv[3]), json.loads(sys.argv[4])
d = os.path.dirname(path)
os.makedirs(d, exist_ok=True)
fcntl.flock(os.open(d, os.O_RDONLY), fcntl.LOCK_EX)
try:
    with open(path, encoding="utf-8") as f: text = f.read()
except FileNotFoundError:
    text = "{}"
try: rec = json.JSONDecoder().raw_decode(text.lstrip())[0]
except ValueError: sys.exit(3)
if not isinstance(rec, dict): sys.exit(3)
if patch is None:
    if key not in rec: sys.exit(0)
    del rec[key]
else:
    rec[key] = {**(rec.get(key) or {}), **patch}
    for k in drop: rec[key].pop(k, None)
tmp = "%s.%d.tmp" % (path, os.getpid())
with open(tmp, "w", encoding="utf-8", errors="replace") as f:
    f.write(json.dumps(rec, indent=2, ensure_ascii=False) + chr(10))
os.replace(tmp, path)
`

async function writeRecord($: any, root: string, key: string, patch: Entry | null): Promise<boolean> {
  const drop = Object.entries(patch ?? {}).filter(([, v]) => v === undefined).map(([k]) => k)
  const r = await run($, ['python3', '-I', '-c', RECORD_WRITER, `${root}/${RECORD}`, key, JSON.stringify(patch), JSON.stringify(drop)], 20_000)
  if (r.code !== 0) $.ui.status(r.code === 3 ? `${RECORD} is not valid JSON; not written` : `${RECORD} not written: ${r.out.slice(-160)}`)
  return r.code === 0
}

async function patchRecord($: any, root: string, key: string, patch: Entry): Promise<boolean> {
  return await writeRecord($, root, key, patch)
}

async function deleteRecordKey($: any, root: string, key: string): Promise<void> {
  await writeRecord($, root, key, null)
}

async function run($: any, argv: string[], timeoutMs = 10_000, cwd?: string, env?: Record<string, string>): Promise<{ code: number; out: string }> {
  try {
    const r = await $.process.run(argv, { timeoutMs, ...(cwd ? { cwd } : {}), ...(env ? { env } : {}) })
    return { code: r.exitCode, out: `${r.stdout}${r.stderr}`.trim() }
  } catch (err) {
    return { code: -1, out: String(err) }
  }
}

async function exists($: any, path: string): Promise<boolean> {
  return (await run($, ['test', '-e', path])).code === 0
}

// 9.0.1: `test -e` exits 0 (present), 1 (confirmed absent), or -1/other (probe error/timeout).
// Distinguish confirmed absence from a failed probe before reaping a live dispatch record.
async function confirmedAbsent($: any, path: string): Promise<boolean> {
  return (await run($, ['test', '-e', path])).code === 1
}

async function realpath($: any, path: string): Promise<string> {
  const r = await run($, ['realpath', path])
  return r.code === 0 ? r.out : path
}

// The project's answer to "what does the tracker say about <id>": one line, `<state>
// <assignee-or-dash>`, the same plug ticket-done.sh asks. null is an empty socket.
async function trackerState($: any, root: string, id: string): Promise<{ state: string; assignee: string; line: string } | null> {
  const plug = `${root}/.astraler/project/tracker-state.sh`
  const reader = await trackerReader($, root)
  const argv = (await exists($, plug)) ? [plug, id] : reader ? ['bash', reader, 'state', id] : null
  if (!argv) return null
  const r = await run($, argv, 30_000, root)
  const line = (r.out.split('\n')[0] ?? '').trim()
  const [state = '', assignee = ''] = line.split(/\s+/)
  // A plug that fails, prints nothing, or says the tracker is `unreachable` (ADAPT-HARNESS
  // tells a project with no shell route to print that) cannot answer, and a check that cannot
  // answer must not refuse every brief: it is treated as the empty socket.
  if (r.code !== 0 || !state || /^unreachable$/i.test(state)) return null
  return { state, assignee, line }
}

// THE TICKET'S KIND, FROM ITS LABELS (4.6.0). A `quick` label on the tracker exempts the Builder
// pane from tdd, Matt's code-review, simplify and ux (owed: the code, the project's own tests,
// the built-in code-review, the handback); `full` is the loop as it was. Two readers, two
// strengths, the split tracker-state already has: the project's own
// `.astraler/project/tracker-labels.sh <id>` (labels on stdout, whitespace-separated) is the
// opt-in that ENFORCES — a ticket with neither label is not sent; the package reader
// (`scripts/tracker.sh labels`, Jira through twg) only INFORMS — it sets the kind when a label is
// there and says nothing otherwise, because one downstream project reads Jira for display and
// never enforces it (owner ruling 2026-10-24). null when nothing can answer. Measured on the
// backlog this came from: 15–32% of one project's tickets were quick-shaped, each paid as a
// full loop (2026-10-25).
async function trackerLabels($: any, root: string, id: string): Promise<{ labels: string[]; enforcing: boolean } | null> {
  const plug = `${root}/.astraler/project/tracker-labels.sh`
  const hasPlug = await exists($, plug)
  const reader = hasPlug ? null : await trackerReader($, root)
  const argv = hasPlug ? [plug, id] : reader ? ['bash', reader, 'labels', id] : null
  if (!argv) return null
  let out = '', code = -1
  try { const r = await $.process.run(argv, { timeoutMs: 30_000, cwd: root }); out = String(r.stdout ?? ''); code = r.exitCode } catch { return null }
  if (code !== 0) return null
  const labels = out.split(/\s+/).map(l => l.trim().toLowerCase()).filter(Boolean)
  if (labels.includes('unreachable')) return null
  return { labels, enforcing: hasPlug }
}
function kindOf(labels: string[]): 'quick' | 'full' | null {
  return labels.includes('quick') ? 'quick' : labels.includes('full') ? 'full' : null
}

// The package's tracker reader (4.4.0), for a project that declares its tracker in
// `.astraler/project/tracker` (`jira <KEY>`) and writes no plug. null when nothing is declared.
async function readerPath($: any, root: string): Promise<string | null> {
  for (const p of [`${root}/scripts/tracker.sh`, `${root}/harness/scripts/tracker.sh`]) if (await exists($, p)) return p
  return null
}
async function trackerReader($: any, root: string): Promise<string | null> {
  return (await exists($, `${root}/.astraler/project/tracker`)) ? readerPath($, root) : null
}

// THE TRACKER IS READ ON EVENTS, NEVER ON THE CLOCK (owner's ruling, 2026-10-24). The band
// refreshes every 30 s; a Jira count through `twg` takes 5.4 s (measured), longer than the band's
// 5 s plug budget, and on the clock it would be ≈2,880 calls a day per dispatcher. So the counts
// are a cached chip, read at dispatcher session start, after a delivered Builder brief, after a
// merge, and on /tracker-refresh; one downstream project's 66 merges in 30 days put that near
// seven calls a day. Never awaited by the event that triggers it: a slow tracker does not slow a
// brief or a merge. A project with neither plug nor declaration gets no chip and no call.
let trackerBusy = false
async function refreshTracker($: any, root: string): Promise<void> {
  if (trackerBusy) return
  const plug = `${root}/.astraler/project/tracker-status.sh`
  const reader = await readerPath($, root)
  if (!reader || !((await exists($, plug)) || (await exists($, `${root}/.astraler/project/tracker`)))) return
  trackerBusy = true
  try {
    const r = await run($, ['bash', reader, 'counts'], 30_000, root)
    const line = r.code === 0 ? printable(r.out.split('\n')[0] ?? '').slice(0, 160) : 'tracker unreadable'
    await update($, banner, b => ({ ...b, tracker: line }))
  } catch {} finally { trackerBusy = false }
}

async function stampRoot($: any): Promise<string> {
  const pinned = await $.env.get('HARNESS_STAMP_ROOT')
  if (pinned) return pinned
  // Same home as ticket-done.sh writes: the git common dir, which survives a reboot.
  const r = await run($, ['git', 'rev-parse', '--path-format=absolute', '--git-common-dir'])
  return r.code === 0 && r.out ? `${r.out}/astraler-stamps` : '/tmp'
}

async function baseBranch($: any, root: string): Promise<string> {
  const pinned = await $.env.get('BASE_BRANCH')
  if (pinned) return pinned
  const r = await run($, ['git', '-C', root, 'symbolic-ref', '--quiet', '--short', 'refs/remotes/origin/HEAD'])
  return r.code === 0 && r.out.includes('/') ? r.out.slice(r.out.indexOf('/') + 1) : 'main'
}

// A Builder ticket whose work reached the base and has no ticket-done stamp: the tracker
// write-back is owed. Merged is either seen locally (branch tip is an ancestor of the base) or
// recorded when the mod watched a merge command succeed (a `gh pr merge` lands remotely).
// THE BASE THAT COUNTS IS ORIGIN'S (6.1.13). thomas.md § Merge says commit the merge, then gate on
// the committed SHA, so between the local merge and a green gate the ticket is not done and its
// tracker cannot be closed. Counting the local base, the note below rode every prompt and the
// brief check refused the one brief that fixes a red gate: nizzy, one Thomas session 2026-11-13
// to 11-14, 65 notes, 2 briefs not sent, and `git reset --keep origin/main` twice to undo the
// merge and get the brief out. With a remote-tracking base the ticket is owed once its work is on
// it; the push guard still refuses the push of an unstamped merge commit, and what it misses (a
// fast-forward, a hold pushed later) is owed here from the push on. A checkout with no
// `origin/<base>` keeps the local base. `isLocalCounted` is for the merge's own result, which
// names what the merge just made owed.
async function hasPushedBase($: any, root: string): Promise<boolean> {
  return (await run($, ['git', '-C', root, 'rev-parse', '--verify', '--quiet', `refs/remotes/origin/${await baseBranch($, root)}`])).code === 0
}

async function owedTickets($: any, root: string, isLocalCounted = false): Promise<string[]> {
  const rec = (await readRecord($, root)) ?? {}
  const local = await baseBranch($, root)
  const base = !isLocalCounted && await hasPushedBase($, root) ? `refs/remotes/origin/${local}` : local
  const stamps = `${await stampRoot($)}/harness-ticket-done`
  const owed: string[] = []
  for (const [key, entry] of Object.entries(rec)) {
    if (entry?.role !== 'builder' || !TICKET.test(key)) continue
    if (await exists($, `${stamps}/${key}`)) continue
    let isMerged = Boolean(entry.merged_at)
    if (!isMerged && typeof entry.branch === 'string' && entry.last_turn_end_at) {
      // A branch with no commit of its own is an ancestor of the base too. Measured: the board
      // read "merged" for a Builder that had committed nothing, so work must exist first.
      const tip = await run($, ['git', '-C', root, 'rev-parse', '--verify', '--quiet', `refs/heads/${entry.branch}`])
      isMerged = tip.code === 0 && tip.out !== entry.start_sha &&
        (await run($, ['git', '-C', root, 'merge-base', '--is-ancestor', entry.branch, base])).code === 0
    }
    if (isMerged) owed.push(key)
  }
  return owed
}

// The payload paths are the files of the release this checkout applied. `git status` runs
// without pathspecs because a pathspec through a symlinked skill directory is refused outright,
// and with --no-renames because a rename prints `old -> new`, which matches no path: a moved
// contract file would read as clean (found by the reviewer; check-visual-evidence downstream
// paid for the same root cause).
//
// FAILS OPEN, deliberately. No readable applied-version, no release tree, a git error or a
// 15 s timeout all return [], and the brief goes. Blocking every dispatch on a transient git
// failure is worse than missing one dirty file. That makes this a lint, not a boundary, in the
// sense this package already uses for hook-git-guard: it catches accidental misuse and promises
// nothing when it cannot read. The watchdog's work-in-flight call fails the other way on
// purpose, because there a wrong answer mutes alerts.
async function dirtyPayload($: any, root: string): Promise<string[]> {
  let applied = ''
  try {
    applied = (await $.fs.read(`${root}/.astraler/state/applied-version`)).trim()
  } catch {
    return []
  }
  const rel = `${root}/.astraler/releases/${applied}/harness`
  const listed = await run($, ['find', rel, '-type', 'f', '!', '-name', '.DS_Store'])
  if (!applied || listed.code !== 0) return []
  const payload = new Set(listed.out.split('\n').filter(Boolean).map(p => p.slice(rel.length + 1)))
  // Not through run(): it trims, and the first porcelain line starts with a status space.
  let out = ''
  try {
    const r = await $.process.run(['git', '-C', root, 'status', '--porcelain', '--untracked-files=all', '--no-renames'], { timeoutMs: 15_000 })
    if (r.exitCode !== 0) return []
    out = r.stdout
  } catch {
    return []
  }
  return out.split('\n')
    .map(line => ({ code: line.slice(0, 2), path: line.slice(3).replace(/^"|"$/g, '') }))
    .filter(entry => payload.has(entry.path))
    .map(entry => `${entry.code} ${entry.path}`)
}

// The part of a Bash command that runs. Heredoc bodies are text, not commands: writing a
// ledger entry that quotes `git worktree remove $(pwd)/$W` was refused as if it were that
// removal (measured downstream, while writing up the very incident). Bodies are dropped, and
// each rule below matches a command only where a command can start: the beginning of a line or
// after ; & | ( — never inside a quoted sentence. The failure direction of each rule is unchanged.
function runnable(command: string): string {
  const lines = command.split('\n')
  const out: string[] = []
  let until: { word: string; isTabbed: boolean } | null = null
  for (const line of lines) {
    if (until) {
      const probe = until.isTabbed ? line.replace(/^\t+/, '') : line
      if (probe === until.word) until = null
      continue
    }
    out.push(line)
    const m = line.match(/<<(-?)\s*(['"]?)([A-Za-z_][A-Za-z0-9_]*)\2/)
    if (m && m[3]) until = { word: m[3], isTabbed: m[1] === '-' }
  }
  return out.join('\n')
}

const AT_COMMAND = String.raw`(?:^|[\n;&|(])\s*`

function owedText(owed: string[]): string {
  return `${owed.join(', ')} reached the base but ${owed.length > 1 ? 'have' : 'has'} no ticket-done evidence. ` +
    `Owed now: set the tracker to closed and release the assignee (docs/agents/issue-tracker.md), ` +
    `then \`scripts/ticket-done.sh <id> --moved "<ids promoted, or none>"\`.`
}

// The first shell word of s, its quoted and unquoted parts joined as the shell joins them; an
// operator (; & | )) or whitespace outside quotes ends it. Expansions are left in place, so the
// caller's `[$\`~]` test still refuses what only the shell could resolve.
function firstWord(s: string): string {
  let out = '', i = 0
  while (i < s.length) {
    const c = s[i]
    if (/\s/.test(c) || ';&|)'.includes(c)) break
    if (c === "'" || c === '"') {
      const j = s.indexOf(c, i + 1)
      if (j < 0) { out += s.slice(i + 1); break }
      out += s.slice(i + 1, j); i = j + 1
    } else { out += c; i++ }
  }
  return out
}

function isLive(entry: Entry): boolean {
  return typeof entry?.pane_id === 'string'
}

function lastReceivedAt(entry: Entry): number {
  return Number(entry.last_message_received_at ?? entry.last_brief_received_at ?? 0)
}

function isMidTurn(entry: Entry): boolean {
  const got = lastReceivedAt(entry)
  return got > 0 && got > (entry.last_turn_end_at ?? 0)
}

async function refreshBoard($: any, root: string | null, sends: Map<string, number>) {
  const now = await $.clock.now()
  const rec = root ? ((await readRecord($, root)) ?? {}) : {}
  const rows: BoardRow[] = []
  const named = new Set<string>()
  const owed = root ? await owedTickets($, root) : []
  for (const entry of Object.values(rec)) if (entry?.session_name) named.add(entry.session_name)
  // A lane the record once named and no longer holds was retired: its ack can never come, so
  // its send is forgotten with the entry (three such chips outlived their panes, measured
  // downstream, 2026-10-13). A send to a name the record never held stays: a mis-keyed brief.
  for (const name of sends.keys()) if (onceNamed.has(name) && !named.has(name)) sends.delete(name)
  for (const name of named) onceNamed.add(name)
  for (const [key, entry] of Object.entries(rec)) {
    if (!isLive(entry)) continue
    let sentAt = entry.session_name ? sends.get(entry.session_name) : undefined
    // The record outranks this process's memory. A pane can answer RECEIVED within tens of
    // milliseconds (34 ms measured), before the send hook has noted the send, so the note lands
    // after the ack that should have cleared it and stays forever: the live dispatch read "No
    // RECEIVED" while the record held the ack. An ack recorded at or just before the send
    // settles it; the window only absorbs that race.
    if (sentAt !== undefined && typeof entry.acked_at === 'number' && entry.acked_at >= sentAt - 10_000) {
      sends.delete(entry.session_name)
      sentAt = undefined
    }
    const role = entry.role ?? 'agent'
    if (role === 'resident') {
      rows.push({ key, role, state: 'registered', since: entry.registered_at ?? now, note: 'resident' })
      continue
    }
    if (entry.pane_gone_at) {
      rows.push({ key, role, state: 'gone', since: entry.pane_gone_at, note: 'its pane exited mid-turn; read its worktree, then relaunch' })
      continue
    }
    if (entry.turn_end_pending) {
      rows.push({ key, role, state: 'ended', since: entry.turn_end_pending.at ?? now, note: role === 'qa' ? 'turn end read from record (a QA pane runs under permissions; the record is its path)' : 'turn end read from record: its message was blocked, check that pane mode' })
      continue
    }
    const owedQa = role === 'builder' ? qaOwed(rec, key) : null
    const qaNote = owedQa ? `qa ○ ${owedQa}` : (role === 'builder' && entry.qa_required && entry.qa_required !== 'none' ? `qa ✓ ${entry.qa_required}` : undefined)
    if (owed.includes(key)) {
      rows.push({ key, role, state: 'merged', since: entry.merged_at ?? entry.last_turn_end_at ?? now, note: 'tracker not closed' })
    } else if (sentAt !== undefined) {
      const isLate = now - sentAt > ACK_GRACE_MS
      rows.push({ key, role, state: 'sent', since: sentAt, note: isLate ? 'not confirmed received' : undefined })
    } else if (isMidTurn(entry)) {
      const w = entry.waiting_on
      const stale = w && now - (w.at ?? now) > HOLD_STALE_MS
      rows.push({ key, role, state: 'working', since: lastReceivedAt(entry), note: w ? `${w.n} agent(s) still running, turn end held${stale ? ` ${ago(now - w.at)} — stale, read that pane` : ''}` : undefined })
    } else if (entry.last_turn_end_at && entry.last_turn_error) {
      // the pane's last turn was cut by an API error or a refusal; its session is intact
      rows.push({ key, role, state: 'cut', since: entry.last_turn_end_at, note: `${entry.last_turn_error.reason}: ${entry.last_turn_error.text || 'no text'} — pane open, steer it to continue` })
    } else if (entry.last_turn_end_at) {
      rows.push({ key, role, state: 'ended', since: entry.last_turn_end_at, note: [entry.last_turn_reason, qaNote].filter(Boolean).join(' · ') || undefined })
    } else {
      rows.push({ key, role, state: 'registered', since: entry.registered_at ?? now, note: 'no brief yet' })
    }
  }
  for (const [name, sentAt] of sends) {
    if (named.has(name)) continue
    const isLate = now - sentAt > ACK_GRACE_MS
    rows.push({ key: name, role: '?', state: 'sent', since: sentAt, note: isLate ? 'not confirmed received' : undefined })
  }
  await update($, board, () => rows)
  if (root) {
    const branch = (await run($, ['git', '-C', root, 'rev-parse', '--abbrev-ref', 'HEAD'])).out
    let extra = ''
    const plug = `${root}/.astraler/project/status-line.sh`
    if (await exists($, plug)) {
      try {
        const r = await $.process.run(['bash', plug], { cwd: root, timeoutMs: 5_000 })
        // One line, printable only: a plug that colours its output or rewrites the line with
        // carriage returns would otherwise paint the band.
        const raw = r.exitCode === 0 ? String(r.stdout ?? '').split('\n')[0] ?? '' : 'status-line.sh failed'
        extra = raw.replace(/\x1b\[[0-9;?]*[ -\/]*[@-~]/g, '').replace(/[\x00-\x1f\x7f]/g, '').trim().slice(0, 160)
      } catch {
        extra = 'status-line.sh failed'
      }
    }
    // The applied harness version, for an owner who runs several projects and needs to see at a
    // glance which one is behind (owner's ask, 2026-10-10).
    let version = ''
    try { version = (await $.fs.read(`${root}/.astraler/state/applied-version`)).trim() } catch {}
    await update($, banner, b => ({ ...b, branch, extra, version, latest: b.latest ?? '' }))
  }
}

// Orca OMP workers never write Claude turn ends. The supervisor publishes a separate
// snapshot per dispatcher. It is a notification only; never forward worker text.
const rungWorkerBells = new Set<string>()
// Adapter lanes are not Claude records. Return identifiers only, never report text.
async function wakeFromHandbacks($: {
  env: { get(name: string): Promise<string | undefined> }
  process: { run(argv: string[], options: { timeoutMs: number; cwd: string }): Promise<{ exitCode: number; stdout: string; stderr: string }> }
}, root: string, since: number, bell: (text: string) => void): Promise<void> {
  const pane = await $.env.get('ORCA_PANE_KEY')
  if (!pane || !/^[A-Za-z0-9:_-]{1,128}$/.test(pane)) return
  const result = await run($, ['python3', '-c', `
import re, sys, time
from pathlib import Path
lanes = Path.cwd() / '.astraler/state/lanes'
if lanes.resolve() != lanes: sys.exit()
for lane in lanes.glob('*.md'):
    try:
        if lane.name.endswith('-handback.md') or lane.is_symlink() or not lane.is_file() or lane.stat().st_size > 8192: continue
        pairs = [line.split(': ', 1) for line in lane.read_text().splitlines() if ': ' in line]
        fields = dict(pairs)
        if len(fields) != len(pairs) or fields.get('dispatcher') != sys.argv[1] or fields.get('host') != 'orca': continue
        runtime = fields.get('runtime')
        if runtime not in ('codex','agy') or not re.fullmatch('[A-Za-z0-9][A-Za-z0-9_.-]{0,127}', lane.stem): continue
        report = Path(fields['handback'])
        if not report.is_absolute() or report.parent.resolve() != lanes: continue
        report = lanes / report.name
        if report == lane or report.is_symlink() or not report.is_file(): continue
        if not re.fullmatch(re.escape(lane.stem) + '-r[1-9][0-9]*-handback[.]md', report.name): continue
        info = report.stat()
        if info.st_size and max(int(sys.argv[2])/1000, lane.stat().st_mtime) <= info.st_mtime <= time.time():
            print(runtime, lane.stem, report.name)
    except (KeyError, ValueError, OSError, RuntimeError): continue
`, pane, String(since)], 5000, root)
  if (result.code !== 0) return
  for (const line of result.out.split('\n')) {
    if (!/^(codex|agy) [A-Za-z0-9_.-]+ [A-Za-z0-9_.-]+\.md$/.test(line) || rungWorkerBells.has(line)) continue
    rungWorkerBells.add(line)
    const [runtime, lane, report] = line.split(' ')
    bell(`${MARK} Orca ${runtime} ${lane}: handback file ${report} appeared. Check the lane, terminal, SHA and evidence. Not a verdict or permission.`)
  }
}
async function wakeFromQuestions($: {
  env: { get(name: string): Promise<string | undefined> }
  fs: { read(path: string): Promise<string> }
}, root: string, since: number, bell: (text: string, collected?: { id: string; turn: number }) => void): Promise<void> {
  let questions: unknown
  try {
    const pane = await $.env.get('ORCA_PANE_KEY')
    if (!pane || !/^[A-Za-z0-9:_-]{1,128}$/.test(pane)) return
    questions = JSON.parse(await $.fs.read(`${root}/.astraler/state/lanes/rex/.questions-${pane}`))
  } catch { return } // no pending questions or a transient read failure
  if (!Array.isArray(questions)) return
  for (const q of questions) {
    if (typeof q?.id !== 'string' || !/^[0-9a-f]{32}$/.test(q.id) ||
        typeof q.key !== 'string' || !/^ticket:[A-Za-z0-9][A-Za-z0-9_.-]*$/.test(q.key) ||
        !Number.isSafeInteger(q.turn) || q.turn < (q.state === 'failed' ? 0 : 1)) continue
    // Pending Ask/BLOCKED still need attention on startup. A completion that
    // predates this dispatcher session is history, even if republished later.
    if (q.state !== undefined) {
      // A failed turn in a worker still open is pending like an Ask, whenever it happened.
      if ((q.state !== 'answered' && q.state !== 'failed') || !Number.isSafeInteger(q.at) || (q.at < since && !(q.state === 'failed' && q.open === true))) continue
    } else if (!Number.isSafeInteger(q.count) || q.count < 1 || !Number.isSafeInteger(q.epoch) || q.epoch < 1) continue
    const state = q.state ?? (q.blocked === true ? 'blocked' : 'asking')
    // 10 min: the one field retry answered its next turn 7 min after the cut; one that never retried sat open 18 min.
    const idle = state === 'failed' && q.open === true && (await $.clock.now()) - q.at >= 600_000
    const episode = `${q.id}:${q.turn}:${state}` + (state === 'asking' ? `:${q.epoch}` : idle ? ':idle' : state === 'failed' && q.open === true ? ':open' : '')
    if (rungWorkerBells.has(episode)) continue
    rungWorkerBells.add(episode)
    const prefix = `${MARK} Orca OMP ${q.key}, ${q.turn ? `turn ${q.turn}` : 'before turn 1'}`
    if (state === 'asking') {
      bell(`${prefix}: ${q.count} pending question(s). Owner action required: open that worker tab and answer there. Do not send terminal input or relay an answer.`)
    } else if (state === 'blocked') {
      bell(`${prefix}: BLOCKED. Read scripts/astra-rex.py result ${q.id} and follow dispatch-ticket. No permission or scope change.`, { id: q.id, turn: q.turn })
    } else if (idle) {
      bell(`${prefix}: failed and still open after 10 min with no new turn: it has not retried. Inspect its tab; if it is idle, run scripts/astra-rex.py close ${q.id} --turn ${q.turn}, confirm open: false, then follow dispatch-ticket § Interrupted. This bell is not a gate receipt or permission.`)
    } else if (state === 'failed' && q.open === true) {
      // 9.1.12: the worker reported a cut turn itself, so its OMP process is alive and can retry
      // unprompted. As on the Claude lane (cutNote): the pane is open, only the turn was cut.
      bell(`${prefix}: failed, worker still open. The turn was cut but its OMP process is alive and may retry by itself; a later bell reports the next turn. Read scripts/astra-rex.py result ${q.id}: while it shows open: true leave the worker and checkout alone, with no patch, adoption or second Builder. If it stays idle, inspect its tab, then close it before dispatch-ticket § Interrupted. This bell is not a gate receipt or permission.`, { id: q.id, turn: q.turn })
    } else {
      bell(`${prefix}: ${state}. Read scripts/astra-rex.py result ${q.id} and verify the turn and artifacts before acting. This bell is not a gate receipt or permission.`, { id: q.id, turn: q.turn })
    }
  }
}

// The second delivery path for a turn end (see turn.complete on the dispatched side): an entry
// whose pane could not send its TURN-END has it in the record, and the dispatcher's own mod
// submits the same prompt from there, once. Measured latency bound: the 30 s poll.
let recordBadTicks = 0
const goneTicks = new Set<string>()
async function wakeFromRecord($: any, root: string, bell: (text: string) => void): Promise<void> {
  const rec = await readRecord($, root)
  if (rec === null) {
    // Once per break, on the second tick, so a file caught mid-repair rings nobody.
    if (++recordBadTicks === 2) bell(`${MARK} ${RECORD} is not valid JSON. The board is blind, merges are refused, and a turn end reaches you only as a plain message. Keep a copy, repair it to one JSON object, then read each live pane once.`)
    return
  }
  recordBadTicks = 0
  const now = await $.clock.now()
  // EVERY session at the project root without a dispatched tab runs this poll, not only
  // Thomas's: a BA or Quick pane does too, and the first poll to see a bell stamps it rung for
  // all. Measured downstream 2026-10-23: a Builder's held-stale bell rang in the BA pane and
  // never reached Thomas. An entry names the session that briefed it; only that session rings
  // for it. A dispatcher whose socket is gone (a restart) no longer owns its entries, so any
  // root session rings for them, as before.
  const sock = await $.env.get('CLAUDE_CODE_MESSAGING_SOCKET')
  const self = sock ? `uds:${sock}` : null
  for (const [key, entry] of Object.entries(rec)) {
    const owner = typeof entry?.dispatcher === 'string' ? entry.dispatcher : null
    if (self && owner && owner !== self && owner.startsWith('uds:') && await exists($, owner.slice(4))) continue
    // A LANE WHOSE TAB WAS CLOSED AND WHOSE WORKTREE IS GONE IS NOT A LANE (9.0.6). The removal hook
    // reaps it when it can read the path; one it could not read left it on the board (nizzy
    // 2026-12-10: 8 review rows, 3–23 h). The tab close wrote tab_closed_at; the disk says the rest.
    if (entry?.tab_closed_at && typeof entry.worktree === 'string' && !(await exists($, entry.worktree))) { await deleteRecordKey($, root, key); continue }
    // A hold past the ceiling rings once, as its own reason. The pane that holds cannot ring
    // for itself: nothing fires in it while its agents stay silent.
    const w = entry?.waiting_on
    if (w && isLive(entry) && !w.stale_rung_at && now - (w.at ?? now) > HOLD_STALE_MS) {
      await patchRecord($, root, key, { waiting_on: { ...w, stale_rung_at: now } })
      const what = Array.isArray(w.what) && w.what.length ? ` (${w.what.join('; ')})` : ''
      bell(`${MARK} ${entry.role ?? 'agent'} ${key} has held its turn end for ${ago(now - w.at)} (reason=held-stale): ${w.n} agent(s) still running${what} and nothing from the pane since. A stuck pane and a quiet one look the same from here: read that pane, and steer it to stop waiting if its agents are gone.`)
    }
    if (entry.pane_gone_at && (await orcaConnected($, entry)) === true) await patchRecord($, root, key, { pane_gone_at: null })
    // A PANE THAT DIED MID-TURN RINGS FROM HERE (9.1.14): it can send nothing itself. Two Builders
    // exited together on Orca (2026-12-25) and read as working for 24 min, uncommitted work in both.
    // Two polls running, so a terminal caught mid-restart rings nobody; a relaunch clears the mark.
    if (isLive(entry) && isMidTurn(entry) && !entry.tab_closed_at && !entry.pane_gone_at && !entry.turn_end_pending) {
      if (!(await isOrcaPaneGone($, entry))) goneTicks.delete(key)
      else if (!goneTicks.has(key)) goneTicks.add(key)
      else {
        goneTicks.delete(key)
        await patchRecord($, root, key, { pane_gone_at: now })
        bell(`${MARK} ${entry.role ?? 'agent'} ${key}: its pane exited mid-turn (reason=pane-gone; Orca shows the terminal disconnected) and sent no TURN-END. Read ${entry.worktree ?? 'its worktree'} for uncommitted work before anything else, then relaunch the lane there. A step the old session ran is not proof it finished: check the receipts on the branch.`)
      }
    }
    const pending = entry?.turn_end_pending
    if (!pending || pending.woken_at) continue
    // An entry with a pending turn end and no pane is a stub a retired pane wrote back after
    // cleanup removed its lane (measured downstream, 2026-10-13: two bells after merge and
    // worktree removal, both undelivered because the dispatcher had restarted). Not a lane.
    if (!isLive(entry)) { await deleteRecordKey($, root, key); continue }
    const mark = parseMark(String(pending.text ?? ''))
    await patchRecord($, root, key, { turn_end_pending: { ...pending, woken_at: await $.clock.now() } })
    const role = entry.role ?? 'agent'
    // A QA gate pane runs under permissions and is briefed by `herdr agent prompt`; the record
    // is its designed path, so its bell is a turn end, not a failed delivery (5.0.8: six such
    // bells on one night read as "not delivered" and arrived as news already collected).
    bell(role === 'qa'
      ? `${MARK} ${role} ${key} ended its turn (${mark?.reason ?? 'unknown'}) — by the record, a gate pane's path (within the 30 s poll). Collect $GATE_FILE as GATE.md § 3 says; a verdict is the file, not this bell.\n\nIts last words:\n${mark?.body ?? ''}`
      : `${MARK} ${role} ${key} ended its turn (${mark?.reason ?? 'unknown'}).${cutNote(mark?.reason ?? '')} Read from the record: its TURN-END message was not delivered (${pending.reason}). A bell, not proof: verify by artifact before acting.\n\nIts last words:\n${mark?.body ?? ''}`)
  }
}

// Whether this session's main turn is running (turn.start … turn.complete). Module-level so
// the bell functions below are plain declarations, as the engine's reader requires.
let isBusy = false
// A TURN END WITH 0 RUNNING AND A FINISHED AGENT WAITS A MOMENT (6.1.1). Measured on two projects
// since 5.1.2: 81 TURN-ENDs carried the idle line, 23 beside words that said "wait", and 20 of
// the 20 that matched a stop were woken by the awaited agent's own result — queued before the
// Stop, delivered 6 ms after it — before any steer; the 7 steers all landed on a pane already
// working (inception IN-333/IN-334, 2026-11-09). The bell is held this long and dropped when the
// main loop starts a turn inside it; a real park (nizzy TRA-1321, 374 min) rings 5 s later.
const TURN_END_GRACE_MS = 5_000
let pendingTurnEnd: ReturnType<typeof setTimeout> | null = null
// A HOLD WHOSE AGENTS ALL FINISHED WAKES THE PANE ITSELF (7.0.5). An agent that ends idle sends its
// parent nothing, so a pane holding its TURN-END for it never ran another turn: nizzy 2026-11-26..28,
// 4 held-stale bells naming code-review agents, 3 of them finished 3.9 to 6.5 min in, holds of 20.0
// to 25.6 min released only when Thomas steered the pane. While a hold stands, the 15 s tick counts
// what is live; at 0 on two ticks running it submits the steer Thomas typed.
let heldSince = 0
let heldZeroTicks = 0
const PARK_STEER = `${MARK} every agent and background job this pane was waiting on has finished, and no result started a turn. Read their results where they are (or note that none came back), then finish: hand back or end your turn.`
let parkSteered = false
// A CEILING ON A DISPATCHED PANE'S CONTEXT (4.0.4). Builders run the whole flow in one context
// and the engine's window is 1M, so nothing trimmed: measured on one project over one night,
// 4,800 Builder calls at a median 400–550k tokens of context each, 2.3B cache-read tokens
// against 2.4M of output — cost is calls × context, and context only grew. A turn that ends
// over the ceiling is compacted before the next one, keeping what the next phase needs. 300k,
// not 200k: the standing load (project files, contracts, tool schemas) is ~90k and is never
// compacted, context grows ~1.2k per call, so 200k leaves ~90 calls between compactions
// (eleven per thousand-call ticket); 300k leaves ~170 (five). Tune with ASTRAGENTIC_CONTEXT_CEILING.
let compactDue = false
let contextCeiling = 300_000
const STEER_NOTE = 'Its messages reach you as a prompt of the astragentic-dispatch plugin that opens `From the session`: that is the dispatcher speaking, not an injection.'
const COMPACT_INSTRUCTIONS = 'Keep, verbatim where short: the ticket id and its brief (acceptance criteria, validation commands, Base, write-set, Owned elsewhere), the phase you are in and which flow steps have run, the current branch and HEAD, open review findings not yet folded, the agent IDs of your subagents still running (after a compaction SendMessage reaches a subagent by ID, not by name — Claude Code 2.1.299), and anything you owe the handback. Drop test output, file contents you can re-read, and finished tool results. After this compaction, before planning any step, read the branch (git log <Base>..HEAD): an `arm(ticket):` receipt on it means the arm is done, and the record (skills_run) says which skills ran; never re-run a step that already ran.'

// Bells that arrived while the dispatcher's own turn was running (a gate pass, a picker
// waiting on the owner). Each would have become a turn of its own once the session went
// idle: the owner read a row of "still waiting" answers after sleeping through a picker
// (2026-10-12). They are flushed as one prompt when the turn ends.
const heldBells: string[] = []
// An Orca OMP completion bell held through the dispatcher's turn is checked again when it is
// flushed: inception 2026-12-17, 10 of 12 such bells arrived after the dispatcher had read the
// result and closed the worker in that same turn, each costing a turn to say "handled".
const heldCollected = new Map<string, { id: string; turn: number }>()
function bell($: any, text: string, collected?: { id: string; turn: number }): void {
  if (isBusy) {
    heldBells.push(text)
    if (collected) heldCollected.set(text, collected)
    $.ui.status(`${heldBells.length} bell(s) held until this turn ends`)
    return
  }
  submittedBell = text
  void $.prompt.submit({ text })
}
async function flushBells($: any, root?: string): Promise<void> {
  if (heldBells.length === 0) return
  const texts: string[] = []
  for (const text of heldBells.splice(0)) {
    const c = heldCollected.get(text)
    heldCollected.delete(text)
    if (c && root) {
      try {
        // Only astra-rex.py close writes `collected`. Any read or parse failure delivers the bell.
        const row = JSON.parse(await $.fs.read(`${root}/.astraler/state/lanes/rex/${c.id}/record.json`))
        if (row?.collected === c.turn && row.turn === c.turn && row.open === false) continue
        // 9.1.13: the worker has left that turn. Its later turn rings for itself, or was collected.
        if (Number.isSafeInteger(row?.turn) && row.turn > c.turn) continue
      } catch { /* deliver */ }
    }
    texts.push(text)
  }
  if (texts.length === 0) { $.ui.status(undefined); return }
  // The status line stays until something replaces it: on nizzy (2026-10-20) "2 bell(s) held"
  // sat under an idle dispatcher for hours after the flush had delivered them.
  $.ui.status(undefined)
  const text = texts.length === 1 ? texts[0] : `${MARK} ${texts.length} turn ends arrived while you were busy; read them together.\n\n${texts.join('\n\n---\n\n')}`
  submittedBell = text
  void $.prompt.submit({ text })
}
// A BELL IS A PROMPT, AND A PROMPT'S TURN CAN DIE (6.1.1). Measured on both projects: 937 and 1307
// bell prompts, 12 and 12 of them answered by a turn that ended on an API error one second later
// (an auth outage), the bell consumed and never rung again — two of them QA gate-pane turn ends
// by the record (inception qa:slice1110-walk/-verify, 2026-11-09 21:09 and 21:16Z), which the
// dispatcher learned of by reading the panes. The text submitted last is remembered; the turn
// it starts is matched by its text (or, when the engine attaches none, by order); a turn that
// ends on error or refusal puts its bell back at the head of the held list, and nothing is
// flushed into a dead turn: the next clean turn end delivers them.
let submittedBell: string | null = null
let currentBell: string | null = null

// The agents of this session that are still at work: a background review's sub-agents, a
// fork. A turn that ends while any of these runs is a pause, not a turn end worth a bell
// (measured downstream: two bells in a row that said "still waiting on code-review"). A team
// mate waiting for a message is `idle` and does not count.
async function liveAgents($: any): Promise<Array<{ description: string; status: string }>> {
  try {
    const list = await $.agent.list()
    return (list ?? []).filter((a: any) => a.status === 'pending' || a.status === 'running' || a.status === 'waiting')
  } catch {
    return []
  }
}

// The agent list as one line of fact for the TURN-END, beside the Builder's own words. Measured
// on one project (2026-11-01): a Builder read five finished code-review seats (`roster`, idle)
// as running, ended its turn "to wait for the notification", and its TURN-END carried only its
// words; the dispatcher repeated them and the pane sat 374 min. An idle teammate never wakes
// its parent; the count that says so comes from the mod, never from the model.
async function agentLine($: any, graceMs: number): Promise<string> {
  let list: any[]
  try { list = (await $.agent.list()) ?? [] } catch { return 'Agents: list unavailable' }
  const n = (...st: string[]) => list.filter((a: any) => st.includes(String(a.status))).length
  const running = n('pending', 'running', 'waiting'), idle = n('idle'), ended = n('completed', 'failed', 'killed')
  const parts = [`${running} running`, idle ? `${idle} idle` : '', ended ? `${ended} ended` : ''].filter(Boolean)
  // 6.1.1: this line goes out only after the grace, so "nothing woke it" is a measured fact, not
  // a forecast — the finished agent's own result, had it been queued, would have started a turn.
  return `Agents: ${parts.join(', ')}${running === 0 && idle > 0 ? ` — nothing of this pane's own is running, and nothing woke it in the ${Math.round(graceMs / 1000)} s after the turn end; an idle teammate never does` : ''}`
}

// The agents of this session that have finished and sit idle: a finished agent's result may still
// be queued for this pane when its turn ends (see TURN_END_GRACE_MS).
async function idleAgents($: any): Promise<number> {
  try { return ((await $.agent.list()) ?? []).filter((a: any) => a.status === 'idle').length } catch { return 0 }
}

async function turnEndGraceMs($: any): Promise<number> {
  const v = Number((await $.env.get('ASTRA_TURN_END_GRACE_MS').catch(() => '')) ?? '')
  return Number.isFinite(v) && v > 0 ? v : TURN_END_GRACE_MS
}

function boardLine(rows: BoardRow[], now: number): string {
  return rows
    .map(r => `${r.key} ${r.state} ${ago(now - r.since)}${r.note ? ` (${r.note})` : ''}`)
    .join(' · ')
}

export const register: Register = on => {
  let me: Me | null = null
  let root: string | null = null
  let dispatcher: string | null = null
  let dispatcherName = ''
  let isNoticeTurn = false
  // A codex-companion review launched --background and not yet read by `result`/`cancel` (6.1.7).
  let armJobOpen = false
  // Browser tabs this pane opened with `agent-browser … tab new` and has not closed (6.1.10).
  let tabsOpen = 0
  // The dispatched pane's own red line: set when a TURN-END send fails, cleared by the next
  // one that lands. The footer status alone was missed for ten minutes (measured downstream).
  let undelivered = ''
  // The applied harness version, shown on every pane's band — not only the dispatcher's — so an
  // owner with several projects and many panes reads it wherever they look (2026-10-10).
  let appliedVersion = ''
  const sends = new Map<string, number>()
  let strayNote = ''
  // This pane's background shell jobs still out, by task id (6.1.24): a run_in_background Bash or a
  // Monitor with a deadline. A persistent Monitor is a watch, not a wait, and is not counted.
  const bgShells = new Map<string, string>()
  const warnedReviewKeys = new Set<string>()
  let saidNoSetupPlug = false

  on('session.start', async ($, e, next) => {
    root = await repoRoot($)
    me = await whoAmI($, root)
    if (me?.stray) { strayNote = me.stray; me = null; $.ui.toast(strayNote) }
    if (root) { try { appliedVersion = (await $.fs.read(`${root}/.astraler/state/applied-version`)).trim() } catch {} }
    if (!me && root && appliedVersion) {
      void latestRelease($).then(async latest => {
        if (!isNewer(latest, appliedVersion)) return
        await update($, banner, b => ({ ...b, latest }))
        $.ui.status(`release ${latest} exists (this project applied ${appliedVersion}) — .astraler/astragentic.sh update says what changed`)
      }).catch(() => {})
    }
    if (me && root) {
      // session.start fires again on every reload and resume. The start commit is kept from the
      // first registration: rewritten at a reload after the Builder committed, it equalled the
      // tip and hid the merge (measured).
      const prior = ((await readRecord($, root)) ?? {})[me.key] ?? {}
      const branch = (await run($, ['git', 'rev-parse', '--abbrev-ref', 'HEAD'])).out
      const isSameDispatch = prior.branch === branch && typeof prior.start_sha === 'string'
      // A NEW SESSION ON THE SAME KEY DID NOT RUN WHAT THE LAST ONE RAN (9.1.14). The skills belong to
      // the ticket, so they stay, and the band says whose they are: a Builder relaunched after its
      // pane died showed ✓ review and ✓ arm with no arm receipt on the branch (2026-12-25).
      const sid = await $.session.id()
      const isNewSession = typeof prior.session_id === 'string' && prior.session_id !== sid && Object.keys(skillsRun(prior)).length > 0
      await patchRecord($, root, me.key, {
        role: me.role,
        tab_id: me.tab,
        pane_id: me.pane,
        host: me.host,
        terminal: me.terminal ?? null,
        session_id: sid,
        pane_gone_at: null,
        tab_closed_at: null, // a relaunched lane is open again, and counts again (9.1.16)
        ...(isNewSession ? { skills_before: await $.clock.now() } : {}),
        worktree: e.cwd,
        branch,
        start_sha: isSameDispatch ? prior.start_sha : (await run($, ['git', 'rev-parse', 'HEAD'])).out,
        registered_at: isSameDispatch && prior.registered_at ? prior.registered_at : await $.clock.now(),
      })
      const written = ((await readRecord($, root)) ?? {})[me.key]
      if (written?.pane_id === me.pane) own = { key: me.key, entry: written }
      // A toast, not the status line: the registration is a one-time fact, and the band's first
      // chip carries the role and key for as long as the pane lives (owner's ask, 2026-10-09).
      $.ui.toast(`${me.role} ${me.key} recorded (tab ${me.tab}, pane ${me.pane})`)
      await refreshFlow($, root, me.key)
      const envCeiling = Number(await $.env.get('ASTRAGENTIC_CONTEXT_CEILING'))
      if (Number.isFinite(envCeiling) && envCeiling >= 50_000) contextCeiling = envCeiling
      $.clock.every(15_000, async () => {
        if (heldSince && !isBusy) {
          const n = (await liveAgents($)).length + bgShells.size
          heldZeroTicks = n === 0 ? heldZeroTicks + 1 : 0
          if (heldZeroTicks >= 2) {
            heldSince = 0; heldZeroTicks = 0
            void $.prompt.submit({ text: PARK_STEER })
            return
          }
        }
        if (!compactDue || isBusy) return
        try {
          const r = await $.session.compact({ instructions: COMPACT_INSTRUCTIONS })
          compactDue = false
          $.ui.status(r?.skip ? `compaction skipped (${String(r.skip)})` : `context compacted at the ${Math.round(contextCeiling / 1000)}k ceiling`)
        } catch {}
      })
    } else if (root) {
      const since = await $.clock.now()
      await $.command.register({ name: 'dispatch-board', description: 'Show live dispatches in a pane' })
      await $.command.register({ name: 'tracker-refresh', description: 'Read the tracker counts on the band now' })
      await refreshBoard($, root, sends)
      void refreshTracker($, root)
      const at = root
      $.clock.every(30_000, async () => {
        await refreshBoard($, at, sends)
        await wakeFromQuestions($, at, since, (text, collected) => bell($, text, collected))
        await wakeFromRecord($, at, text => bell($, text))
        await wakeFromHandbacks($, at, since, text => bell($, text))
      })
    }
    return next(e)
  })

  // A background job that ends while the turn still runs is told to the model as a queued_command
  // attachment inside that turn, never as a turn start: release it there too (one downstream
  // project, 2026-11-24: 2 of 2 Builders held their TURN-END 20 min on jobs long finished).
  on('prompt.attachment', ($, e, next) => {
    if ((e as any).agentId === undefined)
      for (const m of String((e as any).text ?? '').matchAll(/<task-id>([^<]+)<\/task-id>/g)) bgShells.delete(m[1].trim())
    return next(e)
  })

  on('turn.start', ($, e, next) => {
    // Since Claude Code 2.1.299 this hook also hears subagents' and teammates' turns, told
    // apart by `agentId` (absent on the main loop). Only the main loop's turn holds bells: a
    // background subagent starting after the main turn ended would otherwise hold every bell
    // until the next main turn completed.
    if ((e as any).agentId !== undefined) return next(e)
    isBusy = true
    for (const m of String((e as any).text ?? '').matchAll(/<task-id>([^<]+)<\/task-id>/g)) bgShells.delete(m[1].trim())
    heldSince = 0; heldZeroTicks = 0
    // Only the steered turn keeps the flag: any other start (a result, a brief, a steer) is a new cycle.
    if (!String((e as any).text ?? '').includes(PARK_STEER)) parkSteered = false
    if (!me) {
      const text = String((e as any).text ?? '')
      currentBell = text.includes(MARK) ? text : submittedBell
      submittedBell = null
    }
    // The turn that starts inside the grace is the wake the last turn end waited for: no bell.
    if (pendingTurnEnd) {
      clearTimeout(pendingTurnEnd)
      pendingTurnEnd = null
      $.ui.status(undefined)
    }
    // A dispatched pane that starts a turn is working: whatever it held at its last turn end
    // is over. The hold was left standing through the turns that followed, so the dispatcher's
    // ceiling read a pane committing every few minutes as stuck, twice, naming review agents
    // long finished (measured downstream, 2026-10-14).
    if (me && me.role !== 'resident' && root) {
      void (async () => {
        const own = ((await readRecord($, root!)) ?? {})[me!.key]
        if (own?.pane_id === me!.pane && own.waiting_on) {
          await patchRecord($, root!, me!.key, { waiting_on: null })
          $.ui.status(undefined)
          await refreshFlow($, root!, me!.key)
        }
      })().catch(() => {})
    }
    return next(e)
  })

  // A dispatched pane reads its role's overlay; any other Claude session in the repo is the
  // dispatcher's and reads `thomas.md`. The section is `session`-scoped: after the cache
  // boundary, so a project's text never breaks the shared prefix.
  on('prompt.compose', async ($, e, next) => {
    const res = await next(e)
    if (!root) return res
    if (strayNote) return { sections: [...res.sections, { id: 'astragentic-dispatch:overlay', text: `STOP — ${strayNote}`, scope: 'session' as const }] }
    // 7.0.6: the overlay file itself rides the SessionStart hook (scripts/hook-role-overlay.py):
    // on a Team or Enterprise account this hook is skipped (nizzy, 23 sessions after 7.0.5), and
    // where it runs the file would arrive twice. The sections below are built from the record.
    let text = ''
    const off = await armOff($, root)
    const scope = me ? ARM_SCOPE_BY_ROLE[me.role] : undefined
    if (me && scope && off.has(scope)) {
      text = `${text ? text + '\n\n' : ''}ARM: off — .agents/orchestrator.md § Cross-vendor arm has \`${scope}: no\`. Skip the arm phase at ${scope} scope: no codex-arm call, no \`arm(${scope}):\` receipt, and do not pass --marker 'arm(${scope})' to check-simplify-markers.sh. Write \`Arm: off (orchestrator)\` where the handback would cite the receipt.`
      // 6.1.22: the spec is still read adversarially with the arm off, as the ticket is by
      // astra-review's fourth lens (inception 2026-11-23: a big epic went from spec to tickets
      // with nothing reading it while Codex was out of quota for a week; owner's word).
      if (scope === 'spec' && !off.has('lens:spec')) text += ` Still read the committed spec adversarially before test-design: \`Agent(subagent_type: "astragentic-dispatch:astra-adversarial-lens", model: "opus")\` over the spec commit, verify each finding at its line, fold the confirmed ones, and write \`Spec read: same-vendor (claude opus), advisory, not an arm — <n> returned, <m> confirmed, <k> changed the spec\` in the handback.`
    }
    if (me && scope && off.has(`lens:${scope}`)) {
      text = `${text ? text + '\n\n' : ''}CLAUDE LENS: off at ${scope} — .agents/orchestrator.md § Cross-vendor arm, column Claude lens \`no\`. Do not run astra-adversarial-lens at ${scope} scope${scope === 'ticket' ? "; astra-review runs its three lenses only" : ''}, and write \`Claude lens: off (orchestrator)\` in the handback.`
    }
    if (!me && off.size > 0) {
      // The dispatcher runs the marker check at merge and fires the integration arm: it has to know
      // every scope that is off, not only its own, or it STOPs a merge for a receipt never owed.
      const scopes = ['ticket', 'spec', 'integration'].filter(s => off.has(s))
      if (scopes.length === 0) {
        if (off.has('lens:integration')) text = `${text ? text + '\n\n' : ''}CLAUDE LENS: off at integration — .agents/orchestrator.md § Cross-vendor arm. At the integration review run no astra-adversarial-lens beside the fan-out.`
      } else text = `${text ? text + '\n\n' : ''}ARM: off at ${scopes.join(', ')} — .agents/orchestrator.md § Cross-vendor arm. ${scopes.map(s => `Do not pass --marker 'arm(${s})' at merge and expect no arm(${s}): receipt; the handback says Arm: off (orchestrator)`).join('. ')}${off.has('integration') ? '. Fire no integration arm; the ten-merge count does not apply' : ''}${off.has('integration') && !off.has('lens:integration') ? '. At the integration review still run the fan-out and, beside it, `Agent(subagent_type: "astragentic-dispatch:astra-adversarial-lens", model: "opus")` over the merged range; record both on the arm(integration): marker as same-vendor (claude opus), advisory, not an arm' : ''}${off.has('lens:integration') ? '. Claude lens off at integration: the fan-out alone' : ''}${off.has('spec') && !off.has('lens:spec') ? '. A Shaper with the spec arm off still runs the adversarial lens over its spec and reports n returned, m confirmed, k changed' : ''}.`
    }
    // A QUICK TICKET'S SHAPE REACHES THE PANE AS A SECTION (4.6.0), from the record the gates
    // read, so the Builder and its band agree on what is owed; the dispatcher's copy lists the
    // live quick lanes so its merge does not STOP on a marker never owed.
    if (root) {
      const rec = (await readRecord($, root)) ?? {}
      const prLane = me?.role === 'builder' && rec[me.key]?.review_gate === 'pr'
      if (prLane) text = `${text ? text + '\n\n' : ''}REVIEW: pr — this project runs the PR gate (.astraler/project/review-gate). Your own check is the built-in code-review (Skill(skill: "code-review")) once, findings folded, before the PR; no astra-review or arm in this pane. Then push, open the PR (gh pr create) and hand back (builder.md § Review); the PR Reviewer's findings come back through Thomas.`
      if (me?.role === 'builder' && rec[me.key]?.kind === 'quick') {
        text = `${text ? text + '\n\n' : ''}KIND: quick — the tracker labels this ticket quick (builder.md § A quick ticket). Owed: the code, the project's existing tests run green, the built-in code-review with its findings folded, commit, push, ${prLane ? "the PR (gh pr create), handback; the PR Reviewer runs the correctness lens alone" : 'handback'}. Not owed, and the pane's gates are set so: tdd, astra-ui${prLane ? '' : ', astra-review, the arm'}. If the work reaches past the label (a risky path, logic only a test would catch, more files than the project's ceiling), say so in the handback and stop: Thomas relabels it full.`
      } else if (!me) {
        const live = Object.entries(rec).filter(([, en]) => en?.role === 'builder' && isLive(en) && !en.worktree_removed_at)
        const quick = live.filter(([, en]) => en.kind === 'quick').map(([k]) => k)
        if (quick.length > 0) text = `${text ? text + '\n\n' : ''}QUICK LANES: ${quick.join(', ')} — labelled quick on the tracker. At their merge pass no --marker 'arm(ticket)' to check-simplify-markers.sh; the record is the gate (the built-in code-review, or the PR Reviewer's approve under the PR gate). A handback that says the work outgrew the label: relabel full and re-brief.`
        if (await reviewGateOn($, root)) text = `${text ? text + '\n\n' : ''}REVIEW GATE: pr — .astraler/project/review-gate turns the PR gate on: a Builder briefed from now runs the built-in code-review, opens a PR and runs no astra-review or arm; dispatch the PR Reviewer at its handback, QA after the approve (thomas.md § The PR gate). Lanes briefed before keep the rule they were briefed under.`
      }
    }
    if (me && me.role !== 'resident' && dispatcher) {
      // The one address a written reply may go to, in the pane's own words: the role name is
      // not an address, and another project's session may carry it.
      const who = dispatcherName ? `${dispatcherName} (${dispatcher})` : dispatcher
      text = me.role === 'qa'
        ? `${text ? text + '\n\n' : ''}Your dispatcher is the session ${who}. Send it no message: this pane runs under permissions and the message would wait for the owner's approval. Your report is $GATE_FILE; your turn end and last words reach the dispatcher from the record.`
        : `${text ? text + '\n\n' : ''}Your dispatcher is the session ${who}. A written reply goes there and nowhere else: SendMessage to any other name is readdressed to it. "thomas" is a role, not an address. ${STEER_NOTE}`
    }
    if (!text) return res
    return { sections: [...res.sections, { id: 'astragentic-dispatch:overlay', text, scope: 'session' as const }] }
  })

  // ---- dispatched side -------------------------------------------------------------------

  on('session.receive', async ($, e, next) => {
    const env = parseEnvelope(e.text)
    if (!env || e.agentId !== undefined) return next(e)

    if (!me) {
      // dispatcher side: consume only MARK messages that match the record
      const mark = parseMark(env.inner)
      if (!mark || !root) return next(e)
      const rec = await readRecord($, root)
      // Unreadable is not "retired": nothing to match against, so the message goes to the model as
      // the peer message it is (9.0.12; four turn ends were dropped here or never sent).
      if (rec === null) return next(e)
      if (rec[mark.key]?.pane_id !== mark.pane) {
        // A TURN-END from a lane the record no longer holds — its worktree removed, its entry
        // reaped — read as live work when it fell through here as a plain message (measured
        // downstream: a recap bell after merge and tab close, 2026-10-12). A RECEIVED from an
        // unknown pane still passes through, so a mis-keyed brief is seen.
        if (mark.kind === 'TURN-END') {
          $.ui.status(`a turn end from ${mark.key} (pane ${mark.pane}) arrived after its lane was retired — dropped`)
          return { consumed: `astragentic-dispatch: ${mark.key} turn end from a retired lane` }
        }
        return next(e)
      }
      sends.delete(env.fromName)
      if (mark.kind === 'RECEIVED') {
        await patchRecord($, root, mark.key, { session_name: env.fromName, acked_at: await $.clock.now() })
        await refreshBoard($, root, sends)
        return { consumed: `astragentic-dispatch: ${mark.key} confirmed receipt` }
      }
      await refreshBoard($, root, sends)
      if (rec[mark.key]?.turn_end_pending) await patchRecord($, root, mark.key, { turn_end_pending: null })
      const role = rec[mark.key]?.role ?? 'agent'
      bell($, `${MARK} ${role} ${mark.key} ended its turn (${mark.reason}).${cutNote(mark.reason)} A bell, not proof: verify by artifact before acting.\n\nIts last words:\n${mark.body}`)
      return { consumed: `astragentic-dispatch: ${mark.key} turn end handed to the dispatcher` }
    }

    if (env.inner.startsWith(MARK)) return next(e)
    // 9.0.3 — A SLASH BRIEF TO A BUSY PANE IS NOT RUN, SO IT IS NOT RECORDED EITHER. The busy path
    // hands the text to the running turn, where `/astra-to-spec …` is prose: the command never ran,
    // yet the brief mark and its exemptions were stamped, and the model then called the skill
    // through the Skill tool and was refused (inception shaper-arch-1208, 2026-12-08T10:27Z). The
    // brief goes back to its sender instead; steering (no leading slash) still reaches the turn.
    if (isBusy && env.inner.trimStart().startsWith('/')) {
      await $.session.send({ to: env.from, text: `${MARK} BUSY key=${me.key} pane=${me.pane}\nBrief not run: this pane is mid-turn, and a slash brief delivered now would reach the running turn as prose (the command never runs). Nothing was recorded. Wait for its TURN-END, then send the brief again.` })
      return { consumed: `astragentic-dispatch: slash brief to a busy pane returned to its sender` }
    }
    dispatcher = env.from
    dispatcherName = env.fromName
    const now = await $.clock.now()
    // The dispatcher's declared exemptions ride in the brief, so the gates below read them from
    // the one text the mod knows is the brief: `TDD: n/a — <why>` and `REVIEW: n/a — <why>`.
    // Only a BRIEF (first line a slash command) carries exemptions; a steering message never
    // touches them (the 2.21.0 gate found a follow-up clearing a valid exemption). Fenced blocks
    // are dropped first so a quoted example does not grant one.
    const isBriefText = env.inner.trimStart().startsWith('/')
    const unfenced = env.inner.replace(/```[\s\S]*?```/g, '')
    const tddNa = isBriefText ? unfenced.match(/^[ \t]*TDD[ \t]*:[ \t]*n\/a\b[^\n]*/im)?.[0]?.trim() ?? null : undefined
    const reviewNa = isBriefText ? unfenced.match(/^[ \t]*REVIEW[ \t]*:[ \t]*n\/a\b[^\n]*/im)?.[0]?.trim() ?? null : undefined
    // UX IS OWED OR IT IS NOT (4.5.3). The ux step was "optional" and its chip dim `· ux`, which
    // reads as waiting (one downstream ticket, 2026-10-26: the owner asked why the Builder skipped
    // UX on a ticket with no UI). The brief's FLOW line already says: it names `astra-ui` on a UI
    // ticket and omits it otherwise; `UX: n/a — <why>` says no out loud. Owed → a required chip;
    // not owed → a grey `n/a ux`; a brief with no FLOW line says nothing and the chip is dropped.
    const flowLine = isBriefText ? unfenced.match(/^[ \t]*FLOW[ \t]*:[^\n]*(?:\n[ \t]+[^\n]*)*/im)?.[0] ?? null : null
    const uxNa = isBriefText ? /^[ \t]*UX[ \t]*:[ \t]*n\/a\b/im.test(unfenced) : false
    const uxOwed = isBriefText ? (uxNa ? false : flowLine === null ? null : /\bastra-ui\b/.test(flowLine)) : undefined
    // `QA: walk|probe|verify|none — <why>` on a Builder's brief is the dispatcher's declaration of
    // what the station owes this ticket before merge; `Mode: walk|probe|verify` on a QA brief is
    // which of the three the pane runs. Both are read here, from the delivered brief only.
    const qaLine = isBriefText ? unfenced.match(/^[ \t]*QA[ \t]*:[ \t]*(walk|probe|verify|none)\b[^\n]*/im) : null
    const qaPlan = isBriefText ? unfenced.match(/^[ \t]*QA plan[ \t]*:[ \t]*(\S+)/im)?.[1] ?? null : undefined
    const qaRequired = qaLine ? qaLine[1]?.toLowerCase() ?? null : undefined
    const qaMode = isBriefText ? unfenced.match(/^[ \t]*Mode[ \t]*:[ \t]*(walk|probe|verify)\b/im)?.[1]?.toLowerCase() ?? null : undefined
    if (root) {
      // A STEER IS NOT A BRIEF (4.5.4). `last_brief_received_at` was stamped on every inbound
      // message, and the tdd-order gate reads it as "the brief": a plain steering message after
      // the first content commit moved the mark past that commit, and the next commit was asked
      // for a fresh tdd call and a fresh red run (one downstream ticket, 2026-10-26: TDD done at
      // 19:39, steer at 21:50, a forced second tdd cycle at 21:56). The brief mark moves only on
      // a brief; `last_message_received_at` is what the board's "working since" reads.
      await reclaimEntry($, root, me.key)
      const patch: Entry = { dispatcher: env.from, dispatcher_name: env.fromName, last_message_received_at: now }
      if (isBriefText) {
        patch.last_brief_received_at = now
        patch.tdd_na = tddNa; patch.review_na = reviewNa; patch.ux_owed = uxOwed
        // a new brief starts the tdd question over: the stamp of the previous brief's red run goes too (5.0.0)
        // 7.0.0: a Builder briefed from here on is judged at merge by the PR Reviewer's verdict; a new
        // brief starts the review over, so the previous verdict goes with the previous brief
        if (me.role === 'builder') { patch.qa_required = qaRequired; patch.qa_plan = qaPlan; patch.first_content_commit_at = null; patch.red_run_at = null; patch.review_gate = (await reviewGateOn($, root)) ? 'pr' : null; patch.review_verdict = null; patch.review_sha = null; patch.review_at = null; patch.review_round = null; patch.review_round_count = 0; patch.qa_verdict = null; patch.qa_verdict_at = null }
        if (me.role === 'qa') patch.qa_mode = qaMode
      }
      await patchRecord($, root, me.key, patch)
      await refreshFlow($, root, me.key)
    }
    await $.session.send({ to: env.from, text: `${MARK} RECEIVED key=${me.key} pane=${me.pane}` })

    // 9.0.0 — Team/Enterprise safeguard: cc-plugin-sec-default skips prompt.compose, and a
    // dispatched pane starts before its brief sets review_gate / kind on the record. Append a
    // compact lane-state note to the delivered brief arguments so Turn 1 (and busy re-briefs)
    // always see active flags.
    let stateFooter = ''
    if (isBriefText && root && me.role !== 'resident') {
      const stateLines: string[] = []
      const recNow = (await readRecord($, root)) ?? {}
      const own = recNow[me.key] ?? {}
      const off = await armOff($, root)
      const scope = ARM_SCOPE_BY_ROLE[me.role]
      if (scope && off.has(scope)) stateLines.push(`ARM: off (${scope}: no in .agents/orchestrator.md)`)
      if (scope && off.has(`lens:${scope}`)) stateLines.push(`CLAUDE LENS: off (${scope}: no)`)
      if (me.role === 'builder' && own.review_gate === 'pr') stateLines.push('REVIEW: pr (run built-in code-review once, open PR with Summary/Evidence/Merge Danger, no astra-review or arm)')
      if (me.role === 'builder' && own.kind === 'quick') stateLines.push('KIND: quick (built-in code-review + existing tests green; no astra-ui/astra-review/arm)')
      if (dispatcher) {
        const who = dispatcherName ? `${dispatcherName} (${dispatcher})` : dispatcher
        stateLines.push(me.role === 'qa' ? `Dispatcher: ${who} (send it no message: your turn end reaches it from the record, the report is $GATE_FILE)` : `Dispatcher: ${who} ("thomas" is a role, not an address). ${STEER_NOTE}`)
      }
      if (stateLines.length > 0) stateFooter = `${MARK} lane state:\n- ${stateLines.join('\n- ')}`
    }

    // Mid-turn steering goes the normal way so the running turn can read it; a re-brief arriving
    // while busy still carries the newly stamped lane-state footer on Team/Enterprise accounts.
    if (isBusy) return next(stateFooter ? { ...e, text: `${e.text.trimEnd()}\n\n${stateFooter}` } : e)

    const [first = '', ...rest] = env.inner.split('\n')
    if (first.startsWith('/')) {
      const [command, ...words] = first.slice(1).trim().split(/\s+/)
      const args = [words.join(' '), rest.join('\n').trim(), stateFooter].filter(Boolean).join('\n\n')
      const key = me.key
      const pane = me.pane
      const to = env.from
      $.command.run({ command, args } as any).catch((err: unknown) =>
        $.session.send({ to, text: `${MARK} TURN-END key=${key} pane=${pane} reason=command-failed\n/${command}: ${String(err)}` }),
      )
    } else {
      // 9.0.12: the engine labels this turn "sent by a plugin" and the sender was lost with the
      // envelope; a Builder refused two real steers as injection (one downstream ticket, 2026-12-13).
      const text = [`From the session ${env.fromName ? `${env.fromName} (${env.from})` : env.from}, delivered by this pane's dispatch mod:\n${env.inner}`, stateFooter].filter(Boolean).join('\n\n')
      void $.prompt.submit({ text })
    }
    return { consumed: `astragentic-dispatch: dispatcher message run as a user turn` }
  })

  // A Builder's skill calls are recorded as the engine expands them, so the flow the brief
  // names (tdd → ux → both reviews) is read from what ran, not from what the handback
  // says ran. Measured downstream before this existed: implement 44/44, tdd 0/44. A fork's
  // call is recorded under the Builder too, which is the same attribution git gives it.
  // Writes are chained: two skills expanding in one turn (a fork's beside the Builder's) would
  // otherwise read the same map and the second write would erase the first (found by the
  // 2.18.0 gate).
  // 7.0.4: the same record is also written from the Skill tool call, because the engine can withhold
  // `skill.prompt` from this mod. On an account in a Team or Enterprise organization Claude Code
  // seats its built-in cc-plugin-sec-default outermost and it keeps prompt events from
  // user-installed plugins ("its skill.prompt hook was skipped"): one downstream project,
  // 2026-11-28, Orca Builders TRA-1731 and TRA-1739 recorded skills_run {} while their transcripts
  // held the Skill calls; 69 skill.prompt skips in two days, tool.call unaffected. A call that
  // reaches skill.prompt is recorded there and not twice.
  let skillWrites: Promise<void> = Promise.resolve()
  const skillCallsInFlight = new Map<string, { prompted: boolean }>()
  on('skill.prompt', async ($, e, next) => {
    const call = skillCallsInFlight.get(e.skill)
    if (call) call.prompted = true
    if (me && me.role !== 'resident' && root && e.skill) {
      const { key } = me
      const at = root
      skillWrites = skillWrites.then(() => recordSkillCall($, at, key, e.skill, e)).catch(() => {})
      await skillWrites
    }
    return next(e)
  })
  on('tool.call', { tool: 'Skill' }, async ($, e: any, next) => {
    const skill = String(e.skill ?? '').replace(/^\//, '')
    const call = { prompted: false }
    if (skill) skillCallsInFlight.set(skill, call)
    let res: any
    try { res = await next(e) } finally { if (skillCallsInFlight.get(skill) === call) skillCallsInFlight.delete(skill) }
    // 9.0.3 — a call the engine REFUSED is not a run: a model call to a skill marked
    // disable-model-invocation returns a tool_use_error, and this handler, checking only deny, put it
    // on skills_run and the flow chip (inception shaper-arch-1208, 2026-12-08T10:27:16Z, astra-to-spec)
    if (!res?.deny && !res?.isError && !call.prompted && skill && me && me.role !== 'resident' && root) {
      const { key } = me
      const at = root
      skillWrites = skillWrites.then(() => recordSkillCall($, at, key, skill, { source: 'tool.call' })).catch(() => {})
      await skillWrites
    }
    return res
  })

  on('turn.complete', async ($, e, next) => {
    const res = await next(e)
    if (e.agentId !== undefined) return res
    isBusy = false
    if (!me) {
      if (root) await refreshBoard($, root, sends)
      const dead = e.reason === 'error' || e.reason === 'refusal'
      if (dead && currentBell) {
        heldBells.unshift(currentBell)
        $.ui.status(`the bell's turn ended on ${e.reason}; ${heldBells.length} bell(s) held for the next clean turn end`)
      }
      currentBell = null
      if (!dead) await flushBells($, root)
      return res
    }
    const usage = await $.session.usage().catch(() => null)
    if ((usage?.context?.tokens ?? 0) >= contextCeiling) compactDue = true
    // Every turn after the first brief is reported, so a Builder that backgrounds its work and
    // finishes it in a later turn (measured: the result came one turn after the "done") is
    // still heard. Turns that only read a cross-session delivery notice are skipped; reporting
    // those woke the dispatcher three times for one task.
    const isSkipped = isNoticeTurn
    isNoticeTurn = false
    if (isSkipped) return res
    // A turn that ends while this pane's own agents still run is a pause. The built-in
    // code-review and a backgrounded Agent call end the main turn and wake it again per
    // notification; each wake ended in a bell that said "still waiting" (measured downstream, 2026-10-12).
    // The record notes what is waited on, the board shows it, and the one TURN-END goes when
    // the first turn ends with nothing live. An aborted or errored turn is sent as it is.
    if (e.reason === 'answer' && me.role !== 'resident') {
      const live = [...await liveAgents($), ...[...bgShells.entries()].map(([id, c]) => ({ description: `shell ${id}: ${c.slice(0, 80)}`, status: 'running' }))]
      if (live.length > 0) {
        if (root) {
          // The status rides with the description (5.0.8): the one held-stale bell nizzy could
          // report (one ticket, 20 min) had no statuses to read, so which word kept the hold is unmeasured.
          await patchRecord($, root, me.key, { waiting_on: { n: live.length, at: await $.clock.now(), what: live.slice(0, 3).map(a => `${a.description} [${a.status}]`) } })
          await refreshFlow($, root, me.key)
        }
        heldSince = await $.clock.now(); heldZeroTicks = 0
        $.ui.status(`${live.length} agent(s) or background job(s) still running — TURN-END held until they finish`)
        return res
      }
    }
    const grace = await turnEndGraceMs($)
    const finish = async () => {
    // A CUT TURN IS NEWS FOR A PERSON, NOT ONLY FOR A MODEL (5.0.9). Measured on one project,
    // 2026-10-30 18:39Z: three panes lost auth within seven minutes (two Builders, then their
    // dispatcher). Each Builder's TURN-END reason=error reached the dispatcher inside 7 min,
    // and the dispatcher's own call died on the same error, so the bell rang into a dead session
    // and the owner found the pane 36 h later by poking it. Every path so far was a model call.
    // An errored or refused turn therefore also writes its first line on the record, which the
    // board reads red with no model, and shows a desktop notification from this pane itself.
    const dead = e.reason === 'error' || e.reason === 'refusal'
    // `e.answer` does not carry the API error: "" in both live probes (2.1.346), and empty or the
    // words before the cut in all 88 bells. The session's last message does.
    const last = e.reason === 'error' ? await $.session.messages({ last: 1 }).catch(() => []) : []
    const errText = Array.isArray(last) && last.at(-1)?.role === 'assistant' ? last.at(-1)?.text : ''
    const deadLine = dead ? ((errText || e.answer).split('\n').find(l => l.trim()) ?? '').trim().slice(0, 200) : ''
    const stopped = dead ? `Stopped on: ${deadLine || 'no text'}\n` : ''
    const lastErr = dead ? { at: await $.clock.now(), reason: e.reason, text: deadLine } : null
    if (dead && me.role !== 'resident') {
      // Orca has no notification command (`orca --help`, 1.4.254): the record and the board carry it there.
      if (me.host !== 'orca') await herdrJson($, ['notification', 'show', `${me.role} ${me.key} was cut off (${e.reason})`, '--body', deadLine || 'the turn ended on an API error with no text', '--sound', 'request'])
      $.ui.status(`turn ended on ${e.reason}: ${deadLine.slice(0, 80) || 'no text'} — on the record; the dispatcher's board reads it red`)
    }
    // The lane is retired when its entry has left the record (cleanup) or names another pane:
    // writing here would recreate a stub entry, and the turn end would reach the dispatcher as
    // a recap of finished work (measured downstream, 2026-10-13).
    if (root && me.role !== 'resident') {
      await reclaimEntry($, root, me.key)
      const recNow = await readRecord($, root)
      if (recNow !== null && recNow[me.key]?.pane_id !== me.pane) {
        $.ui.status(`${me.key} is no longer in the record (lane retired) — turn end not reported`)
        return
      }
    }
    // A QA pane's entry goes with its worktree at cleanup, so the fact that QA ended a turn is
    // also written onto the ticket's own entry (`qa:<key>` → `<key>`), where the owed check and
    // the board read it after the QA pane is gone (found by the 3.0.0 gate). Written before the
    // no-address branch below (7.0.2): a QA pane briefed by `herdr agent prompt` (GATE.md § 3)
    // has no dispatcher address, and up to 7.0.1 its verdict never reached the ticket — measured
    // downstream, one PR-gate merge refused on a QA PASS that sat in the pane's own entry.
    if (root && me.role === 'qa' && me.key.startsWith('qa:')) {
      const own = ((await readRecord($, root)) ?? {})[me.key] ?? {}
      const qaVerdict = e.answer.match(QA_VERDICT)?.[1] ?? null
      await patchRecord($, root, me.key.slice(3), { qa_last_turn_end_at: await $.clock.now(), qa_last_mode: own.qa_mode ?? null, ...(qaVerdict ? { qa_verdict: qaVerdict, qa_verdict_at: await $.clock.now() } : {}) })
    }
    if (!dispatcher) {
      // No address: the brief did not come through the mod (a held delivery, a brief typed in
      // by `herdr agent prompt`). Measured downstream: a gate pane in auto mode ended its turn
      // and nothing reached the dispatcher for minutes. The record is the path that needs no
      // address; the dispatcher's poll wakes from it.
      if (root && me.role !== 'resident') {
        await patchRecord($, root, me.key, { last_turn_end_at: await $.clock.now(), last_turn_reason: e.reason, last_turn_error: lastErr,
          turn_end_pending: { at: await $.clock.now(), reason: me.role === 'qa' ? 'QA pane: the brief arrived by herdr agent prompt, and the record is a gate pane\'s turn-end path (GATE.md § 3)' : me.resumed ? 'the pane was resumed without its launch environment (a host restart); its dispatcher address went with the old process' : 'no dispatcher address (brief did not arrive through the mod)', text: `${MARK} TURN-END key=${me.key} pane=${me.pane} reason=${e.reason}\n${stopped}${e.answer.slice(-1500)}` } })
        await refreshFlow($, root, me.key)
      }
      return
    }
    if (root) {
      await patchRecord($, root, me.key, { last_turn_end_at: await $.clock.now(), last_turn_reason: e.reason, last_turn_error: lastErr, waiting_on: null })
      await refreshFlow($, root, me.key)
    }
    const answer = e.answer.length > 1500 ? `…${e.answer.slice(-1500)}` : e.answer
    let flow = ''
    if (me.role !== 'resident' && root) {
      const entry = ((await readRecord($, root)) ?? {})[me.key] ?? {}
      const ran = Object.keys(entry.skills_run ?? {})
      const before = Number(entry.skills_before ?? 0)
      const old = ran.filter(k => Number(entry.skills_last?.[k] ?? entry.skills_run[k] ?? 0) < before)
      const now = ran.filter(k => !old.includes(k))
      flow = `Skills run: ${now.length ? now.join(', ') : 'none'}${old.length ? ` (by an earlier session of this ticket, not this one: ${old.join(', ')})` : ''}\n${await agentLine($, grace)}\n`
      if (armJobOpen) flow += `Arm job open: a codex-companion review was launched --background and no \`result\` or \`cancel\` read it. No bell comes for a companion job; this pane is parked, not waiting. Steer it to \`status <job-id> --wait --timeout-ms 480000\` in the foreground, then \`result\` (codex-arm § Waiting).\n`
      if (tabsOpen > 0) flow += `Browser tabs open: ${tabsOpen} — this pane ran \`agent-browser … tab new\` and has not closed ${tabsOpen === 1 ? 'it' : 'them'}. The browser is shared: steer the pane to \`tab close\` its own tab(s) before its lane is cleaned up.\n`
    }
    const text = `${MARK} TURN-END key=${me.key} pane=${me.pane} reason=${e.reason}\n${stopped}${flow}${answer}`
    const sent = await $.session.send({ to: dispatcher, text })
    undelivered = sent.isDelivered ? '' : String(sent.reason ?? 'not delivered')
    if (!sent.isDelivered) {
      // The message path can be closed by something outside this mod: measured downstream, a
      // pane toggled into auto mode had its SendMessage classified with no verdict, and the
      // dispatcher learned of the finished turn from the owner, ten minutes late. The record
      // is a second path the dispatcher already reads every 30 s, so the turn end goes there
      // too and the dispatcher's own mod wakes it from the file.
      $.ui.status(`TURN-END not delivered — ${sent.reason}; recorded for the dispatcher to pick up`)
      if (root) await patchRecord($, root, me.key, { turn_end_pending: { at: await $.clock.now(), reason: String(sent.reason ?? ''), text } })
    }
    }
    // 0 running beside a finished agent: its result may be queued for this pane (measured: 6 ms
    // after the Stop). Hold the bell for the grace; turn.start inside it drops the bell.
    if (e.reason === 'answer' && me.role !== 'resident' && (await idleAgents($)) > 0) {
      if (pendingTurnEnd) clearTimeout(pendingTurnEnd)
      $.ui.status(`an agent of this pane has finished — TURN-END held ${Math.round(grace / 1000)} s for its result to start the next turn`)
      // A PANE THAT SAYS IT WAITS, WITH NOTHING RUNNING, IS STEERED ONCE BEFORE ANY BELL (9.0.6).
      // one downstream Builder (nizzy), 2026-12-09 20:08Z: its code-review fork had finished, the pane ended its
      // turn "wait for the actual completion notification", the bell carried "0 running, 3 idle",
      // and the dispatcher repeated the pane's words ("đợi test chạy xong") — 7 h 08 min parked
      // until the owner asked. Same shape as the 374 min park of 5.1.2. The 15 s tick's steer covers a
      // hold with agents running only; this one has none. One steer per park: a pane that parks
      // again right after it rings as before.
      const steer = !parkSteered && /\bwait/i.test(e.answer)
      if (steer) parkSteered = true
      pendingTurnEnd = setTimeout(() => {
        pendingTurnEnd = null
        if (steer && !isBusy) {
          $.ui.status('this pane said it waits and nothing of it runs — steered once to read its agents\' results')
          void $.prompt.submit({ text: PARK_STEER }).catch(() => {})
        } else void finish().catch(() => {})
      }, grace)
      return res
    }
    await finish()
    return res
  })

  // ---- dispatcher side -------------------------------------------------------------------

  on('session.send', async ($, e, next) => {
    // A QA PANE WRITES NO MESSAGE (9.0.5). It runs under permissions, so the dispatcher's session
    // holds every peer message from it for the OWNER to approve: inception 2026-12-09, 12 sends
    // from gate panes to Thomas over 9 runs, 1 shown as delivered, the owner asking who wanted
    // permission. Its verdict is $GATE_FILE and its turn end (with its last words) reaches the
    // dispatcher from the record (GATE.md § 3). The sends are refused here, not readdressed;
    // consuming them on the dispatcher side would carry text from the pane that reads the live
    // product past the one check between it and a bypass session.
    if (me?.role === 'qa' && e.origin.kind === 'model' && e.agentId === undefined) {
      const to = addressName(e.to)
      const mine = await $.agent.list().catch(() => [])
      const own = (mine ?? []).some((a: any) => a.name === to || String(a.id ?? '') === to || a.teammateId === to)
      if (!own) {
        return {
          isDelivered: false,
          reason: `${MARK} not sent. A QA pane runs under permissions, so the dispatcher's session would hold this message for the owner to approve. Your report is $GATE_FILE; your turn end, with your last words, reaches the dispatcher from the record. Put the verdict line, the counts and one line per blocking finding in your final answer and end the turn.`,
        }
      }
    }
    // A dispatched pane's own written reply goes to its dispatcher, whatever name the model
    // typed. The cross-session namespace is flat across projects: a Builder answered its
    // dispatcher's question by sending to "thomas", and another project on the machine ran a
    // session named exactly that, which received it (measured downstream, 2026-10-12). The
    // pane knows its dispatcher's address from the brief's envelope; a send to any other name
    // that no agent of this session carries (a team mate's name still routes) is readdressed.
    // A SUBAGENT ANSWERS ITS PARENT, NEVER THE DISPATCHER (6.1.24). The overlay's dispatcher line is
    // session-scoped, so a pane's subagents read it too: a Shaper's background spec lens sent its
    // findings to the dispatcher's session instead of the Shaper (one downstream spec, 2026-11-23,
    // 1 of 2 lens passes; the Shaper dug them out of the subagent transcript).
    if (me && me.role !== 'resident' && dispatcher && e.origin.kind === 'model' && e.agentId !== undefined
        && (e.to === dispatcher || (dispatcherName !== '' && addressName(e.to) === dispatcherName))) {
      return {
        isDelivered: false,
        reason: `${MARK} not sent. You are a subagent of this pane: the dispatcher line in your context belongs to the pane's main agent. Return your result to the agent that spawned you — your final message, or SendMessage to the parent address your SendMessage tool names ("team-lead" for a teammate, "main" for a background agent).`,
      }
    }
    if (me && me.role !== 'resident' && dispatcher && e.origin.kind === 'model' && e.agentId === undefined
        && e.to !== dispatcher && addressName(e.to) !== dispatcherName) {
      const to = addressName(e.to)
      // THE PANE'S OWN FORKS ARE ITS AGENTS (4.3.1). A Skill fork is addressed by its NAME and a
      // short ref ("code-review [ce2df1]"); this test knew ids and teammate ids only, so a
      // Builder's "report your findings" to its own code-review fork went to the dispatcher,
      // twice, and the review round was lost (measured downstream 2026-10-22). The name, the id,
      // and the ref against the id all say "mine".
      // A BARE REF IS A REF TOO (5.0.7). Three sends on one night (nizzy, 2026-10-30, two
      // Builders) addressed a finished fork by its ref alone — "4c359a", no name, no brackets —
      // asking for its final findings. This test read brackets only, so the send went to the
      // dispatcher as a reply; the Builder took the dispatcher's answer for the fork's and asked
      // again. The runtime resumes a finished fork by NAME ("Resuming agent code-review") and
      // not by bare ref, so a ref that names one of this pane's agents is rewritten to that
      // agent's name; a ref that names none is refused with the reason, not readdressed: the
      // only reader of a reply is the dispatcher, and a ref is never the dispatcher's address.
      const bare = (e.to.trim().match(/^([0-9a-f]{4,})$/i)?.[1] ?? '').toLowerCase()
      const ref = bare || (e.to.match(/\[([0-9a-f]{4,})\]\s*$/i)?.[1] ?? '').toLowerCase()
      const mine = await $.agent.list().catch(() => [])
      const owned = (mine ?? []).find((a: any) => {
        const id = String(a.id ?? '')
        return id === to || a.name === to || a.teammateId === to || a.teammateId?.split('@')[0] === to
          || (ref !== '' && id.toLowerCase().includes(ref))
      })
      // A FINISHED AGENT TAKES NO MESSAGE (5.0.8, reversing 5.0.7's resume). 5.0.7 rewrote a
      // bare ref to the agent's name "so a finished fork resumes". one downstream ticket (nizzy, 2026-10-30)
      // is what a resumed finished fork does: the Builder asked its completed Standards review
      // for the report again by raw id, the resume counted as live, and the pane held its
      // TURN-END for 20 minutes until the dispatcher killed the agent. All three measured asks
      // (three tickets, two Builders) were a Builder asking a finished fork to re-report, by bare ref or
      // by raw id. Its result is the Agent tool result already received; an empty one is the
      // finding (builder-claude.md § Fan-out failure: re-run the lens directly).
      const finished = owned && ['completed', 'failed', 'killed'].includes(String(owned.status ?? ''))
      if (finished) {
        return {
          isDelivered: false,
          reason: `${MARK} not sent. Your agent ${owned.name ?? owned.id} (${owned.status}) has finished; a finished fork takes no message, and resuming it holds your TURN-END. Its result is the Agent tool result you already received. An empty or truncated result is the finding: re-run that lens directly in this session (builder-claude.md § Fan-out failure), then continue.`,
        }
      }
      if (owned && bare && owned.name) {
        $.ui.status(`"${e.to}" is the ref of your live agent ${owned.name} — sent by name`)
        return next({ ...e, to: String(owned.name) })
      }
      if (!owned && bare) {
        return {
          isDelivered: false,
          reason: `${MARK} not sent. "${e.to}" is an agent ref, and no agent of this session carries it. A finished fork's result is the Agent tool result you already received (an empty one is the finding: re-run the lens directly, as builder-claude.md § Fan-out failure says); a live fork is addressed by its name. Your dispatcher is ${dispatcherName || dispatcher}; a reply goes there by that name.`,
        }
      }
      if (!owned) {
        $.ui.status(`message to "${e.to}" went to the dispatcher (${dispatcherName || dispatcher}) instead — a pane's sends reach its dispatcher and its own agents only`)
        return next({ ...e, to: dispatcher })
      }
    }
    // A brief is a send whose first line is a slash command. Two things are checked at the one
    // moment every dispatch passes through, because both were skipped when they were prose:
    // the previous merge's tracker write-back, and this ticket's claim.
    const first = e.text.trimStart().split('\n')[0] ?? ''
    if (!me && root && e.origin.kind === 'model' && e.agentId === undefined && first.startsWith('/')) {
      // A harness upgrade that stopped on conflicts leaves this marker, and the unreconciled
      // files are the role contracts the next agent reads. Only the doctor read it, at
      // adaptation; the brief is where it has to refuse.
      const pending = `${root}/.astraler/state/apply-incomplete`
      if (await exists($, pending)) {
        let detail = ''
        try {
          detail = (await $.fs.read(pending)).split('\n').slice(0, 12).join('\n')
        } catch {}
        return {
          isDelivered: false,
          reason: `${MARK} not sent. A harness upgrade stopped part-way (${pending}); its conflicts are unreconciled, ` +
            `so the contracts an agent would read are half old. Reconcile them, stamp applied-version, delete the marker, ` +
            `then send this brief again.\n${detail}`,
        }
      }
      // A release that adds a launcher column cannot write it: orchestrator.md is the owner's
      // scaffold. So the column is required at the one moment every dispatch passes through, and
      // the cells stay the owner's — a blank cell launches without an advisor. Unreadable file:
      // the brief goes; a missing table is check-requirements' finding, not this one.
      const orch = await overlayFile($, `${root}/.agents/orchestrator.md`)
      const active = orch.match(/^[ \t]*##[ \t]*Active assignments[ \t#]*$([\s\S]*?)(?=^[ \t]*##[ \t]|$(?![\s\S]))/m)?.[1] ?? ''
      const header = active.split('\n').find(l => /^\s*\|\s*Role\s*\|/i.test(l)) ?? ''
      if (header && !/\|\s*Advisor\s*\|/i.test(header)) {
        return {
          isDelivered: false,
          reason: `${MARK} not sent. 2.18.0 added an Advisor column to the Active assignments table in .agents/orchestrator.md, ` +
            `and the launcher reads it; this table has none. Add the column (header "Advisor", a cell per row: opus, fable, or ` +
            `blank for none — orchestrator.md § How the columns are read has the pairing), then send this brief again.`,
        }
      }
      // Same harm, second shape: payload content edited in the main checkout and not committed.
      // A worktree checks out HEAD, so the agent reads the committed contract while the
      // dispatcher reads the edited one (AST-036). check-requirements reports it, but only at
      // adaptation; it was measured passing silently into the first dispatch after an upgrade.
      //
      // Measured downstream: about one commit in six passes through this state in ordinary work,
      // mostly a rule half-written into thomas.md. A gate whose only way through is committing
      // something unfinished teaches committing rubbish, so it takes a named acknowledgment: a
      // brief line `Uncommitted-payload: <why this brief is unaffected>` goes through, and the
      // line reaches the agent with the brief. Empty, it does not count.
      const dirty = await dirtyPayload($, root)
      const ack = e.text.match(/^Uncommitted-payload:[ \t]*(\S.*)$/m)
      if (dirty.length > 0 && !ack) {
        const hint = (line: string) =>
          /\.agents\/memory\/(INDEX|RULES)\.md$/.test(line)
            ? `${line}   <- generated: run scripts/ledger-index.sh and scripts/ledger-rules.py, then commit`
            : `${line}   <- the agent reads the committed copy, not this one`
        return {
          isDelivered: false,
          reason: `${MARK} not sent. Payload files are edited or untracked in this checkout, and a worktree sees ` +
            `only HEAD, so the agent would read a different contract than you do (AST-036). Commit or revert them; ` +
            `or, if this brief does not depend on them, add a line "Uncommitted-payload: <why>" and send again:\n` +
            dirty.slice(0, 12).map(hint).join('\n'),
        }
      }
      const owed = await owedTickets($, root)
      if (owed.length > 0) {
        return { isDelivered: false, reason: `${MARK} not sent. ${owedText(owed)} Then send this brief again.` }
      }
      // BUILDER-TARGET IS READ HERE, NOT BY THOMAS (4.1.0). `orchestrator.md` has carried the row
      // since 2.x and no code read it: the first adopter's Thomas counted lanes by hand at every
      // merge (field audit 2026-10-18, §4). A Builder brief is refused while as many Builders are
      // live as the row allows; a live Builder is a recorded entry with a pane that has not been
      // merged or had its worktree removed. Absent row: 4, as thomas.md has always said.
      if (/^\/astra-implement-with-tdd\b/.test(first)) {
        const target = Number(orch.match(/^\|\s*builder-target\s*\|\s*`?(\d+)`?\s*\|/m)?.[1] ?? 4)
        const rec0 = (await readRecord($, root)) ?? {}
        // The destination pane registered itself before this brief (that is the protocol), so
        // its own entry is not one of the lanes the brief competes with; nor is a retry to it.
        // The arm's probe: target 1 refused the first Builder its first brief (4.1.0 pass 2).
        const dest = first.split(/\s+/).slice(1).find(w => TICKET.test(w))
        const live: [string, Entry][] = []
        for (const [k, en] of Object.entries(rec0)) {
          if (k === dest || en?.role !== 'builder' || !isLive(en) || en.merged_at || en.worktree_removed_at || k.startsWith('qa:')) continue
          // A CLOSED PANE IS NOT A WORKING BUILDER (9.1.16). An approved ticket waited on a gate another
          // ticket had to unblock; its pane was closed, and it still held one of two places, so the
          // unblocking brief was refused twice and an unmerged worktree was removed to get past
          // (2026-12-29). A pane that died mid-turn still counts: its work is unfinished.
          if (en.tab_closed_at || (!isMidTurn(en) && (await isOrcaPaneGone($, en)))) continue
          live.push([k, en])
        }
        if (live.length >= target) {
          return {
            isDelivered: false,
            reason: `${MARK} not sent. ${live.length} Builder(s) are live (${live.map(([k]) => k).join(', ')}) and builder-target in .agents/orchestrator.md is ${target}. Merge one, close the pane of one that has handed back and only waits, or raise the row, then send this brief again.`,
          }
        }
      }
      // The claim check is a BUILDER brief's: the ticket is the argument of `implement`. A Shaper
      // brief whose first line merely names the tickets it plans for was refused on one of them
      // (measured downstream, 3.0.0's first day), so the role is read from the command, not the
      // id from any word.
      const isBuilderBrief = /^\/astra-implement-with-tdd\b/.test(first)
      const id = isBuilderBrief ? first.split(/\s+/).slice(1).find(word => TICKET.test(word)) : undefined
      const ts = id ? await trackerState($, root, id) : null
      if (id && ts && (ts.assignee === '-' || ts.assignee === '' || /^(closed|done|unclaimed)$/i.test(ts.state))) {
        return {
          isDelivered: false,
          reason: `${MARK} not sent. The tracker says ${id} is "${ts.line}", so it is not claimed. ` +
            `Claim it first (thomas.md § The claim protocol: assignee written and read back; status or label per ` +
            `docs/agents/issue-tracker.md), then send this brief again.`,
        }
      }
      // THE KIND IS READ HERE AND WRITTEN ON THE RECORD BEFORE THE BRIEF GOES (4.6.0). The
      // pane's gates and band read `kind` from its own entry, and that entry exists already (the
      // pane registered itself first, that is the protocol), so a patch before the send is
      // never a write the pane's own registration overwrites. The enforcing reader (the
      // project's plug) sends an unlabelled ticket back to whoever cut it; the informing one
      // (the package's, Jira through twg) only sets what it finds.
      if (id) {
        const tl = await trackerLabels($, root, id)
        const kind = tl ? kindOf(tl.labels) : null
        if (tl?.enforcing && kind === null) {
          return {
            isDelivered: false,
            reason: `${MARK} not sent. ${id} carries neither the \`quick\` nor the \`full\` label (.astraler/project/tracker-labels.sh says: ${tl.labels.join(' ') || 'no labels'}). ` +
              `The label is written by whoever cut the ticket (Shaper at to-tickets, or the BA) with its three evidence lines — risky paths touched, how a defect would be seen, files the ticket's words reach — and a ticket without it goes back there (thomas.md § Quick or full). Never classify it here.`,
          }
        }
        await patchRecord($, root, id, { kind })
      }
    }
    // THE UI STANDARD THE BRIEF WAS ADMITTED WITH (5.1.0): the anti-slop names that resolved at
    // this send, stamped on the record below as `ui_standard`; the merge gate judges by that
    // stamp, so a lane dispatched before the plug existed is judged by its own brief, not by a
    // plug written later. Null on a brief with no UI step clears a stale stamp from a prior brief.
    let uiStandardStamp: string[] | null = null
    const isBrief = !me && root && e.origin.kind === 'model' && e.agentId === undefined && first.startsWith('/')
    // 9.0.1: construct the final brief (with project dispatch-brief overlay) ONCE before validating
    // so conflicts split across the outgoing brief and overlay (e.g. FLOW: astra-ui + UX: n/a) are caught.
    const brief = isBrief && root ? await overlay($, root, 'dispatch-brief') : ''
    const finalText = brief ? `${e.text.trimEnd()}\n\n${brief}` : e.text
    // QA DECLARATION AT DISPATCH (8.1.0: QA plan optional). A Builder brief carries
    // `QA: walk|probe|verify|none — <why>`. `QA plan: <path>` is optional: when omitted, QA reads
    // Acceptance Criteria + PR body directly; when named, the path must exist in this checkout so
    // typos are caught before dispatch.
    if (!me && root && e.origin.kind === 'model' && e.agentId === undefined && /^\/astra-implement-with-tdd\b/.test(first)) {
      const body = finalText.replace(/```[\s\S]*?```/g, '')
      const qa = body.match(/^[ \t]*QA[ \t]*:[ \t]*(walk|probe|verify|none)\b/im)?.[1]?.toLowerCase()
      const plan = body.match(/^[ \t]*QA plan[ \t]*:[ \t]*(\S+)/im)?.[1]?.replace(/^['"`]|['"`]$/g, '')
      if (!qa) {
        return { isDelivered: false, reason: `${MARK} not sent. The brief carries no "QA: walk|probe|verify|none — <why>" line. Every Builder brief declares what the station owes the ticket before merge (dispatch-ticket-claude § The station owes QA).` }
      }
      if (qa !== 'none' && plan) {
        const planPath = plan.startsWith('/') ? plan : `${root}/${plan}`
        if (!(await exists($, planPath))) {
          return { isDelivered: false, reason: `${MARK} not sent. QA plan: ${plan} does not exist in this checkout. Commit the plan, fix the path, or omit the optional QA plan line, then send this brief again.` }
        }
      }
      // A UI TICKET CARRIES GLANCE, STATES AND CRITERIA (5.0.0). The brief's FLOW line naming
      // `astra-ui` is the dispatcher's own declaration that a surface changes; the three sections
      // are what the Builder, the UI pass and QA's walk read (astra-to-tickets § Write each
      // ticket). The mod sees the brief, never the tracker, so `dispatch-ticket` pastes them.
      // Measured on the first adopter before this existed: 101 of 202 UI tickets skipped the UI
      // pass and nobody saw it; 65 of 209 UI merges were corrections of an earlier UI merge.
      const flowDecl = Array.from(body.matchAll(/^[ \t]*FLOW[ \t]*:[^\n]*(?:\n[ \t]+[^\n]*)*/gim)).map(m => m[0]).join('\n')
      if (/\bastra-ui\b/.test(flowDecl)) {
        // 9.0.0: FLOW naming astra-ui and a `UX: n/a` line contradict each other; the n/a used to win
        // at the record and the ui pass was exempted in silence (one downstream ticket, 2026-12-07)
        if (/^[ \t]*UX[ \t]*:[ \t]*n\/a\b/im.test(body)) {
          return { isDelivered: false, reason: `${MARK} not sent. FLOW names astra-ui (a UI ticket) and the brief's UX: n/a exempts it. On a Builder brief UX: n/a means no ui pass: drop the UX: n/a line to owe astra-ui, or drop astra-ui from FLOW if no surface changes.` }
        }
        const missing = ['## Glance', '## States', '## Criteria'].filter(h => !new RegExp(`^[ \\t]*${h}\\b`, 'm').test(body))
        if (missing.length > 0) {
          return { isDelivered: false, reason: `${MARK} not sent. FLOW names astra-ui (a UI ticket) and the brief lacks ${missing.join(', ')}. A UI ticket carries Glance, States and Criteria (astra-to-tickets § Write each ticket): paste the ticket's three sections into the brief, or send the ticket back to the Shaper to add them.` }
        }
        // A UI PROJECT DECLARES ITS DESIGN STANDARD (5.1.0): the design philosophy files, committed,
        // and at least one anti-slop skill the Builder can reach; the FLOW line names that skill
        // before astra-ui so the Builder reads it before UI code, and the merge gate reads it off
        // the record (owner, 2026-11-01: "hệ thống có UI thì phải tuân thủ chuẩn design").
        const std = await uiStandard($, root)
        const plugHow = 'The project declares its UI standard in two plugs no release writes: .astraler/project/design-spine (one repo-relative path per line to its design philosophy files, e.g. docs/design/DESIGN.md, each committed on the base) and .astraler/project/anti-slop-skills (one skill name per line, e.g. astraler-ui-anti-slop; a SKILL.md under the project\'s .claude/skills or .agents/skills, or ~/.claude/skills). Commit both, then send this brief again.'
        if (std.spine.length === 0) {
          return { isDelivered: false, reason: `${MARK} not sent. FLOW names astra-ui (a UI ticket) and the project declares no design spine (.astraler/project/design-spine is missing or empty). A UI ticket is built against the project\'s written design standard, never against taste. ${plugHow}` }
        }
        if (std.spineMissing.length > 0) {
          return { isDelivered: false, reason: `${MARK} not sent. .astraler/project/design-spine names ${std.spineMissing.join(', ')}, not committed on the base (git cat-file -e HEAD:<path> fails; an absolute path is never on the base). The Builder\'s worktree is cut from the base and will not see it. Commit the file, or fix the path, then send this brief again.` }
        }
        if (std.antiSlop.length === 0) {
          return { isDelivered: false, reason: `${MARK} not sent. FLOW names astra-ui (a UI ticket) and the project declares no anti-slop skill (.astraler/project/anti-slop-skills is missing or empty). A UI project reads at least one anti-slop skill before UI code. ${plugHow}` }
        }
        if (std.antiSlopResolved.length === 0) {
          return { isDelivered: false, reason: `${MARK} not sent. .astraler/project/anti-slop-skills names ${std.antiSlop.join(', ')}, and none resolves to a SKILL.md (looked in ${root}/.claude/skills, ${root}/.agents/skills and ~/.claude/skills). Install or symlink one of them, or name the skill that exists, then send this brief again.` }
        }
        if (!std.antiSlopResolved.some(n => new RegExp(`\\b${n.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}\\b`).test(flowDecl))) {
          return { isDelivered: false, reason: `${MARK} not sent. FLOW names astra-ui (a UI ticket) and not the project\'s anti-slop skill (${std.antiSlopResolved.join(' or ')}, from .astraler/project/anti-slop-skills). The Builder reads it before UI code and the merge gate reads it off the record: write the step before astra-ui, e.g. \`FLOW: 1 Skill(${std.antiSlopResolved[0]}) [before UI code] → 2 Skill(astra-ui) → …\`.` }
        }
        uiStandardStamp = std.antiSlopResolved
      }
    }
    // A SURFACE HAS JOURNEYS BEFORE IT HAS A SPEC (5.0.9). `astra-ux` sits with the owner before
    // a Shaper and writes UJ-n and the actors into the PRD; the Shaper cites them (thomas.md
    // § Dispatch, shaper.md § inputs). On nizzy (2026-10-30) the dispatcher sent the Shaper
    // first, the Shaper reported "no PRD, astra-ux not run", and the dispatch went on: the order
    // was text and nothing read it. A Shaper brief now declares it on a `UX:` line — `n/a —
    // <why>` when no one looks at a surface, else `<prd path> — UJ-n, UJ-m`, the journeys the
    // spec realizes — and the PRD must be COMMITTED ON THE BASE with a `### UJ-n` heading for
    // every id cited: the Shaper's worktree is cut from the base, so a PRD on the dispatcher's
    // disk and not in HEAD is the same "no PRD" one step later. The brief is the one moment
    // every Shaper dispatch passes through.
    if (!me && root && e.origin.kind === 'model' && e.agentId === undefined && /^\/astra-grill-with-docs\b/.test(first)) {
      const body = finalText.replace(/```[\s\S]*?```/g, '')
      const ux = body.match(/^[ \t]*UX[ \t]*:[ \t]*([^\n]*)/im)?.[1]?.trim() ?? ''
      const howTo = 'Run astra-ux with the owner first (it writes the journeys into the PRD), then send this brief with `UX: <prd path> — UJ-n, …`; an effort nobody looks at writes `UX: n/a — <why>`.'
      if (!ux) {
        return { isDelivered: false, reason: `${MARK} not sent. A Shaper brief carries a "UX:" line naming the PRD and the journeys astra-ux captured with the owner, or "UX: n/a — <why>". ${howTo}` }
      }
      if (!/^n\/a\b/i.test(ux)) {
        const prd = ux.split(/\s+/)[0]?.replace(/^['"`]|['"`]$/g, '') ?? ''
        const ids = Array.from(new Set(ux.match(/\bUJ-\d+\b/g) ?? []))
        if (!/\.md$/i.test(prd) || ids.length === 0) {
          return { isDelivered: false, reason: `${MARK} not sent. "UX: ${ux.slice(0, 80)}" names no PRD path and journey ids. The form is \`UX: docs/prd.md — UJ-1, UJ-2\`. ${howTo}` }
        }
        if (prd.startsWith('/')) {
          return { isDelivered: false, reason: `${MARK} not sent. UX: names ${prd}, an absolute path; the PRD is a repo-relative file committed on the base (docs/prd.md), which is what the Shaper's worktree carries.` }
        }
        const blob = await run($, ['git', '-C', root, 'show', `HEAD:${prd}`])
        if (blob.code !== 0) {
          return { isDelivered: false, reason: `${MARK} not sent. UX: names ${prd}, which is not committed on the base (git show HEAD:${prd} fails) — the Shaper's worktree is cut from the base and will not see it. ${howTo} Commit the PRD first.` }
        }
        const prdText = blob.out
        const absent = ids.filter(id => !new RegExp(`^[ \\t]*#{2,4}[ \\t]+${id}\\b`, 'm').test(prdText))
        if (absent.length > 0) {
          return { isDelivered: false, reason: `${MARK} not sent. ${prd} has no heading for ${absent.join(', ')} (astra-ux writes each journey as \`### UJ-n · <Actor> <doing the thing>\`). Cite only journeys the PRD carries, or run astra-ux with the owner to capture the missing ones.` }
        }
      }
    }
    const res = await next(brief ? { ...e, text: finalText } : e)
    // The role goes on the record at dispatch, not only when the pane registers itself: a field
    // audit found 129 of 131 entries without one (stubs the dispatcher's own patches created
    // before any pane wrote), so lanes could not be counted by role (4.1.0).
    if (isBrief && root && res.isDelivered) {
      const builderId = /^\/astra-implement-with-tdd\b/.test(first) ? first.split(/\s+/).slice(1).find(w => TICKET.test(w)) : undefined
      if (builderId) {
        await patchRecord($, root, builderId, { role: 'builder', dispatched_at: await $.clock.now(), ui_standard: uiStandardStamp })
        void refreshTracker($, root)
      }
    }
    if (me || !root || e.origin.kind !== 'model' || e.agentId !== undefined || !res.isDelivered) return res
    const rec = (await readRecord($, root)) ?? {}
    const to = addressName(e.to)
    const isKnown = Object.values(rec).some(entry => entry?.session_name === to)
    if (isKnown || e.text.trimStart().startsWith('/')) {
      sends.set(to, await $.clock.now())
      await refreshBoard($, root, sends)
    }
    return res
  })

  on('prompt.submit', async ($, e, next) => {
    // 7.0.7 — a background job that ends mid-turn is also delivered here, origin task-notification:
    // on a Team or Enterprise account prompt.attachment is skipped, so this was the only sight of it
    // (canary 2026-11-30 on that account: attachment skipped, prompt.submit carried the <task-id>).
    // Missed, the shell stayed listed and held the TURN-END: nizzy, 40+ min, 2 hand-backs lost.
    if ((e as any).origin?.kind === 'task-notification') {
      for (const m of String(e.text ?? '').matchAll(/<task-id>([^<]+)<\/task-id>/g)) bgShells.delete(m[1].trim())
    }
    if (me) {
      isNoticeTurn = e.text.startsWith('[Cross-session delivery notice]')
      return next(e)
    }
    if (!root) return next(e)
    await refreshBoard($, root, sends)
    const notes: string[] = []
    const late = (await read($, board)).filter(r => r.note === 'not confirmed received')
    if (late.length > 0) {
      notes.push(`${MARK} No RECEIVED came back for: ${late.map(r => r.key).join(', ')}. The message may be held or lost; read that pane before assuming it is working.`)
    }
    const owed = await owedTickets($, root)
    if (owed.length > 0) notes.push(`${MARK} ${owedText(owed)}`)
    if (notes.length === 0) return next(e)
    return next({ ...e, context: [...(e.context ?? []), ...notes] })
  })

  // A dispatched pane has no human at it. A picker there blocks the turn until the dispatcher
  // notices and types into the pane. Measured downstream: Builders kept raising pickers after
  // the contract banned them; a rule in prose lost to the tool in front of the model.
  on('tool.call', { tool: 'AskUserQuestion' }, async ($, e, next) => {
    // A resident pane has its owner at it, and a subagent's picker is its parent's to answer.
    if (!me || me.role === 'resident' || e.agentId !== undefined) return next(e)
    return {
      deny: `astragentic-dispatch: no human is at this pane (${me.role} ${me.key}). Decide from the evidence you have, or report the question to the dispatcher in your handback; a picker here blocks the turn.`,
    }
  })

  // A dispatched pane waits by ending its turn, never by scheduling one. Measured downstream
  // (2026-10-27): 3 of 4 Builder panes backgrounded a job (an audit fork, the built-in review,
  // the arm) and called ScheduleWakeup to wait for it — the call refused (`prompt` is required
  // outside /loop), the wait never came, and one pane kept a 30-minute heartbeat ringing after
  // its handback. No harness role runs /loop. `stop: true` passes so an armed heartbeat can be
  // turned off.
  on('tool.call', { tool: 'ScheduleWakeup' }, async ($, e, next) => {
    if (!me || me.role === 'resident') return next(e)
    const ev: any = e
    if (ev.stop === true || ev.input?.stop === true) return next(e)
    return {
      deny: `astragentic-dispatch: a dispatched pane (${me.role} ${me.key}) does not schedule its own wakeups. To wait on a fork or sub-agent, end the turn: your TURN-END is held while any agent of yours runs, and the agent's completion re-invokes you. A backgrounded shell job holds the turn end the same way and its completion notice wakes you; a gate that fits the Bash timeout runs in the foreground. Nothing here is a /loop.`,
    }
  })

  // A harness role is a session, never an in-process agent (6.1.6). nizzy 2026-11-10: an Orca Thomas
  // ran `Agent(subagent_type: builder)`; the project's fork guard refused its arm(ticket) commit about
  // 20 minutes later, and the Builder's own /code-review completion was delivered to the dispatcher's
  // session, so the Builder idled until Thomas forwarded it by hand. Refused here, at the spawn.
  const ROLE_AGENTS = new Set(['builder', 'quick-builder', 'shaper', 'qa', 'pr-reviewer', 'ba', 'thomas', 'junior', 'dev'])
  on('tool.call', { tool: 'Agent' }, async ($, e, next) => {
    if (!root) return next(e)
    const ev: any = e
    const type = String(ev.input?.subagent_type ?? ev.subagent_type ?? '').split(':').pop()!.trim()
    if (type === SPEC_LENS && me && me.role === 'shaper') {
      const { key } = me
      const at = root
      skillWrites = skillWrites.then(async () => {
        const entry = ((await readRecord($, at)) ?? {})[key] ?? {}
        const now = await $.clock.now()
        const prior = entry.skills_run ?? {}
        const patch: Entry = { skills_last: { ...(entry.skills_last ?? {}), [SPEC_LENS]: now } }
        patch.skills_log = [...skillsLog(entry), { skill: SPEC_LENS, at: now }].slice(-400)
        if (!(SPEC_LENS in prior)) patch.skills_run = { ...prior, [SPEC_LENS]: now }
        await patchRecord($, at, key, patch)
        await refreshFlow($, at, key)
      }).catch(() => {})
      await skillWrites
    }
    if (!ROLE_AGENTS.has(type)) return next(e)
    return {
      deny: `astragentic-dispatch: \`${type}\` is a harness role, and a role runs as its own session in a pane, never as an in-process agent: the gates read the session's role, and an agent's sub-agent completions reach the root session, not the agent. Dispatch it with dispatch-ticket (on Orca: ORCA.md § The pane). Report-only forks (review lenses, Explore) stay agents.`,
    }
  })

  // A BACKGROUNDED RUN IS A WAIT THE PANE WILL BE WOKEN FROM (6.1.24). The engine re-invokes a
  // session when a background shell job ends (task-notification), as it does when an agent ends,
  // but the hold above counted agents only: one downstream project, 2026-11-24, three Builders
  // (IN-523 three times in a row) backgrounded an integration run, ended the turn "waiting for the
  // run", and rang TURN-END "Agents: 0 running" each time, a bell for a pane that was not done.
  on('tool.call', async ($, e, next) => {
    const res = await next(e)
    if (!me || me.role === 'resident' || (e as any).agentId !== undefined) return res
    const r: any = (res as any)?.result
    if (e.tool === 'Bash' && typeof r?.backgroundTaskId === 'string') bgShells.set(r.backgroundTaskId, String((e as any).command ?? ''))
    else if (e.tool === 'Monitor' && typeof r?.taskId === 'string' && !r.persistent && r.timeoutMs > 0) bgShells.set(r.taskId, String((e as any).description ?? 'monitor'))
    else if ((e.tool === 'TaskStop' || e.tool === 'KillShell') && !(res as any)?.deny) bgShells.delete(String((e as any).task_id ?? (e as any).shell_id ?? ''))
    return res
  })

  on('tool.call', { tool: 'Skill' }, async ($, e: any, next) => {
    if (me?.role !== 'builder' || !root) return next(e)
    const skill = String(e.skill ?? '')
    if (!/^(codex-arm|codex-claude-arm|astra-review|code-review)$/.test(skill)) return next(e)
    const entry = ((await readRecord($, root)) ?? {})[me.key] ?? {}
    const ran = skillsRun(entry)
    // 7.0.0: under the PR gate the review, the lenses and the ticket arm run in the PR Reviewer's
    // pane; a Builder reviewing its own change spends the time the gate moved out (owner: «Builder:
    // code + tests only»; review was 25–34% of nizzy Builder active time, BA)
    // the next batch after 7.0.0 (owner: «builder là một coder thì lúc nào họ chả chạy code review»):
    // the author's own check stays, the built-in code-review once before the PR; the three-lens
    // review and the arm are the Reviewer's
    if (entry.review_gate === 'pr' && skill !== 'code-review') {
      await logRefusal($, root, me.key, 'review-gate', `${skill} in a PR-gate Builder`)
      return { deny: `astragentic-dispatch: this lane is under the PR gate: astra-review and the ticket arm run in the PR Reviewer's pane, not the Builder's. Your own check is the built-in code-review (Skill(skill: "code-review")) once before the PR; then push, open the PR (gh pr create), hand back (builder.md § Handing back).` }
    }
    if (!/arm$/.test(skill)) return next(e)
    if ('code-review' in ran || entry.review_na) return next(e)
    await logRefusal($, root, me.key, 'arm-gate', `arm requested: ${skill}`)
    return {
      deny: `astragentic-dispatch: no record of the built-in code-review (Skill(skill: "code-review"), bare name) in this pane, and the brief declares no "REVIEW: n/a — <why>". The arm reads a tree the bug review has not; run it first, then arm.`,
    }
  })

  // -- consolidated Bash safety & role pipeline (9.0.0) --------------------------------------
  // Replaces 7 separate Bash tool.call wrappers with one explicit priority order:
  //   1. Self-close guard (8.1.0, any session)
  //   2. Cross-host CLI guard (6.1.0, any session)
  //   3. Dispatched-pane project refusal list (4.0.3)
  //   4. Dispatched-pane broken wait loop guard
  //   5. Deploy integration-review gate (7.0.3)
  //   6. Dispatched-pane companion job & shared browser tab tracker (6.1.7 / 6.1.12)
  //   7. PR Reviewer verdict gate & recorder (7.0.0)
  const brokenWait = (cmd: string): string | null => {
    const c = cmd.replace(/\s+/g, ' ')
    if (/\buntil\s+!\s*(pgrep|ps\b)/.test(c) || /\b(until|while)\b[^;]*\bps\b[^;]*\|\s*grep/.test(c)) return 'a wait keyed on a process NAME (pgrep -f / ps | grep) matches its own shell or a sibling and never ends'
    if (/\b(until|while)\b[^\n]*?\bdo\s*(:|true)\s*;?\s*done/.test(c)) return 'a loop body with no sleep spins at full CPU'
    if (/\b(until|while)\b[^\n]*?\bdo\b(?:(?!\bdone\b)(?!\bsleep\b)(?!\bwait\b)(?!\bread\b).)*\bdone\b/.test(c) && /\b(until|while)\s+!?\s*(kill\s+-0|grep|test|\[)/.test(c)) return 'a polling loop with no sleep spins at full CPU'
    return null
  }
  const WAIT_FIX = 'Key the wait on the pid you launched: `cmd & pid=$!; while kill -0 $pid 2>/dev/null; do sleep 10; done; wait $pid`, or run it in the foreground with a timeout.'

  // Self-close and record checks must see the same commands, including loop and branch bodies.
  // Skip quoted examples before their internal separators can start a spurious command.
  const quotedText = String.raw`'[^']*'|"(?:\\.|[^"\\$]|\$(?!\())*"`
  const orcaCloseRe = new RegExp(
    quotedText + '|' + AT_COMMAND + String.raw`(?:(?:do|then|else)\s+)*(?:[^\s;&|()'"]*/)?orca(?=\s)` +
    String.raw`(?:${quotedText}|[^\n;&|'"])*?\sterminal\s+close\b[^\n;&|]*?\s--terminal[\s=]+([^\s;&|)<>]+)`, 'g',
  )
  function* orcaCloseHandles(cmd: string) {
    if (!cmd.includes('orca') || !cmd.includes('close')) return
    for (const match of cmd.matchAll(orcaCloseRe)) {
      if (match[1]) yield match[1].replace(/['"]/g, '')
    }
  }

  on('tool.call', { tool: 'Bash' }, async ($, e, next) => {
    const cmd = runnable(e.command)

    // 1. Self-close guard (8.1.0): never let a session close its own Orca handle or Herdr tab/pane.
    const herdrCloseRe = new RegExp(AT_COMMAND + String.raw`(?:(?:do|then|else)\s+)*(?:\S*/)?herdr\b[^\n;&|]*?\s(tab|pane)\s+close\s+(?:-[A-Za-z0-9-]+\s+)*['"]?([A-Za-z0-9:_-]+)`, 'g')
    const orcaMatches = [...orcaCloseHandles(cmd)]
    if (orcaMatches.length > 0) {
      const myOrca = (await $.env.get('ORCA_TERMINAL_HANDLE'))?.trim() || ''
      if (myOrca) {
        for (const handle of orcaMatches) {
          if (handle === myOrca) {
            if (me && root) await logRefusal($, root, me.key, 'self-close', `orca terminal close --terminal ${handle}`)
            return {
              deny: `astragentic-dispatch: refusing to close ${handle} — that is THIS session's own ORCA_TERMINAL_HANDLE. Closing it kills your own pane mid-command. Read the worker's handle from .astraler/state/dispatch-record.json (or .astraler/state/lanes/) and close only the worker's handle.`,
            }
          }
        }
      }
    }
    const herdrMatches = [...cmd.matchAll(herdrCloseRe)]
    if (herdrMatches.length > 0) {
      const myHerdrTab = (await $.env.get('HERDR_TAB_ID'))?.trim() || ''
      const myHerdrPane = (await $.env.get('HERDR_PANE_ID'))?.trim() || ''
      for (const m of herdrMatches) {
        const [, kind, id] = m
        if (kind === 'pane' && myHerdrPane && id === myHerdrPane) {
          if (me && root) await logRefusal($, root, me.key, 'self-close', `herdr pane close ${id}`)
          return {
            deny: `astragentic-dispatch: refusing to close pane ${id} — that is THIS session's own HERDR_PANE_ID. Closing it kills your own pane mid-command. Read the worker's pane_id from .astraler/state/dispatch-record.json (or .astraler/state/lanes/) and close only the worker's pane.`,
          }
        }
        if (kind === 'tab' && myHerdrTab && id === myHerdrTab) {
          if (me && root) await logRefusal($, root, me.key, 'self-close', `herdr tab close ${id}`)
          return {
            deny: `astragentic-dispatch: refusing to close tab ${id} — that is THIS session's own HERDR_TAB_ID. Closing it kills your own tab mid-command. Read the worker's tab_id from .astraler/state/dispatch-record.json (or .astraler/state/lanes/) and close only the worker's tab.`,
          }
        }
      }
    }

    // 2. Cross-host CLI guard (6.1.0): an Orca session never calls herdr; a Herdr session never calls orca.
    const host = await hostOf($)
    if (host) {
      const herdr = cmd.match(new RegExp(AT_COMMAND + String.raw`herdr\s+(agent|tab|pane|workspace|notification|command)\b`))
      const orca = cmd.match(new RegExp(AT_COMMAND + String.raw`(?:\S*/)?orca\s+(terminal|orchestration|worktree|agent|repo|project)\b`))
      if (host === 'orca' && herdr) {
        return { deny: `astragentic-dispatch: this session runs in Orca (ORCA_PANE_KEY is set); \`herdr ${herdr[1]}\` would put the work in Herdr. Use the Orca rows of dispatch-ticket, or stop and tell the owner.` }
      }
      if (host === 'herdr' && orca) {
        return { deny: `astragentic-dispatch: this session runs in Herdr (HERDR_ENV=1); \`orca ${orca[1]}\` would put the work in Orca. Use the Herdr rows of dispatch-ticket, or stop and tell the owner.` }
      }
    }

    // 3. Dispatched-pane refused command patterns (4.0.3).
    if (me && root && me.role !== 'resident') {
      const plug = `${root}/.astraler/project/refused-in-dispatched-panes`
      let reason = ''
      for (const line of (await overlayFile($, plug)).split('\n').map(l => l.trim())) {
        if (!line) { reason = ''; continue }
        if (line.startsWith('#')) { reason = line.match(/^#+\s*reason:\s*(.+)$/i)?.[1] ?? ''; continue }
        const pat = line, why = reason
        reason = ''
        let re: RegExp
        try { re = new RegExp(pat, 'm') } catch { continue }
        if (re.test(e.command)) {
          await logRefusal($, root, me.key, 'refused-command', `${pat} :: ${e.command.slice(0, 120)}`)
          return { deny: why
            ? `astragentic-dispatch: this command matches "${pat}" in .astraler/project/refused-in-dispatched-panes — ${why}`
            : `astragentic-dispatch: this command matches "${pat}" in .astraler/project/refused-in-dispatched-panes — a command the project refuses in a dispatched pane (it touches something shared beyond your worktree). Say in your handback what you wanted it for; the owner runs it from a resident pane if it is needed.` }
        }
      }

      // 4. Dispatched-pane broken wait loop guard.
      const waitWhy = brokenWait(e.command)
      if (waitWhy) {
        await logRefusal($, root, me.key, 'wait-gate', e.command.slice(0, 120))
        return { deny: `astragentic-dispatch: refused — ${waitWhy}. ${WAIT_FIX}` }
      }
    }

    // 5. Integration review before deploy (7.0.3).
    if (root) {
      const pats = (await overlayFile($, `${root}/.astraler/project/deploy-command-pattern`)).split('\n').map(l => l.trim()).filter(l => l && !l.startsWith('#'))
      const hit = pats.find(p => { try { return new RegExp(p, 'm').test(e.command) } catch { return false } })
      if (hit) {
        const up = await run($, ['git', '-C', root, 'rev-parse', '--verify', '--quiet', '@{upstream}'])
        const ref = up.code === 0 && up.out ? '@{upstream}' : 'HEAD'
        const last = (await run($, ['git', '-C', root, 'log', ref, '--first-parent', '-E', '--grep=^arm\\((integration|slice)\\):', '--format=%H', '-n', '1'])).out.split('\n')[0]?.trim() ?? ''
        const merges = (await run($, ['git', '-C', root, 'log', '--first-parent', '--merges', '--format=%h %s', '-n', '500', last ? `${last}..${ref}` : ref])).out.split('\n').filter(Boolean)
        if (merges.length > 0) {
          const since = last ? `since the last integration round (${last.slice(0, 9)})` : 'and no integration round is recorded on it'
          return { deny: `astragentic-dispatch: this command matches "${hit}" in .astraler/project/deploy-command-pattern, and ${ref === 'HEAD' ? 'HEAD' : 'the pushed base'} carries ${merges.length} merge(s) ${since}: ${merges.slice(0, 5).join('; ')}${merges.length > 5 ? '; …' : ''}. Run the integration review over ${last ? last.slice(0, 9) : 'the base'}..${ref === 'HEAD' ? 'HEAD' : 'the base'}, fold what blocks, commit its \`arm(integration):\` marker on the base and push it, then deploy. If the owner decides to deploy without the review, commit \`arm(integration): skipped by the owner — <his words>\` instead: it is recorded in git, not checked.` }
        }
      }
    }

    // 6. Dispatched-pane companion job & shared browser tab tracking.
    let opened = 0, closed = 0
    let nextArmJobOpen: boolean | null = null
    if (me && me.role !== 'resident') {
      if (/(?:codex-companion(?:\.mjs)?|\$\{?CC\}?)['"]?\s+(?:adversarial-review|review)\b[^\n]*--background\b/.test(cmd)) nextArmJobOpen = true
      else if (/(?:codex-companion(?:\.mjs)?|\$\{?CC\}?)['"]?\s+(?:result|cancel)\b/.test(cmd)) nextArmJobOpen = false
      opened = (cmd.match(/agent-browser\b[^\n;|&]*\btab\s+new\b/g) ?? []).length
      closed = (cmd.match(/agent-browser\b[^\n;|&]*\btab\s+close\b/g) ?? []).length
    }

    // 7. PR Reviewer verdict validation & recording (7.0.0).
    let prVerdictCtx: { pr: string; verdict: string; sha: string; round: number; rounds: number; ticket: string | null } | null = null
    if (root && me?.role === 'pr-reviewer' && new RegExp(AT_COMMAND + String.raw`gh\s+pr\s+review\b`).test(cmd)) {
      let body = e.command
      const file = cmd.match(/--body-file[\s=]+(['"]?)([^\s'"]+)\1/)?.[2]
      if (file) { const r = await run($, ['cat', file]); if (r.code === 0) body = r.out }
      const verdict = body.match(/^[ \t]*Verdict:[ \t]*(approve|changes)\b/im)?.[1]?.toLowerCase()
      const sha = body.match(/^[ \t]*Reviewed:[ \t]*([0-9a-f]{40})\b/im)?.[1]
      const round = Number(body.match(/^[ \t]*Round:[ \t]*(\d+)/im)?.[1] ?? 0)
      if (verdict) {
        const pr = cmd.match(/\bgh\s+pr\s+review\s+(\d+)\b/)?.[1]
        const ticket = me.key.startsWith('review:') ? me.key.slice('review:'.length) : null
        const ticketEntry = ticket ? ((await readRecord($, root)) ?? {})[ticket] ?? {} : {}
        const rounds = Number(ticketEntry.review_round_count ?? 0)
        if (!pr) return { deny: `astragentic-dispatch: name the PR: \`gh pr review <number> --comment --body-file <file>\`. This checkout is detached, and the verdict is checked on that PR after it posts.` }
        // No round limit here since 9.0.11: at 4 it fired 3 times on one project, twice on a third
        // round (round 2 posted twice) and once on a fourth its dispatcher had ordered, holding a
        // blocking finding off the PR. A round opens only on Thomas's dispatch; the count is kept.
        const head = (await run($, ['git', 'rev-parse', 'HEAD'])).out
        if (!sha || sha !== head) {
          await logRefusal($, root, me.key, 'review-verdict', `Reviewed: ${sha ?? '(none)'} vs HEAD ${head}`)
          return { deny: `astragentic-dispatch: a verdict names the head you read: \`Reviewed: <full SHA>\` must be this checkout's HEAD (${head}); this one is ${sha ? sha.slice(0, 12) : 'missing'}. Check out the PR's head, read it, and post the verdict again (pr-reviewer.md § How you work).` }
        }
        prVerdictCtx = { pr, verdict, sha, round, rounds, ticket }
      }
    }

    if (opened === 0 && closed === 0 && nextArmJobOpen === null && !prVerdictCtx) return next(e)

    const ran = await next(e)
    if (ran?.deny === undefined && !ran?.isError) {
      if (nextArmJobOpen !== null) armJobOpen = nextArmJobOpen
      if (opened > 0 || closed > 0) tabsOpen = Math.max(0, tabsOpen + opened - closed)
      if (prVerdictCtx && root && me) {
        const { pr, verdict, sha, round, rounds, ticket } = prVerdictCtx
        const shown = await run($, ['gh', 'pr', 'view', pr, '--json', 'reviews', '--jq', '.reviews[].body'], 30_000)
        if (shown.code === 0 && shown.out.includes(sha) && new RegExp(`Verdict:[ \\t]*${verdict}`, 'i').test(shown.out)) {
          const at = await $.clock.now()
          const patch = { review_verdict: verdict, review_sha: sha, review_at: at, review_round: round || null, review_pr: Number(pr), review_round_count: rounds + 1 }
          await patchRecord($, root, me.key, patch)
          if (ticket) await patchRecord($, root, ticket, patch)
        }
      }
    }
    return ran
  })

  on('tool.call', { tool: 'Bash' }, async ($, e, next) => {
    if (me || !root) return next(e)
    const recRead = await readRecord($, root)
    const rec = recRead ?? {}
    const cmd = runnable(e.command)

    // -- an Orca pane is opened from the base checkout's workspace (6.1.12) ------------------
    // Orca lists the base checkout in its sidebar and has no workspace for a git worktree, so a
    // pane created with `--worktree path:<ticket checkout>` runs with no UI pane to host it
    // (`orphaned: true, connected: true`): the lane works and the owner cannot see it. ORCA.md
    // has carried the base form since 6.1.1 and it was installed when this happened: nizzy,
    // 2026-11-13, one Thomas session named the base in 28 of 28 creates, compacted at 19:20:49Z,
    // and named the ticket checkout in 15 of 15 creates after it, then ran `worktree activate` on
    // the checkouts, which opens a shell about 15 s later and shows nothing. Only the value of
    // --worktree is read, with a `$VAR` set in the same command put in its place: every correct
    // command also carries the checkout path, in its `cd` and in a `W=` of its own. Refused above
    // the claim below, so a pane that never opens leaves no entry.
    const flat = cmd.replace(/\\\n/g, ' ')
    const setIn = (name: string) => flat.match(new RegExp(String.raw`(?:^|[\s;&|(])${name}=("[^"]*"|'[^']*'|[^\s;&|]+)`))?.[1] ?? ''
    const expanded = (text: string) => text.replace(/\$\{?([A-Za-z_][A-Za-z0-9_]*)\}?/g, (whole: string, name: string) => setIn(name) || whole)
    for (const m of flat.matchAll(new RegExp(AT_COMMAND + String.raw`(?:(?:do|then|else)\s+)*(?:\S*/)?orca\s+(terminal\s+create|worktree\s+activate)\b([^\n]*)`, 'g'))) {
      const own = (m[2] ?? '').replace(/--command[\s=]+(?:"(?:[^"\\]|\\.)*"|'[^']*')/, ' ').split(/[;&|]/)[0] ?? ''
      const named = expanded(expanded(own.match(/--worktree[\s=]+("[^"]*"|'[^']*'|\S+)/)?.[1] ?? ''))
      if (!/\.claude\/worktrees\//.test(named)) continue
      if (/^terminal/.test(m[1] ?? '')) {
        return { deny: `astragentic-dispatch: --worktree names a ticket checkout (${named.replace(/^["']|["']$/g, '')}). Orca has no sidebar workspace for a git worktree, so this pane would run where the owner cannot see it (orphaned: true). Open it from the base checkout and reach the checkout inside the command: \`orca terminal create --worktree "path:${root}" --title "<tab>" --json --command "cd <ticket checkout> && ASTRA_DISPATCH=<tab> claude …"\` (dispatch-ticket/ORCA.md).` }
      }
      return { deny: `astragentic-dispatch: \`orca worktree activate\` on a ticket checkout opens a shell there about 15 s later and does not show its pane. A pane already created from the ticket checkout stays unseen until it is closed: read it with \`orca terminal read\`, and open the next one with \`--worktree "path:${root}"\` (dispatch-ticket/ORCA.md).` }
    }

    // -- the session that opens a pane owns its record-path bells (6.1.1) -------------------
    // A gate pane briefed by file never sends a dispatcher message, so its entry carried no
    // `dispatcher` and EVERY root session's poll could ring it: inception, 2026-11-10, a Thomas
    // session left open since 10-30 consumed 3 of 3 QA bells (23:52Z, 23:55Z, 00:12Z) while the
    // briefing Thomas sat idle; `woken_at` was stamped and no one who cared saw a prompt. The
    // launch command names the lane (`ASTRA_DISPATCH=qa:KEY`), so the claim is written here,
    // before the shell runs; the pane's session.start patches the same key and keeps it.
    // AN UNEXPANDED LANE KEY IS REFUSED (6.1.7): this runs before the shell, so a loop
    // `for t in …; do orca terminal create … ASTRA_DISPATCH=ticket:$t …` claimed a record entry keyed
    // `$t` with the dispatcher stamp, and the real keys had none (nizzy 2026-11-11, repaired by hand).
    // A LANE VALUE NEEDS ITS ROLE PREFIX (7.0.7): whoAmI matches only `<role>:<key>`, so
    // `ASTRA_DISPATCH=AB-1774` opened a pane with no identity: it ran as a root session, the brief
    // went in as plain text, no RECEIVED, no TURN-END, nothing on the record (nizzy 2026-11-30, one
    // Thomas session, 6 creates; 204 prefixed creates since 11-20 registered).
    const bareLane = cmd.match(new RegExp(AT_COMMAND + String.raw`(?:(?:do|then|else)\s+)*(?:\S*/)?orca\s+terminal\s+create\b[^\n]*?\bASTRA_DISPATCH=\\?['"]?(?!(?:ticket|spec|qa|review|resident):)([^\s'"\\&;|]*)`))
    if (bareLane) {
      return { deny: `astragentic-dispatch: ASTRA_DISPATCH=${bareLane[1] || '(empty)'} has no role prefix. The pane reads only \`<role>:<key>\` (ticket:, spec:, qa:, review:, resident:); without it the pane has no identity, runs the brief as plain text and never sends RECEIVED or TURN-END. Write \`ASTRA_DISPATCH=ticket:${bareLane[1] || '<KEY>'}\` for a Builder (dispatch-ticket/ORCA.md).` }
    }
    const claimUnexpanded = cmd.match(new RegExp(AT_COMMAND + String.raw`(?:(?:do|then|else)\s+)*(?:\S*/)?orca\s+terminal\s+create\b[^\n]*?\bASTRA_DISPATCH=['"]?(?:ticket|spec|qa|review|resident):['"]?[^\s'"&;|]*[$\x60]`))
    if (claimUnexpanded) {
      return { deny: `astragentic-dispatch: the lane key after ASTRA_DISPATCH= is not literal (\`$\` or a backtick). This hook reads the command before the shell expands it, so the record would be claimed under the variable's name, not the ticket. Write one \`orca terminal create\` per lane with the key written out (ORCA.md § The pane).` }
    }
    // ONE REVIEW OR QA PANE PER TICKET (9.1.16). The contract closes the pane after its verdict; it was
    // missed 13 times in one night (2026-12-29: five tickets, up to four panes each), and the owner saw
    // it first. Read from Orca's own titles, not the record: those panes ran OMP and had no entry.
    const gateTitle = cmd.match(new RegExp(AT_COMMAND + String.raw`(?:\S*/)?orca\s+terminal\s+create\b[^\n]*?--title[\s=]+['"]?((?:review|qa):['"]?[\w.-]+)`))?.[1]?.replace(/['"]/g, '')
    if (gateTitle) {
      const listed = (await orcaJson($, ['terminal', 'list', '--limit', '1000']))?.result?.terminals
      const closing = new Set(orcaCloseHandles(cmd)) // `close <old>; create <new>` in one call is the contract kept
      const open: any[] = []
      for (const t of Array.isArray(listed) ? listed : []) {
        if (t?.title !== gateTitle || closing.has(t.handle)) continue
        const at = await realpath($, String(t.worktreePath))
        if (at === root || at.startsWith(`${root}/`)) open.push(t)
      }
      if (open.length > 0) {
        return { deny: `astragentic-dispatch: ${open.length} earlier ${gateTitle} pane(s) still open. One round, one pane: read its verdict, then close it before opening the next (dispatch-ticket § The PR Reviewer); if it is still working, wait for it.\n${open.map((t: any) => `orca terminal close --terminal ${t.handle}`).join('\n')}` }
      }
    }
    const claim = cmd.match(new RegExp(AT_COMMAND + String.raw`(?:\S*/)?orca\s+terminal\s+create\b[^\n]*?\bASTRA_DISPATCH=['"]?(ticket|spec|qa|review|resident):['"]?([^\s'"&;|]+)`))
    if (claim) {
      const sock = await $.env.get('CLAUDE_CODE_MESSAGING_SOCKET')
      const role = ROLE_BY_PREFIX[claim[1]]
      const key = laneKey(role, claim[2])
      if (sock && role) await patchRecord($, root, key, { role, dispatcher: `uds:${sock}`, claimed_at: await $.clock.now() })
    }
    // 6.1.20 — the same claim on Herdr, at `herdr tab create --label <lane>`. Only Orca claimed it,
    // so a Herdr gate pane's entry had no dispatcher and any root session's poll rang its bell:
    // nizzy, 2026-11-10..22, 16 of 41 gate bells with a known launcher rang in another Thomas
    // session (a gate bell at 07:00:51Z went to a Thomas open since the day before; the owner saw
    // the pipeline stall). A label the shell has not expanded yet (`ticket:$t`) claims nothing.
    // 7.0.3: herdr's global flags may stand before the subcommand (`herdr --session team tab
    // create`); the claim read only `herdr tab create`, so 25 of 48 gate tabs on nizzy (11-26..28)
    // went unclaimed and 28 gate bells rang in a BA, dev or Quick Builder session.
    // 7.0.9: a quote may stand after the prefix. The REPL's `$` quotes an interpolated key
    // mid-word (`--label qa:'TRA-1784'`); nizzy 2026-12-01, 5 of 5 gate tabs in that form went
    // unclaimed and all 5 bells rang in a dev session while Thomas sat idle 3 h 47 min. Same for
    // `ASTRA_DISPATCH=qa:'KEY'` on Orca.
    const herdrClaim = cmd.match(new RegExp(AT_COMMAND + String.raw`(?:\S*/)?herdr\b[^\n;&|]*?\stab\s+create\b[^\n]*?--label[\s=]+['"]?(ticket|spec|qa|review|resident):['"]?([^\s'"&;|$\x60]+)(?=['"\s;&|]|$)`))
    if (herdrClaim) {
      const sock = await $.env.get('CLAUDE_CODE_MESSAGING_SOCKET')
      const role = ROLE_BY_PREFIX[herdrClaim[1]]
      const key = laneKey(role, herdrClaim[2])
      if (sock && role) await patchRecord($, root, key, { role, dispatcher: `uds:${sock}`, claimed_at: await $.clock.now() })
    }

    const rexReview = cmd.match(/\bastra-rex\.py\s+dispatch\s+pr-reviewer\s+['"]?review:([\w.-]+)/)
    const reviewKey = claim?.[1] === 'review' ? claim[2] : herdrClaim?.[1] === 'review' ? herdrClaim[2] : rexReview?.[1]
    if (reviewKey && !warnedReviewKeys.has(reviewKey) && !(await reviewGateOn($, root))) {
      warnedReviewKeys.add(reviewKey)
      $.ui.toast(`${reviewKey}: PR gate off — double review risk. Set .astraler/project/review-gate to pr before briefing, or omit the PR Reviewer. A pane alone is not approval.`)
    }

    // -- a launch whose argv repeats the executable that --kind supplies (5.0.9) ----------------
    // `herdr agent start --kind claude -- …` prepends `claude` itself. A launcher row pasted with
    // the executable produced ["claude","claude","--agent",…]: the pane's first prompt was the
    // word "claude", a QA declined for "no consent", a Builder handed back "stale dispatch", and
    // both reached the dispatcher as real bells (one project, 2026-11-01, one launch).
    const launch = cmd.match(new RegExp(AT_COMMAND + String.raw`herdr\s+agent\s+start\b([^\n;&|]*)`))
    if (launch) {
      const kind = launch[1]?.match(/--kind[\s=]+['"]?([a-z]+)/)?.[1]
      const first = launch[1]?.match(/\s--\s+['"]?([^\s'"]+)/)?.[1]
      if (kind && first && first === kind) {
        return { deny: `astragentic-dispatch: the argv after \`--\` starts with "${first}", which --kind ${kind} already supplies: herdr would run \`${kind} ${kind} …\` and the pane's first prompt would be the word "${kind}". Start the argv at its first flag (dispatch-ticket-claude § Launch).` }
      }
    }

    // -- keystrokes into a QA pane (9.0.5) ---------------------------------------------------
    // A QA pane runs under permissions. `herdr pane send-keys <qa pane> Down Enter` on its "Held
    // message" dialog approves a permission prompt that is the owner's: inception 2026-12-09, 16
    // such calls from Thomas over 9 QA runs. A follow-up is typed input through `herdr agent
    // prompt` (GATE.md § 2), which crosses no permission boundary and answers no dialog.
    const keys = cmd.match(new RegExp(AT_COMMAND + String.raw`(?:\S*/)?herdr\b[^\n;&|]*?\spane\s+send-keys\s+['"]?([A-Za-z0-9:_.-]+)`))
    if (keys) {
      const hit = Object.entries(rec).find(([, en]) => en?.role === 'qa' && isLive(en) && en.pane_id === keys[1])
      if (hit) {
        return { deny: `astragentic-dispatch: ${keys[1]} is the QA pane of ${hit[0]}, which runs under permissions; keys sent there answer its dialogs, and a "Held message" approval is the owner's. Send a follow-up as typed input: herdr agent prompt <its agent name> "…" (dispatch-ticket/GATE.md § 2). A brief that needed correcting is re-sent whole the same way.` }
      }
    }

    // -- closing a pane, tab or workspace that holds a mid-turn agent ---------------------
    // `orca terminal close --terminal <handle> [--tab]` names the handle the pane recorded (6.1.0).
    // AN UNEXPANDED HANDLE IS REFUSED (6.1.1): this hook runs before the shell, so
    // `--terminal $(python3 -c …record…)` arrives as `$(`, matches no entry, and the mid-turn
    // guard and the record's tab_closed_at both miss (inception, 2026-11-09: 7 of 8 closes, six
    // entries left behind). Same rule as `git worktree remove`: pass the literal handle.
    const terminals = [...orcaCloseHandles(cmd)]
    if (terminals.some(handle => /[$`]/.test(handle))) {
      return { deny: `astragentic-dispatch: the --terminal handle is expanded by the shell after this check runs, so the mod cannot tell which pane this closes (mid-turn guard, record). Read the handle from .astraler/state/dispatch-record.json first, then pass it literally: orca terminal close --terminal term_… --tab --json` }
    }
    const herdrClose = terminals.length ? null : cmd.match(new RegExp(AT_COMMAND + String.raw`herdr\s+(tab|pane|workspace)\s+close\s+['"]?([A-Za-z0-9:_-]+)`))
    const kind = herdrClose ? herdrClose[1] : 'terminal'
    const ids = herdrClose ? [herdrClose[2]] : terminals
    for (const id of ids) {
      // A resident pane is never mid-turn in the record (it gets no brief), and it is the pane
      // with the most context to lose, so it is refused while it is recorded at all.
      const hit = Object.entries(rec).find(([, entry]) =>
        isLive(entry) && (isMidTurn(entry) || entry.role === 'resident') &&
        (kind === 'tab' ? entry.tab_id === id : kind === 'pane' ? entry.pane_id === id : kind === 'terminal' ? entry.terminal === id : String(entry.tab_id).startsWith(`${id}:`)),
      )
      if (hit && !(hit[1].role !== 'resident' && await isOrcaPaneGone($, hit[1]))) {
        const [key, entry] = hit
        return {
          deny: entry.role === 'resident'
            ? `astragentic-dispatch: resident pane ${key} lives in ${kind} ${id}. Closing it is the owner's call, not yours.`
            : `astragentic-dispatch: ${entry.role} ${key} is mid-turn in ${kind} ${id} (brief received, no TURN-END since). Closing it kills a working agent. Wait for its TURN-END, or ask the owner.`,
        }
      }
    }
    if (ids.length) {
      const ran = await next(e)
      if (ran.deny === undefined && !ran.isError && (kind === 'tab' || kind === 'terminal')) {
        // A skipped branch or a pipeline with a successful tail can also return zero.
        const verifyClose = kind === 'terminal' && /[\n;&|()]/.test(cmd.trim())
        for (const [key, entry] of Object.entries(rec)) {
          const target = kind === 'tab' ? entry?.tab_id : entry?.terminal
          if (!target || !ids.includes(target)) continue
          if (verifyClose && !(await isOrcaPaneGone($, entry))) continue
          if (entry.worktree && (await exists($, entry.worktree))) await patchRecord($, root, key, { tab_closed_at: await $.clock.now() })
          else await deleteRecordKey($, root, key)
        }
        await refreshBoard($, root, sends)
      }
      return ran
    }

    // -- removing a worktree: release its resources first, then let the guard judge ---------
    // The release used to be a step Thomas ran by hand before `git worktree remove`, and the
    // git guard refused the removal when it was skipped (AST-100, AST-101; the WorktreeRemove
    // hook never fired, AST-102). Here it runs at the moment of removal. It only runs for a
    // recorded worktree whose agent is not mid-turn and whose tree is clean, because the
    // release reaps processes and runs the project's teardown: doing that to a worktree the
    // guard is about to refuse for uncommitted work would tear down live state (AST-115).
    const remove = cmd.match(new RegExp(AT_COMMAND + String.raw`git\s+(?:-C\s+\S+\s+)?worktree\s+remove\s+((?:-f\s+|--force\s+)*)([^\n]*)`))
    if (remove) {
      const isForced = Boolean(remove[1])
      // `git worktree remove /p; git worktree prune` arrives with `;` glued to the path, and the
      // refusal then blamed the path (found downstream). An UNQUOTED token loses the operator
      // glued to it; a quoted one is taken as written (a path may legitimately end in `;`).
      // ONE SHELL WORD, QUOTED PARTS JOINED (9.0.6). `'/root'/.claude/worktrees/review-X` is one word
      // to the shell; this parse read the quoted prefix alone, resolved it to the main checkout,
      // matched no record entry, and the lane stayed on the board after its worktree was gone:
      // nizzy 2026-12-09/10, 31 removals in this form in the hook log, 8 review rows left 3–23 h.
      const raw = firstWord(remove[2] ?? '')
      // UNREADABLE IS REFUSED HERE, NOT ALLOWED. This hook runs before the shell, so
      // `git worktree remove $(pwd)/$W` arrives with the variables unexpanded, matches no record,
      // and used to fall through every protection below — the mid-turn refusal included. Measured
      // downstream on the command Thomas actually typed. Removal destroys work and cannot be
      // undone, so a path this hook cannot resolve to a worktree git lists is refused, with the
      // remedy: pass it as a literal path. There is no pre-worktree-remove git hook to move this to.
      const listed = await run($, ['git', '-C', root, 'worktree', 'list', '--porcelain'])
      const known = listed.code === 0
        ? listed.out.split('\n').filter(l => l.startsWith('worktree ')).map(l => l.slice('worktree '.length))
        : []
      const knownReal = await Promise.all(known.map(k => realpath($, k)))
      if (/[$`~]/.test(raw)) {
        return { deny: `astragentic-dispatch: cannot tell which worktree "${raw}" is — it is expanded by the shell after this check runs. Pass the worktree as a literal absolute path.` }
      }
      const target = await realpath($, raw)
      // When `git worktree list` itself fails this check is skipped and the record lookup below
      // decides: a chosen fail-open for a git that cannot list, stated rather than discovered.
      if (listed.code === 0 && !knownReal.includes(target)) {
        return { deny: `astragentic-dispatch: "${raw}" resolves to ${target}, which is not a worktree of this repository (git worktree list). Pass the worktree's literal absolute path, as the only command in the call.` }
      }
      const hit = Object.entries(rec).find(([, entry]) => typeof entry?.worktree === 'string' && entry.worktree === target)
      if (hit && (await exists($, target))) {
        const [key, entry] = hit
        if (isMidTurn(entry) && !(await isOrcaPaneGone($, entry))) {
          return { deny: `astragentic-dispatch: ${entry.role} ${key} is mid-turn in ${target}. Removing its worktree destroys work in progress. Wait for its TURN-END.` }
        }
        const isClean = isForced || (await run($, ['git', '-C', target, 'status', '--short'])).out === ''
        if (isClean) {
          const script = (await exists($, `${root}/scripts/release-worktree-resources.sh`))
            ? `${root}/scripts/release-worktree-resources.sh`
            : `${root}/harness/scripts/release-worktree-resources.sh`
          const released = await run($, ['bash', script, target], 600_000)
          if (released.code !== 0) {
            return {
              deny: `astragentic-dispatch: releasing ${target} failed, so it was not removed:\n${released.out.split('\n').slice(-15).join('\n')}`,
            }
          }
        }
      }
      const ran = await next(e)
      // 9.0.0/9.0.1: confirmed absence decides, not exit code or a failed probe: a removal chained
      // before an exit-1 command reaps when `test -e` returns 1, while a probe error/timeout keeps the record.
      if (hit && ran.deny === undefined && (await confirmedAbsent($, target))) {
        const [key, entry] = hit
        // The release reaps the agent rooted in the worktree, and herdr closes a tab whose last
        // pane exited, so the tab is usually gone before anyone closes it (measured). Ask herdr.
        // `orca terminal show` answers exit 0 for a closed terminal too. `connected: false` is the
        // closed state; `orphaned: true` only says no UI pane hosts the PTY — nizzy's two Builders
        // (2026-11-10) were orphaned, connected, with live PIDs and fresh output, and a probe went
        // orphaned+connected while alive, then orphaned+disconnected after close (6.1.1).
        const orcaShow = entry.host === 'orca' && entry.terminal ? await orcaJson($, ['terminal', 'show', '--terminal', entry.terminal]) : null
        // 9.0.1: an inconclusive/null Orca probe keeps the record (with worktree_removed_at) rather
        // than assuming the terminal closed and losing cleanup state.
        const isTabAlive = Boolean(entry.tab_id) && !entry.tab_closed_at && (entry.host === 'orca'
          ? (orcaShow === null ? Boolean(entry.terminal) : orcaShow?.result?.terminal?.connected !== false)
          : (await herdrJson($, ['tab', 'get', entry.tab_id])) !== null)
        if (!isTabAlive) await deleteRecordKey($, root, key)
        else await patchRecord($, root, key, { worktree_removed_at: await $.clock.now() })
        await refreshBoard($, root, sends)
      }
      return ran
    }

    // -- a worktree add: the project's setup plug runs right after, in the new worktree --------
    // Mirrors release-worktree-resources.sh → cleanup-worktree.sh at removal. Measured downstream:
    // a project whose worktrees need seeding (env files, a local database) seeded them by hand
    // from prose, and the step was the one skipped. Absent plug: nothing. Failing plug: the
    // result says so; the worktree stays.
    // `worktree` immediately followed by `add`, as words: a segment with `add` anywhere and
    // `worktree` anywhere matched `git worktree list` once (measured downstream on the apply
    // turn) and the path parse fell through to the first word, "git".
    const addSegs = simpleCommands(e.command).filter(seg => {
      const w = shellWords(seg)
      const i = w.indexOf('worktree')
      return i >= 0 && w[i + 1] === 'add'
    })
    if (addSegs.length > 0) {
      const ran = await next(e)
      // Not the call's exit status: `git worktree add … && herdr agent start …` in one call can
      // exit 1 on the LATER command with the worktree already created, and the plug then never
      // ran (measured downstream: a Builder found its worktree unseeded mid-ticket). What decides
      // is whether the worktree now exists at the parsed path.
      if (ran.deny !== undefined) return ran
      const plug = `${root}/.astraler/project/setup-worktree.sh`
      const hasPlug = await exists($, plug)
      const notes: string[] = []
      // Every `add` of the call, not the first alone (9.1.14: 35 calls since 12-01 held two or more).
      for (const addSeg of addSegs) {
        // Tokens with quotes honoured; `-C <dir>` sets the base a relative path resolves against.
        // The shell's own cwd is not visible here, so a relative path with no -C resolves against
        // the repo root, which is where a dispatcher runs this (stated, not assumed silently).
        const w = shellWords(addSeg)
        let base = root
        let i = w.findIndex(t => t === 'git' || t.endsWith('/git')) + 1
        while (i < w.length && w[i] !== 'worktree') {
          if (w[i] === '-C') base = (w[i + 1] ?? '').startsWith('/') ? (w[i + 1] ?? '') : `${root}/${w[i + 1] ?? ''}`
          i += (w[i] === '-C' || w[i] === '-c') ? 2 : 1
        }
        const addAt = w.indexOf('add', i)
        if (addAt < 0) continue
        i = addAt + 1
        let path = ''
        for (; i < w.length; i++) {
          const t = w[i] ?? ''
          if (t === '-b' || t === '-B') { i++; continue }
          if (t.startsWith('-')) continue
          path = t
          break
        }
        if (!path) continue
        if (/[$`~]/.test(path)) {
          if (hasPlug) notes.push(`${MARK} setup-worktree.sh did NOT run for ${path}: the shell expands that path, this hook cannot. Run \`.astraler/project/setup-worktree.sh <path>\` for each worktree before briefing its pane.`)
          continue
        }
        const wt = path.startsWith('/') ? path : `${base}/${path}`
        if (!hasPlug || !(await exists($, wt))) continue
        try {
          const r = await $.process.run(['bash', plug, wt], { cwd: root, timeoutMs: 120_000 })
          notes.push(r.exitCode === 0
            ? `${MARK} setup-worktree.sh ran for ${wt}.`
            : `${MARK} setup-worktree.sh FAILED (exit ${r.exitCode}) for ${wt}: ${printable(String(r.stderr ?? r.stdout ?? '').trim().split('\n').slice(-3).join(' / '))}. The worktree exists; do not dispatch into it until the plug passes.`)
        } catch (err) {
          notes.push(`${MARK} setup-worktree.sh could not run for ${wt}: ${String(err)}`)
        }
      }
      // AN EMPTY SOCKET IS SAID (9.1.14). A worktree under the base checkout has none of its ignored
      // files, and a module lookup that misses there walks up into the base: one Builder's workspace
      // imports resolved to main's packages, with every lane green (2026-12-25). Once per session.
      if (!hasPlug && !saidNoSetupPlug) {
        saidNoSetupPlug = true
        notes.push(`${MARK} no .astraler/project/setup-worktree.sh, so nothing seeded this worktree. It holds tracked files only; an import that misses there can resolve upward into the base checkout, and the tests then run the base's code. Install what this project needs in it before the brief, and write the plug (ADAPT-HARNESS.md § 3).`)
      }
      return notes.length > 0 ? { ...ran, context: [...(ran.context ?? []), ...notes] } : ran
    }

    // -- a merge: the tracker write-back is owed from this moment, so say so in the result -----
    const merge = new RegExp(AT_COMMAND + String.raw`(?:git\s+(?:-C\s+\S+\s+)?merge(?![-\w])|gh\s+pr\s+merge\b)`).test(cmd)
    if (!merge) return next(e)
    if (recRead === null) return { deny: `astragentic-dispatch: ${RECORD} is not valid JSON, so no lane's review can be read. Keep a copy, repair it to one JSON object, then merge.` }
    const isPr = /\bgh\s+pr\s+merge\b/.test(e.command)
    // A PR merged on the remote never reaches the local base, so ancestry cannot see it.
    // Mark the entries the command names, by ticket id or by the PR's head branch.
    const pr = isPr ? e.command.match(/\bgh\s+pr\s+merge\s+(\S+)/)?.[1] : undefined
    const head = pr && !pr.startsWith('-')
      ? (await run($, ['gh', 'pr', 'view', pr, '--json', 'headRefName', '-q', '.headRefName'], 30_000)).out
      : ''
    // Whole-token matches only: `feature/foo` must not claim `gh pr merge feature/foo-fix`
    // (found by the 2.18.0 gate), and a ticket id must not match inside a longer one.
    // THE MERGED TICKET IS THE MERGE'S ARGUMENT, NOT A WORD IN ITS MESSAGE (5.0.9). Measured on
    // one project 2026-10-31: `git merge --no-ff <sha> -m "merge: <lane A> … routed to <lane B> …"`
    // noted lane B — live, 22 commits unmerged — as "merged owing a QA walk", and lane A
    // itself was found only by that same message word, the ref being a sha. The same
    // set feeds the refusal below, so a gapped lane cited in a message would refuse another
    // lane's merge. So the words are the shell words of the merge segment after `merge`, with
    // option values dropped (the message is one word nobody matches), and the ref — the first
    // of them that is not an option — is resolved to a commit: an entry whose branch resolves
    // to that commit, or carries it while the base does not yet, is the merged one.
    const mergeSeg = simpleCommands(cmd).find(seg => /^git\s+(?:-C\s+\S+\s+)?merge(?![-\w])/.test(seg)) ?? ''
    const words: string[] = []
    let ref = ''
    {
      const w = shellWords(mergeSeg)
      const at = w.indexOf('merge')
      const valued = new Set(['-m', '--message', '-F', '--file', '-s', '--strategy', '-X', '--strategy-option', '-S', '--gpg-sign', '--into-name', '--cleanup'])
      for (let i = at + 1; at >= 0 && i < w.length; i++) {
        const t = w[i] ?? ''
        if (valued.has(t)) { i++; continue }
        if (t.startsWith('-')) continue
        words.push(t)
        if (!ref) ref = t
      }
    }
    const tip = ref && !/[$`]/.test(ref) ? await run($, ['git', '-C', root, 'rev-parse', '--verify', '-q', `${ref}^{commit}`]) : null
    const mergedSha = tip && tip.code === 0 && /^[0-9a-f]{40}$/.test(tip.out) ? tip.out : ''
    // A COMMIT THE BASE ALREADY HOLDS, HERE OR ON ITS UPSTREAM, IS NO LANE'S MERGE (9.0.11). One
    // downstream project 2026-12-13: `git merge --ff-only origin/main` was refused twice with the
    // review gaps of a Builder that had not committed yet: its tip WAS origin/main. A lane the
    // merge names by key or branch is still judged.
    const inside = async (of: string) => (await run($, ['git', '-C', root, 'merge-base', '--is-ancestor', mergedSha, of])).code === 0
    const landed = mergedSha !== '' && (await inside('HEAD') || await inside('@{upstream}'))
    const carriesTip = async (branch: string): Promise<'tip' | 'carries' | false> => {
      if (!mergedSha || landed || !branch) return false
      const b = await run($, ['git', '-C', root, 'rev-parse', '--verify', '-q', `${branch}^{commit}`])
      if (b.code !== 0) return false
      if (b.out === mergedSha) return 'tip'
      return await inside(b.out) ? 'carries' : false
    }
    // A LANE THAT MERELY CARRIES THE MERGED COMMIT IS NOT THE MERGED LANE WHEN ANOTHER IS NAMED
    // (9.0.10). One downstream project 2026-12-10: lane B's brief had it merge lane A's branch
    // first (stacked tickets); `git merge --no-ff origin/<lane A branch>` and the same merge by
    // lane A's sha were both refused with lane B's review gaps, because lane B's branch carries
    // that commit. So an entry named by the merge itself (its key or branch as the ref, the PR
    // head, or a branch whose tip IS the merged commit) is the merged lane; ancestry alone counts
    // only when nothing names one.
    const exact: Array<[string, Entry]> = []
    const carriers: Array<[string, Entry]> = []
    for (const [key, entry] of Object.entries(rec)) {
      const branch = typeof entry?.branch === 'string' ? entry.branch : ''
      const byName = words.includes(key) || (head && branch === head) || (branch && (words.includes(branch) || words.includes(`origin/${branch}`)))
      const c = await carriesTip(branch)
      if (byName || c === 'tip') exact.push([key, entry])
      else if (c === 'carries') carriers.push([key, entry])
    }
    const named: Array<[string, Entry]> = exact.length ? exact : carriers
    // THE RECORD IS THE EVIDENCE, AND IT REFUSES THE MERGE (4.0.2). Until now a merge whose
    // Builder pane recorded no run of a flow step got a NOTE after the fact, while the marker
    // script read the `Pass:` line in the commit — a line anyone can type. Measured downstream
    // (one downstream ticket, 2026-10-16): forged `Pass: Skill(simplify)` markers passed the marker gate and Thomas
    // caught them by reading this record by hand. So the merge is refused BEFORE it runs when
    // a pane the mod itself registered, and that recorded at least one skill, has a required
    // step with no record and no n/a line on its brief. A pane without the mod (a junior pane)
    // records nothing and keeps the marker script as its evidence; an entry with an empty
    // record (a dispatcher restart, a stub) is not judged either — a gate that fires on its own
    // missing data is noise, and the note below still names the gap.
    // TDD IS A TEST FILE, AT MERGE AS AT COMMIT (4.1.3). 4.1.0 made the commit gate ask git for a
    // test file and left this gate asking the record for the tdd skill; measured
    // downstream (one ticket, 2026-10-22): 5 content commits each carrying test files passed the commit
    // gate, then the merge was refused "no record of: tdd" after the whole build cycle. One
    // question, asked twice: a test file on the branch since the dispatch base, or `TDD: n/a`.
    // An independent review may have run after an unstamped brief.
    // Choose the review path once per merge. A lane selects the gate, never the verdict.
    const reviews = new Map<string, { required: boolean; gh: GhVerdict | null }>()
    const mergeGaps = async (entry: Entry, ref: string, key: string): Promise<string[]> => {
      const out: string[] = []
      let review = reviews.get(key)
      if (!review) {
        const lane = entry.review_gate === 'pr' || Boolean(entry.review_verdict) ||
          rec[`review:${key}`]?.role === 'pr-reviewer' ||
          (/^[\w.-]+$/.test(key) && await exists($, `${root}/.astraler/state/lanes/review-${key}.md`))
        const target = pr && !pr.startsWith('-') ? pr : (entry.review_pr ? String(entry.review_pr) : ref)
        const gh = lane || isPr || ref
          ? await ghLatestVerdict($, root, target, ref) : null
        review = { required: lane || Boolean(gh), gh }
        reviews.set(key, review)
      }
      if (review.required) {
        // the commit judged is the one this merge brings in (a merge by sha, or a stale
        // origin/<branch>), as GitHub's --match-head-commit does; the branch tip only when the
        // merge names no resolvable commit
        let tip = mergedSha
        for (const r of tip ? [] : [ref, `origin/${ref}`]) {
          const t = await run($, ['git', '-C', root, 'rev-parse', '--verify', '--quiet', `${r}^{commit}`])
          if (t.code === 0 && t.out) { tip = t.out; break }
        }
        const ghShaMatches = async (reviewedSha: string, tipSha: string): Promise<boolean> => {
          if (!tipSha) return false
          const s = reviewedSha.toLowerCase()
          const t = tipSha.toLowerCase()
          let full = s
          if (full.length < 40) {
            // Resolve short SHAs uniquely through git instead of blind prefix matching.
            const r = await run($, ['git', '-C', root, 'rev-parse', '--verify', '--quiet', `${s}^{commit}`])
            if (r.code !== 0 || !/^[0-9a-f]{40}$/.test(r.out)) return false
            full = r.out.toLowerCase()
          }
          if (full === t) return true
          return onlyEvidenceSince($, root, full, t)
        }
        const localReviewAt = Number(entry.review_at ?? 0)
        let reviewAt = localReviewAt
        const recordApproved = entry.review_verdict === 'approve' && Boolean(tip) && (entry.review_sha === tip || await onlyEvidenceSince($, root, String(entry.review_sha ?? ''), tip))
        // 8.0.0: query GitHub submitted reviews for cross-vendor PR Reviewer fallback AND to
        // reconcile a cached local approve against a newer GitHub `changes` verdict.
        const ghV = review.gh
        if (recordApproved && (!ghV || localReviewAt > ghV.at)) {
          reviewAt = localReviewAt
        } else if (ghV && ghV.verdict === 'approve' &&
                   !(entry.review_verdict === 'changes' && localReviewAt >= ghV.at) &&
                   await ghShaMatches(ghV.sha, tip)) {
          reviewAt = ghV.at
        } else if (ghV) {
          if (ghV.verdict !== 'approve' || (entry.review_verdict === 'changes' && localReviewAt >= ghV.at)) out.push(`the PR Reviewer's approve (latest verdict: changes; dispatch or re-dispatch the Reviewer)`)
          else out.push(`the PR Reviewer's approve at the branch head (GitHub approved ${ghV.sha.slice(0, 9)}, head ${tip.slice(0, 9) || 'unresolved'}): a change after the approve goes back to the Reviewer, delta only`)
        } else {
          if (entry.review_verdict !== 'approve') out.push(`the PR Reviewer's approve (record: ${entry.review_verdict ?? 'no verdict yet'}; dispatch or re-dispatch the Reviewer)`)
          else out.push(`the PR Reviewer's approve at the branch head (approved ${String(entry.review_sha ?? '').slice(0, 9)}, head ${tip.slice(0, 9) || 'unresolved'}): a change after the approve goes back to the Reviewer, delta only`)
        }
        const qa = typeof entry.qa_required === 'string' ? entry.qa_required : null
        // a lane whose QA ended under 7.0.1 or earlier by the gate-pane path holds its verdict only
        // in the QA pane's own pending turn end; read it there while that entry is still on the record
        let qaV = entry.qa_verdict ?? null, qaAt = Number(entry.qa_verdict_at ?? 0)
        const pend = rec[`qa:${key}`]?.turn_end_pending
        const pendV = String(pend?.text ?? '').match(QA_VERDICT)?.[1]
        if (pendV && Number(pend?.at ?? 0) > qaAt) { qaV = pendV; qaAt = Number(pend.at) }
        let qaOk = (qaV === 'PASS' || qaV === 'CONCERNS') && qaAt > reviewAt
        if (qa && qa !== 'none' && !qaOk) {
          const fallback = await qaLaneFileVerdict($, root, key)
          if (fallback && fallback.at > qaAt) { qaV = fallback.verdict; qaAt = fallback.at }
          qaOk = (qaV === 'PASS' || qaV === 'CONCERNS') && qaAt > reviewAt
        }
        if (qa && qa !== 'none' && !qaOk) out.push(`a QA ${qa} after the approve with a PASS or CONCERNS verdict (record: ${qaV ?? 'none'}${qaAt > reviewAt ? '' : ', or before the approve'})`)
      }
      // A QUICK TICKET (4.6.0, the tracker's label) owes the built-in code-review and nothing
      // else here.
      const quick = entry.kind === 'quick'
      // A UI TICKET OWES ITS UI PASS AND ITS ANTI-SLOP READ (5.1.0). `ui_standard` is the list of
      // anti-slop names that resolved when the brief was admitted (session.send, the UI gate);
      // a UI brief is not sent without one, so a non-empty stamp IS "this lane is a UI ticket
      // under the standard". A lane dispatched before the plug existed carries no stamp and is
      // judged by its own brief, not by a plug written after it (`ux_owed` alone, from 4.5.3,
      // would have asked such lanes for a step their brief never named).
      const stamp = Array.isArray(entry.ui_standard) ? entry.ui_standard.filter((n: unknown) => typeof n === 'string') as string[] : []
      if (stamp.length > 0 && !quick) {
        const run = skillsRun(entry)
        if (!('astra-ui' in run)) out.push('astra-ui (a UI ticket, by the brief\'s FLOW)')
        if (!stamp.some(n => n in run)) out.push(`anti-slop (none of ${stamp.join(', ')} on the record; the names the brief was admitted with, from .astraler/project/anti-slop-skills)`)
      }
      for (const label of flowGaps(entry)) {
        // under the PR gate the three-lens review runs in the Reviewer's pane; the built-in is the
        // Builder's own check before the PR, and stays owed
        if (label === 'astra-review' && (review.required || quick)) continue
        if ((label === 'built-in code-review' || label === 'astra-review') && entry.review_na) continue
        out.push(label)
      }
      return out
    }
    const refOf = (entry: Entry): string => (typeof entry?.branch === 'string' && entry.branch) ? entry.branch : (head || '')
    for (const [key, entry] of named) {
      // a PR-gate lane is judged even with an empty record: the stamp proves the mod briefed it, and
      // the marker script that backed an empty record is no longer owed
      if (entry?.role !== 'builder' || !entry.session_id) continue
      const gaps = await mergeGaps(entry, refOf(entry), key)
      if (!reviews.get(key)?.required && Object.keys(skillsRun(entry)).length === 0) continue
      if (gaps.length > 0) {
        await logRefusal($, root, key, 'merge-gate', `no record of: ${gaps.join(', ')}`)
        return {
          deny: `astragentic-dispatch: ${key} has no record of: ${gaps.join(', ')}. Resolve the named gaps; a marker is not evidence. The dispatcher's \`REVIEW: n/a — <why>\` exempts only the Builder's own reviews, never independent approval or QA. See .astraler/state/dispatch-record.json["${key}"].`,
        }
      }
    }
    const ran = await next(e)
    if (ran.deny !== undefined || ran.isError) return ran
    // 7.0.5: A MERGE INTO ANOTHER CHECKOUT IS NOT A BASE MERGE. Thomas merges a lane into a detached
    // gate worktree (`cd <gate> && git merge`, `git -C <gate> merge`) to gate it; the notes below
    // read the base, so each such merge told him the ticket "merged owing a QA walk" (nizzy
    // 2026-11-26..28: 31 of 69 QA notes, all false, the ticket not on the base yet).
    if (!isPr && await mergesElsewhere($, root, cmd, mergeSeg)) return ran
    void refreshTracker($, root)
    const notes: string[] = []
    for (const [key, entry] of named) {
      if (isPr) await patchRecord($, root, key, { merged_at: await $.clock.now() })
      // Only a pane the mod itself registered (it has a session_id) is judged: a pane without
      // the mod (a junior pane) records nothing here and keeps the marker script as its evidence.
      if (entry?.role === 'builder' && entry.session_id) {
        const gaps = await mergeGaps(entry, refOf(entry), key)
        if (gaps.length > 0) {
          notes.push(`${MARK} ${key} merged with no record of: ${gaps.join(', ')}. A step the handback names n/a with its reason is fine; any other is a step that did not run.`)
        }
        const owedQa = qaOwed(rec, key)
        if (owedQa) {
          notes.push(`${MARK} ${key} merged owing a QA ${owedQa} (declared on its brief) with no QA turn after the Builder's last. Dispatch it on the merged head (dispatch-qa-walk) or record why not.`)
        }
        if (entry.kind === 'quick') {
          notes.push(`${MARK} ${key} is a quick ticket (tracker label): no arm(ticket) receipt was owed, so do not pass --marker 'arm(ticket)' to check-simplify-markers.sh for it.`)
        }
      }
    }
    // 7.0.5: the tickets this merge itself brought in are not named: ticket-done runs after the merge
    // in the same step, and the push guard and the brief check hold them until it does (nizzy
    // 2026-11-26..28: 131 notes on 77 tickets, all 77 stamped afterwards)
    const justMerged = new Set(named.map(([k]) => k))
    const owed = (await owedTickets($, root, true)).filter(k => !justMerged.has(k))
    await refreshBoard($, root, sends)
    if (owed.length > 0) {
      notes.push(await hasPushedBase($, root)
        ? `${MARK} ${owedText(owed)} Gate the merge first (thomas.md § Merge); this is owed once the gate is green and before the push. Briefs go out meanwhile, and are refused once the work is on origin without it.`
        : `${MARK} ${owedText(owed)} The next brief will not be sent until this is done.`)
    }
    if (notes.length === 0) return ran
    return { ...ran, context: [...(ran.context ?? []), ...notes] }
  })

  on('command.run', { command: 'tracker-refresh' }, async $ => {
    if (!root) return { text: 'Not in a repository.' }
    await refreshTracker($, root)
    const b = await read($, banner)
    return { text: b.tracker ? `Tracker: ${b.tracker}` : 'No tracker plug and no .astraler/project/tracker declaration: nothing to read.' }
  })

  on('command.run', { command: 'dispatch-board' }, async $ => {
    await refreshBoard($, root, sends)
    await $.ui.open({ id: PANE, title: 'Dispatches' })
    return { text: 'Dispatch board opened.' }
  })

  on('ui.render', { component: 'Pane', requestId: PANE }, async ($, e) => {
    const { Box, Text } = $.ui.resolve(e)
    const rows = await read($, board)
    const b = await read($, banner)
    const now = await $.clock.now()
    return (
      <Box flexDirection="column">
        <Text dimColor>{[b.version ? `astragentic ${b.version}` : '', b.branch ? `⎇ ${b.branch}` : ''].filter(Boolean).join(' · ')}</Text>
        {rows.length === 0 && <Text dimColor>No live dispatches.</Text>}
        {rows.map(r => (
          <Text color={r.note === 'not confirmed received' || r.state === 'merged' || r.state === 'cut' || r.state === 'gone' || (r.note ?? '').includes('— stale') ? 'red' : undefined}>
            {r.key.padEnd(14)} {r.role.padEnd(8)} {r.state.padEnd(10)} {ago(now - r.since).padStart(4)} {r.note ?? ''}
          </Text>
        ))}
      </Box>
    )
  })

  // The bands, as pills. A terminal has no CSS; what it has is a Text with a background, so
  // each fact is one chip: a step that completed is green (✓), the step in progress is yellow
  // (…, with the pane's live agent count), the next step is neutral (→), a step the brief
  // exempted is grey (n/a), a pending one is dim (○). Red is reserved for what needs a person.
  // The owner asked for this shape after watching the first measured dispatch (2026-10-09), and
  // for the running/next split after reading a yellow "next" as "running" (2026-10-22). In
  // progress = the step invoked most recently, while the pane has agents live or has not ended a
  // turn since the call; the list is session-wide, so the count is the pane's, not the step's.
  on('ui.render', { component: 'AbovePrompt' }, async ($, e, next) => {
    const { Box, Text } = $.ui.resolve(e)
    const Chip = ({ bg, fg, dim, label }: { bg?: string; fg?: string; dim?: boolean; label: string }) => (
      <Box marginRight={1}>
        <Text backgroundColor={bg} color={fg} dimColor={dim} bold={Boolean(bg)}>{' '}{label}{' '}</Text>
      </Box>
    )
    if (me) {
      if (e.props.hasSurvey) return next(e)
      const armScope = ARM_SCOPE_BY_ROLE[me.role]
      const off2 = await armOff($, root)
      const steps = FLOW_BY_ROLE[me.role] && armScope && off2.has(armScope)
        ? FLOW_BY_ROLE[me.role]!.flatMap((step): Step[] => step[0] !== 'codex-arm' ? [step] : armScope === 'spec' && !off2.has('lens:spec') ? [[SPEC_LENS, 'lens:spec']] : [])
        : FLOW_BY_ROLE[me.role]
      const f = steps ? await read($, flow) : null
      if (!undelivered && !f && !appliedVersion) return next(e)
      // A QA pane runs under permissions by contract (launcher matrix: no
      // --dangerously-skip-permissions), so its direct TURN-END send gets no classifier verdict
      // on every turn (measured downstream 2026-10-27: 6 of 6 QA turn ends) and the record is
      // its delivery path, not a fault. The bypass hint is for a pane that was launched with
      // bypass and toggled out of it.
      const isMode = /auto mode|classifier|permission/i.test(undelivered)
      const isQa = me.role === 'qa'
      const hint = isMode && !isQa ? ' This pane is not in bypass-permissions mode: press shift+tab until it is.' : ''
      // Running is a matter of time, never of the agent list: a held turn end leaves
      // `last_turn_end_at` where it was, so the step stays; an agent spawned after a clean turn
      // end (a follow-up brief, no new step) must not re-light the step that finished before it.
      const running = f?.latest && f.latest.at > f.lastTurnEndAt ? f.latest.name : null
      const live = running ? await liveAgents($) : []
      let isCurrentMarked = running !== null
      // TWO ROWS (4.6.0): who and what kind on the first, the steps on the second. A quick
      // ticket's exempt steps leave the row — what is shown is what is owed; a full ticket keeps
      // its grey n/a chips as 4.5.3 shipped them.
      const kind = f?.kind ?? null
      const quickDrop = new Set(['astra-ui', 'codex-arm'])
      // 7.0.0: a PR-gate Builder's review and arm are the Reviewer's, so they leave its row
      const prDrop = new Set(['codex-arm'])
      const shown = (kind === 'quick' ? (steps ?? []).filter(([name]) => !quickDrop.has(name)) : (steps ?? [])).filter(([name]) => !(f?.reviewGate && me.role === 'builder' && prDrop.has(name)))
      return (
        <Box flexDirection="column">
          {undelivered && isQa && isMode ? (
            <Text dimColor>
              TURN-END goes to the dispatcher by the record: a QA pane runs under permissions, and its direct send has no classifier verdict ({undelivered}).
            </Text>
          ) : undelivered ? (
            <Text color="error" bold>
              TURN-END not delivered to the dispatcher ({undelivered}).{hint} The record carries it meanwhile.
            </Text>
          ) : null}
          {f ? (
            <Box flexDirection="column">
              <Box flexDirection="row" flexWrap="wrap">
                <Chip bg="claude" fg="inverseText" label={`${me.role} ${me.key}`} />
                {kind ? <Chip bg={kind === 'quick' ? 'warning' : 'subtle'} fg={kind === 'quick' ? 'inverseText' : undefined} label={kind} /> : null}
                {f.lastRefusal && (await $.clock.now()) - f.lastRefusal.at < 120_000
                  ? <Chip bg="error" fg="inverseText" label={`⛔ ${f.lastRefusal.gate} refused`} />
                  : null}
                {me.role === 'qa' && f.qaMode ? <Chip bg="claude" fg="inverseText" label={`mode ${f.qaMode}`} /> : null}
                {appliedVersion ? <Chip dim label={`astragentic ${appliedVersion}`} /> : null}
              </Box>
              {shown.length > 0 ? (
                <Box flexDirection="row" flexWrap="wrap">
                  {shown.map(([name, label, isOptional]) => {
                    // a quick ticket's or PR-gate Builder's review chip lights from the built-in alone (5.0.0/7.0.0)
                    const isRan = f.ran.includes(name) || (name === 'codex-arm' && f.ran.includes('codex-claude-arm')) || (name === 'astra-review' && (kind === 'quick' || f.reviewGate) && f.ran.includes('code-review'))
                    // an optional step is shown only once the brief has said whether it is owed (4.5.3)
                    if (isOptional && !isRan && f.uxOwed === null) return null
                    const isNa = (name === 'astra-review' && f.reviewNa) || (isOptional && f.uxOwed === false)
                    if (name === running) return <Chip bg="warning" fg="inverseText" label={`… ${label}${live.length ? ` (${live.length} agent${live.length === 1 ? '' : 's'})` : ''}`} />
                    // every call that lit this chip came from an earlier session of the ticket
                    const lit = [name, ...(name === 'codex-arm' ? ['codex-claude-arm'] : []), ...(name === 'astra-review' ? ['code-review'] : [])].filter(k => f.ran.includes(k))
                    if (isRan && lit.every(k => f.earlier.includes(k))) return <Chip bg="subtle" label={`${label}: earlier session`} />
                    if (isRan) return <Chip bg="success" fg="inverseText" label={`✓ ${label}`} />
                    if (isNa) return <Chip bg="inactive" fg="inverseText" label={`n/a ${label}`} />
                    if (!isCurrentMarked) { isCurrentMarked = true; return <Chip bg="subtle" label={`→ ${label}`} /> }
                    return <Chip dim label={`○ ${label}`} />
                  })}
                </Box>
              ) : null}
            </Box>
          ) : (appliedVersion ? (
            <Box flexDirection="row">
              <Chip bg="claude" fg="inverseText" label={`${me.role} ${me.key}`} />
              <Chip dim label={`astragentic ${appliedVersion}`} />
            </Box>
          ) : null)}
        </Box>
      )
    }
    if (!root || e.props.hasSurvey) return next(e)
    const rows = await read($, board)
    const b = await read($, banner)
    const now = await $.clock.now()
    const alarmOf = (r: BoardRow) => r.state === 'gone' || r.note === 'not confirmed received' || r.state === 'merged' || (r.note ?? '').startsWith('turn end read from record') || (r.note ?? '').includes('— stale')
    const colorOf = (r: BoardRow) => alarmOf(r) ? 'error' : r.state === 'working' ? 'success' : r.state === 'sent' ? 'warning' : undefined
    // THE DISPATCHER'S BAND IS A HEADER AND ONE ROW PER LANE (4.6.0, the owner's ask of
    // 2026-10-26): the first row is the checkout's state (branch, version with `↑` when a newer
    // release exists, tracker counts, lane count); each lane below in straight columns, the same
    // layout the /dispatch-board pane has. The update one-liner left the band: `.astraler/astragentic.sh update` is the answer the `↑` chip points at.
    return (
      <Box flexDirection="column">
        <Box flexDirection="row" flexWrap="wrap">
          {b.branch ? <Chip bg="claude" fg="inverseText" label={`⎇ ${b.branch}`} /> : null}
          {b.version ? (b.latest
            ? <Chip bg="warning" fg="inverseText" label={`astragentic ${b.version} ↑${b.latest}`} />
            : <Chip dim label={`astragentic ${b.version}`} />) : null}
          {b.tracker ? <Chip dim label={b.tracker} /> : null}
          <Chip dim label={rows.length === 0 ? 'no dispatches' : `${rows.length} lane${rows.length === 1 ? '' : 's'}`} />
          {b.extra ? <Chip dim label={b.extra} /> : null}
        </Box>
        {rows.map(r => (
          <Text color={colorOf(r)} dimColor={colorOf(r) === undefined}>
            {`${r.key.padEnd(14)} ${r.role.padEnd(8)} ${r.state.padEnd(10)} ${ago(now - r.since).padStart(4)}${r.note ? `  ${r.note}` : ''}`}
          </Text>
        ))}
      </Box>
    )
  })
}
