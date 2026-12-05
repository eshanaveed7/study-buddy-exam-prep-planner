"""Quizzes: get questions, submit answers (one database transaction), review, history,
CSV export and bookmarks."""
import csv
import io
import json

from flask import Blueprint, Response, g, jsonify, request
from mysql.connector import errors as mysql_errors

from auth import error, token_required
from db import call_proc, execute, fetch_all, fetch_one
from helpers import as_int, first_row, proc_error
from topics import own_topic

quiz_bp = Blueprint("quiz", __name__, url_prefix="/api")

LETTERS = ("A", "B", "C", "D")


@quiz_bp.get("/topics/<int:topic_id>/quiz")
@token_required
def get_quiz(topic_id):
    """Random questions of a topic. The correct answers are NOT sent."""
    if own_topic(topic_id) is None:
        return error("Topic not found", 404)
    limit = as_int(request.args.get("limit", "10"))
    if limit is None or not 1 <= limit <= 50:
        return error("limit must be between 1 and 50", 400)
    rows = fetch_all(
        "SELECT question_id, question_text, option_a, option_b, option_c, option_d "
        "FROM questions WHERE topic_id = %s ORDER BY RAND() LIMIT %s",
        (topic_id, limit),
    )
    if not rows:
        return error("This topic has no questions yet", 404)
    return jsonify({"topic_id": topic_id, "questions": rows})


@quiz_bp.post("/topics/<int:topic_id>/quiz")
@token_required
def submit_quiz(topic_id):
    """Body: {"answers": [{"question_id": 10, "selected": "B"}, ...]}.
    Saved by the stored procedure save_quiz_attempt (COMMIT or ROLLBACK)."""
    if own_topic(topic_id) is None:
        return error("Topic not found", 404)
    body = request.get_json(silent=True) or {}
    answers = body.get("answers")
    if not isinstance(answers, list) or not 1 <= len(answers) <= 100:
        return error("answers must be a list of 1 to 100 items", 400)

    cleaned, seen = [], set()
    for item in answers:
        if not isinstance(item, dict):
            return error("Each answer must be an object", 400)
        question_id = as_int(item.get("question_id"))
        if question_id is None or question_id in seen:
            return error("Each answer needs a different, valid question_id", 400)
        selected = item.get("selected")
        if selected is not None:
            if not isinstance(selected, str) or selected.strip().upper() not in LETTERS:
                return error("selected must be A, B, C, D or null", 400)
            selected = selected.strip().upper()
        seen.add(question_id)
        cleaned.append({"question_id": question_id, "selected": selected})

    try:
        result_sets = call_proc(
            "CALL save_quiz_attempt(%s, %s, %s)",
            (g.user["user_id"], topic_id, json.dumps(cleaned)),
        )
    except mysql_errors.DatabaseError as exc:
        problem = proc_error(exc)
        if problem:
            return error(*problem)
        raise
    return jsonify({"result": first_row(result_sets)}), 201


ATTEMPTS_SQL = (
    "SELECT a.attempt_id, a.topic_id, t.topic_name, c.course_name, a.score, a.attempted_at "
    "FROM quiz_attempts a "
    "JOIN topics t  ON t.topic_id  = a.topic_id "
    "JOIN courses c ON c.course_id = t.course_id "
    "WHERE a.user_id = %s ORDER BY a.attempted_at DESC, a.attempt_id DESC"
)


@quiz_bp.get("/quiz/attempts")
@token_required
def list_attempts():
    limit = as_int(request.args.get("limit", "20"))
    if limit is None or not 1 <= limit <= 200:
        return error("limit must be between 1 and 200", 400)
    rows = fetch_all(ATTEMPTS_SQL + " LIMIT %s", (g.user["user_id"], limit))
    return jsonify({"attempts": rows})


def _csv_safe(value):
    """Stop spreadsheet programs from running text that starts like a formula."""
    text = "" if value is None else str(value)
    return "'" + text if text[:1] in ("=", "+", "-", "@") else text


@quiz_bp.get("/quiz/attempts/export.csv")
@token_required
def export_attempts():
    rows = fetch_all(ATTEMPTS_SQL, (g.user["user_id"],))
    buffer = io.StringIO()
    writer = csv.writer(buffer)
    writer.writerow(["attempt_id", "course", "topic", "score", "attempted_at"])
    for row in rows:
        writer.writerow([
            row["attempt_id"], _csv_safe(row["course_name"]), _csv_safe(row["topic_name"]),
            row["score"], row["attempted_at"],
        ])
    return Response(
        buffer.getvalue(),
        mimetype="text/csv",
        headers={"Content-Disposition": "attachment; filename=quiz_history.csv"},
    )


@quiz_bp.get("/quiz/attempts/<int:attempt_id>")
@token_required
def review_attempt(attempt_id):
    """Answer review: your answer, the correct answer and whether you were right."""
    attempt = fetch_one(
        "SELECT a.attempt_id, a.topic_id, t.topic_name, a.score, a.attempted_at "
        "FROM quiz_attempts a JOIN topics t ON t.topic_id = a.topic_id "
        "WHERE a.attempt_id = %s AND a.user_id = %s",
        (attempt_id, g.user["user_id"]),
    )
    if attempt is None:
        return error("Attempt not found", 404)
    answers = fetch_all(
        "SELECT qa.question_id, q.question_text, q.option_a, q.option_b, q.option_c, "
        "       q.option_d, qa.selected_option, q.correct_option, qa.is_correct "
        "FROM quiz_answers qa JOIN questions q ON q.question_id = qa.question_id "
        "WHERE qa.attempt_id = %s ORDER BY qa.answer_id",
        (attempt_id,),
    )
    return jsonify({"attempt": attempt, "answers": answers})


# ---------------------------------------------------------------- bookmarks
def _own_question(question_id):
    """A question that belongs to one of the student's own topics."""
    return fetch_one(
        "SELECT q.question_id FROM questions q "
        "JOIN topics t  ON t.topic_id  = q.topic_id "
        "JOIN courses c ON c.course_id = t.course_id "
        "WHERE q.question_id = %s AND c.user_id = %s",
        (question_id, g.user["user_id"]),
    )


@quiz_bp.get("/bookmarks")
@token_required
def list_bookmarks():
    """Bookmarked questions, shown as flashcards (with the correct answer)."""
    rows = fetch_all(
        "SELECT q.question_id, t.topic_name, q.question_text, q.option_a, q.option_b, "
        "       q.option_c, q.option_d, q.correct_option "
        "FROM bookmarks b "
        "JOIN questions q ON q.question_id = b.question_id "
        "JOIN topics t    ON t.topic_id    = q.topic_id "
        "WHERE b.user_id = %s ORDER BY t.topic_name, q.question_id",
        (g.user["user_id"],),
    )
    return jsonify({"bookmarks": rows})


@quiz_bp.post("/questions/<int:question_id>/bookmark")
@token_required
def add_bookmark(question_id):
    if _own_question(question_id) is None:
        return error("Question not found", 404)
    execute(
        "INSERT IGNORE INTO bookmarks (user_id, question_id) VALUES (%s, %s)",
        (g.user["user_id"], question_id),
    )
    return jsonify({"message": "Bookmarked"}), 201


@quiz_bp.delete("/questions/<int:question_id>/bookmark")
@token_required
def remove_bookmark(question_id):
    execute(
        "DELETE FROM bookmarks WHERE user_id = %s AND question_id = %s",
        (g.user["user_id"], question_id),
    )
    return jsonify({"message": "Bookmark removed"})
