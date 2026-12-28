#!/usr/bin/env bash
# Resolve the freshly published tag before any release checkout. No run
# artifacts or commands from a triggering workflow are consumed.
set -euo pipefail
repo="repos/${GITHUB_REPOSITORY:?}"
tag=${RELEASE_TAG:-}
revision=${GITHUB_SHA:?}
validTag() { [[ $1 =~ ^v[0-9]+\.[0-9]+\.[0-9]+(-[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)*)?$ ]]; }
case "$GITHUB_EVENT_NAME" in
    workflow_run)
        revision=${RELEASE_SHA:?}
        # Publishing with GITHUB_TOKEN suppresses downstream release events.
        # A successful artifacts-only build or an unrelated merge is not a release.
        candidates=$(gh api --paginate "$repo/releases?per_page=100" |
            jq -r --arg start "${STARTED:?}" --arg end "${FINISHED:?}" \
               '.[] | select(.draft == false and .published_at >= $start and .published_at <= $end) | .tag_name')
        while IFS= read -r candidate; do
            validTag "$candidate" || continue
            sha=$(gh api "$repo/commits/$candidate" --jq .sha)
            [[ $sha == "$revision" ]] || continue
            [[ -z $tag ]] || { echo 'Multiple releases for this SHA. Replay each by tag.' >&2; exit 1; }
            tag=$candidate
        done <<< "$candidates"
        if [[ -z $tag ]]; then echo 'No corresponding published version.' >&2; exit 0; fi ;;
    release|workflow_dispatch)
        if [[ -n $tag ]]; then
            validTag "$tag" || exit 1
            published=$(gh api "$repo/releases/tags/$tag" --jq 'select(.draft == false and .published_at != null) | .tag_name')
            [[ $published == "$tag" ]] || exit 1
            revision=$(gh api "$repo/commits/$tag" --jq .sha)
            if [[ $GITHUB_EVENT_NAME == release ]]; then [[ $revision == "$GITHUB_SHA" ]] || exit 1; fi
        elif [[ $GITHUB_EVENT_NAME == release ]]; then exit 1; fi ;;
    push) ;;
    *) exit 1 ;;
esac
[[ $revision =~ ^[0-9a-f]{40}$ ]] || exit 1
levels='["O0","O1","O2","O3","Os"]'
printf 'version=%s\nrevision=%s\nlevels=%s\n' "${tag:-dev-$revision}" "$revision" "$levels"
