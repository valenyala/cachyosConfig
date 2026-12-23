# CachyOS fish configuration — migrated from dotfiles/shell/.zshrc, which was
# ported from nixConfig programs/shell/{.zshrc,zsh.nix}.

# CachyOS defaults (fastfetch greeting, done notifications, !! / !$ bindings,
# its own aliases). Sourced first so everything below overrides it.
source /usr/share/cachyos-fish-config/cachyos-config.fish

# ---------------------------------------------------------------------------
# Environment (also in .zprofile / environment.d for non-fish sessions)
# ---------------------------------------------------------------------------

set -gx PNPM_HOME $HOME/.local/share/pnpm
# Highest priority first (fish_add_path keeps argument order): ~/.local/bin must
# beat ~/.npm-global/bin so the native claude wins over any npm copy; -m moves
# entries already inherited from the parent environment into this order.
fish_add_path -gm $HOME/.local/bin $PNPM_HOME $HOME/.cargo/bin $HOME/.npm-global/bin $HOME/go/bin

set -gx EDITOR nvim
set -gx SUDO_ASKPASS $HOME/.config/cachyos/scripts/askpass.sh

# zsh's AUTOCD / history dedup options have no equivalent to set: fish already
# cds into paths typed as commands (ending in / or starting with ./ ../ ~) and
# stores each command once.

if status is-interactive
    type -q starship; and starship init fish | source
    type -q zoxide; and zoxide init fish | source
    type -q fnm; and fnm env --use-on-cd --shell fish | source
    type -q direnv; and direnv hook fish | source
end

# ---------------------------------------------------------------------------
# Functions
# ---------------------------------------------------------------------------

function mkdirAndCd --description 'mkdir -p and cd into it'
    mkdir -p $argv[1]; and cd $argv[1]
end
alias mkcd mkdirAndCd

function rmAlias --description 'Move files/dirs to ~/.trash after confirmation'
    if test (count $argv) -eq 0
        echo "Usage: rmAlias <file/directory> [file/directory ...]"
        return 1
    end
    mkdir -p ~/.trash
    for item in $argv
        if not test -e $item
            echo "Error: '$item' does not exist."
            continue
        end
        set -l kind file
        set -l label File
        if test -d $item
            set kind directory
            set label Directory
        end
        read -l -P "Are you sure you want to delete the $kind '$item'? (y/n): " confirm
        if test "$confirm" = y
            mv -- $item ~/.trash/
            echo "$label '$item' moved to ~/.trash/."
        else
            echo "Deletion of '$item' cancelled."
        end
    end
end
alias trash rmAlias

function mixVideoAndAudio --description 'Mux <prefix>.mp4 video with <prefix>a.mp4 audio'
    if test (count $argv) -eq 0
        echo "Usage: mix <prefix>"
        return 1
    end
    set -l videoFile $argv[1].mp4
    set -l audioFile $argv[1]a.mp4
    set -l blendedFile $argv[1]-blended.mp4
    if not test -f $videoFile
        echo "Error: Video file '$videoFile' not found!"
        return 1
    end
    if not test -f $audioFile
        echo "Error: Audio file '$audioFile' not found!"
        return 1
    end
    ffmpeg -i $videoFile -i $audioFile -c:v copy -c:a aac -shortest $blendedFile
end
alias mix mixVideoAndAudio

function connectToRDP --description 'RDP into an HTB Academy target'
    xfreerdp3 /u:htb-student /p:Academy_WinFun! /v:$argv[1]
end
alias rdp connectToRDP

function y --description 'yazi, cd into the directory it exits in'
    set -l tmp (mktemp -t "yazi-cwd.XXXXXX")
    yazi $argv --cwd-file="$tmp"
    if read -z -l cwd <$tmp; and test -n "$cwd"; and test "$cwd" != "$PWD"
        builtin cd -- $cwd
    end
    command rm -f -- $tmp
end

function n --description 'Run a command detached, output discarded'
    nohup $argv >/dev/null 2>&1 &
    disown
end

function resizeImage --description 'Scale an image to 2560px wide as <name>_res.<ext>'
    set -l name (string split -f1 . -- $argv[1])
    set -l extension (string split -f2 . -- $argv[1])
    ffmpeg -i "$name.$extension" -vf scale=2560:-1 "$name"_res."$extension"
end

# ---------------------------------------------------------------------------
# Aliases
# ---------------------------------------------------------------------------

# fzf history (fish history is already newest-first and deduplicated)
alias hf 'builtin history | fzf'

# cd shortcuts
alias 2. 'cd ../..'
alias 3. 'cd ../../..'

# bat (cat replacement)
alias nlcat 'bat --theme="Solarized (dark)" --style plain'
alias cat 'bat --theme="Solarized (dark)"'

# eza (ls replacement; overrides the CachyOS ls/la)
alias la 'eza -la'
alias lst 'eza -l -snew'
alias ls 'eza -l'
alias lat 'eza -la -snew'

