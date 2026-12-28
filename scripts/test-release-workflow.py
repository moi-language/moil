#!/usr/bin/env python3
"""Offline regression tests: never contact GitHub or publish releases."""
import base64
import hashlib
import tempfile
import importlib.util
from pathlib import Path
import subprocess
import sys
import unittest
from unittest.mock import patch

sys.dont_write_bytecode = True
import release_request
spec = importlib.util.spec_from_file_location('releaseWorkflow', Path(__file__).with_name('release-workflow.py'))
workflow = importlib.util.module_from_spec(spec)
spec.loader.exec_module(workflow)


def environment(version='1.2.3', mode='release', **changes):
    env = dict(GITHUB_EVENT_NAME='workflow_dispatch', GITHUB_REF_TYPE='branch',
               GITHUB_REF_NAME='master', GITHUB_REPOSITORY='example/repo',
               INPUT_VERSION=version, INPUT_MODE=mode, GITHUB_RUN_NUMBER='42')
    env.update(changes)
    return env


class RequestTests(unittest.TestCase):
    def setUp(self):
        self.owner = dict(login='Maintainer', type='User', id=7)
        self.allowed = release_request.owners('# policy\n* @old\n* @maintainer @org/team\n/docs @writer')
        self.assertEqual(self.allowed, {'maintainer'})
        self.pr = dict(number=42, state='open', head=dict(sha='abc'), base=dict(ref='master', repo=dict(id=9)),
                       merged_at='2026-12-26T12:00:00Z', merge_commit_sha='merge')
        self.event = dict(after='merge', before='previous', ref='refs/heads/master',
                          repository=dict(id=9), forced=False, deleted=False)
        self.comments = []
        self.canWrite = True
        self.policy = '* @maintainer'

    def api(self, path, pages=False, body=None):
        if path == 'collaborators/maintainer/permission':
            return dict(user=dict(id=7, permissions=dict(push=self.canWrite)))
        if path == 'pulls/42':
            return self.pr
        if path == 'commits/merge/pulls' and pages:
            return [self.pr]
        if path == 'contents/.github/CODEOWNERS?ref=previous':
            return dict(content=base64.b64encode(self.policy.encode()).decode())
        if path == 'issues/42/comments':
            if pages:
                return self.comments
            self.add(body, dict(login='github-actions[bot]', type='Bot'))
            return
        self.fail(path)

    def add(self, body, user=None):
        comment = dict(body=body, user=user or self.owner, id=len(self.comments)+1,
                       created_at='2026-12-26T11:00:00Z', updated_at='2026-12-26T11:00:00Z')
        self.comments.append(comment)
        return comment

    def post(self, body, user=None):
        event = dict(comment=self.add(body, user), issue=dict(number=42))
        release_request.acknowledge(event, self.allowed, self.api, workflow.resolve)

    def result(self):
        return release_request.merged(self.event, self.allowed, self.api, workflow.resolve)

    def testCommands(self):
        for invalid in ('/release 1.2.3-beta', '/prerelease 1.2.3', '/release v1.2.3',
                        '/release 1.2.3\nmode=release', '/release $(id)', '/prerelease 1.2.3-rc.01'):
            self.assertIsNone(release_request.command(invalid, workflow.resolve))
        self.assertIsNone(self.result())
        self.post('/release 1.2.3')
        self.assertEqual(self.result(), ('release', '1.2.3'))
        self.post('/prerelease 1.2.4-rc.1')
        self.assertEqual(self.result(), ('prerelease', '1.2.4-rc.1'))
        self.post('/release cancel')
        self.assertIsNone(self.result())
        self.comments.pop(-2)
        self.assertIsNone(self.result())

    def testUnauthorized(self):
        self.post('/release 1.2.3', dict(login='writer', type='User', id=4))
        self.post('/release 1.2.3', dict(login='maintainer', type='User', id=42))
        self.assertEqual(len(self.comments), 2)
        self.post('/release 1.2.3')
        self.canWrite = False
        self.assertIsNone(self.result())
        self.canWrite = True
        self.policy = '* @someoneElse'
        self.assertIsNone(self.result())

    def testStaleAndForged(self):
        self.post('/release 1.2.3')
        original, bot = self.comments
        self.pr['head']['sha'] = 'new'
        self.assertIsNone(self.result())
        self.pr['head']['sha'] = 'abc'
        bot['user']['login'] = 'another-bot'
        self.assertIsNone(self.result())
        bot['user']['login'] = 'github-actions[bot]'
        original['updated_at'] = '2026-12-26T11:15:00Z'
        self.assertIsNone(self.result())
        original['updated_at'] = original['created_at']
        self.add('/release cancel')
        self.assertIsNone(self.result())

    def testOnlyExactMerge(self):
        self.post('/prerelease 1.0.0-preview.1')
        for change in (dict(merged_at=None), dict(merge_commit_sha='wrong'),
                       dict(base=dict(ref='other')), dict(base=dict(ref='master', repo=dict(id=1)))):
            with patch.dict(self.pr, change):
                self.assertIsNone(self.result())
        for change in (dict(deleted=True), dict(forced=True), dict(ref='refs/heads/other')):
            with patch.dict(self.event, change):
                self.assertIsNone(self.result())
        self.comments[1]['created_at'] = self.comments[1]['updated_at'] = '2026-12-26T12:05:00Z'
        self.assertIsNone(self.result())


