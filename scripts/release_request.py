"""PR release authorization. Only read the event and trusted GitHub metadata."""
import base64
import json
from pathlib import Path
import re
import subprocess


def owners(text):
    # Only individual accounts on the last global rule can authorize a release.
    result = set()
    for line in text.splitlines():
        fields = line.partition('#')[0].split()
        if fields and fields[0] == '*':
            result = {owner[1:].lower() for owner in fields[1:]
                      if re.fullmatch(r'@[A-Za-z0-9-]+', owner)}
    return result


def command(body, resolve):
    if body == '/release cancel':
        return ('cancel', '-')
    match = re.fullmatch(r'/(release|prerelease) ([0-9A-Za-z.-]{1,100})', body)
    if not match:
        return None
    mode, version = match.groups()
    try:
        plan = resolve(dict(GITHUB_EVENT_NAME='workflow_dispatch',
                            INPUT_MODE=mode, INPUT_VERSION=version))
    except ValueError:
        return None
    return (mode, version) if plan['mode'] == mode else None


def marker(comment, head, request):
    mode, version = request
    return f"<!-- moi-release:{comment['id']}:{head}:{mode}:{version} -->"


def authorized(comment, allowed, api):
    user = comment['user']
    login = user['login'].lower()
    if user['type'] != 'User' or login not in allowed:
        return False
    permission = api(f'collaborators/{login}/permission')
    return (permission['user']['id'] == user['id'] and
            permission['user']['permissions']['push'] is True)


def acknowledge(event, allowed, api, resolve):
    comment = event['comment']
    if not authorized(comment, allowed, api):
        return
    number = event['issue']['number']
    pr = api(f'pulls/{number}')
    if pr['state'] != 'open' or pr['base']['ref'] != 'master':
        return
    request = command(comment['body'], resolve)
    if not request:
        message = 'Invalid release command. Use `/release 1.2.3`, `/prerelease 1.2.3-rc.1` or `/release cancel`.'
    else:
        head = pr['head']['sha']
        mode, version = request
        if mode == 'cancel':
            message = 'Release request cancelled.'
        else:
            message = (f'Queued **{mode} v{version}** for `{head}` after merge to `master`. '
                       'A new commit requires a new command. Use `/release cancel` before merge to cancel.')
        message += '\n\n' + marker(comment, head, request)
    api(f'issues/{number}/comments', body=message)


def approved(pr, comments, allowed, api, resolve):
    # Order by the owner's command, never by completion order of bot jobs.
    commands = []
    receipts = {}
    for item in comments:
        if item['created_at'] > pr['merged_at']:
            continue
        body = item['body'] or ''
        user = item['user']
        if user['login'] == 'github-actions[bot]' and user['type'] == 'Bot':
            match = re.search(r'<!-- moi-release:([0-9]+):[^\n]+ -->\Z', body)
            if match:
                receipts[int(match[1])] = item
        elif user['login'].lower() in allowed and body.startswith(('/release ', '/prerelease ')):
            commands.append(item)
    if not commands or not receipts:
        return None
    last = max(commands, key=lambda c: c['id'])
    receipt = receipts[max(receipts)]
    request = command(last['body'], resolve)
    if not request or request[0] == 'cancel' or last['id'] != max(receipts):
        return None
    if any(c['created_at'] != c['updated_at'] for c in (last, receipt)):
        return None
    if not receipt['body'].endswith(marker(last, pr['head']['sha'], request)):
        return None
    return request if authorized(last, allowed, api) else None


def merged(event, allowed, api, resolve):
    sha = event['after']
    if event['ref'] != 'refs/heads/master' or event['forced'] or event['deleted']:
        return None
    matches = [pr for pr in api(f'commits/{sha}/pulls', pages=True)
               if pr['merged_at'] and pr['merge_commit_sha'] == sha and
               pr['base']['ref'] == 'master' and pr['base']['repo']['id'] == event['repository']['id']]
    if len(matches) != 1:
        return None
    pr = matches[0]
    comments = api(f"issues/{pr['number']}/comments", pages=True)
    if not comments:
        return None
    # Updating CODEOWNERS in the release PR cannot authorize its own author.
    previous = api(f"contents/.github/CODEOWNERS?ref={event['before']}")
    allowed = allowed & owners(base64.b64decode(previous['content']).decode())
    return approved(pr, comments, allowed, api, resolve)


def execute(action, env, resolve):
    event = json.loads(Path(env['GITHUB_EVENT_PATH']).read_text())
    allowed = owners(Path('.github/CODEOWNERS').read_text())

    def api(path, pages=False, body=None):
        args = ['gh', 'api', f"repos/{env['GITHUB_REPOSITORY']}/{path}"]
        if pages:
            args.extend(['--paginate', '--slurp'])
        if body is not None:
            args.extend(['-f', 'body=' + body])
        result = json.loads(subprocess.check_output(args, text=True))
        return [item for page in result for item in page] if pages else result

    if action == 'acknowledge':
        acknowledge(event, allowed, api, resolve)
        return
    if event['after'] != env['GITHUB_SHA']:
        raise ValueError('Unexpected merge revision')
    request = merged(event, allowed, api, resolve)
    if not request:
        print('No confirmed release request for this merge.')
        return
    mode, version = request
    with open(env['GITHUB_OUTPUT'], 'a', encoding='utf-8') as output:
        output.write(f'mode={mode}\nversion={version}\n')
    print(f"Confirmed {mode} v{version} at {event['after']}")
