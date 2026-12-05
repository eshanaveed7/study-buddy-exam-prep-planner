"""Courses: list, create, rename, delete (soft delete).
Every query is limited to the logged-in student's own rows."""
from flask import Blueprint, g, jsonify, request
from mysql.connector import errors as mysql_errors

from auth import error, token_required
from db import execute, fetch_all, fetch_one
from helpers import clean_text

courses_bp = Blueprint("courses", __name__, url_prefix="/api/courses")

COURSE_SQL = (
    "SELECT course_id, course_name, course_code, created_at FROM courses "
    "WHERE course_id = %s AND user_id = %s AND is_deleted = 0"
)


def own_course(course_id):
    return fetch_one(COURSE_SQL, (course_id, g.user["user_id"]))


@courses_bp.get("")
@token_required
def list_courses():
    rows = fetch_all(
        "SELECT c.course_id, c.course_name, c.course_code, c.created_at, "
        "  (SELECT COUNT(*) FROM topics t "
        "    WHERE t.course_id = c.course_id AND t.is_deleted = 0) AS topic_count, "
        "  (SELECT MIN(e.exam_date) FROM exams e "
        "    WHERE e.course_id = c.course_id AND e.exam_date >= CURDATE()) AS next_exam_date "
        "FROM courses c WHERE c.user_id = %s AND c.is_deleted = 0 "
        "ORDER BY c.course_name",
        (g.user["user_id"],),
    )
    return jsonify({"courses": rows})


@courses_bp.post("")
@token_required
def create_course():
    body = request.get_json(silent=True) or {}
    name = clean_text(body.get("course_name"), 100)
    if name is None:
        return error("course_name is required (max 100 characters)", 400)
    code = None
    if body.get("course_code") not in (None, ""):
        code = clean_text(body.get("course_code"), 20)
        if code is None:
            return error("course_code must be at most 20 characters", 400)

    uid = g.user["user_id"]
    existing = fetch_one(
        "SELECT course_id, is_deleted FROM courses "
        "WHERE user_id = %s AND course_name = %s",
        (uid, name),
    )
    if existing and not existing["is_deleted"]:
        return error("You already have a course with this name", 409)

    if existing:  # a deleted course with the same name: bring it back
        execute(
            "UPDATE courses SET is_deleted = 0, course_code = %s "
            "WHERE course_id = %s AND user_id = %s",
            (code, existing["course_id"], uid),
        )
        return jsonify({"course": own_course(existing["course_id"]), "restored": True}), 201

    try:
        course_id, _ = execute(
            "INSERT INTO courses (user_id, course_name, course_code) VALUES (%s, %s, %s)",
            (uid, name, code),
        )
    except mysql_errors.IntegrityError as exc:
        if exc.errno == 1062:
            return error("You already have a course with this name", 409)
        raise
    return jsonify({"course": own_course(course_id), "restored": False}), 201


@courses_bp.put("/<int:course_id>")
@token_required
def update_course(course_id):
    if own_course(course_id) is None:
        return error("Course not found", 404)
    body = request.get_json(silent=True) or {}
    changes, values = [], []

    if "course_name" in body:
        name = clean_text(body["course_name"], 100)
        if name is None:
            return error("course_name must be 1-100 characters", 400)
        changes.append("course_name = %s")
        values.append(name)
    if "course_code" in body:
        code = None
        if body["course_code"] not in (None, ""):
            code = clean_text(body["course_code"], 20)
            if code is None:
                return error("course_code must be at most 20 characters", 400)
        changes.append("course_code = %s")
        values.append(code)
    if not changes:
        return error("Nothing to update", 400)

    try:
        execute(
            "UPDATE courses SET " + ", ".join(changes) +
            " WHERE course_id = %s AND user_id = %s",
            (*values, course_id, g.user["user_id"]),
        )
    except mysql_errors.IntegrityError as exc:
        if exc.errno == 1062:
            return error("You already have a course with this name", 409)
        raise
    return jsonify({"course": own_course(course_id)})


@courses_bp.delete("/<int:course_id>")
@token_required
def delete_course(course_id):
    """Soft delete: the row stays in the database but is hidden everywhere."""
    if own_course(course_id) is None:
        return error("Course not found", 404)
    execute(
        "UPDATE courses SET is_deleted = 1 WHERE course_id = %s AND user_id = %s",
        (course_id, g.user["user_id"]),
    )
    return jsonify({"message": "Course deleted"})
