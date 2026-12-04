"""Pure-Python reference of the business rules, for local testing and demos."""
import re
from datetime import date, datetime

COUNTRIES = {"IND": "IND", "USA": "USA", "PHIL": "PHL", "CAN": "CAN", "AU": "AUS", "AUS": "AUS"}
FIELDS = ("record_type", "member_name", "member_id", "enrollment_date", "last_flight_date",
          "tier_code", "agent_name", "state", "country", "dob", "is_active", "post_code")


def parse_date(text, fmt="%Y%m%d"):
    """Strict date parsing; DOB (MMDDYYYY) may have lost its leading zero."""
    if text and fmt == "%m%d%Y" and len(text) == 7:
        text = "0" + text
    if not text or not re.fullmatch(r"\d{8}", text):
        return None
    try:
        return datetime.strptime(text, fmt).date()
    except ValueError:
        return None


def age(dob, today):
    if dob is None:
        return None
    return today.year - dob.year - ((today.month, today.day) < (dob.month, dob.day))


def is_stale(last_flight, today):
    return None if last_flight is None else (today - last_flight).days > 90


def parse_line(line):
    values = [v.strip() or None for v in line.rstrip("\r\n").split("|")[1:]]
    return dict(zip(FIELDS, values + [None] * (len(FIELDS) - len(values))))


def validate(raw, file_date: date, today: date):
    """Return (record, errors) for one detail row."""
    enrolled = parse_date(raw["enrollment_date"])
    flight = parse_date(raw["last_flight_date"])
    dob = parse_date(raw["dob"], "%m%d%Y")
    country = COUNTRIES.get((raw["country"] or "").upper())
    errors = []
    if not raw["member_name"]:
        errors.append("missing member_name")
    if not re.fullmatch(r"[0-9]{1,18}", raw["member_id"] or ""):
        errors.append("invalid member_id")
    if not enrolled:
        errors.append("missing or invalid enrollment_date")
    if raw["last_flight_date"] and not flight:
        errors.append("invalid last_flight_date")
    if raw["dob"] and not dob:
        errors.append("invalid dob")
    if not country:
        errors.append("missing or unknown country")
    if any(d and d > file_date for d in (enrolled, flight, dob)):
        errors.append("date after file date")
    if dob and dob.year < 1900:
        errors.append("dob before 1900")
    for name, limit in (("member_name", 255), ("agent_name", 255), ("tier_code", 5),
                        ("state", 5), ("post_code", 5)):
        if len(raw[name] or "") > limit:
            errors.append(f"{name} too long")
    if raw["is_active"] and raw["is_active"] not in ("A", "I"):
        errors.append("invalid is_active")
    record = {**raw, "enrollment_date": enrolled, "last_flight_date": flight, "dob": dob,
              "country": country, "file_date": file_date,
              "age": age(dob, today), "stale_member": is_stale(flight, today)}
    return record, errors


def latest_per_member(records):
    """Later file date wins, then later flight date, then later position."""
    winners = {}
    for r in records:
        key = lambda x: (x["file_date"], x["last_flight_date"] or date.min)
        held = winners.get(r["member_id"])
        if held is None or key(r) >= key(held):
            winners[r["member_id"]] = r
    return list(winners.values())


def split_by_country(records):
    tables = {}
    for r in latest_per_member(records):
        tables.setdefault(r["country"], []).append(r)
    return tables


def flatten(payload):
    return [{"member_id": payload["member_id"], "feed_date": payload["feed_date"], **t}
            for t in payload.get("redemptions") or []]
