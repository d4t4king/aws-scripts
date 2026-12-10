#!/bin/bash

set -euo pipefail
source "$(dirname "$(readlink -f "$0")")/private-workspace.sh"

DATE=$(date '+%Y-%m-%d')
ARCHIVE="$BACKUP_DIR/www.dataking.us-${DATE}.tar.xz"
tar cvpfJ "$ARCHIVE" --exclude="$BACKUP_DIR" --directory /root/ /usr/share/nginx/html/ /root/www.dataking.us/ || {
	echo "There was a problem with the backup." >&2
	exit 1
}
# The local copy is kept, as before.
scp -P 2222 "$ARCHIVE" root@vhome.dataking.us:/media/sf_backups/ || {
	echo "There was a problem with the transfer.  Kept $ARCHIVE" >&2
	exit 1
}
