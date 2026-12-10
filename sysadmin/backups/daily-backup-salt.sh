#!/bin/bash

set -euo pipefail
source "$(dirname "$(readlink -f "$0")")/private-workspace.sh"

DATE=$(date '+%Y-%m-%d')
ARCHIVE="$BACKUP_DIR/salt.dataking.us-${DATE}.tar.xz"
tar cvpfJ "$ARCHIVE" --exclude="$BACKUP_DIR" --exclude-vcs --exclude-backups --exclude="/var/www/salt.dataking.us/db/mem.db" --exclude="/var/www/salt.dataking.us/db/pingtimes.db" --directory /root/ /var/www/salt.dataking.us/ /var/www/charlesheselton.com/ /etc/nginx/ || {
	echo "There was a problem with the backup." >&2
	exit 1
}
aws s3 cp "$ARCHIVE" s3://dk-website-backups/salt.dataking.us/ || {
	echo "There was a problem with the transfer.  Kept $ARCHIVE" >&2
	exit 1
}
rm -f "$ARCHIVE"
