#!/usr/bin/env python3
"""dispatch-record.py — add fields to one dispatch-record entry, or delete one, under the mod's lock.

  scripts/dispatch-record.py patch <KEY> '{"write_set": ["src/a.ts"]}'
  scripts/dispatch-record.py delete <KEY>

The panes write .astraler/state/dispatch-record.json while the dispatcher works. A hand-rolled
json.load / json.dump, or a whole-entry assignment, erases what they wrote: on one project
(2026-12-25) it took pane_id and session_id off 2 of 4 live lanes, so no TURN-END could ring and the
merge gate skipped both. The fields the mod owns are refused here.

WRITER is the mod's RECORD_WRITER (register.tsx), byte for byte; selftest.sh compares the two.
"""
import json, os, subprocess, sys

WRITER = r'''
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
'''

MOD_OWNED = {"role", "tab_id", "pane_id", "session_id", "session_name", "host", "start_sha",
             "registered_at", "dispatcher", "dispatcher_name", "kind", "acked_at", "turn_end_pending",
             "waiting_on"}
MOD_PREFIXES = ("skills_", "review_", "qa_", "last_")


def main(argv):
    if len(argv) == 3 and argv[0] == "patch":
        try:
            patch = json.loads(argv[2])
        except ValueError as err:
            return "patch is not valid JSON: %s" % err
        if not isinstance(patch, dict) or not patch:
            return "patch must be a non-empty JSON object of fields to add"
        owned = sorted(k for k in patch if k in MOD_OWNED or k.startswith(MOD_PREFIXES))
        if owned:
            return "the dispatch mod writes %s; not written. Read them, never set them." % ", ".join(owned)
    elif len(argv) == 2 and argv[0] == "delete":
        patch = None
    else:
        return "usage: dispatch-record.py patch <KEY> '<json object>' | delete <KEY>"
    common = subprocess.run(["git", "rev-parse", "--path-format=absolute", "--git-common-dir"],
                            capture_output=True, text=True)
    if common.returncode != 0:
        return "not inside a git checkout"
    path = os.path.join(os.path.dirname(common.stdout.strip()), ".astraler/state/dispatch-record.json")
    done = subprocess.run([sys.executable, "-I", "-c", WRITER, path, argv[1], json.dumps(patch), "[]"])
    if done.returncode == 3:
        return "%s is not valid JSON; not written. Keep a copy, repair it, then run this again." % path
    if done.returncode != 0:
        return "%s not written (exit %d)" % (path, done.returncode)
    print("%s %s" % ("deleted" if patch is None else "patched", argv[1]))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
