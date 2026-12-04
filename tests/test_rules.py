from datetime import date

import pytest

from src.rules import age, flatten, is_stale, parse_date, parse_line, split_by_country, validate

LINE = "|D|Elena|223457|20101012|20121013|GLD|Sam|CA|USA|03051985|A"
DAY = date(2024, 1, 15)


def record(**changes):
    return validate({**parse_line(LINE), **changes}, DAY, DAY)


def test_sample_row_is_valid():
    row, errors = record()
    assert errors == []
    assert (row["dob"], row["age"], row["stale_member"]) == (date(1985, 3, 5), 38, True)
    assert row["post_code"] is None


def test_dob_without_leading_zero():
    assert parse_date("3051985", "%m%d%Y") == date(1985, 3, 5)


@pytest.mark.parametrize("bad", ["20211313", "NULL", "2021-01-01", "", None])
def test_bad_dates(bad):
    assert parse_date(bad) is None


def test_age_changes_on_birthday():
    dob = date(2000, 6, 15)
    assert age(dob, date(2024, 6, 14)) == 23
    assert age(dob, date(2024, 6, 15)) == 24


def test_stale_boundary():
    assert is_stale(date(2024, 1, 1), date(2024, 3, 31)) is False  # 90 days
    assert is_stale(date(2024, 1, 1), date(2024, 4, 1)) is True    # 91 days
    assert is_stale(None, DAY) is None


@pytest.mark.parametrize("field,value", [
    ("member_name", None), ("member_id", None), ("enrollment_date", "20211313"),
    ("country", "XYZ"), ("dob", "NULL"), ("last_flight_date", "20990101"), ("is_active", "Z"),
])
def test_invalid_rows_are_rejected(field, value):
    assert record(**{field: value})[1]


def test_moved_member_lands_only_in_latest_country():
    old = {"member_id": "1", "country": "IND", "file_date": date(2024, 1, 1), "last_flight_date": None}
    new = {**old, "country": "USA", "file_date": date(2024, 1, 2)}
    for order in ([old, new], [new, old]):
        assert list(split_by_country(order)) == ["USA"]


def test_flatten():
    payload = {"member_id": "1", "feed_date": "20240115", "redemptions": [{"txn_id": "A"}, {"txn_id": "B"}]}
    assert [t["txn_id"] for t in flatten(payload)] == ["A", "B"]
    assert flatten({**payload, "redemptions": []}) == []
