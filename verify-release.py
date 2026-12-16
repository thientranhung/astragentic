"""Match the staged distribution against the publisher's tested Git ref, not a local stamp."""
import hashlib
import os
from pathlib import Path
import re
import stat
import subprocess
import sys

UPSTREAM = 'https://github.com/thientranhung/astragentic.git'


def fingerprint(root):
    digest = hashlib.sha256()
    for path in sorted(root.rglob('*')):
        mode = path.lstat().st_mode
        if stat.S_ISDIR(mode):
            continue
        if not stat.S_ISREG(mode):
            raise ValueError(f'not a regular release file: {path}')
        digest.update(os.fsencode(path.relative_to(root)) + b'\0')
        digest.update(b'x' if mode & 0o111 else b'-')
        digest.update(hashlib.sha256(path.read_bytes()).digest())
    return digest.hexdigest()


def verify(root, version):
    if not re.fullmatch(r'[0-9]+\.[0-9]+\.[0-9]+', version):
        raise ValueError('invalid release version')
    if os.environ.get('ASTRAGENTIC_REPO', UPSTREAM) != UPSTREAM:
        return 3
    release = 'refs/tags/v' + version
    prefix = 'refs/tags/checked-' + version + '-'
    try:
        listing = subprocess.check_output(
            ['git', 'ls-remote', '--refs', UPSTREAM, release, prefix + '*'],
            timeout=15, text=True, stderr=subprocess.DEVNULL, env=dict(os.environ, GIT_TERMINAL_PROMPT='0'))
    except (subprocess.CalledProcessError, subprocess.TimeoutExpired):
        return 3
    refs = {name: oid for oid, name in (line.split() for line in listing.splitlines())}
    checked = [name for name in refs if name.startswith(prefix)]
    if not checked:
        return 3
    if len(checked) != 1 or refs[checked[0]] != refs.get(release):
        raise ValueError('ambiguous or mismatched upstream release verification')
    if checked[0] != prefix + fingerprint(root):
        raise ValueError('staged content differs from the tested distribution; use a clean release')
    return 0


if __name__ == '__main__':
    try:
        if sys.argv[1] == '--digest':
            print(fingerprint(Path(sys.argv[2])))
        else:
            sys.exit(verify(Path(sys.argv[1]), sys.argv[2]))
    except (OSError, ValueError) as exc:
        sys.exit(f'Verification failed: {exc}')
