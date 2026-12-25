export type BoardRow = {
  key: string
  role: string
  state: 'registered' | 'sent' | 'received' | 'working' | 'ended' | 'merged' | 'cut' | 'gone'
  since: number
  note?: string
}

export type Banner = {
  branch: string
  extra: string
  version: string
  /** newest release tag at the package remote when newer than `version`, else '' */
  latest: string
  /** open tickets per status, from `scripts/tracker.sh counts`, refreshed on events only; '' until read */
  tracker?: string
}

export type Flow = {
  ran: string[]
  earlier: string[]  // of `ran`, last called before this session registered
  /** the flow step invoked most recently, by its latest call; null before the first */
  latest: { name: string; at: number } | null
  /** when the pane last ended a turn with nothing live; 0 before the first */
  lastTurnEndAt: number
  tddNa: boolean
  reviewNa: boolean
  reviewGate: boolean     // 7.0.0: briefed under the PR gate (review and arm in the Reviewer pane)
  uxOwed: boolean | null   // 4.5.3: what the brief said (FLOW names astra-ui, or `UX: n/a`); null before a brief or with no FLOW line
  redRun: boolean          // 5.0.0: a RED test run logged since the brief; lights the tdd chip (one Skill expansion is one record line, so tdd cannot be a call)
  /** 4.6.0: the tracker's label, written on the record by the dispatcher before the brief; null when no reader answered */
  kind: 'quick' | 'full' | null
  refusals: number
  lastRefusal: { gate: string; at: number } | null
  qaMode: string | null
}

declare module 'claude-code' {
  interface PluginState {
    'astragentic-dispatch': { board: BoardRow[]; banner: Banner; flow: Flow }
  }
}
