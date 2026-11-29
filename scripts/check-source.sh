#!/bin/bash
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
python3 -c 'import ast,pathlib; [ast.parse(p.read_text()) for p in pathlib.Path("Project").glob("*.py")]'
for f in scripts/*.sh "Start HELIOS.command"; do bash -n "$f"; done
echo "Python and shell syntax checks passed (not runtime tests)."
