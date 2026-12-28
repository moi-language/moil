#!/usr/bin/env python3
"""Resolve release inputs and publish only artifacts from the selected commit."""
import glob
import hashlib
from pathlib import Path
import json
import os
import re
import subprocess
import sys


def resolve(env):
    event = env.get('GITHUB_EVENT_NAME', '')
    refType = env.get('GITHUB_REF_TYPE', '')
    refName = env.get('GITHUB_REF_NAME', '')
    version = env.get('INPUT_VERSION', '')
    mode = env.get('INPUT_MODE', '') or 'artifacts'
    if event == 'push' and refType == 'tag':
        if not refName.startswith('v'):
            raise ValueError('Release tags must start with v')
        version = refName[1:]
        mode = 'prerelease' if '-' in version else 'release'
    elif event == 'push' and refType == 'branch' and refName == 'master':
        # workflow_call keeps the caller's push event and immutable merge SHA.
        if env.get('GITHUB_REF') != 'refs/heads/master' or not env.get('GITHUB_SHA'):
            raise ValueError('Missing PR merge context')
    elif event == 'workflow_dispatch':
        if refType == 'tag' and refName != 'v' + version:
            raise ValueError('Manual version must match the selected tag')
    elif event == 'pull_request':
        version = '0.0.0-ci.' + env['GITHUB_RUN_NUMBER']
        mode = 'artifacts'
    else:
        raise ValueError('Unsupported release event')
    if mode not in ('artifacts', 'prerelease', 'release'):
        raise ValueError('Unknown release mode')
    if not re.fullmatch(r'(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)(-[0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*)?', version):
        raise ValueError('Version must be MAJOR.MINOR.PATCH[-pre], without v')
    base, _, suffix = version.partition('-')
    if any(part.isdigit() and len(part) > 1 and part.startswith('0') for part in suffix.split('.')):
        raise ValueError('Numeric prerelease identifiers cannot have leading zeroes')
    if mode == 'release' and suffix:
        # A version suffix always denotes a prerelease, even when the operator
        # selected the general release action. Never publish it as stable.
        mode = 'prerelease'
    if mode == 'prerelease' and not suffix:
        raise ValueError('Prerelease mode requires a version suffix (e.g. -preview.1)')
    buildMatch = re.search(r'([0-9]+)$', suffix)
    build = int(buildMatch[1]) if buildMatch else 0
    return dict(version=version, mode=mode, tag='v' + version,
                msiVersion=base + '.' + str(build))


def run(*args):
    return subprocess.check_output(args, text=True, stderr=subprocess.PIPE).strip()


def api(path):
    try:
        return json.loads(run('gh', 'api', path))
    except subprocess.CalledProcessError as error:
        if 'HTTP 404' in error.stderr:
            return None
        raise


def tagCommit(prefix, tag):
    ref = api(prefix + '/git/ref/tags/' + tag)
    if ref is None:
        return None
    target = ref['object']
    # Peel annotated tags; lightweight tags already point to a commit.
    for _ in range(16):
        if target['type'] == 'commit':
            return target['sha']
        if target['type'] != 'tag':
            break
        target = api(prefix + '/git/tags/' + target['sha'])['object']
    raise ValueError('Version tag does not resolve to a commit')


