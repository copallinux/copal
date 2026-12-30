#!/bin/sh
# typer.sh [seconds] -- a steady stand-in for typing: 20 characters a second,
# wrapping, for the given time (30 s), then the window closes. The same load as
# docs/display-refresh-lab-report.md, so the numbers compare.
# SPDX-License-Identifier: MIT
set -u   # not -e: a probe that fails is a result, and the script goes on
t="the quick brown fox jumps over the lazy dog 0123456789 "
end=$(( $(date +%s) + ${1:-30} ))
while [ "$(date +%s)" -lt "$end" ]; do
    r=$t
    while [ -n "$r" ]; do
        printf '%s' "${r%"${r#?}"}"     # the first character of r
        r=${r#?}
        sleep 0.05
    done
done
