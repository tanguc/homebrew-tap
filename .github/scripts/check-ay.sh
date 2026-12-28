#!/bin/bash
# Checks the ay formula of this checkout. It installs ay with the brew on PATH,
# so run it in CI or with a scratch Homebrew
set -euo pipefail

cd "$(dirname "$0")/../.."
tap=$(brew --repository tanguc/tap)
if [[ ! -e "${tap}" ]]; then
  mkdir -p "${tap%/*}"
  ln -s "${PWD}" "${tap}"
elif [[ ! "${tap}" -ef "${PWD}" ]]; then
  echo "brew already has another copy of the tap: ${tap}" >&2
  exit 1
fi

brew trust --formula tanguc/tap/ay
brew style tanguc/tap/ay
brew audit --strict --online --formula tanguc/tap/ay
brew install tanguc/tap/ay
brew test tanguc/tap/ay
.github/scripts/test-ay-launcher.sh
