#!/bin/bash
# Removes VNP's root helper and its passwordless rule. Disconnect VNP first.
set -euo pipefail
sudo rm -f /etc/sudoers.d/vnp
sudo rm -rf /Library/PrivilegedHelperTools/local.vnp.client
echo "Removed. Turn off “Auto-launch” in VNP and move /Applications/VNP.app to the Trash."
