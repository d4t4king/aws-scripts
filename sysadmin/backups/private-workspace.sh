# Sourced by the backup scripts; not meant to be run directly.
#
# Archives hold /etc, /root and TLS keys, so they must never be readable by other
# users. This sets a restrictive umask and provides BACKUP_DIR, a directory only
# the current user can enter. Override the location with the BACKUP_DIR variable.

umask 077
BACKUP_DIR=${BACKUP_DIR:-/var/backups/aws-scripts}

# Refuse a symlink or someone else's directory instead of writing into it.
mkdir -p "$BACKUP_DIR" && [[ ! -L $BACKUP_DIR && -O $BACKUP_DIR ]] && chmod 700 "$BACKUP_DIR" || {
	echo "Unsafe or unusable backup directory: $BACKUP_DIR" >&2
	exit 1
}
