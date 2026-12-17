#!/bin/bash
# Runs as root once, through the password dialog: install.sh SOURCE_DIR UID
# Copies VNP's helper to a root-owned folder and lets that one file run without a password.
set -euo pipefail
umask 022
src=${1:?} uid=${2:?}
[[ $uid =~ ^[0-9]+$ ]] || { echo "Invalid user id." >&2; exit 1; }
dest=/Library/PrivilegedHelperTools/local.vnp.client

mkdir -p "$dest/lib"
chown root:wheel "$dest" "$dest/lib"
chmod 755 "$dest" "$dest/lib"
# -S replaces files atomically, so a running tunnel keeps its old copy.
for file in vnp-helper helper.sh bash wg wg-quick wireguard-go lib/libreadline.8.dylib lib/libhistory.8.dylib lib/libncursesw.6.dylib lib/libintl.8.dylib; do
	install -S -o root -g wheel -m 755 "$src/$file" "$dest/$file"
done
install -S -o root -g wheel -m 644 "$src/version" "$dest/version"

rule=$(mktemp -t vnp)
echo "#$uid ALL=(root) NOPASSWD: $dest/vnp-helper" >"$rule"
visudo -cqf "$rule" || { echo "Could not create the sudo rule." >&2; exit 1; }
mkdir -p /etc/sudoers.d
install -S -o root -g wheel -m 440 "$rule" /etc/sudoers.d/vnp
rm -f "${rule:?}"
