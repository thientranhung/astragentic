// Loaded explicitly by astra-launch.py. OMP rebinds the extension in subagents;
// their ctx.agent.name changes, but the launch role still governs their calls.
import { execFile, execFileSync } from 'node:child_process';
import { lstatSync, readFileSync, realpathSync } from 'node:fs';
import { homedir, tmpdir } from 'node:os';
import { createServer } from 'node:net';
import { basename, dirname, relative, resolve, sep } from 'node:path';
import { fileURLToPath } from 'node:url';

const guard = fileURLToPath(new URL('./hook-git-guard.py', import.meta.url));
// Invoke main directly: the Claude entry point logs and swallows a crash. On
// OMP a crashed guard must reject the tool call, not look like an empty allow.
const invoke = `import runpy, sys; runpy.run_path(sys.argv[1])['main']()`;

function checkCommand(payload) {
    return new Promise((accept, reject) => {
        const child = execFile('python3', ['-I', '-c', invoke, guard],
            { cwd: payload.cwd, timeout: 25000 }, (error, stdout) => {
                if (error) reject(error);
                else accept(stdout.trim());
            });
        child.stdin.on('error', reject);
        child.stdin.end(JSON.stringify(payload));
    });
}

function editsFiles(tool, input) {
    if (['edit', 'write', 'ast_edit'].includes(tool)) return true;
    return tool === 'lsp' && (input.action === 'code_actions' ? input.apply :
        ['rename', 'rename_file'].includes(input.action) && input.apply !== false);
}

// Only this single JS expression, with canonical JSON string literals. Never
// execute a user-supplied expression to decide if it is safe to execute.
function selectiveCommit(input) {
    const prefix = 'await (await commit.draft()).commit(';
    const code = input.code?.trim();
    if (input.language !== 'js' || !code?.startsWith(prefix) || !code.endsWith(')')) return false;
    const args = code.slice(prefix.length, -1);
    try {
        const values = JSON.parse(`[${args}]`);
        return values.length >= 1 && values.length <= 2 && values.every(v => typeof v === 'string') &&
            values[0].trim() && values.map(v => JSON.stringify(v)).join(',') === args;
    } catch {
        return false;
    }
}

// Regenerate the only accepted cell from disk. No caller-provided globs,
// repository, message, shell, draft options or hook overrides.
function upgradeCommit(cwd, code) {
    const git = (...args) => execFileSync('git', args, { cwd, encoding: 'utf8', timeout: 10000 });
    const read = path => {
        const file = resolve(cwd, path);
        if (realpathSync(file) !== file || !lstatSync(file).isFile()) throw new Error(`Not a regular file: ${path}`);
        return readFileSync(file);
    };
    const applied = '.astraler/state/applied-version';
    const candidate = '.astraler/CANDIDATE';
    const report = '.astraler/state/ADAPTATION-REPORT.md';
    const orch = '.agents/orchestrator.md';
    if (process.env.ASTRA_REX_WORKER || process.env.ASTRA_DISPATCH ||
        git('rev-parse', '--show-toplevel').trimEnd() !== cwd ||
        git('rev-parse', '--absolute-git-dir').trimEnd() !== resolve(cwd, '.git') ||
        !['main', 'master'].includes(git('branch', '--show-current').trim())) return false;
    const version = read(applied).toString().trim();
    const release = `.astraler/releases/${version}`;
    const previous = git('show', `HEAD:${applied}`).trim();
    const semver = /^\d+\.\d+\.\d+$/;
    if (!semver.test(previous) || !semver.test(version)) return false;
    const before = previous.split('.').map(Number);
    const after = version.split('.').map(Number);
    const changed = after.findIndex((value, i) => value !== before[i]);
    if (changed < 0 || after[changed] < before[changed]) return false;
    if (read(candidate).toString().trim() !== version ||
        read(`${release}/VERSION`).toString().trim() !== version) return false;
    try {
        lstatSync(resolve(cwd, '.astraler/state/apply-incomplete'));
        return false;
    } catch (error) {
        if (error.code !== 'ENOENT') throw error;
    }
    const paths = git('status', '--porcelain=v1', '-z', '--untracked-files=all', '--ignore-submodules=none')
        .split('\0').filter(Boolean);
    const selected = [];
    let hasPayload = false;
    for (const entry of paths) {
        const path = entry.slice(3);
        if (![' M ', '?? '].includes(entry.slice(0, 3)) || !/^[\w./-]+$/.test(path)) return false;
        const trackedAdapter = entry.startsWith(' M ') && /^\.agents\/agents\/[a-z][a-z0-9-]*\/agent\.md$/.test(path);
        const isPayload = trackedAdapter || /^(scripts|\.agents\/(roles|skills)|\.claude\/skills)\//.test(path);
        if (!isPayload && ![candidate, applied, report, orch].includes(path)) return false;
        const bytes = read(path);
        if (path === orch) {
            const tables = text => text.split('\n').filter(line => /^\s*\|/.test(line)).join('\n');
            if (tables(bytes.toString()) !== tables(git('show', `HEAD:${orch}`))) return false;
        } else if (isPayload && !bytes.equals(read(`${release}/harness/${path}`))) {
            return false;
        }
        hasPayload ||= isPayload;
        selected.push(path);
    }
    if (!hasPayload || !selected.includes(applied) || git('diff', '--summary', 'HEAD')) return false;
    const list = JSON.stringify(selected.sort());
    const expected = `{
const d = await commit.draft();
const paths = ${list};
await d.only(...paths);
for (const path of paths) await d.take(path);
await d.commit("chore(harness): upgrade astragentic to ${version}");
}`;
    return code === expected;
}

