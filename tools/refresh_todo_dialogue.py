"""Refreshes docs/todo-dialogue.xlsx against the code.

The spreadsheet tracks every place the clone shows stand-in text instead of Classic World's real lines, so
contributors can see what is still missing. The scanned columns go stale as dialogue lands; this script
re-counts them and leaves the hand-kept ones (Status, CW dialogue source, Notes) alone.

    python -I tools/refresh_todo_dialogue.py [--dry-run]

What it does, per row of the "Scripts" sheet:

* counts the ``todo(`` call sites in the row's file and writes it to "Stand-in lines";
* skips rows that share a file with other rows (the shared scripts and the script items): their split
  between rows is a human's judgement, so the script only reports when the file's total moved;
* flags a row whose file is gone, or whose count reached 0, as finished, so a human can mark it Done;
* lists files that have stand-in lines but no row at all.

The "Missing quest script" and "Missing portal script" rows are not re-checked: those come from the client
data, not from the code. The Summary sheet's counts are formulas over the Scripts sheet, so they follow.
"""

import argparse
import collections
import datetime
import os
import re
import sys

try:
    import openpyxl
except ImportError:  # pragma: no cover
    sys.exit("openpyxl is needed: pip install openpyxl")

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
PROJECT = os.path.join(ROOT, "src")
WORKBOOK = os.path.join(ROOT, "docs", "todo-dialogue.xlsx")
SHEET = "Scripts"
# The dated note sits on the Summary sheet; the Scripts sheet's row 2 is already data.
NOTE_SHEET = "Summary"
NOTE_CELL = "A2"

# ``todo("...")`` call sites, but not the helper's own ``static func todo(line)``.
CALL = re.compile(r"(?<![\w.])todo\(")
DEFINITION = re.compile(r"func\s+todo\(")
# Rows whose file is one of these are counted by hand, not here.
SCANNED_CATEGORIES = {"NPC", "Quest script", "Shared script", "Portal script", "Item"}


def scan(project: str) -> dict[str, int]:
    """Stand-in line counts per project-relative script path."""
    counts: dict[str, int] = {}
    server = os.path.join(project, "server")
    for folder, _dirs, files in os.walk(server):
        for name in files:
            if not name.endswith(".gd"):
                continue
            path = os.path.join(folder, name)
            text = open(path, encoding="utf-8").read()
            total = len(CALL.findall(text)) - len(DEFINITION.findall(text))
            if total > 0:
                counts[os.path.relpath(path, project).replace("\\", "/")] = total
    return counts


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dry-run", action="store_true", help="report without writing the workbook")
    arguments = parser.parse_args()

    counts = scan(PROJECT)
    book = openpyxl.load_workbook(WORKBOOK)
    sheet = book[SHEET]
    header = [cell.value for cell in sheet[1]]
    column = {name: index + 1 for index, name in enumerate(header)}

    shared_files = collections.Counter(
        sheet.cell(row=row, column=column["File"]).value for row in range(2, sheet.max_row + 1)
    )
    changed: list[str] = []
    finished: list[str] = []
    split_moved: list[str] = []
    covered: set[str] = set()

    for row in range(2, sheet.max_row + 1):
        category = sheet.cell(row=row, column=column["Category"]).value
        path = sheet.cell(row=row, column=column["File"]).value
        name = sheet.cell(row=row, column=column["ID / script"]).value
        if not path:
            continue
        covered.add(path)
        if category not in SCANNED_CATEGORIES:
            continue
        current = counts.get(path, 0)
        cell = sheet.cell(row=row, column=column["Stand-in lines"])
        was = cell.value or 0
        if shared_files[path] > 1 or sheet.cell(row=row, column=column["Uses shared script"]).value:
            # The file's lines are split over several rows by hand; only report a moved total.
            continue
        if current != was:
            cell.value = current
            changed.append(f"{name}: {was} -> {current}")
        if current == 0 and was != 0:
            finished.append(f"{name} ({path})")

    for path, total in sorted(counts.items()):
        if shared_files.get(path, 0) > 1:
            by_hand = sum(
                sheet.cell(row=row, column=column["Stand-in lines"]).value or 0
                for row in range(2, sheet.max_row + 1)
                if sheet.cell(row=row, column=column["File"]).value == path
            )
            if by_hand != total:
                split_moved.append(f"{path}: rows total {by_hand}, file has {total}")

    missing = sorted(path for path in counts if path not in covered)

    today = datetime.date.today().isoformat()
    book[NOTE_SHEET][NOTE_CELL] = (
        f"Scanned {today} by tools/refresh_todo_dialogue.py. Edit the yellow columns on the Scripts sheet; "
        "this sheet counts from them."
    )

    print(f"{sum(counts.values())} stand-in lines in {len(counts)} files")
    for title, items in (
        ("counts changed", changed),
        ("now at zero - check and mark Done", finished),
        ("split by hand, file total moved", split_moved),
        ("files with no row", missing),
    ):
        print(f"\n{title}: {len(items)}")
        for item in items:
            print(f"  {item}")

    if arguments.dry_run:
        print("\n--dry-run: nothing written")
    else:
        book.save(WORKBOOK)
        print(f"\nwrote {WORKBOOK}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
