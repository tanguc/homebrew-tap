class Ay < Formula
  desc "Starts Claude Code on any of your AI accounts, through a local gateway"
  homepage "https://github.com/tanguc/ay"
  url "https://github.com/tanguc/ay-shipyard/releases/download/v0.20.0/install.sh"
  sha256 "ddddf67d9147cc40cade905fec3f47d7d1c0eea4536805c3935af7e111a2463c"
  revision 1

  livecheck do
    url :stable
    strategy :github_latest
  end

  depends_on :macos

  def install
    libexec.install "install.sh"
    # a formula can't write to the home folder, so ay is set up at its first start
    (bin/"ay").write <<~SH
      #!/bin/bash
      # ay-homebrew-launcher
      # Starts the ay that the AyStack installer put into the home folder, where
      # it updates itself. Without one it runs that installer.

      installer="#{opt_libexec}/install.sh"
      home=${HOME%/}

      # a link to this launcher or a copy of it is not the real ay
      is_ay() {
        local first="" second=""
        [[ -f $1 && -x $1 ]] || return 1
        { IFS= read -r -n 80 first; IFS= read -r -n 80 second; } 2>/dev/null <"$1"
        [[ $first$second != "#!/bin/bash# ay-homebrew-launcher" ]]
      }

      # sets ay. After --prefix it isn't in ~/.local/bin, but the installer's list
      # of files says where
      find_ay() {
        local component class
        while IFS=$'\\t' read -r _ ay _ _ _ component class _; do
          [[ $component = ay && $class = bin && $ay = */ay ]] && is_ay "$ay" && return
        done 2>/dev/null <"$home/.local/share/ay-shipyard/manifest.tsv"
        ay=$home/.local/bin/ay
        is_ay "$ay"
      }

      if find_ay; then
        # a terminal from before the setup doesn't have this folder on its PATH, and
        # ay looks there for claude and its own commands
        case ":$PATH:" in
          *":${ay%/*}:"*) ;;
          *) export PATH="${ay%/*}${PATH:+:$PATH}" ;;
        esac
        exec "$ay" "$@"
      fi

      not_yet="AyStack is not set up on this Mac yet."

      case ${1:-} in
        uninstall)
          # what an earlier uninstall kept goes with --purge
          exec /bin/bash "$installer" "$@"
          ;;
        -h | --help | help)
          printf '%s\\n' "$not_yet To set it up, type: ay login" \\
            "These options can follow, for example: ay --no-telemetry" ""
          exec /bin/bash "$installer" --help
          ;;
      esac

      if ! [[ -t 0 && -t 1 ]]; then
        printf '%s\\n' "$not_yet Nothing was changed." \\
          "To set it up, type in a terminal: ay login" \\
          "or run in a script: /bin/bash $installer --yes" >&2
        exit 3
      fi

      # the setup asks for the sign-in itself
      if [[ ${1:-} = login && $# = 1 ]]; then shift; fi

      case ${1:-} in
        # options go to the installer, but not a command meant for ay
        "" | --[!v]* | --verbose) ;;
        *)
          printf '%s\\n' "$not_yet To set it up, type: ay login" >&2
          exit 3
          ;;
      esac

      printf '%s\\n' "$not_yet The installer starts now. It puts ay, the gateway ay needs" \\
        "(a background service) and the menu bar app ay-bar into your home folder and Applications." ""
      exec /bin/bash "$installer" "$@"
    SH
  end

  def caveats
    <<~EOS
      Type `ay login` in a terminal to set up AyStack and sign in. It installs
      ay, its gateway and the menu bar app ay-bar into your home folder and
      Applications, and they update themselves from then on.

      The installer sends install statistics, which are stored with your IP
      address; start the setup with `ay --no-telemetry` to turn that off.

      Run `ay uninstall` before `brew uninstall ay`, which removes only the
      launcher.
    EOS
  end

  test do
    # HOME is a scratch folder here, and without a terminal nothing is set up
    assert_match "not set up", shell_output("#{bin}/ay </dev/null 2>&1", 3)
    refute_path_exists testpath/".local"

    ay = testpath/".local/bin/ay"
    ay.write <<~SH
      #!/bin/sh
      printf '%s\\n' "$0" "$@"
      exit 7
    SH
    ay.chmod 0755
    assert_equal "#{ay}\ntwo words\n", shell_output("#{bin}/ay 'two words'", 7)

    assert_match "SHIPYARD_VERSION=#{version}\n", (libexec/"install.sh").read
    system "/bin/bash", "-n", libexec/"install.sh"
  end
end