// A release launcher can run against an older checkout before any upgrade writes.
// The launch pin binds the reviewed prose too; the shape check is independent of the pin.
function fullOmpPolicy(cwd, code, pin, push = false) {
    const path = '.agents/orchestrator.md';
    const expected = `{
const d = await commit.draft();
await d.only(".agents/orchestrator.md");
await d.take(".agents/orchestrator.md", {grep:"."});
await d.commit("chore(policy): use native OMP reviews");
}`;
    if ((!push && code !== expected) || process.env.ASTRA_REX_WORKER || process.env.ASTRA_DISPATCH ||
        process.env.GIT_INDEX_FILE || process.env.GIT_DIR || process.env.GIT_WORK_TREE) return false;
    const git = (...args) => execFileSync('git', args, {cwd, encoding:'utf8', timeout:10000});
    const branch = git('branch', '--show-current').trim();
    const file = resolve(cwd, path);
    if (!['main', 'master'].includes(branch) || git('rev-parse', '--absolute-git-dir').trimEnd() !== resolve(cwd, '.git') ||
        git('status', '--porcelain=v1', '-z', '-uall', '--ignore-submodules=none') !== (push ? '' : ` M ${path}\0`) ||
        realpathSync(file) !== file || !lstatSync(file).isFile() ||
        lstatSync(resolve(cwd, '.astraler/state/apply-incomplete'), {throwIfNoEntry:false})) return false;
    const base = git('rev-parse', push ? 'HEAD^' : 'HEAD').trim();
    const blob = git('hash-object', '--no-filters', path).trim();
    if (pin !== `${base}:${blob}` || git('rev-parse', `refs/remotes/origin/${branch}`).trim() !== base ||
        git('hash-object', path).trim() !== blob || git('diff', '--summary', base)) return false;
    if (push && (code !== `git push origin ${branch}` || git('log', '-1', '--format=%P').trim() !== base ||
        git('diff', '--name-only', base, 'HEAD') !== path + '\n' || git('rev-parse', `HEAD:${path}`).trim() !== blob ||
        git('log', '-1', '--format=%s').trim() !== 'chore(policy): use native OMP reviews')) return false;
    const before = git('show', `${base}:${path}`);
    const after = readFileSync(file, 'utf8');
    const section = /^## Cross-vendor arm\n[\s\S]*?(?=^## |(?![\s\S]))/gm;
    const [old, duplicate] = before.match(section) || [];
    if (!old || duplicate) return false;
    let updated = old;
    for (const scope of ['ticket', 'spec', 'integration']) {
        const line = new RegExp(`^\\| ${scope} \\| no \\| (yes|no) \\|$`, 'gm');
        const rows = old.match(line);
        if (rows?.length !== 1 || rows[0] !== `| ${scope} | no | yes |`) return false;
        updated = updated.replace(line, `| ${scope} | no | no |`);
    }
    // Only the final owner-decision paragraph may change alongside the three cells.
    const note = /\n\n\*\*Full OMP [^\n|]+(?:\n[^\s#|][^\n|]*)*\n\n$/;
    const replacement = after.match(section)?.[0].match(note)?.[0];
    if (!replacement) return false;
    const start = updated.trimEnd().lastIndexOf('\n\n');
    if (start < 0 || !updated.slice(start).startsWith('\n\n**Codex all ') || updated.slice(start).includes('|')) return false;
    return after === before.replace(old, () => updated.slice(0, start) + replacement);
}

// Resolve existing ancestors too: a symlink in docs/ must not redirect a write.
function destination(path) {
    try {
        if (lstatSync(path).isSymbolicLink()) throw new Error('Refusing a symlink target');
        return realpathSync(path);
    } catch (error) {
        if (error.code !== 'ENOENT') throw error;
        return resolve(destination(dirname(path)), basename(path));
    }
}

function rolePath(role, cwd, target) {
    if (typeof target !== 'string' || !target || target.includes('://')) return false;
    const path = destination(resolve(cwd, target.replace(/^~\//, homedir() + sep)));
    const local = relative(realpathSync(cwd), path);
    if (role === 'pr-reviewer') return false;
    if (['ba', 'dev'].includes(role) && path.startsWith(destination(resolve(homedir(), '.astraler/handoff')) + sep)) return true;
    if (role === 'qa') return dirname(path) === destination(resolve(tmpdir(), 'astraler-gates')) &&
        local.startsWith('../') && path.endsWith('.md');
    if (!local || local === '..' || local.startsWith('../') || local.split('/').includes('.git')) return false;
    if (role === 'shaper') return /^(docs\/.+\.mdx?|(?:DESIGN|GLOSSARY(?:-MAP)?|CONTEXT)\.md)$/.test(local);
    if (role === 'thomas') return /^(?:\.astraler\/|\.agents\/|\.claude\/skills\/|docs\/|\.scratch\/)/.test(local);
    return ['builder', 'dev', 'quick-builder'].includes(role);
}

function allowedEdit(role, cwd, tool, input) {
    if (['builder', 'dev', 'shaper', 'quick-builder'].includes(role)) {
        const root = realpathSync(cwd);
        const handoff = role === 'dev' && tool === 'write' && typeof input.path === 'string' &&
            destination(resolve(root, input.path.replace(/^~\//, homedir() + sep))).startsWith(
                destination(resolve(homedir(), '.astraler/handoff')) + sep);
        if (handoff) return true;
        if (!lstatSync(resolve(root, '.git'), {throwIfNoEntry: false})?.isFile()) return false;
        const branch = execFileSync('git', ['branch', '--show-current'], {cwd, encoding:'utf8'}).trim();
        if (branch && ['main', 'master', process.env.ASTRA_REX_BASE].includes(branch)) return false;
        if (role === 'dev' && branch && !branch.startsWith('dev/')) return false;
        if (role === 'shaper' && (/^(dev|ops|builder)\//.test(branch) ||
            (process.env.ASTRA_REX_BRANCH !== undefined && branch !== process.env.ASTRA_REX_BRANCH))) return false;
        if (role === 'quick-builder' && (!/^ops\/[\w.-]+$/.test(branch) ||
            (process.env.ASTRA_REX_BRANCH && branch !== process.env.ASTRA_REX_BRANCH))) return false;
        if (role === 'builder' && (!branch || /^(dev|ops)\//.test(branch) ||
            (process.env.ASTRA_REX_BRANCH && branch !== process.env.ASTRA_REX_BRANCH))) return false;
    }
    if (tool === 'write') return rolePath(role, cwd, input.path);
    if (tool === 'edit') {
        const paths = [...(input.input || '').matchAll(/^@@:open (.+)$/gm)];
        return paths.length > 0 && paths.every(match => rolePath(role, cwd, match[1]));
    }
    return ['builder', 'quick-builder', 'dev'].includes(role) && rolePath(role, cwd, input.path);
}

function evidenceCommit(cwd) {
    if (!lstatSync(resolve(cwd, '.git'), { throwIfNoEntry: false })?.isDirectory()) return false;
    const git = (...args) => execFileSync('git', args, { cwd, encoding: 'utf8', timeout: 10000 }).trimEnd();
    if (process.env.ASTRA_REX_WORKER || process.env.ASTRA_DISPATCH ||
        git('rev-parse', '--absolute-git-dir') !== resolve(cwd, '.git') ||
        !['main', 'master'].includes(git('branch', '--show-current'))) return false;
    const paths = git('status', '--porcelain=v1', '-z', '-uall').split('\0').filter(Boolean);
    return paths.length > 0 && paths.every(entry => /^( M |\?\? )(?:\.scratch\/qa\/[^/]+|\.astraler\/state\/(?:qa-verified-clean|gate-history\/[^/]+))\.md$/.test(entry)
        && destination(resolve(cwd, entry.slice(3))) === resolve(cwd, entry.slice(3)));
}

export default function (pi) {
    const flag = process.argv.indexOf('--agent-name');
    const role = process.argv[flag + 1];
    if (flag < 0 || !role) throw new Error('Missing Astragentic launch role');

    if (process.env.ASTRA_REX_WORKER && process.env.ASTRA_REX_EVENTS) {
        const [python, ...args] = JSON.parse(process.env.ASTRA_REX_EVENTS);
        let turn = 0;
        let busy = true;
        pi.on('session_start', (_, ctx) => {
            if (!ctx.hasUI || ctx.agent?.kind !== 'main') return;
            const server = createServer({ allowHalfOpen: true }, socket => {
                let request = '';
                socket.setTimeout(3000, () => socket.destroy());
                socket.on('error', () => socket.destroy());
                socket.on('data', chunk => {
                    request += chunk;
                    if (request.length > 80) socket.destroy();
                });
                socket.on('end', () => {
                    if (busy || request !== `${process.env.ASTRA_REX_WORKER}:${turn}` ||
                        !ctx.isIdle() || ctx.hasPendingMessages() || ctx.ui.getEditorText()) {
                        socket.end('busy');
                        return;
                    }
                    socket.end('ok', () => ctx.shutdown());
                });
            });
            server.listen(process.env.ASTRA_REX_CONTROL).unref();
            pi.on('session_shutdown', () => server.close());
        });
        function notify(ctx, event, data) {
            if (ctx.agent?.kind !== 'main' || !ctx.hasUI) return;
            const output = execFileSync(python, [...args, event], {
                input: JSON.stringify(data), cwd: ctx.cwd, timeout: 15000,
            });
            busy = event === 'start';
            if (busy) turn = Number(output.toString());
        }
        pi.on('agent_start', (_, ctx) => notify(ctx, 'start'));
        pi.on('agent_end', ({ messages }, ctx) => {
            const last = messages.at(-1);
            const answer = last?.role === 'assistant' ? last.content
                .filter(part => part.type === 'text').map(part => part.text).join('\n') : '';
            notify(ctx, 'end', { stop: last?.stopReason, answer });
        });
    }

    pi.on('tool_call', async ({ toolName, input }, ctx) => {
        const pin = process.env.ASTRA_FULL_OMP_POLICY;
        if (pin) {
            const stop = {block:true, reason:'Policy-only session: verify the pinned diff, selective commit and named base push only.'};
            if (role !== 'thomas' || ctx.agent?.kind !== 'main') return stop;
            if (toolName === 'bash') {
                const command = input.command?.trim();
                if (/^git push origin (main|master)$/.test(command)) {
                    try {
                        if (!fullOmpPolicy(realpathSync(ctx.cwd), command, pin, true)) return stop;
                    } catch { return stop; }
                } else if (!/^git (status(?: --porcelain=v1 -uall)?|diff (?:HEAD|--cached) -- \.agents\/orchestrator\.md|rev-parse (?:HEAD\^?|HEAD:\.agents\/orchestrator\.md|origin\/(?:main|master))|hash-object --no-filters \.agents\/orchestrator\.md|show --stat HEAD|fetch origin|ls-remote origin refs\/heads\/(?:main|master))$/.test(command)) return stop;
            } else if (!['read', 'grep', 'glob', 'todo', 'eval'].includes(toolName)) return stop;
        }
        // OMP's eval sh() runs outside the bash tool, without a nested tool_call.
        if (toolName === 'eval') {
            let allowed = !pin && ctx.agent?.kind === 'main' && selectiveCommit(input) &&
                (['builder', 'quick-builder', 'dev', 'shaper'].includes(role) ||
                 (role === 'thomas' && evidenceCommit(realpathSync(ctx.cwd))));
            if (role === 'thomas' && ctx.agent?.kind === 'main' && input.language === 'js' &&
                input.code?.trim().startsWith('{\nconst d = await commit.draft();')) {
                try {
                    allowed = pin ? fullOmpPolicy(realpathSync(ctx.cwd), input.code.trim(), pin)
                                  : upgradeCommit(realpathSync(ctx.cwd), input.code.trim());
                } catch (error) {
                    return { block: true, reason: `Cannot verify Thomas commit: ${error.message}` };
                }
            }
            if (!allowed) return { block: true, reason: 'Use guarded bash. Only the main role may use its documented selective commit in its own checkout.' };
            // Run the same role decision as a normal commit, before OMP runs its hooks.
            input = { command: 'git commit' };
        }
        if (editsFiles(toolName, input)) {
            try {
                if (allowedEdit(role, ctx.cwd, toolName, input)) return;
            } catch (error) {
                return { block: true, reason: `Cannot verify ${role} destination: ${error.message}` };
            }
            return { block: true, reason: `Outside the ${role} write scope.` };
        }
        if (toolName !== 'bash' && toolName !== 'eval') return;
        if (typeof input.command !== 'string') return { block: true, reason: 'Missing bash command' };
        const output = await checkCommand({
            hook_event_name: 'PreToolUse', tool_name: 'Bash', tool_input: { command: input.command },
            agent_type: role, cwd: ctx.cwd, runtime: 'omp', selective: toolName === 'eval',
        });
        if (!output) return;
        const decision = JSON.parse(output).hookSpecificOutput;
        return { block: true, reason: decision?.permissionDecisionReason || 'Unexpected git guard response' };
    });
}