def candidateAssets(env, root=Path('.')):
    plan = resolve(env)
    version = plan['version']
    if plan['mode'] == 'artifacts' or env.get('INPUT_MODE') != plan['mode'] or env.get('INPUT_VERSION') != version:
        raise ValueError('Publication requires a matching release event')
    if env.get('GITHUB_REF_TYPE') == 'branch' and env.get('GITHUB_REF_NAME') != 'master':
        raise ValueError('Release dispatch requires master or the matching tag')
    expected = env.get('TESTED_DIGEST', '')
    if not re.fullmatch('[0-9a-f]{64}', expected):
        raise ValueError('Missing consumer digest')
    archives = [root / 'dist' / f'moi-{version}.yaml', root / 'windows' / f'moil-{version}-x86_64.msi']
    for host in ('linux-aarch64', 'linux-x86_64', 'darwin-x86_64', 'darwin-aarch64', 'windows-x86_64', 'windows-aarch64'):
        extension = 'zip' if host.startswith('windows-') else 'tar.gz'
        for package in ('moi', 'moil'):
            archives.append(root / 'dist' / f'{package}-{version}-{host}.{extension}')
    assets = []
    for archive in archives:
        checksum = archive.with_name(archive.name + '.sha256')
        if not archive.is_file() or not checksum.is_file() or not archive.stat().st_size:
            raise ValueError(f'Missing or empty asset: {archive.name}')
        with archive.open('rb') as stream:
            digest = hashlib.file_digest(stream, 'sha256').hexdigest()
        # WiX packaging emits uppercase hex and MSYS sha256sum marks binary files with '*'.
        fields = checksum.read_text().split()
        if (len(fields) != 2 or fields[0].lower() != digest or
                fields[1].removeprefix('*') not in (archive.name, 'dist/' + archive.name)):
            raise ValueError(f'Invalid checksum for {archive.name}')
        if archive.name == f'moil-{version}-linux-x86_64.tar.gz' and digest != expected:
            raise ValueError('Published CLI differs from the one tested by consumers')
        assets.extend([str(archive), str(checksum)])
    return assets


def publish(env, patterns):
    plan = resolve(env)
    if plan['mode'] == 'artifacts':
        raise ValueError('Artifact-only runs cannot publish')
    assets = sorted({path for pattern in patterns for path in glob.glob(pattern)})
    if not assets:
        raise ValueError('No release assets found')
    repo = env['GITHUB_REPOSITORY']
    commit = run('git', 'rev-parse', 'HEAD')
    if env.get('GITHUB_EVENT_NAME') == 'push' and env.get('GITHUB_REF_TYPE') == 'branch':
        if commit != env['GITHUB_SHA']:
            raise ValueError('Release checkout does not match the authorized merge')
    tag = plan['tag']
    prefix = 'repos/' + repo
    target = tagCommit(prefix, tag)
    if target and target != commit:
        raise ValueError('Version tag points to a different commit')
    if not target and env['GITHUB_EVENT_NAME'] == 'push' and env['GITHUB_REF_TYPE'] == 'tag':
        raise ValueError('Tag-triggered release requires an existing tag')
    release = api(prefix + '/releases/tags/' + tag)
    prerelease = plan['mode'] == 'prerelease'
    if release and (release['draft'] or release['prerelease'] != prerelease):
        raise ValueError('Existing release has a different publication state')
    if not release:
        args = ['gh', 'release', 'create', tag, '-R', repo, '--target', commit,
                '--title', 'Moilang ' + plan['version'], '--generate-notes']
        if prerelease:
            args += ['--prerelease', '--latest=false']
        run(*args)
    target = tagCommit(prefix, tag)
    if target != commit:
        raise ValueError('Published tag does not match the built commit')
    run('gh', 'release', 'upload', tag, '-R', repo, '--clobber', *assets)


if __name__ == '__main__':
    try:
        if sys.argv[1] == 'resolve':
            plan = resolve(os.environ)
            with open(os.environ['GITHUB_OUTPUT'], 'a', encoding='utf-8') as output:
                output.write(''.join(f'{key}={value}\n' for key, value in plan.items()))
        elif sys.argv[1] in ('acknowledge', 'merged-request'):
            import release_request
            release_request.execute(sys.argv[1], os.environ, resolve)
        elif sys.argv[1] == 'publish':
            publish(os.environ, candidateAssets(os.environ))
        else:
            raise ValueError('Expected resolve or publish')
    except (ValueError, subprocess.CalledProcessError) as error:
        print(f'::error::{error}', file=sys.stderr)
        if isinstance(error, subprocess.CalledProcessError) and error.stderr:
            diagnostic = error.stderr
            token = os.environ.get('GH_TOKEN', '')
            if token:
                diagnostic = diagnostic.replace(token, '***')
            print(diagnostic.rstrip(), file=sys.stderr)
        sys.exit(1)
