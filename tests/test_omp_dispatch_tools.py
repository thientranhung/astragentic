"""Exercise the native tool boundary without creating real host windows or issuing claims."""
import fcntl
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


SCRIPTS = Path(__file__).resolve().parents[1] / 'harness/scripts'
HOOK = SCRIPTS / 'hook-omp.mjs'
LANE = '7' * 32

DRIVER = r'''
import assert from 'node:assert/strict';
import {pathToFileURL} from 'node:url';
import {readFileSync, existsSync} from 'node:fs';
const install = (await import(pathToFileURL(process.argv[1]))).default;
const id = '7'.repeat(32);
const call = {action:'result', id};
const snapshot = {action:'snapshot'};
const dispatch = {action:'dispatch',role:'builder',key:'ticket:TRA-8',workspace:'/tmp/linked tree',brief:'/private/a b.md'};
const reply = {action:'reply',id,turn:2,ref:'docs/x/spec.v2.md:19'};
const close = {action:'close',id,turn:2};
function start(agent = {kind:'main', name:'thomas'}, schema = true) {
    const hooks = {}, tools = [];
    const optional = () => ({optional(){return this}});
    install({on(k,f){(hooks[k] ??= []).push(f)},registerTool(t){tools.push(t)},
        zod:schema ? {object: x=>x, string:optional, enum:optional, number:optional} : undefined});
    const ctx = {agent, cwd:process.cwd(), hasUI:false, mode:'print', sessionManager:{getSessionId:()=> 'session-A'}};
    async function emit(event, data={}, context=ctx) {
        for (const fn of hooks[event] || []) {
            const response = await fn(data,context);
            if (response?.block) return response;
        }
    }
    const check = (input,context,extra={}) => emit('tool_call',{toolName:'astra_worker',input,...extra},context);
    const invoke = (input,context=ctx,signal) => tools[0].execute('tool-id',input,signal,undefined,context);
    async function use(input) {
        assert.equal(await check(input),undefined);
        const result = await invoke(input);
        assert.doesNotMatch(JSON.stringify(result), /PRIVATE/);
        return JSON.parse(result.content[0].text);
    }
    async function deny(input,context) {
        assert.equal((await check(input,context))?.block,true);
        await assert.rejects(invoke(input,context), /Invalid Astra worker/);
    }
    return {emit,tools,ctx,check,invoke,use,deny};
}
'''

# A bounded supervisor stand-in for commands that would otherwise open or close live tabs.
SUPERVISOR = r'''
import json, os, sys
from pathlib import Path
assert sys.flags.isolated
args = sys.argv[1:]
with Path('calls').open('a') as log:
    print(json.dumps(args),file=log)
host = 'rex' if os.getenv('REX_BLOCK') else 'orca'
row = dict(id='7'*32,host=host,dispatcher=os.getenv('REX_BLOCK') or os.getenv('ORCA_PANE_KEY'),
           turn=2,open=False,state='answered',answer='PRIVATE',manual_claim={'id':'PRIVATE'},control='PRIVATE')
if args[0] == 'snapshot':
    row = dict(rows=[],observedAt=12,truncated=False)
if args[0] == 'reply':
    row['submitted'] = 'clarification' if '--clarify' in args else 'a'*40 + ':' + args[-1]
case = os.getenv('CASE')
if case == 'refuse':
    sys.exit('PRIVATE')
if case == 'oversize':
    print('PRIVATE'*100000)
    sys.exit()
if case == 'foreign':
    row['dispatcher'] = 'other'
if case == 'wrong-turn':
    row['turn'] += 1
if case == 'failed':
    row.update(state='failed',error='PRIVATE')
print(json.dumps(row))
sys.exit(1 if case == 'failed' else 0)
'''


