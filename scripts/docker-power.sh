#!/usr/bin/env bash
# docker-power down|up -- put all of Docker to sleep, and wake it back up.
#
#   down: remember which containers are running, stop them, then stop dockerd.
#   up:   start dockerd, then start exactly the containers `down` stopped.
#
# Why remember the list: `docker stop` marks a container as stopped by hand, so
# dockerd will not bring it back on start even with `--restart unless-stopped`.
# Without the list, `up` would give you a daemon and no containers.
#
# Why stop docker.socket too: docker.nix runs dockerd socket-activated, so with
# only docker.service stopped the very next `docker ps` (or lazydocker) would
# silently start the daemon again.

set -euo pipefail

state_dir="${XDG_STATE_HOME:-$HOME/.local/state}/docker-power"
state_file="$state_dir/running"

down() {
    mkdir -p "$state_dir"
    if systemctl is-active --quiet docker.service; then
        docker ps -q >"$state_file"
        if [[ -s "$state_file" ]]; then
            echo "stopping $(wc -l <"$state_file") container(s)"
            xargs docker stop <"$state_file" >/dev/null
        fi
    fi
    sudo systemctl stop docker.socket docker.service
    echo "docker is down"
}

up() {
    sudo systemctl start docker.socket docker.service
    if [[ -s "$state_file" ]]; then
        echo "starting $(wc -l <"$state_file") container(s)"
        # A container removed while docker was down would fail the whole start;
        # keep going and let docker print which ones are gone.
        xargs docker start <"$state_file" >/dev/null || true
        rm -f "$state_file"
    fi
    echo "docker is up"
    docker ps --format 'table {{.Names}}\t{{.Status}}'
}

case "${1:-}" in
    down) down ;;
    up) up ;;
    *)
        echo "usage: docker-power down|up" >&2
        exit 2
        ;;
esac
