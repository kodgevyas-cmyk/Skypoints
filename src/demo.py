"""Run the rules on the sample feeds: python -m src.demo"""
import json
from datetime import date
from pathlib import Path

from src.rules import flatten, parse_line, split_by_country, validate

DATA = Path(__file__).resolve().parent.parent / "data"

if __name__ == "__main__":
    good = []
    for line in (DATA / "members_20240115.txt").read_text().splitlines():
        if line.startswith("|D|"):
            record, errors = validate(parse_line(line), date(2024, 1, 15), date.today())
            if errors:
                print("REJECT", record["member_id"], errors)
            else:
                good.append(record)
    for country, rows in split_by_country(good).items():
        for r in rows:
            print(f"TABLE_{country}", r["member_id"], r["member_name"], r["age"], r["stale_member"])
    for txn in flatten(json.loads((DATA / "redemptions_20240115.json").read_text())):
        print("TXN", txn)
