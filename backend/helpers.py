"""Small input-checking helpers shared by the route files."""
from datetime import datetime


def as_int(value):
    """Return an int for 5 or "5"; None for anything else (including True/False)."""
    if isinstance(value, bool):
        return None
    if isinstance(value, int):
        return value
    if isinstance(value, str) and value.strip().isdigit():
        return int(value.strip())
    return None


def clean_text(value, max_len):
    """Return the trimmed text, or None if it is missing, empty or too long."""
    if not isinstance(value, str):
        return None
    value = value.strip()
    if not value or len(value) > max_len:
        return None
    return value


def parse_date(value):
    """Return a date for "2026-12-10", or None if the text is not a valid date."""
    if not isinstance(value, str):
        return None
    try:
        return datetime.strptime(value.strip(), "%Y-%m-%d").date()
    except ValueError:
        return None


def first_row(result_sets):
    """First row of the first result set of a CALL, or None."""
    return result_sets[0][0] if result_sets and result_sets[0] else None


def proc_error(exc):
    """Turn an error raised by a stored procedure (SIGNAL, error 1644) into
    (message, http_status). Returns None for any other database error."""
    if getattr(exc, "errno", None) != 1644:
        return None
    message = exc.msg or "Request not allowed"
    return message, (404 if "not found" in message.lower() else 400)
