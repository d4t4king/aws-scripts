#!/bin/bash

set -euo pipefail
source "$(dirname "$(readlink -f "$0")")/private-workspace.sh"

# Site-specific names stay out of the repository; fail before doing any work.
: "${WORK_BACKUP_HOST:?set to the host that receives backups}"

DATE=$(date "+%Y-%m-%d-%H-%M-%S")

echo $DATE

HOSTNAME=$(hostname -f)

echo $HOSTNAME
if [ "${1:-}" == "home" ]; then
	TARBALL="${BACKUP_DIR}/home_${HOSTNAME}_${DATE}.tar"
	echo $TARBALL
	tar cvf "${TARBALL}" --exclude="${BACKUP_DIR}" --exclude-backups --exclude="*.iso" /home/ /root/
	xz -9 "${TARBALL}"
elif [ "${1:-}" == "var" ]; then
	TARBALL="${BACKUP_DIR}/varetc_${HOSTNAME}_${DATE}.tar"
	echo $TARBALL
	tar cvf "${TARBALL}" --exclude="${BACKUP_DIR}" --exclude-backups --exclude=/var/run --exclude=/var/tmp --exclude=/var/spool/clientmqueue --exclude="/var/cache/apt/archive*" /var /etc
	xz -9 "${TARBALL}"
else
	# Skip any VMs for the full backup.  We should have gotten them in the "home" backup.
	TARBALL="${BACKUP_DIR}/full_${HOSTNAME}_${DATE}.tar"
	# This is not how we want to backup the backups, so skip that directory for now.
	if [ "${HOSTNAME}" = "${WORK_BACKUP_SERVER:-}" ]; then
		tar cvf "${TARBALL}" --exclude="${BACKUP_DIR}" --exclude=/dev --exclude=/tmp --exclude=/proc --exclude=/sys --exclude-backups --exclude=/media --exclude=/mnt --exclude=/var/tmp --exclude=/run --exclude=/var/run --exclude="*.iso" --exclude="*/VirtualBox VMs" --exclude="*/vmware/*" --exclude="*.ova" --exclude="/var/cache/*" --exclude=/var/cache --exclude=/opt --exclude="/opt/*" /
		xz -9 "${TARBALL}"
	else
		tar cvf "${TARBALL}" --exclude="${BACKUP_DIR}" --exclude=/dev --exclude=/tmp --exclude=/proc --exclude=/sys --exclude-backups --exclude=/media --exclude=/mnt --exclude=/var/tmp --exclude=/run --exclude=/var/run --exclude="*.iso" --exclude="*/VirtualBox VMs" --exclude="*/vmware/*" --exclude="*.ova" --exclude="/var/cache/*" --exclude=/var/cache --exclude=/opt/rapid7 --exclude=/opt/nessus /
		xz -9 "${TARBALL}"
	fi
fi

scp "${TARBALL}.xz" "${WORK_BACKUP_HOST}":/opt/backups/ || {
	echo "There was a problem copying the tarball!  Kept ${TARBALL}.xz" >&2
	exit 1
}
rm -vf "${TARBALL}.xz"
