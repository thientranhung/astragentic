"""A translation is Markdown but belongs to the site, not the Shaper."""
import json
import shutil
import subprocess
import unittest

if __package__:
    from . import test_astra_rex as rex
else:
    import test_astra_rex as rex


class ShaperDocGateTests(unittest.TestCase):
    @unittest.skipUnless(shutil.which('node'), 'requires Node')
    def test_translation_outside_source_scope(self):
        fixture = rex.RexTests()
        self.addCleanup(fixture.doCleanups)
        fixture.setUp()
        source = fixture.ws / 'docs/prd.md'
        source.parent.mkdir(exist_ok=True)
        source.write_text('# Product\n')
        translation = 'docs_site/i18n/vi/docusaurus-plugin-content-docs/current/prd.md'
        script = '''
            import {pathToFileURL} from 'node:url';
            const ext = await import(pathToFileURL(process.argv[1]));
            let hook;
            ext.default({on(name, fn) { if (name === 'tool_call') hook = fn; }});
            const ctx = {cwd:process.cwd(), agent:{kind:'main'}};
            const blocked = async (toolName, input) => Boolean((await hook({toolName,input}, ctx))?.block);
            console.log(JSON.stringify([
                await blocked('write', {path:'docs/prd.md'}),
                await blocked('write', {path:process.env.TRANSLATION}),
                await blocked('eval', {language:'js', code:'await (await commit.draft()).commit("spec")'})
            ]));
        '''

        def decisions():
            return json.loads(subprocess.check_output([
                'node', '--input-type=module', '-e', script, '--', fixture.base / 'scripts/hook-omp.mjs',
                '--agent-name', 'shaper'], cwd=fixture.ws,
                env=dict(fixture.env, TMPDIR=str(fixture.base.parent), TRANSLATION=translation)))

        self.assertEqual(decisions(), [False, True, False])
        site_page = fixture.ws / translation
        site_page.parent.mkdir(parents=True)
        site_page.write_text('# Sản phẩm\n')
        self.assertEqual(decisions(), [False, True, True])
