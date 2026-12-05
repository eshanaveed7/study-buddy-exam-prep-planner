"""Exams: list (upcoming by default), create, edit, delete.
Creating an exam fires a database trigger that adds a notification."""
from flask import Blueprint, g, jsonify, request

from auth import error, token_required
from courses import own_course
from db import execute, fetch_all, fetch_one
from helpers import as_int, clean_text, parse_date

exams_bp = Blueprint("exams", __name__, url_prefix="/api/exams")

EXAM_SQL = (
    "SELECT e.exam_id, c.course_id, c.course_name, e.exam_type, e.exam_date, "
    "       DATEDIFF(e.exam_date, CURDATE()) AS days_remaining "
    "FROM exams e JOIN courses c ON c.course_id = e.course_id "
    "WHERE c.user_id = %s AND c.is_deleted = 0"
)


def own_exam(exam_id):
    return fetch_one(EXAM_SQL + " AND e.exam_id = %s", (g.user["user_id"], exam_id))


@exams_bp.get("")
@token_required
def list_exams():
    """Upcoming exams (from the view). Add ?include_past=1 to see old ones too."""
    if request.args.get("include_past") == "1":
        rows = fetch_all(EXAM_SQL + " ORDER BY e.exam_date", (g.user["user_id"],))
    else:
        rows = fetch_all(
            "SELECT exam_id, course_id, course_name, exam_type, exam_date, days_remaining "
            "FROM v_upcoming_exams WHERE user_id = %s ORDER BY exam_date",
            (g.user["user_id"],),
        )
    return jsonify({"exams": rows})


@exams_bp.post("")
@token_required
def create_exam():
    body = request.get_json(silent=True) or {}
    course_id = as_int(body.get("course_id"))
    if course_id is None or own_course(course_id) is None:
        return error("Course not found", 404)
    exam_date = parse_date(body.get("exam_date"))
    if exam_date is None:
        return error("exam_date is required in the format YYYY-MM-DD", 400)
    exam_type = "Final"
    if "exam_type" in body:
        exam_type = clean_text(body["exam_type"], 30)
        if exam_type is None:
            return error("exam_type must be 1-30 characters", 400)

    exam_id, _ = execute(
        "INSERT INTO exams (course_id, exam_type, exam_date) VALUES (%s, %s, %s)",
        (course_id, exam_type, exam_date),
    )
    return jsonify({"exam": own_exam(exam_id)}), 201


@exams_bp.put("/<int:exam_id>")
@token_required
def update_exam(exam_id):
    if own_exam(exam_id) is None:
        return error("Exam not found", 404)
    body = request.get_json(silent=True) or {}
    changes, values = [], []

    if "exam_type" in body:
        exam_type = clean_text(body["exam_type"], 30)
        if exam_type is None:
            return error("exam_type must be 1-30 characters", 400)
        changes.append("exam_type = %s")
        values.append(exam_type)
    if "exam_date" in body:
        exam_date = parse_date(body["exam_date"])
        if exam_date is None:
            return error("exam_date must be in the format YYYY-MM-DD", 400)
        changes.append("exam_date = %s")
        values.append(exam_date)
    if not changes:
        return error("Nothing to update", 400)

    execute(
        "UPDATE exams SET " + ", ".join(changes) + " WHERE exam_id = %s",
        (*values, exam_id),
    )
    return jsonify({"exam": own_exam(exam_id)})


@exams_bp.delete("/<int:exam_id>")
@token_required
def delete_exam(exam_id):
    if own_exam(exam_id) is None:
        return error("Exam not found", 404)
    execute("DELETE FROM exams WHERE exam_id = %s", (exam_id,))
    return jsonify({"message": "Exam deleted"})
