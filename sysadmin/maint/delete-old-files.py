#!/usr/bin/python3
"""Delete files that have not been modified for MAXIMUM_AGE_DAYS or more.

Run with --dry-run first to list what would be removed. System directories are
refused, and symbolic links are judged by their own age and never followed.
"""

import argparse
import os
import sys
import time
from pathlib import Path

MAXIMUM_AGE_DAYS = 90
SECONDS_PER_DAY = 86400
# Nothing inside these may be cleaned.
PROTECTED_TREES = tuple(map(Path, (
    "/bin", "/boot", "/dev", "/etc", "/lib", "/lib64", "/proc", "/sbin",
    "/sys", "/usr")))
# These may not be cleaned as a whole, though their subdirectories may.
PROTECTED_DIRECTORIES = tuple(map(Path, (
    "/", "/home", "/opt", "/root", "/srv", "/var")))


def parse_arguments():
    parser = argparse.ArgumentParser(description="Delete old files.")
    parser.add_argument("-v", "--verbose", action="store_true",
                        help="Report the age of every file.")
    parser.add_argument("-n", "--dry-run", action="store_true",
                        help="List what would be deleted, delete nothing.")
    parser.add_argument("-d", "--directory", required=True,
                        help="Directory to search for old files.")
    return parser.parse_args()


def is_protected(directory):
    """True if the resolved directory must not be cleaned."""
    return (directory in PROTECTED_DIRECTORIES
            or any(directory == tree or tree in directory.parents
                   for tree in PROTECTED_TREES))


def main():
    arguments = parse_arguments()
    directory = Path(arguments.directory).resolve()
    if not directory.is_dir():
        sys.exit(f"Not a directory: {directory}")
    if is_protected(directory):
        sys.exit(f"Refusing to delete files in {directory}")

    now_seconds = time.time()
    failures = 0
    for parent, _, names in os.walk(directory):
        for name in names:
            path = os.path.join(parent, name)
            try:
                modified_seconds = os.lstat(path).st_mtime
                age_days = (now_seconds - modified_seconds) / SECONDS_PER_DAY
                if arguments.verbose:
                    print(f"{path!r}: {age_days:.2f} days old")
                if age_days < MAXIMUM_AGE_DAYS:
                    continue
                if not arguments.dry_run:
                    os.remove(path)
                action = "Would delete" if arguments.dry_run else "Deleted"
                # repr() keeps odd file names from driving the terminal
                print(f"{action} {path!r} ({age_days:.2f} days)")
            except OSError as error:
                print(f"Skipped {path!r}: {error}", file=sys.stderr)
                failures += 1
    sys.exit(1 if failures else 0)


if __name__ == "__main__":
    main()
