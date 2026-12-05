"""Student reports: per-course performance, weekly summary, most-missed questions."""
from flask import Blueprint, g, jsonify, request

from auth import error, token_required
from db import fetch_all, fetch_one
from helpers import as_int

reports_bp = Blueprint("reports", __name__, url_prefix="/api/reports")


@reports_bp.get("/courses")
@token_required
def course_performance():
    """Quiz attempts, average score and study minutes for each course."""
    rows = fetch_all(
        "SELECT c.course_id, c.course_name, "
        "       COUNT(a.attempt_id) AS quiz_attempts, "
        "       ROUND(AVG(a.score), 2) AS avg_score, "
        "       (SELECT CAST(COALESCE(SUM(s.duration_minutes), 0) AS UNSIGNED) "
        "          FROM study_sessions s JOIN topics t2 ON t2.topic_id = s.topic_id "
        "         WHERE t2.course_id = c.course_id AND s.user_id = c.user_id) AS study_minutes "
        "FROM courses c "
        "LEFT JOIN topics t ON t.course_id = c.course_id AND t.is_deleted = 0 "
        "LEFT JOIN quiz_attempts a ON a.topic_id = t.topic_id AND a.user_id = c.user_id "
        "WHERE c.user_id = %s AND c.is_deleted = 0 "
        "GROUP BY c.course_id, c.course_name, c.user_id ORDER BY c.course_name",
        (g.user["user_id"],),
    )
    return jsonify({"courses": rows})


@reports_bp.get("/weekly-summary")
@token_required
def weekly_summary():
    """The last 7 days (today included): study time, quizzes and a per-day list."""
    uid = g.user["user_id"]
    study = fetch_one(
        "SELECT CAST(COALESCE(SUM(duration_minutes), 0) AS UNSIGNED) AS study_minutes, "
        "       COUNT(*) AS sessions, COUNT(DISTINCT session_date) AS days_studied "
        "FROM study_sessions WHERE user_id = %s "
        "AND session_date >= DATE_SUB(CURDATE(), INTERVAL 6 DAY)",
        (uid,),
    )
    quizzes = fetch_one(
        "SELECT COUNT(*) AS quizzes_taken, ROUND(AVG(score), 2) AS avg_score "
        "FROM quiz_attempts WHERE user_id = %s "
        "AND attempted_at >= DATE_SUB(CURDATE(), INTERVAL 6 DAY)",
        (uid,),
    )
    per_day = fetch_all(
        "SELECT session_date, CAST(SUM(duration_minutes) AS UNSIGNED) AS minutes "
        "FROM study_sessions WHERE user_id = %s "
        "AND session_date >= DATE_SUB(CURDATE(), INTERVAL 6 DAY) "
        "GROUP BY session_date ORDER BY session_date",
        (uid,),
    )
    return jsonify({"summary": {**study, **quizzes, "per_day": per_day}})


@reports_bp.get("/most-missed")
@token_required
def most_missed():
    """Your own most-missed questions, with the correct answer for revision."""
    limit = as_int(request.args.get("limit", "10"))
    if limit is None or not 1 <= limit <= 100:
        return error("limit must be between 1 and 100", 400)
    rows = fetch_all(
        "SELECT q.question_id, t.topic_name, q.question_text, q.correct_option, "
        "       COUNT(*) AS times_answered, "
        "       CAST(SUM(qa.is_correct = 0) AS UNSIGNED) AS times_wrong, "
        "       ROUND(100 * SUM(qa.is_correct = 0) / COUNT(*), 1) AS miss_rate "
        "FROM quiz_answers qa "
        "JOIN quiz_attempts a ON a.attempt_id = qa.attempt_id "
        "JOIN questions q     ON q.question_id = qa.question_id "
        "JOIN topics t        ON t.topic_id    = q.topic_id "
        "WHERE a.user_id = %s "
        "GROUP BY q.question_id, t.topic_name, q.question_text, q.correct_option "
        "HAVING SUM(qa.is_correct = 0) > 0 "
        "ORDER BY miss_rate DESC, times_wrong DESC, q.question_id LIMIT %s",
        (g.user["user_id"], limit),
    )
    return jsonify({"most_missed": rows})
