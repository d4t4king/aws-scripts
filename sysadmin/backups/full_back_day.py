#!/usr/bin/env python3
"""Run a full local backup on the first Saturday of the month.

Intended to be scheduled daily; on any other day it only reports why it
did nothing.
"""

import datetime
import subprocess
from pathlib import Path

BACKUP_SCRIPT = Path(__file__).resolve().with_name("backup_local.sh")
SATURDAY = 5  # date.weekday(): Monday is 0


def main():
    """Start the backup if today is the first Saturday of the month."""
    today = datetime.date.today()
    print(f"Today is {today.isoformat()}.")
    if today.day > 7:
        print("Not in the first week of the month.")
    elif today.weekday() != SATURDAY:
        print("Today is not Saturday.  Don't run the full backup.")
    else:
        print("Run the full backup.")
        # Discard tar's file listing; errors still reach stderr.
        subprocess.run([BACKUP_SCRIPT, "full"], check=True,
                       stdout=subprocess.DEVNULL)


if __name__ == "__main__":
    main()
