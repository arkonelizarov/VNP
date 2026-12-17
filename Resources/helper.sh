#!/bin/bash
# Runs as root. Usage: helper.sh TOOLS_DIR up CONF [CONF_TO_STOP] | TOOLS_DIR down CONF
set -u
tools=${1:?} action=${2:?} conf=${3:?} previous=${4:-}
run=${VNP_RUN_DIR:-/var/run/wireguard}
umask 022

quick() { "$tools/bash" "$tools/wg-quick" "$@"; }
name_of() { basename "$1" .conf; }

# wg-quick refuses to start if a crashed tunnel left its files behind.
clean_stale() {
	local name real
	name=$(name_of "$1")
	[[ -f "$run/$name.name" ]] || return 0
	real=$(<"$run/$name.name")
	[[ $real =~ ^utun[0-9]+$ ]] || { echo "Unexpected content in $run/$name.name" >&2; return 1; }
	ifconfig "$real" >/dev/null 2>&1 && return 0
	rm -f "${run:?}/${name:?}.name"
	rm -f "${run:?}/${real:?}.sock"
}

# The route monitor of a stopped tunnel cleans up after itself; let it finish first.
wait_for_monitor() {
	local name i
	name=$(name_of "$1")
	for ((i = 0; i < 30; i++)); do
		ps -axo command | grep -F "wg-quick up " | grep -qF "/$name.conf" || return 0
		sleep 0.2
	done
}

down() {
	local out
	clean_stale "$1" || return 1
	[[ -f "$run/$(name_of "$1").name" ]] || return 0
	out=$(quick down "$1" 2>&1) || { echo "$out" >&2; return 1; }
	wait_for_monitor "$1"
}

up() {
	local log pid i
	clean_stale "$1" || return 1
	[[ ! -f "$run/$(name_of "$1").name" ]] || return 0 # already up, e.g. by a queued command
	wait_for_monitor "$1"
	log=$(mktemp -t vnp) || return 1
	# wg-quick may stay in the foreground when it thinks launchd started it, so it runs
	# in the background and is considered done once its route monitor has started.
	# Not nohup: it fails under "with administrator privileges" (no console to detach from).
	(trap '' HUP; exec "$tools/bash" "$tools/wg-quick" up "$1") >"$log" 2>&1 </dev/null &
	pid=$!
	for ((i = 0; i < 150; i++)); do
		if grep -q 'Backgrounding route monitor' "$log"; then
			rm -f "${log:?}"
			return 0
		fi
		if ! kill -0 "$pid" 2>/dev/null; then
			cat "$log" >&2
			rm -f "${log:?}"
			return 1
		fi
		sleep 0.2
	done
	kill "$pid" 2>/dev/null
	wait "$pid" 2>/dev/null
	rm -f "${log:?}"
	echo "Connection timed out." >&2
	return 1
}

case $action in
up)
	[[ -z $previous ]] || down "$previous" || exit 1
	up "$conf"
	;;
down) down "$conf" ;;
*)
	echo "Unknown command: $action" >&2
	exit 2
	;;
esac
