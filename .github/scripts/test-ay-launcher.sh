#!/bin/bash
# Tests the ay launcher of the formula with stand-ins for the installer and the
# real ay, in a scratch home: test-ay-launcher.sh [LAUNCHER]
# Needs expect, which comes with macOS, for the runs in a terminal.
set -u

launcher=${1:-$(brew --prefix)/bin/ay}
[[ -f "${launcher}" ]] || { echo "no launcher at ${launcher}" >&2; exit 2; }

root=$(mktemp -d "${TMPDIR:-/tmp}/ay-launcher.XXXXXX")
root=$(cd "${root}" && pwd -P)
trap 'rm -rf "${root}"' EXIT
cat >"${root}/terminal" <<'EXPECT'
set timeout 15
spawn -noecho {*}$argv
expect {
  eof {}
  timeout { exit 99 }
}
exit [lindex [wait] 3]
EXPECT
home="${root}/home of a user"
brewbin="${root}/brew/bin"
localbin="${home}/.local/bin"
called="${root}/called"
out="${root}/out"
starts="${root}/starts"
base=/usr/bin:/bin

failed=0
ok() { echo "ok   $1"; }
no() {
  echo "FAIL $1"
  sed 's/^/       /' "${out}"
  failed=1
}
check() {
  local what=$1
  shift
  if "$@"; then ok "${what}"; else no "${what}"; fi
}
says() { grep -qF -- "$1" "${out}"; }
code() { [[ "${status}" == "$1" ]] || { echo "       exit ${status}, not $1"; return 1; }; }
# what the installer was started with, one argument per line
installer_got() { [[ "$(cat "${called}" 2>/dev/null)" == "$1" ]]; }
not_called() { [[ ! -e "${called}" ]]; }
empty_home() { [[ -z "$(ls -A "${home}")" ]]; }

fresh() {
  rm -rf "${home}" "${brewbin}" "${called}" "${out}"
  mkdir -p "${home}" "${brewbin}" "${root}/libexec"
  # the launcher as brew installed it, with another installer. It ends when it
  # starts for the tenth time, so one that starts itself doesn't go on forever
  sed "s|^installer=.*|installer=\"${root}/libexec/install.sh\"; echo >>\"${starts}\"; [[ \$(wc -l <\"${starts}\") -lt 10 ]] \|\| exit 98|" "${launcher}" >"${brewbin}/ay"
  chmod 555 "${brewbin}/ay"
  cat >"${root}/libexec/install.sh" <<SH
echo "installer runs, telemetry \${AY_TELEMETRY:-unset}"
[ -t 0 ] && [ -t 1 ] && echo "installer has the terminal"
printf '%s\n' "start" "\$@" >"${called}"
exit 5
SH
}

# a stand-in for the real ay at $1
real_ay() {
  mkdir -p "${1%/*}"
  cat >"$1" <<'SH'
#!/bin/sh
echo "real $0"
echo "pid $$"
echo "path $PATH"
for a in "$@"; do echo "[$a]"; done
case "${1:-}" in
uninstall) rm "$0" ;;
read) cat ;;
esac
exit 7
SH
  chmod 755 "$1"
}

pipe() {
  rm -f "${starts}"
  env -i HOME="${home}" PATH="${path}" "$@" >"${out}" 2>&1 </dev/null
  status=$?
}
term() {
  rm -f "${starts}"
  env -i HOME="${home}" PATH="${path}" TERM=xterm ${extra:+"${extra}"} /usr/bin/expect "${root}/terminal" "$@" >"${out}" 2>&1
  status=$?
}
extra=""
path="${brewbin}:${base}"

fresh
term ay
check "first start in a terminal runs the installer" installer_got start
check "  with the terminal" says "installer has the terminal"
check "  and says what goes where" says "into your home folder and Applications"
check "  and ends with its exit code" code 5

fresh
pipe ay
check "first start without a terminal exits 3" code 3
check "  says what to type" says "type in a terminal: ay login"
check "  does not run the installer" not_called
check "  leaves the home folder alone" empty_home

