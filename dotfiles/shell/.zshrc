# CachyOS zsh configuration — ported from ~/.config/nix/programs/shell/{.zshrc,zsh.nix}

export PNPM_HOME="$HOME/.local/share/pnpm"
for _p in \
  "$HOME/go/bin" \
  "$HOME/.npm-global/bin" \
  "$HOME/.cargo/bin" \
  "$PNPM_HOME" \
  "$HOME/.local/bin"
do
  case ":$PATH:" in
    *":$_p:"*) ;;
    *) export PATH="$_p:$PATH" ;;
  esac
done
unset _p

HISTFILE=~/.zsh_history
HISTSIZE=10000
SAVEHIST=10000

export EDITOR="nvim"
export SUDO_ASKPASS="$HOME/.config/cachyos/scripts/askpass.sh"

setopt AUTOCD
setopt INC_APPEND_HISTORY
setopt HIST_IGNORE_DUPS
setopt hist_ignore_all_dups
setopt hist_save_no_dups

command -v starship >/dev/null && eval "$(starship init zsh)"
command -v zoxide   >/dev/null && eval "$(zoxide init zsh)"
command -v fnm      >/dev/null && eval "$(fnm env --use-on-cd --shell zsh)"
command -v direnv   >/dev/null && eval "$(direnv hook zsh)"

# ---------------------------------------------------------------------------
# Functions
# ---------------------------------------------------------------------------

mkdirAndCd() { mkdir -p "$1" && cd "$1"; }
alias mkcd='mkdirAndCd'

