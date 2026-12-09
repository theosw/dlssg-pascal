#!/usr/bin/env bash
# SPDX-License-Identifier: LicenseRef-TRP-GPL-3.0-with-exceptions
set -euo pipefail
exec python "$(dirname "$0")/frame.py" "$@"
