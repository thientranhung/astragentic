// Loaded explicitly by astra-launch.py. OMP rebinds the extension in subagents;
// their ctx.agent.name changes, but the launch role still governs their calls.
import { execFile, execFileSync } from 'node:child_process';
import { homedir } from 'node:os';
import { createServer } from 'node:net';
import { resolve, sep } from 'node:path';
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
        // OMP's eval sh() runs outside the bash tool, without a nested tool_call.
        if (toolName === 'eval') {
            if (role !== 'builder' || ctx.agent?.kind === 'sub' || !selectiveCommit(input)) {
                return { block: true, reason: 'Use guarded bash. Only the Builder may use the exact selective commit expression in builder-omp.md.' };
            }
            // Run the same role decision as a normal commit, before OMP runs its hooks.
            input = { command: 'git commit' };
        }
        if ((role === 'pr-reviewer' || role === 'ba') && editsFiles(toolName, input)) {
            if (role === 'ba' && toolName === 'write' && typeof input.path === 'string') {
                const path = resolve(ctx.cwd, input.path.replace(/^~\//, homedir() + sep));
                if (path.startsWith(resolve(homedir(), '.astraler/handoff') + sep)) return;
            }
            return { block: true, reason: `A ${role} pane does not edit the repository.` };
        }
        if (toolName !== 'bash' && toolName !== 'eval') return;
        if (typeof input.command !== 'string') return { block: true, reason: 'Missing bash command' };
        const output = await checkCommand({
            hook_event_name: 'PreToolUse', tool_name: 'Bash', tool_input: { command: input.command },
            agent_type: role, cwd: ctx.cwd,
        });
        if (!output) return;
        const decision = JSON.parse(output).hookSpecificOutput;
        return { block: true, reason: decision?.permissionDecisionReason || 'Unexpected git guard response' };
    });
}