@unittest.skipUnless(shutil.which('node'), 'requires Node')
class DispatcherToolTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.base = Path(temp.name).resolve()
        subprocess.run(['git', 'init', '-q', self.base], check=True)
        self.hook = self.base / HOOK.name
        shutil.copy(HOOK, self.hook)
        (self.base / 'astra-rex.py').write_text(SUPERVISOR)

    def run_js(self, script, *, host='REX_BLOCK', hook=None):
        env = {'PATH': os.environ['PATH'], host: 'pane-A'}
        subprocess.run(['node', '--input-type=module', '-e', DRIVER + script, '--', hook or self.hook,
                        '--agent-name', 'thomas'], cwd=self.base, env=env, check=True, timeout=12)

    def test_context_checked_at_registration_prepare_and_execution(self):
        self.run_js(r'''
async function absent(agent) {
    const s = start(agent);
    await s.emit('session_start');
    assert.deepEqual(s.tools,[]);
    assert.equal((await s.check(snapshot))?.block,true);
}
await absent({kind:'sub',name:'thomas'});
await absent({kind:'main',name:'builder'});
const unsupported = [start(undefined,false), start(), start()];
unsupported[1].ctx.mode = 'rpc';
unsupported[2].ctx.mode = 'tui';  // no UI
for (const u of unsupported) {
    await u.emit('session_start');
    assert.deepEqual(u.tools,[]);
    assert.equal((await u.check(call))?.block,true);
    assert.equal((await u.emit('tool_call',{toolName:'eval',input:{language:'js',code:'sh("echo no")'}}))?.block,true);
}
process.argv[3] = 'builder';
await absent();
process.argv[3] = 'thomas';
const s = start();
await s.emit('session_start');
assert.deepEqual(s.tools.map(t=>[t.name,t.loadMode]),[['astra_worker','essential']]);
assert.equal((await s.check(snapshot,s.ctx,{parentToolCallId:'nested'}))?.block,true);
await s.deny(snapshot,{...s.ctx,agent:{kind:'sub',name:'thomas'}});
await s.deny(snapshot,{...s.ctx,cwd:'/another/path'});
await s.deny(snapshot,{...s.ctx,mode:'rpc'});
await s.deny(snapshot,{...s.ctx,sessionManager:{getSessionId:()=> 'session-B'}});
for (const [key,value] of Object.entries({ASTRA_REX_WORKER:'w',ASTRA_DISPATCH:'ticket:X',ASTRA_REX_EVENTS:'[]',
    ASTRA_REX_CONTROL:'/tmp/socket',ASTRA_FULL_OMP_POLICY:'pin',HERDR_ENV:'1',ORCA_PANE_KEY:'p',GIT_DIR:'other'})) {
    process.env[key] = value;
    await absent();
    await s.deny(snapshot);
    delete process.env[key];
}
delete process.env.REX_BLOCK;
await absent();
process.env.REX_BLOCK = 'pane-B';
await s.deny(snapshot);
process.env.REX_BLOCK = 'pane-A';
await s.emit('agent_view_changed',{agentId:'child'});
await s.deny(snapshot);
await s.emit('agent_view_changed',{});
assert.equal(await s.check(snapshot),undefined);
await assert.rejects(s.invoke(snapshot,s.ctx,AbortSignal.abort()));
await s.emit('session_switch');
await s.emit('session_start');
await s.deny(snapshot);
const t = start();
await t.emit('session_start');
await t.emit('session_shutdown');
await t.deny(snapshot);
assert.equal(existsSync('calls'),false);
''')

    def test_another_base_is_not_the_launch_checkout(self):
        subprocess.run(['git', 'init', '-q', self.base / 'other'], check=True)
        self.run_js(r'''
const s = start();
s.ctx.cwd += '/other';
await s.emit('session_start');
assert.deepEqual(s.tools,[]);
assert.equal((await s.check(call))?.block,true);
''')

    def test_exact_args_and_private_receipts(self):
        self.run_js(r'''
const s = start();
await s.emit('session_start');
await s.use(snapshot);
await s.use({action:'inspect',target:'ticket:TRA-8'});
await s.use({action:'inspect',target:id});
await s.use({...dispatch,kind:'quick',claimReadback:'/tmp/claim.json'});
await s.use({...dispatch,role:'pr-reviewer',key:'review:TRA-8'});
await s.use({...call,after:1});
assert.deepEqual(await s.use(reply),{id,turn:2,submitted:'a'.repeat(40)+':'+reply.ref});
assert.deepEqual(await s.use({action:'reply',id,turn:2,clarify:'blue'}),{id,turn:2,submitted:'clarification'});
assert.equal((await s.use(close)).open,false);
const args = ['--workspace',dispatch.workspace,'--brief',dispatch.brief];
assert.deepEqual(readFileSync('calls','utf8').trim().split('\n').map(JSON.parse), [
    ['snapshot'],['snapshot','--inspect','ticket:TRA-8'],['snapshot','--inspect',id],
    ['dispatch','builder','ticket:TRA-8',...args,'--kind','quick','--claim-readback','/tmp/claim.json'],
    ['dispatch','pr-reviewer','review:TRA-8',...args],['result',id,'--after','1'],
    ['reply',id,'--turn','2','--ref',reply.ref],['reply',id,'--turn','2','--clarify','blue'],['close',id,'--turn','2']]);
process.env.CASE='failed';
assert.equal((await s.use(call)).state,'failed');
for (const reason of ['refuse','oversize','foreign','wrong-turn']) {
    process.env.CASE=reason;
    await assert.rejects(s.invoke(close),e=>!String(e).includes('PRIVATE') && /refused/.test(e.message));
}
''')

    def test_orca_only_interactive_ticket_builder(self):
        self.run_js(r'''
const s = start();
await s.emit('session_start');
await s.deny(dispatch);
await s.deny({...dispatch,role:'dev',key:'dev:TRA-8'});
await s.deny({...dispatch,role:'quick-builder',key:'quick-builder:TRA-8',kind:'quick'});
await s.use({...dispatch,kind:'full'});
assert.deepEqual(JSON.parse(readFileSync('calls','utf8')),
    ['dispatch','builder','ticket:TRA-8','--workspace',dispatch.workspace,'--brief',dispatch.brief,'--orca','--kind','full']);
''', host='ORCA_PANE_KEY')

    def test_no_generic_commands_flags_or_messages(self):
        self.run_js(r'''
const s = start();
await s.emit('session_start');
for (const bad of [null,{action:'_worker'},{action:'toString'},{action:'snapshot',cwd:'/tmp'},
    {action:'inspect',target:'--help'},{...call,id:'../'+id},{...call,id:[id]},{...call,after:-1},
    {...call,after:'2'},{...call,after:1.5},{...call,wait:60},{...dispatch,role:'thomas'},
    {...dispatch,key:'dev:TRA-8'},{...dispatch,kind:'interactive'},{...dispatch,workspace:'--headless'},
    {...dispatch,brief:'a\nb'},{...dispatch,role:'qa',key:'qa:X',claimReadback:'/tmp/claim'},
    {...dispatch,orca:true},{...dispatch,headless:true},{...dispatch,command:'echo ok'},
    {...reply,ref:'docs/../secret.md:2'},{...reply,ref:'docs/file.md:0'},{...reply,ref:'docs/file.md:1\nOK'},
    {...reply,ref:'docs/file.md:1234567'},{...reply,text:'approved'},{...close,turn:0},
    {...reply,clarify:'both'},{action:'reply',id,turn:2,clarify:'a\nb'},{action:'reply',id,turn:2,clarify:'đ'.repeat(121)},
    {...close,turn:Number.MAX_SAFE_INTEGER+1},{...close,turn:'2'},{...close,turn:undefined}]) await s.deny(bad);
assert.equal(existsSync('calls'),false);
''')

    def test_real_supervisor_scopes_result_and_hides_handback(self):
        lane = self.base / '.astraler/state/lanes/rex' / LANE
        lane.mkdir(parents=True)
        record = lane / 'record.json'
        row = dict(id=LANE, key='ticket:TRA-8', host='rex', dispatcher='pane-A', runtime='omp', role='builder',
                   turn=2, open=True, interactive=True, state='blocked', base_head='a' * 40,
                   answer='BLOCKED: REFERENCE\nPRIVATE', manual_claim={'assignee': 'PRIVATE'},
                   workspace='/PRIVATE', control='PRIVATE')
        record.write_text(json.dumps(row))
        with (lane / 'terminal.lock').open('w') as lease:
            fcntl.flock(lease, fcntl.LOCK_EX)
            self.run_js(r'''
const s = start();
await s.emit('session_start');
assert.equal((await s.use(snapshot)).rows[0].id,id);
const data = await s.use({...call,after:1});
assert.equal(data.referenceRequested,true);
assert.equal(data.base_head,'a'.repeat(40));
assert.equal((await s.use({...call,after:2})).state,'waiting');
''', hook=HOOK)
        refused = r'''
const s = start();
await s.emit('session_start');
await assert.rejects(s.invoke(call));
'''
        for changes in ({'host': 'orca'}, {'dispatcher': 'foreign'}):
            record.write_text(json.dumps({**row, **changes}))
            self.run_js(refused, hook=HOOK)
            self.assertEqual(json.loads(record.read_text()), {**row, **changes})
        other = self.base / 'other-project'
        other.write_text(json.dumps(row))
        record.unlink()
        record.symlink_to(other)
        self.run_js(refused, hook=HOOK)
        self.assertEqual(json.loads(other.read_text()), row)
        self.assertTrue(record.is_symlink())
