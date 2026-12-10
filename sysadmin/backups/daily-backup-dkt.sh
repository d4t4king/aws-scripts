#!/bin/bash

set -euo pipefail
source "$(dirname "$(readlink -f "$0")")/private-workspace.sh"

DATE=$(date '+%Y-%m-%d')
ARCHIVE="$BACKUP_DIR/www.dataking.technology-${DATE}.tar.xz"
tar cvpfJ "$ARCHIVE" --exclude="$BACKUP_DIR" --directory /root/ /usr/share/nginx/html/ /var/www/dataking.technology/ /etc/nginx/ /etc/ssl/ || {
	echo "There was a problem with the backup." >&2
	exit 1
}
aws s3 cp "$ARCHIVE" s3://dk-website-backups/www.dataking.technology/ || {
	echo "There was a problem with the transfer.  Kept $ARCHIVE" >&2
	exit 1
}
rm -f "$ARCHIVE"
