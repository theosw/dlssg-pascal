#!/usr/bin/env bash
# SPDX-License-Identifier: LicenseRef-TRP-GPL-3.0-with-exceptions
set -euo pipefail
HERE="$(cd -- "$(dirname -- "$0")" && pwd)"
exec python "$HERE/e2e.py" "$@"
