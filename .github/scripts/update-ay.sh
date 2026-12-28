#!/bin/bash
# Points Formula/ay.rb at the newest ay-shipyard release. Changes nothing when
# the formula has it already
set -euo pipefail

cd "$(dirname "$0")/../.."
formula=Formula/ay.rb
releases=https://github.com/tanguc/ay-shipyard/releases

old=$(sed -n 's|.*/releases/download/v\([0-9.]*\)/install\.sh".*|\1|p' "${formula}")
# this address redirects to the newest tag, so no API and no token
new=$(curl -fsSI --retry 3 -o /dev/null -w '%{redirect_url}' "${releases}/latest")
new=${new##*/v}
if ! [[ "${old} ${new}" =~ ^[0-9]+\.[0-9]+\.[0-9]+\ [0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "cannot tell the versions: formula '${old}', newest '${new}'" >&2
  exit 1
fi
if [[ "$(printf '%s\n' "${old}" "${new}" | sort -V | tail -n 1)" == "${old}" ]]; then
  echo "ay ${old} is current"
  exit 0
fi

tmp=$(mktemp -d)
trap 'rm -rf "${tmp}"' EXIT
for file in install.sh checksums.txt; do
  curl -fsSL --retry 3 -o "${tmp}/${file}" "${releases}/download/v${new}/${file}"
done
sha=$(awk '$2 == "install.sh" { print $1 }' "${tmp}/checksums.txt")
echo "${sha}  ${tmp}/install.sh" | shasum -a 256 -c -

# a revision is for a changed launcher with the same installer
sed -e "s|/releases/download/v${old}/install\.sh|/releases/download/v${new}/install.sh|" \
  -e "s|^  sha256 \".*\"|  sha256 \"${sha}\"|" \
  -e '/^  revision [0-9]*$/d' "${formula}" >"${tmp}/ay.rb"
cat "${tmp}/ay.rb" >"${formula}"
echo "ay ${old} -> ${new}"
echo "version=${new}" >>"${GITHUB_OUTPUT:-/dev/null}"
