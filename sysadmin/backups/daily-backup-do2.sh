#!/bin/bash

set -euo pipefail
source "$(dirname "$(readlink -f "$0")")/private-workspace.sh"

DATE=$(date '+%Y-%m-%d')
ARCHIVE="$BACKUP_DIR/do2.dataking.us-${DATE}.tar.xz"
tar cvpfJ "$ARCHIVE" --exclude="$BACKUP_DIR" --directory /root/ /var/www/html/ /usr/share/nginx/html /etc/nginx/ || {
	echo "There was a problem with the backup." >&2
	exit 1
}
aws s3 cp "$ARCHIVE" s3://dk-website-backups/do2.dataking.us/ || {
	echo "There was a problem with the transfer.  Kept $ARCHIVE" >&2
	exit 1
}
rm -f "$ARCHIVE"