# file manager (nautilus under NixOS)
alias explorer atlas

# nvim
alias viconf 'nvim ~/.config/nvim'
alias nvimconf 'nvim ~/.config/nvim'
alias vi nvim

# lazygit
alias lg lazygit

# AI CLIs
# session name (local + Remote Control): <folder>/<hostname>, expanded at run time
alias claude 'claude --dangerously-skip-permissions --name (basename "$PWD")/$hostname --remote-control (basename "$PWD")/$hostname'
alias agy 'agy --dangerously-skip-permissions --remote-control'

# shell config (the alias/src* names now point at this file)
alias vifish 'nvim ~/.config/fish/config.fish'
alias viFish vifish
alias vialias vifish
alias viAlias vifish
alias srcfish 'source ~/.config/fish/config.fish'
alias srcFish srcfish
alias srcalias srcfish
alias srcAlias srcfish
alias srczsh srcfish
alias srcZsh srcfish
alias vizsh 'nvim ~/.zshrc'
alias viZsh vizsh

# scripts & desktop helpers
alias ibusR 'systemctl --user restart ibus.service'
# keyboard layout (Hyprland + ibus): qwerty toggles QWERTY <-> valen, valen forces valen
alias qwerty '~/.scripts/qwerty.sh'
alias valen '~/.scripts/dvorak.sh'
alias sscrcpy '~/.config/cachyos/scripts/scrcpy.sh'
alias wsmove '~/.config/cachyos/scripts/wsmove.sh'
alias dockerdown '~/.config/cachyos/scripts/docker-power.sh down'
alias dockerup '~/.config/cachyos/scripts/docker-power.sh up'
alias idle '~/.config/cachyos/scripts/idle-toggle.sh'
alias obs obs
alias burp 'java -jar ~/BurpSuiteCommunity/burpsuite_community.jar'
alias hyprpaperR 'pkill -9 -x hyprpaper'

function wb --description 'Restart waybar'
    pkill -x waybar
    nohup waybar >/dev/null 2>&1 &
    disown
end

function wallnext --description 'Restart the wallpaper randomizer'
    pkill -f randomizeWallpapers.sh
    ~/.config/hypr/randomizeWallpapers.sh &
    disown
end

function ezviz --description 'Launch Ezviz Studio under wine'
    set -l prefix $HOME/.local/share/wineprefixes/ezviz
    env -C "$prefix/drive_c/Program Files (x86)/Ezviz Studio" WINEPREFIX=$prefix \
        nohup wine EzvizStudio.exe >/dev/null 2>&1 &
    disown
end
alias ezvizK 'WINEPREFIX=$HOME/.local/share/wineprefixes/ezviz wineserver -k'

alias hyprR 'hyprctl --instance 0 eval \'hl.config({ misc = { allow_session_lock_restore = true } }) hl.dispatch(hl.dsp.exec_cmd("~/.config/hypr/scripts/lock.sh"))\''

# Windows NTFS partitions (read-only by UUID, in-kernel ntfs3 driver)
function __mount_win_ro --argument-names mnt uuid
    sudo mkdir -p $mnt; or return
    if not mountpoint -q $mnt
        sudo mount -t ntfs3 -o ro,uid=(id -u),gid=(id -g),umask=022 /dev/disk/by-uuid/$uuid $mnt; or return
    end
    echo $mnt
end
alias mountWinC '__mount_win_ro /mnt/winC 4EF62B8CF62B737F'
alias mountWinD '__mount_win_ro /mnt/winD 6448C94148C9132A'
alias umountWinC 'sudo umount /mnt/winC'
alias umountWinD 'sudo umount /mnt/winD'

# OpenVPN
alias ovpn 'sudo openvpn ~/Downloads/academy-regular.ovpn'

# CachyOS system/user config management (replaces hms/nrs/ngc)
alias cachyuser '~/.config/cachyos/setup.sh user'
alias cachysys 'sudo ~/.config/cachyos/setup.sh system'
alias cachyall '~/.config/cachyos/setup.sh all'
alias cachyup 'paru -Syu'

function cachygc --description 'Clean paru cache and remove orphan packages'
    paru -Sc --noconfirm; or return
    set -l orphans (pacman -Qtdq 2>/dev/null)
    if test -n "$orphans"
        sudo pacman -Rns $orphans
    end
    return 0
end

# Nix (only defined if nix / home-manager is installed)
if type -q nix
    alias hms 'home-manager switch --flake ~/.config/nix'
    alias ngc "home-manager expire-generations '-0 days' && nix-collect-garbage -d && sudo nix-collect-garbage -d"
    alias ngc7 "home-manager expire-generations '-7 days' && nix-collect-garbage --delete-older-than 7d && sudo nix-collect-garbage --delete-older-than 7d"
    alias nopt 'nix store optimise'
end
