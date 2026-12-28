#!/bin/sh
# Run precompiled native Moi fixtures. Always use a fresh working directory.
set -eu
bin=${1:?directory with pulsarIo, pulsarTimer, pulsarNetwork, pulsarHttp and standardInput}
bin=$(cd "$bin" && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
unset MOIL_PULSAR_SEED MOIL_PULSAR_TRACE
export MOIS_MEMORY_REPORT=1
checkFixture() (
    caseDir="$work/$1-$MOIL_PULSAR_WORKERS"
    mkdir "$caseDir"
    cd "$caseDir"
    status=0
    # A lost wakeup must fail even on hosts without GNU timeout.
    perl -e 'alarm 10; exec @ARGV or die $!' "$bin/$1" 2>memory || status=$?
    if [ "$status" != 42 ] || ! grep -q 'live blocks 0, live bytes 0' memory; then
        echo "$1 failed with $status on $MOIL_PULSAR_WORKERS workers" >&2
        cat memory >&2
        exit 1
    fi
)
for MOIL_PULSAR_WORKERS in 1 2 4 8; do
    export MOIL_PULSAR_WORKERS
    checkFixture pulsarIo
    checkFixture pulsarTimer
    checkFixture pulsarNetwork
    checkFixture pulsarHttp
done
printf 'ABCline\r\n\000\377' | checkFixture standardInput