fresh
term /bin/sh -c 'ay | cat; exit 0'
check "output into a pipe counts as no terminal" not_called

fresh
term ay --no-telemetry --prefix "/a dir/with  spaces"
check "options of the first start go to the installer" installer_got "$(printf '%s\n' start --no-telemetry --prefix "/a dir/with  spaces")"

fresh
extra=AY_TELEMETRY=0
term ay
extra=""
check "AY_TELEMETRY=0 reaches the installer" says "telemetry 0"

fresh
term ay login
check "ay login before the setup starts it" installer_got start
fresh
term ay login claude
check "  but not with something after it" not_called

for args in claude-work -c --version install; do
  fresh
  term ay "${args}"
  check "ay ${args} before the setup exits 3" code 3
  check "  without running the installer" not_called
done

fresh
pipe ay --help
check "ay --help before the setup shows the installer's options" installer_got "$(printf '%s\n' start --help)"
fresh
pipe ay uninstall --purge
check "ay uninstall --purge before the setup goes to the installer" installer_got "$(printf '%s\n' start uninstall --purge)"

for path in "${brewbin}:${localbin}:${base}" "${localbin}:${brewbin}:${base}"; do
  first=${path%%:*}
  echo "PATH starts with ${first#"${root}/"}"
  fresh
  real_ay "${localbin}/ay"
  pipe ay "two words" "" '$HOME * "x"' --help
  check "the real ay runs under its own path" says "real ${localbin}/ay"
  check "  gets every argument as it was" diff <(tail -n 4 "${out}") <(printf '%s\n' "[two words]" "[]" '[$HOME * "x"]' "[--help]")
  check "  and its exit code comes back" code 7
  check "  PATH stays as it was" says "path ${path}"
  check "  without running the installer" not_called

  fresh
  mkdir -p "${localbin}"
  ln -s "${brewbin}/ay" "${localbin}/ay"
  term ay
  check "ay in ~/.local/bin is a link to the launcher: the installer runs" installer_got start
  pipe ay
  check "  and without a terminal it ends" code 3

  fresh
  mkdir -p "${localbin}"
  cp "${brewbin}/ay" "${localbin}/ay"
  pipe ay
  check "ay in ~/.local/bin is a copy of the launcher: it ends too" code 3

  fresh
  real_ay "${localbin}/ay"
  pipe ay uninstall
  check "ay uninstall goes to the real ay" says "[uninstall]"
  term ay
  check "  and the next ay sets up again" installer_got start
done
path="${brewbin}:${base}"

fresh
real_ay "${localbin}/ay"
pipe ay
check "a PATH without ~/.local/bin gets it in front" says "path ${localbin}:${path}"
printf 'from stdin\n' | env -i HOME="${home}" PATH="${path}" ay read >"${out}" 2>&1
check "stdin reaches the real ay" says "from stdin"
env -i HOME="${home}" PATH="${path}" "${brewbin}/ay" >"${out}" 2>&1 &
pid=$!
wait "${pid}"
# the same process: signals and the terminal are the real ay's
check "the real ay takes the place of the launcher" says "pid ${pid}"

fresh
other="${root}/other prefix/bin/ay"
real_ay "${other}"
mkdir -p "${home}/.local/share/ay-shipyard"
list="${home}/.local/share/ay-shipyard/manifest.tsv"
printf 'file\t%s\tx\tcreated\t-\t%s\t%s\t-\n' "${other%/*}/ay-gateway" gateway bin "${other}" ay bin >"${list}"
pipe ay
check "an install with --prefix is found" says "real ${other}"
real_ay "${localbin}/ay"
pipe ay
check "  and wins over ~/.local/bin" says "real ${other}"
rm "${other}"
pipe ay
check "  until it is gone" says "real ${localbin}/ay"
rm "${localbin}/ay"
cp "${brewbin}/ay" "${other}"
cp "${brewbin}/ay" "${localbin}/ay"
pipe ay
check "two copies of the launcher don't start each other" code 3

exit "${failed}"