rmAlias() {
  if [ $# -eq 0 ]; then
    echo "Usage: rmAlias <file/directory> [file/directory ...]"
    return 1
  fi
  mkdir -p ~/.trash
  for item in "$@"; do
    if [ ! -e "$item" ]; then
      echo "Error: '$item' does not exist."
      continue
    fi
    if [ -d "$item" ]; then
      echo -n "Are you sure you want to delete the directory '$item'? (y/n): "
      read -r confirm
      if [ "$confirm" = "y" ]; then
        mv -- "$item" ~/.trash/
        echo "Directory '$item' moved to ~/.trash/."
      else
        echo "Deletion of '$item' cancelled."
      fi
    else
      echo -n "Are you sure you want to delete the file '$item'? (y/n): "
      read -r confirm
      if [ "$confirm" = "y" ]; then
        mv -- "$item" ~/.trash/
        echo "File '$item' moved to ~/.trash/."
      else
        echo "Deletion of '$item' cancelled."
      fi
    fi
  done
}
alias trash='rmAlias'

mixVideoAndAudio() {
  if [ $# -eq 0 ]; then
    echo "Usage: mix <prefix>"
    return 1
  fi
  videoFile="$1".mp4
  audioFile="$1"a.mp4
  blendedFile="$1"-blended.mp4
  if [ ! -f "$videoFile" ]; then
    echo "Error: Video file '$videoFile' not found!"
    return 1
  fi
  if [ ! -f "$audioFile" ]; then
    echo "Error: Audio file '$audioFile' not found!"
    return 1
  fi
  ffmpeg -i "$videoFile" -i "$audioFile" -c:v copy -c:a aac -shortest "$blendedFile"
}
alias mix='mixVideoAndAudio'

# ---------------------------------------------------------------------------
# Aliases
# ---------------------------------------------------------------------------

# fzf history
alias hf="history 0 | awk '{\$1=\"\"; print substr(\$0,2)}' | awk '!seen[\$0]++' | fzf"

# cd shortcuts
alias 2.='cd ../..'
alias 3.='cd ../../..'

# bat (cat replacement)
alias nlcat='bat --theme="Solarized (dark)" --style plain'
alias cat='bat --theme="Solarized (dark)"'

# eza (ls replacement)
alias la='eza -la'
alias lst='eza -l -snew'
alias ls='eza -l'
alias lat='eza -la -snew'

# file manager
alias explorer='atlas'

# nvim
alias viconf='nvim ~/.config/nvim'
alias nvimconf='nvim ~/.config/nvim'
alias vi='nvim'

# lazygit
alias lg='lazygit'

# AI CLIs
# session name (local + Remote Control): <folder>/<hostname>, expanded at run time
alias claude='claude --dangerously-skip-permissions --name "${PWD:t}/${HOST}" --remote-control "${PWD:t}/${HOST}"'
alias agy='agy --dangerously-skip-permissions --remote-control'

# zsh config
alias vialias='nvim ~/.alias'
alias viAlias='nvim ~/.alias'
alias srcalias='source ~/.alias'
alias srcAlias='source ~/.alias'
alias vizsh='nvim ~/.zshrc'
alias viZsh='nvim ~/.zshrc'
alias srczsh='source ~/.zshrc'
alias srcZsh='source ~/.zshrc'

# scripts & desktop helpers
alias ibusR='systemctl --user restart ibus.service'
alias sscrcpy='~/.config/cachyos/scripts/scrcpy.sh'
alias wsmove='~/.config/cachyos/scripts/wsmove.sh'
alias dockerdown='~/.config/cachyos/scripts/docker-power.sh down'
alias dockerup='~/.config/cachyos/scripts/docker-power.sh up'
alias idle='~/.config/cachyos/scripts/idle-toggle.sh'
alias wb='pkill -x waybar; nohup waybar > /dev/null 2>&1 &'
alias obs='obs'
alias burp='java -jar ~/BurpSuiteCommunity/burpsuite_community.jar'
alias ezviz='( cd "$HOME/.local/share/wineprefixes/ezviz/drive_c/Program Files (x86)/Ezviz Studio" && WINEPREFIX=$HOME/.local/share/wineprefixes/ezviz nohup wine EzvizStudio.exe > /dev/null 2>&1 & )'
alias ezvizK='WINEPREFIX=$HOME/.local/share/wineprefixes/ezviz wineserver -k'
alias hyprR='hyprctl --instance 0 eval '\''hl.config({ misc = { allow_session_lock_restore = true } }) hl.dispatch(hl.dsp.exec_cmd("~/.config/hypr/scripts/lock.sh"))'\'''
alias hyprpaperR='pkill -9 -x hyprpaper'
alias wallnext='pkill -f randomizeWallpapers.sh; ~/.config/hypr/randomizeWallpapers.sh &'

# Windows NTFS partitions (read-only by UUID, in-kernel ntfs3 driver)
alias mountWinC='sudo mkdir -p /mnt/winC && { mountpoint -q /mnt/winC || sudo mount -t ntfs3 -o ro,uid=$UID,gid=$(id -g),umask=022 /dev/disk/by-uuid/4EF62B8CF62B737F /mnt/winC; } && echo /mnt/winC'
alias mountWinD='sudo mkdir -p /mnt/winD && { mountpoint -q /mnt/winD || sudo mount -t ntfs3 -o ro,uid=$UID,gid=$(id -g),umask=022 /dev/disk/by-uuid/6448C94148C9132A /mnt/winD; } && echo /mnt/winD'
alias umountWinC='sudo umount /mnt/winC'
alias umountWinD='sudo umount /mnt/winD'

# OpenVPN
alias ovpn='sudo openvpn ~/Downloads/academy-regular.ovpn'

# CachyOS system/user config management (replaces hms/nrs/ngc)
alias cachyuser='~/.config/cachyos/setup.sh user'
alias cachysys='sudo ~/.config/cachyos/setup.sh system'
alias cachyall='~/.config/cachyos/setup.sh all'
alias cachyup='paru -Syu'
alias cachygc='paru -Sc --noconfirm && { orphans="$(pacman -Qtdq 2>/dev/null || true)"; [ -n "$orphans" ] && sudo pacman -Rns $orphans || true; }'
