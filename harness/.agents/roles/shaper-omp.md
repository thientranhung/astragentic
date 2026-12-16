# Shaper — OMP: adopting two existing drafts

Use the ordinary selective commit for your own edits. This exception is only for a Rex Shaper (`spec:<id>`) asked to commit **two pre-existing drafts as reviewed**, without editing them. A checksum proves identity, not permission. Require explicit owner approval covering the linked checkout, assigned `spec/<slug>` branch, original full HEAD, both paths and their raw SHA256 hashes after review of the complete diff (including all new-file content). Require exclusive use through readback. Missing evidence, another writer or any discrepancy: stop and hand back. Never refresh a pin to fit changed content.

**After upgrading the dispatcher:** an open OMP process still has its old hook and prompt. Hand back without changing the drafts. Thomas must collect the last turn, retire only the idle worker with `astra-rex.py close <id> --turn <N>`, confirm it is no longer open, then dispatch a fresh interactive Shaper with the original key, workspace, approval and pins from the upgraded base. Preserve the dirty checkout. Never start a second writer, patch the running worker or copy scripts into its branch.

1. Read `help://eval/commit`. Compare `git branch --show-current`, `git rev-parse HEAD`, `git status --porcelain=v1 -uall`, the full tracked diff and both files against the approval. Only unstaged modified or untracked nonempty regular, non-executable UTF-8 LF `docs/*.md` files (nested paths allowed), no conversions, other changes or alternate index. Verify raw bytes with `shasum -a 256` on both paths. If blocked, stop.
2. As main Shaper only, use one JS eval cell exactly below. Substitute the approved full HEAD and two `[path,sha256]` pairs in ascending path order, lowercase hex, compact JSON. The hook reconstructs the cell from disk. `^` selects even blank-line changes.

```js
{
const d = await commit.draft();
const head = "FULL_HEAD";
const drafts = [["docs/a.md","SHA256_A"],["docs/b.md","SHA256_B"]];
await d.only(...drafts.map(([path]) => path));
for (const [path] of drafts) await d.take(path,{grep:"^"});
await d.commit("docs: adopt reviewed Shaper drafts");
}
```

3. Verify the sole parent is the approved HEAD, exactly those two paths changed, each `git rev-parse HEAD:<path>` equals `git hash-object --no-filters <path>` for the still-pinned bytes and status is clean. Report the commit SHA to Thomas for normal spec review. On refusal, partial result or drift, stop and report; no shell commit, retry, amend, push or integration.
