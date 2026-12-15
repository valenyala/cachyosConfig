# Login-shell environment and PATH (ported from Home Manager home.sessionVariables / home.sessionPath)
export PNPM_HOME="$HOME/.local/share/pnpm"

path_prepend() {
  case ":$PATH:" in
    *":$1:"*) ;;
    *) export PATH="$1:$PATH" ;;
  esac
}

path_prepend "$HOME/go/bin"
path_prepend "$HOME/.npm-global/bin"
path_prepend "$HOME/.cargo/bin"
path_prepend "$PNPM_HOME"
path_prepend "$HOME/.local/bin"
unset -f path_prepend
