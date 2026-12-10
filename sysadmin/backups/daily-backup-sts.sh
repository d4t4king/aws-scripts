#!/bin/bash

set -euo pipefail
source "$(dirname "$(readlink -f "$0")")/private-workspace.sh"

DATE=$(date '+%Y-%m-%d')
ARCHIVE="$BACKUP_DIR/shermantheshermanator.com-${DATE}.tar.xz"
tar cvpfJ "$ARCHIVE" --exclude="$BACKUP_DIR" --directory /tmp/ /var/www/shermantheshermanator.com/ || {
	echo "There was a problem with the backup." >&2
	exit 1
}
aws s3 cp "$ARCHIVE" s3://dk-website-backups/shermantheshermanator.com/ || {
	echo "There was a problem with the transfer.  Kept $ARCHIVE" >&2
	exit 1
}
rm -f "$ARCHIVE"
