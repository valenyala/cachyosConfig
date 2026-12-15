#!/usr/bin/env bash
# CPU / GPU / RAM as one JSON object, on the 4s cadence Waybar and then eww used.
#
# The eww bar ran three separate defpolls here -- cpu.sh, gpu.sh and mem.sh --
# purely because a defpoll takes one command. Nothing about the three figures
# wanted a process each: two are one read of /proc, the third is one nvidia-smi,
# and cpu.sh has to sit through a sampling window regardless, so the other two are
# free inside it.
set -u

# ---- CPU: whole-CPU usage over a short sampling window, from /proc/stat -------
read_stat() {
  # user nice system idle iowait irq softirq steal ...
  read -r _ u n s i rest < <(grep '^cpu ' /proc/stat)
  local total=$((u + n + s + i))
  for x in $rest; do total=$((total + x)); done
  echo "$total $i"
}

read -r t1 i1 < <(read_stat)
sleep 0.3
read -r t2 i2 < <(read_stat)

dt=$((t2 - t1))
di=$((i2 - i1))
if [ "$dt" -le 0 ]; then cpu=0; else cpu=$(((100 * (dt - di) + dt / 2) / dt)); fi

# ---- GPU: NVIDIA utilisation of the first GPU, 0 if nvidia-smi is not there ---
gpu=$(nvidia-smi --query-gpu=utilization.gpu --format=csv,noheader,nounits 2>/dev/null \
      | head -n1 | tr -d ' \n')
[ -n "$gpu" ] || gpu=0

# ---- RAM: used GiB (Total - Available), one decimal ---------------------------
# Matches Waybar's memory {used:0.1f}G, which also counts cache/buffers as free.
mem=$(awk '/^MemTotal:/{t=$2} /^MemAvailable:/{a=$2} END{printf "%.1f", (t-a)/1048576}' \
      /proc/meminfo)

printf '{"cpu":%d,"gpu":%d,"mem":%s}\n' "$cpu" "$gpu" "${mem:-0}"
