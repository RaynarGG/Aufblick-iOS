#!/usr/bin/env bash
# Runs the AufblickCore tests on Linux with the official Swift image, or natively on a Mac.
set -euo pipefail
cd "$(dirname "$0")/../Packages/AufblickCore"
root=$(cd ../.. && pwd)

# --no-parallel: on Linux, UserDefaults loses writes when many threads use it at once, even with a separate suite for each
# test. Now and then a test failed because of that. One after the other takes a second longer.
if command -v swift >/dev/null; then
  exec swift test --no-parallel "$@"
fi

if ! docker info >/dev/null 2>&1; then
  nohup dockerd >/tmp/dockerd.log 2>&1 &
  for _ in $(seq 20); do docker info >/dev/null 2>&1 && break; sleep 1; done
fi
# --network none: the package has no dependencies, so the tests never need the network.
# The whole repository, because the tests also check the stickers that go into the app.
docker image inspect swift:6.2-noble >/dev/null 2>&1 || docker pull -q swift:6.2-noble
exec docker run --rm --network none -v "$root":/repo -w /repo/Packages/AufblickCore swift:6.2-noble swift test --no-parallel "$@"
