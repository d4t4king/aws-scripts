#!/bin/bash

set -euo pipefail
source "$(dirname "$(readlink -f "$0")")/private-workspace.sh"

usage() {
	echo "Usage: $0 hostname root|home|varetc|full" >&2
	exit 1
}

[[ $# -eq 2 ]] || usage
HOST=$1
TYPE=$2

case $TYPE in
	root) SELECTION=(--exclude-backups /root) ;;
	home) SELECTION=(--exclude-backups --exclude="*.tar.gz" --exclude="*.tar.xz" --exclude="*.iso" /home) ;;
	varetc) SELECTION=(--exclude-backups --exclude-vcs --exclude="/var/tmp" --exclude="/var/tmp/*" --exclude="/var/run" --exclude="/var/run/*" --exclude="/var/cache" --exclude="/var/cache/*" --exclude="/var/lib/lxcfs" --exclude="/var/lib/lxcfs/*" --exclude="/var/spool" --exclude="/var/spool/*" --exclude="/var/agentx/master" --exclude="/var/lib/clamav" --exclude="/var/lib/lxd/unix.socket" --exclude="/var/lib/mysql/ib_logfile0" /etc /var) ;;
	full) SELECTION=(--exclude-backups --exclude-vcs --exclude="/var/tmp" --exclude="/var/tmp/*" --exclude="/var/run/*" --exclude="/var/run" --exclude="/var/cache/*" --exclude="/var/cache" --exclude="/var/spool/*" --exclude="/var/spool" --exclude="/tmp/*" --exclude="/tmp" --exclude="/dev/*" --exclude="/dev" --exclude="/run/*" --exclude="/run" --exclude="/proc/*" --exclude="/proc" --exclude="/sys/*" --exclude="/sys" --exclude="*.tar.gz" --exclude="*.tar.xz" --exclude="/var/lib/lxd/unix.socket" --exclude="/var/lib/lxcfs" --exclude="/var/lib/lxcfs/*" --exclude="/var/lib/clamav" --exclude="/var/lib/fail2ban" --exclude="/var/lib/fail2ban/*" /) ;;
	*) usage ;;
esac

ARCHIVE="$BACKUP_DIR/${TYPE}_${HOST}_$(date '+%Y-%m-%d-%H-%M-%S').tar"
tar cpf "$ARCHIVE" --exclude="$BACKUP_DIR" "${SELECTION[@]}" && xz -9 "$ARCHIVE" || {
	echo "There was a problem with the backup." >&2
	exit 1
}
ARCHIVE+=.xz
aws s3 cp "$ARCHIVE" "s3://dk-website-backups/$HOST/" || {
	echo "There was a problem with the transfer.  Kept $ARCHIVE" >&2
	exit 1
}
rm -f "$ARCHIVE"
