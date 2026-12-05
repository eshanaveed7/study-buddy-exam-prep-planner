"""Study log, progress (weak topics, readiness, streak, weekly hours) and the dashboard.
Most numbers come from the views and stored procedures in the database."""
from datetime import date

from flask import Blueprint, g, jsonify, request
from mysql.connector import errors as mysql_errors

from auth import error, token_required
from db import call_proc, execute, fetch_all, fetch_one
from helpers import as_int, first_row, parse_date, proc_error
from topics import own_topic

study_bp = Blueprint("study", __name__, url_prefix="/api")


# --------------------------------------------------------------- study log
@study_bp.post("/study-sessions")
@token_required
def add_session():
    """Body: topic_id, duration_minutes (1-600), session_date (optional, default today)."""
    body = request.get_json(silent=True) or {}
    topic_id = as_int(body.get("topic_id"))
    if topic_id is None or own_topic(topic_id) is None:
        return error("Topic not found", 404)
    minutes = as_int(body.get("duration_minutes"))
    if minutes is None or not 1 <= minutes <= 600:
        return error("duration_minutes must be between 1 and 600", 400)
    session_date = date.today()
    if "session_date" in body:
        session_date = parse_date(body["session_date"])
        if session_date is None:
            return error("session_date must be in the format YYYY-MM-DD", 400)
        if session_date > date.today():
            return error("session_date cannot be in the future", 400)

    session_id, _ = execute(
        "INSERT INTO study_sessions (user_id, topic_id, duration_minutes, session_date) "
        "VALUES (%s, %s, %s, %s)",
        (g.user["user_id"], topic_id, minutes, session_date),
    )
    session = fetch_one(
        "SELECT s.session_id, s.topic_id, t.topic_name, s.duration_minutes, s.session_date "
        "FROM study_sessions s JOIN topics t ON t.topic_id = s.topic_id "
        "WHERE s.session_id = %s",
        (session_id,),
    )
    return jsonify({"session": session}), 201


@study_bp.get("/study-sessions")
@token_required
def list_sessions():
    limit = as_int(request.args.get("limit", "50"))
    if limit is None or not 1 <= limit <= 500:
        return error("limit must be between 1 and 500", 400)
    rows = fetch_all(
        "SELECT s.session_id, s.topic_id, t.topic_name, s.duration_minutes, s.session_date "
        "FROM study_sessions s JOIN topics t ON t.topic_id = s.topic_id "
        "WHERE s.user_id = %s ORDER BY s.session_date DESC, s.session_id DESC LIMIT %s",
        (g.user["user_id"], limit),
    )
    return jsonify({"sessions": rows})


# ---------------------------------------------------------------- progress
@study_bp.get("/progress/topics")
@token_required
def topic_progress():
    """All topics with score and status (view v_topic_performance). Optional ?course_id=."""
    sql = (
        "SELECT course_id, course_name, topic_id, topic_name, difficulty, avg_score, "
        "       attempts_count, last_studied, status "
        "FROM v_topic_performance WHERE user_id = %s"
    )
    params = [g.user["user_id"]]
    if request.args.get("course_id"):
        course_id = as_int(request.args["course_id"])
        if course_id is None:
            return error("course_id must be a number", 400)
        sql += " AND course_id = %s"
        params.append(course_id)
    rows = fetch_all(sql + " ORDER BY course_name, topic_name", tuple(params))
    return jsonify({"topics": rows})


@study_bp.get("/progress/weak-topics")
@token_required
def weak_topics():
    limit = as_int(request.args.get("limit", "5"))
    if limit is None or not 1 <= limit <= 50:
        return error("limit must be between 1 and 50", 400)
    sets = call_proc("CALL get_weak_topics(%s, %s)", (g.user["user_id"], limit))
    return jsonify({"weak_topics": sets[0] if sets else []})


@study_bp.get("/progress/readiness/<int:exam_id>")
@token_required
def readiness(exam_id):
    try:
        sets = call_proc("CALL calculate_readiness(%s, %s)", (g.user["user_id"], exam_id))
    except mysql_errors.DatabaseError as exc:
        problem = proc_error(exc)
        if problem:
            return error(*problem)
        raise
    return jsonify({"readiness": first_row(sets)})


@study_bp.get("/progress/streak")
@token_required
def streak():
    sets = call_proc("CALL get_study_streak(%s)", (g.user["user_id"],))
    return jsonify({"streak": first_row(sets)})


@study_bp.get("/progress/weekly-hours")
@token_required
def weekly_hours():
    rows = fetch_all(
        "SELECT week_start, sessions, total_minutes, study_hours "
        "FROM v_weekly_study_hours WHERE user_id = %s "
        "ORDER BY week_start DESC LIMIT 12",
        (g.user["user_id"],),
    )
    return jsonify({"weekly_hours": list(reversed(rows))})


# --------------------------------------------------------------- dashboard
@study_bp.get("/dashboard")
@token_required
def dashboard():
    """Everything the dashboard page needs in one request."""
    uid = g.user["user_id"]
    next_exam = fetch_one(
        "SELECT exam_id, course_id, course_name, exam_type, exam_date, days_remaining "
        "FROM v_upcoming_exams WHERE user_id = %s ORDER BY exam_date LIMIT 1",
        (uid,),
    )
    exam_readiness = None
    if next_exam:
        exam_readiness = first_row(
            call_proc("CALL calculate_readiness(%s, %s)", (uid, next_exam["exam_id"]))
        )
    weekly = fetch_all(
        "SELECT week_start, sessions, total_minutes, study_hours "
        "FROM v_weekly_study_hours WHERE user_id = %s ORDER BY week_start DESC LIMIT 8",
        (uid,),
    )
    today_plan = fetch_all(
        "SELECT rp.plan_id, rp.exam_id, t.topic_name, rp.planned_minutes, rp.status "
        "FROM revision_plan rp JOIN topics t ON t.topic_id = rp.topic_id "
        "WHERE rp.user_id = %s AND rp.plan_date = CURDATE() "
        "ORDER BY rp.planned_minutes DESC, t.topic_name",
        (uid,),
    )
    unread = fetch_one(
        "SELECT COUNT(*) AS n FROM notifications WHERE user_id = %s AND is_read = 0",
        (uid,),
    )
    return jsonify({
        "user": {"full_name": g.user["full_name"]},
        "streak": first_row(call_proc("CALL get_study_streak(%s)", (uid,))),
        "next_exam": next_exam,
        "readiness": exam_readiness,
        "weak_topics": (call_proc("CALL get_weak_topics(%s, %s)", (uid, 3)) or [[]])[0],
        "weekly_hours": list(reversed(weekly)),
        "today_plan": today_plan,
        "unread_notifications": unread["n"],
    })