class ReleaseTests(unittest.TestCase):
    def testCandidateAssets(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / 'dist').mkdir()
            (root / 'windows').mkdir()
            digest = hashlib.sha256(b'candidate').hexdigest()
            env = environment(TESTED_DIGEST=digest)
            linux = root / 'dist/moil-1.2.3-linux-x86_64.tar.gz'
            msi = root / 'windows/moil-1.2.3-x86_64.msi'
            for name in ('moi-1.2.3.yaml', 'moil-1.2.3-x86_64.msi', *[
                f'{prefix}-1.2.3-{host}' for prefix in ('moi', 'moil') for host in (
                    'linux-aarch64.tar.gz', 'linux-x86_64.tar.gz', 'windows-x86_64.zip', 'windows-aarch64.zip',
                    'darwin-x86_64.tar.gz', 'darwin-aarch64.tar.gz')]):
                path = root / ('windows' if name.endswith('.msi') else 'dist') / name
                path.write_bytes(b'candidate')
                label = 'dist/' + name if path == linux else name
                Path(str(path) + '.sha256').write_text(f'{digest}  {label}\n')
            (root / 'dist/unexpected').write_bytes(b'not a release asset')
            assets = workflow.candidateAssets(env, root)
            self.assertEqual(len(set(assets)), 28)
            arm = root / "dist/moi-1.2.3-linux-aarch64.tar.gz"
            self.assertIn(str(arm), assets)
            arm.unlink()
            with self.assertRaisesRegex(ValueError, "Missing or empty asset: moi-1.2.3-linux-aarch64"):
                workflow.candidateAssets(env, root)
            arm.write_bytes(b"candidate")
            self.assertIn(str(msi), assets)
            self.assertNotIn(str(root / 'dist/unexpected'), assets)
            msiChecksum = Path(str(msi) + '.sha256')
            for invalid in ('*other.msi', '**' + msi.name, '../' + msi.name, msi.name + ' extra'):
                with self.subTest(label=invalid), self.assertRaisesRegex(ValueError, 'Invalid checksum'):
                    msiChecksum.write_text(f'{digest}  {invalid}\n')
                    workflow.candidateAssets(env, root)
            msiChecksum.write_text(f'{digest.upper()}  {msi.name}\r\n')
            win = root / 'dist/moil-1.2.3-windows-x86_64.zip'
            Path(str(win) + '.sha256').write_text(f'{digest} *dist/{win.name}\n')
            self.assertEqual(workflow.candidateAssets(env, root), assets)
            tagged = dict(env, GITHUB_EVENT_NAME='push', GITHUB_REF_TYPE='tag', GITHUB_REF_NAME='v1.2.3')
            self.assertEqual(workflow.candidateAssets(tagged, root), assets)
            for change in (dict(TESTED_DIGEST=''), dict(TESTED_DIGEST='0' * 64),
                           dict(INPUT_MODE='artifacts'), dict(GITHUB_REF_NAME='feature'),
                           dict(tagged, INPUT_VERSION='1.2.4'), dict(GITHUB_EVENT_NAME='pull_request')):
                with self.subTest(change=change), self.assertRaises(ValueError):
                    workflow.candidateAssets({**env, **change}, root)
            msi.write_bytes(b'altered')
            with self.assertRaisesRegex(ValueError, 'Invalid checksum'):
                workflow.candidateAssets(env, root)
            msi.unlink()
            with self.assertRaisesRegex(ValueError, 'Missing'):
                workflow.candidateAssets(env, root)

    def testManualModes(self):
        for version, mode in [('1.2.3', 'release'), ('1.2.3-rc.2', 'prerelease'),
                              ('1.2.3', 'artifacts'), ('1.2.3-rc.2', 'artifacts')]:
            with self.subTest(version=version, mode=mode):
                result = workflow.resolve(environment(version, mode))
                self.assertEqual(result['mode'], mode)
                self.assertEqual(result['tag'], 'v' + version)
        self.assertEqual(workflow.resolve(environment('1.2.3-rc.2', 'prerelease'))['msiVersion'], '1.2.3.2')

    def testRejectInvalidInputs(self):
        for version, mode in [('1.2.3', 'prerelease'),
                              ('v1.2.3', 'release'), ('01.2.3', 'release'),
                              ('1.2.3-rc..1', 'prerelease'), ('1.2.3-01', 'prerelease'),
                              ('1.2.3\n', 'release'), ('$(id)', 'release'),
                              ('', 'release'), ('1.2.3', 'invalid')]:
            with self.subTest(version=version, mode=mode), self.assertRaises(ValueError):
                workflow.resolve(environment(version, mode))

    def testEventBoundaries(self):
        for tag, mode in [('v1.2.3', 'release'), ('v1.2.3-rc.1', 'prerelease')]:
            result = workflow.resolve(environment('', '', GITHUB_EVENT_NAME='push', GITHUB_REF_TYPE='tag', GITHUB_REF_NAME=tag))
            self.assertEqual(result['mode'], mode)
        result = workflow.resolve(environment(GITHUB_EVENT_NAME='pull_request'))
        self.assertEqual((result['mode'], result['version']), ('artifacts', '0.0.0-ci.42'))
        with self.assertRaises(ValueError):
            workflow.resolve(environment(GITHUB_REF_TYPE='tag', GITHUB_REF_NAME='v9.9.9'))
        result = workflow.resolve(environment(mode='artifacts', GITHUB_REF_TYPE='tag', GITHUB_REF_NAME='v1.2.3'))
        self.assertEqual(result['mode'], 'artifacts')
        with self.assertRaises(ValueError):
            workflow.resolve(environment(GITHUB_EVENT_NAME='push'))

    def publishWith(self, env, responses):
        calls = []
        def fakeRun(*args):
            calls.append(args)
            return 'commit123' if args[0] == 'git' else ''
        with patch.object(workflow, 'run', side_effect=fakeRun), \
             patch.object(workflow, 'api', side_effect=responses), \
             patch.object(workflow.glob, 'glob', return_value=['dist/archive.zip']):
            workflow.publish(env, ['dist/*'])
        return calls

    def testAuthorizedMergePublication(self):
        for version, mode in [('1.2.3', 'release'), ('1.2.3-rc.1', 'prerelease')]:
            env = environment(version, mode, GITHUB_EVENT_NAME='push',
                              GITHUB_REF='refs/heads/master', GITHUB_SHA='commit123')
            calls = self.publishWith(env, [None, None, {'object': {'type': 'commit', 'sha': 'commit123'}}])
            create = next(c for c in calls if c[:3] == ('gh', 'release', 'create'))
            self.assertEqual(create[create.index('--target') + 1], 'commit123')
            self.assertEqual('--prerelease' in create, mode == 'prerelease')
            with self.assertRaisesRegex(ValueError, 'authorized merge'):
                self.publishWith(dict(env, GITHUB_SHA='other'), [])

    def testCreateAtExactCommit(self):
        for version, mode in [('1.2.3', 'release'), ('1.2.3-rc.1', 'prerelease')]:
            calls = self.publishWith(environment(version, mode), [None, None, {'object': {'type': 'commit', 'sha': 'commit123'}}])
            create = next(c for c in calls if c[:3] == ('gh', 'release', 'create'))
            self.assertEqual(create[create.index('--target') + 1], 'commit123')
            self.assertEqual('--prerelease' in create, mode == 'prerelease')
            self.assertEqual('--latest=false' in create, mode == 'prerelease')
            self.assertEqual(calls[-1][:3], ('gh', 'release', 'upload'))

    def testRerunExistingRelease(self):
        calls = self.publishWith(environment(), [{'object': {'type': 'commit', 'sha': 'commit123'}}, {'draft': False, 'prerelease': False}, {'object': {'type': 'commit', 'sha': 'commit123'}}])
        self.assertFalse(any(c[:3] == ('gh', 'release', 'create') for c in calls))
        self.assertEqual(calls[-1][:3], ('gh', 'release', 'upload'))

    def testReleaseWithPreviewSuffix(self):
        env = environment('0.1.0-preview.5', 'release')
        for refType in ('branch', 'tag'):
            with self.subTest(refType=refType):
                env['GITHUB_REF_TYPE'] = refType
                env['GITHUB_REF_NAME'] = 'v0.1.0-preview.5' if refType == 'tag' else 'master'
                self.assertEqual(workflow.resolve(env), dict(
                    version='0.1.0-preview.5', mode='prerelease',
                    tag='v0.1.0-preview.5', msiVersion='0.1.0.5'))
        calls = self.publishWith(env, [None, None, {'object': {'type': 'commit', 'sha': 'commit123'}}])
        create = next(c for c in calls if c[:3] == ('gh', 'release', 'create'))
        self.assertIn('--prerelease', create)
        self.assertIn('--latest=false', create)

    def testConflictsNeverUpload(self):
        for responses in [[{'object': {'type': 'commit', 'sha': 'wrong'}}],
                          [{'object': {'type': 'commit', 'sha': 'commit123'}}, {'draft': False, 'prerelease': True}],
                          [{'object': {'type': 'commit', 'sha': 'commit123'}}, {'draft': True, 'prerelease': False}],
                          [None, None, {'object': {'type': 'commit', 'sha': 'racedCommit'}}]]:
            with self.subTest(responses=responses), \
                 patch.object(workflow, 'run', return_value='commit123') as command, \
                 patch.object(workflow, 'api', side_effect=responses), \
                 patch.object(workflow.glob, 'glob', return_value=['dist/archive.zip']):
                with self.assertRaises(ValueError):
                    workflow.publish(environment(), ['dist/*'])
                self.assertFalse(any(c.args[:3] == ('gh', 'release', 'upload') for c in command.call_args_list))

    def testNoPublicationWithoutAssetsOrPermission(self):
        for env, assets in [(environment(mode='artifacts'), ['dist/a']), (environment(), [])]:
            with patch.object(workflow, 'run') as command, patch.object(workflow.glob, 'glob', return_value=assets):
                with self.assertRaises(ValueError):
                    workflow.publish(env, ['dist/*'])
                command.assert_not_called()

    def testApiErrorsFailClosed(self):
        for status in (403, 500):
            error = subprocess.CalledProcessError(1, 'gh', stderr=f'HTTP {status}')
            with patch.object(workflow, 'run', side_effect=error), self.assertRaises(subprocess.CalledProcessError):
                workflow.api('repos/example/repo/releases/tags/v1.2.3')
        with patch.object(workflow, 'run', side_effect=subprocess.CalledProcessError(1, 'gh', stderr='HTTP 404')):
            self.assertIsNone(workflow.api('missing'))

    def testAnnotatedTags(self):
        with patch.object(workflow, 'api', side_effect=[
                {'object': {'type': 'tag', 'sha': 'annotation'}},
                {'object': {'type': 'commit', 'sha': 'commit123'}}]) as api:
            self.assertEqual(workflow.tagCommit('repos/example/repo', 'v1.2.3'), 'commit123')
            self.assertEqual(api.call_args.args[0], 'repos/example/repo/git/tags/annotation')
        with patch.object(workflow, 'api', return_value={'object': {'type': 'tree', 'sha': 'tree'}}):
            with self.assertRaises(ValueError):
                workflow.tagCommit('repos/example/repo', 'v1.2.3')

    def testMissingTagOnPush(self):
        with patch.object(workflow, 'run', return_value='commit123') as command, \
             patch.object(workflow, 'api', return_value=None), \
             patch.object(workflow.glob, 'glob', return_value=['dist/archive.zip']):
            with self.assertRaises(ValueError):
                workflow.publish(environment(GITHUB_EVENT_NAME='push', GITHUB_REF_TYPE='tag', GITHUB_REF_NAME='v1.2.3'), ['dist/*'])
            self.assertFalse(any(c.args[0] == 'gh' for c in command.call_args_list))


if __name__ == '__main__':
    unittest.main()
