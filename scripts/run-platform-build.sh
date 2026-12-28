#!/usr/bin/env bash
set -uo pipefail

# The pinned bootstrap compiler still emits its historical diagnostic prefix.
# Keep workflow diagnostics in the current Moilang namespace while preserving
# the original make exit status.
make "$@" 2>&1 | sed -E 's/(error\[)[A-Z]+([0-9]{4}\])/\1MOIL\2/g;s/(warning\[)[A-Z]+([0-9]{4}\])/\1MOIW\2/g'
status=${PIPESTATUS[0]}
exit "$status"
