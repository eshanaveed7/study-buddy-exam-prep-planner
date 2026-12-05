"""Admin routes (question bank). These use the studybuddy_admin MySQL account."""
from flask import Blueprint, g, jsonify, request

from auth import admin_required, error
from db import execute, fetch_all, fetch_one
from helpers import as_int, clean_text

admin_bp = Blueprint("admin", __name__, url_prefix="/api/admin")

QUESTION_SQL = (
    "SELECT question_id, topic_id, question_text, option_a, option_b, option_c, option_d, "
    "       correct_option FROM questions WHERE question_id = %s"
)


def _read_question(body, current=None):
    """Validate question fields. Returns (values_dict, error_message)."""
    merged = dict(current or {})
    merged.update({k: body[k] for k in
                   ("question_text", "option_a", "option_b", "option_c", "option_d",
                    "correct_option") if k in body})

    text = clean_text(merged.get("question_text"), 5000)
    if text is None:
        return None, "question_text is required (max 5000 characters)"
    options = {}
    for key in ("option_a", "option_b", "option_c", "option_d"):
        value = merged.get(key)
        if value in (None, ""):
            options[key] = None
            continue
        options[key] = clean_text(value, 255)
        if options[key] is None:
            return None, f"{key} must be at most 255 characters"
    if options["option_a"] is None or options["option_b"] is None:
        return None, "option_a and option_b are required"
    correct = str(merged.get("correct_option", "")).strip().upper()
    if correct not in ("A", "B", "C", "D"):
        return None, "correct_option must be A, B, C or D"
    if options["option_" + correct.lower()] is None:
        return None, f"correct_option is {correct} but option_{correct.lower()} is empty"
    return {"question_text": text, **options, "correct_option": correct}, None


@admin_bp.get("/questions")
@admin_required
def list_questions():
    """Optional ?topic_id=. Includes the correct answer."""
    sql = (
        "SELECT question_id, topic_id, question_text, option_a, option_b, option_c, "
        "       option_d, correct_option FROM questions"
    )
    params = ()
    if request.args.get("topic_id"):
        topic_id = as_int(request.args["topic_id"])
        if topic_id is None:
            return error("topic_id must be a number", 400)
        sql += " WHERE topic_id = %s"
        params = (topic_id,)
    return jsonify({"questions": fetch_all(sql + " ORDER BY question_id", params, role="admin")})


@admin_bp.post("/questions")
@admin_required
def create_question():
    body = request.get_json(silent=True) or {}
    topic_id = as_int(body.get("topic_id"))
    if topic_id is None or fetch_one(
        "SELECT topic_id FROM topics WHERE topic_id = %s", (topic_id,), role="admin"
    ) is None:
        return error("Topic not found", 404)
    values, problem = _read_question(body)
    if problem:
        return error(problem, 400)
    question_id, _ = execute(
        "INSERT INTO questions (topic_id, question_text, option_a, option_b, option_c, "
        "option_d, correct_option) VALUES (%s, %s, %s, %s, %s, %s, %s)",
        (topic_id, values["question_text"], values["option_a"], values["option_b"],
         values["option_c"], values["option_d"], values["correct_option"]),
        role="admin",
    )
    return jsonify({"question": fetch_one(QUESTION_SQL, (question_id,), role="admin")}), 201


@admin_bp.put("/questions/<int:question_id>")
@admin_required
def update_question(question_id):
    current = fetch_one(QUESTION_SQL, (question_id,), role="admin")
    if current is None:
        return error("Question not found", 404)
    body = request.get_json(silent=True) or {}
    values, problem = _read_question(body, current)
    if problem:
        return error(problem, 400)
    execute(
        "UPDATE questions SET question_text = %s, option_a = %s, option_b = %s, "
        "option_c = %s, option_d = %s, correct_option = %s WHERE question_id = %s",
        (values["question_text"], values["option_a"], values["option_b"], values["option_c"],
         values["option_d"], values["correct_option"], question_id),
        role="admin",
    )
    return jsonify({"question": fetch_one(QUESTION_SQL, (question_id,), role="admin")})


@admin_bp.delete("/questions/<int:question_id>")
@admin_required
def delete_question(question_id):
    if fetch_one(QUESTION_SQL, (question_id,), role="admin") is None:
        return error("Question not found", 404)
    used = fetch_one(
        "SELECT COUNT(*) AS n FROM quiz_answers WHERE question_id = %s",
        (question_id,), role="admin",
    )
    if used["n"] > 0:
        return error("This question has been answered in quizzes; edit it instead", 409)
    execute("DELETE FROM questions WHERE question_id = %s", (question_id,), role="admin")
    return jsonify({"message": "Question deleted"})


@admin_bp.get("/topics")
@admin_required
def list_topics():
    """Every active topic of every student, with the owner and the number of questions.
    Used by the admin panel to choose where to add questions."""
    rows = fetch_all(
        "SELECT t.topic_id, t.topic_name, c.course_name, u.full_name AS owner, "
        "  (SELECT COUNT(*) FROM questions q WHERE q.topic_id = t.topic_id) AS question_count "
        "FROM topics t "
        "JOIN courses c ON c.course_id = t.course_id "
        "JOIN users u   ON u.user_id   = c.user_id "
        "WHERE t.is_deleted = 0 AND c.is_deleted = 0 "
        "ORDER BY u.full_name, c.course_name, t.topic_name",
        role="admin",
    )
    return jsonify({"topics": rows})


# ------------------------------------------------------------------- users
@admin_bp.get("/users")
@admin_required
def list_users():
    """All users with simple counts. Optional ?role=student or ?role=admin."""
    sql = (
        "SELECT u.user_id, u.full_name, u.email, u.role, u.created_at, "
        "  (SELECT COUNT(*) FROM courses c "
        "    WHERE c.user_id = u.user_id AND c.is_deleted = 0) AS courses, "
        "  (SELECT COUNT(*) FROM quiz_attempts a WHERE a.user_id = u.user_id) AS quiz_attempts "
        "FROM users u"
    )
    params = ()
    role = request.args.get("role")
    if role:
        if role not in ("student", "admin"):
            return error("role must be student or admin", 400)
        sql += " WHERE u.role = %s"
        params = (role,)
    return jsonify({"users": fetch_all(sql + " ORDER BY u.user_id", params, role="admin")})


def _target_user(user_id):
    return fetch_one(
        "SELECT user_id, full_name, email, role FROM users WHERE user_id = %s",
        (user_id,), role="admin",
    )


@admin_bp.put("/users/<int:user_id>/role")
@admin_required
def change_role(user_id):
    """Body: {"role": "student" | "admin"}. You cannot change your own role."""
    body = request.get_json(silent=True) or {}
    new_role = body.get("role")
    if new_role not in ("student", "admin"):
        return error("role must be student or admin", 400)
    if user_id == g.user["user_id"]:
        return error("You cannot change your own role", 400)
    if _target_user(user_id) is None:
        return error("User not found", 404)
    execute("UPDATE users SET role = %s WHERE user_id = %s", (new_role, user_id), role="admin")
    return jsonify({"user": _target_user(user_id)})


@admin_bp.delete("/users/<int:user_id>")
@admin_required
def delete_user(user_id):
    """Deletes a student and ALL of their data. Needs ?confirm=yes.
    You cannot delete yourself or another admin (demote the admin first)."""
    if user_id == g.user["user_id"]:
        return error("You cannot delete your own account", 400)
    target = _target_user(user_id)
    if target is None:
        return error("User not found", 404)
    if target["role"] == "admin":
        return error("Change this admin to student first, then delete", 400)
    if request.args.get("confirm") != "yes":
        return error("This deletes the user and all their data. Add ?confirm=yes to confirm", 400)
    execute("DELETE FROM users WHERE user_id = %s", (user_id,), role="admin")
    return jsonify({"message": "User deleted"})


# ------------------------------------------------------ statistics and logs
@admin_bp.get("/stats")
@admin_required
def stats():
    row = fetch_one(
        "SELECT "
        " (SELECT COUNT(*) FROM users WHERE role = 'student') AS students, "
        " (SELECT COUNT(*) FROM users WHERE role = 'admin') AS admins, "
        " (SELECT COUNT(*) FROM courses WHERE is_deleted = 0) AS courses, "
        " (SELECT COUNT(*) FROM topics WHERE is_deleted = 0) AS topics, "
        " (SELECT COUNT(*) FROM questions) AS questions, "
        " (SELECT COUNT(*) FROM exams WHERE exam_date >= CURDATE()) AS upcoming_exams, "
        " (SELECT COUNT(*) FROM quiz_attempts) AS quiz_attempts, "
        " (SELECT ROUND(AVG(score), 2) FROM quiz_attempts) AS avg_quiz_score, "
        " (SELECT CAST(COALESCE(SUM(duration_minutes), 0) AS UNSIGNED) "
        "    FROM study_sessions) AS study_minutes, "
        " (SELECT COUNT(*) FROM quiz_attempts "
        "    WHERE attempted_at >= DATE_SUB(CURDATE(), INTERVAL 6 DAY)) AS quizzes_last_7_days, "
        " (SELECT COUNT(*) FROM study_sessions "
        "    WHERE session_date >= DATE_SUB(CURDATE(), INTERVAL 6 DAY)) AS sessions_last_7_days",
        role="admin",
    )
    return jsonify({"stats": row})


@admin_bp.get("/activity-log")
@admin_required
def activity_log():
    """Newest first. Optional ?limit=50 and ?user_id=2."""
    limit = as_int(request.args.get("limit", "50"))
    if limit is None or not 1 <= limit <= 500:
        return error("limit must be between 1 and 500", 400)
    sql = (
        "SELECT l.log_id, l.user_id, u.full_name, l.action, l.created_at "
        "FROM activity_log l LEFT JOIN users u ON u.user_id = l.user_id"
    )
    params = []
    if request.args.get("user_id"):
        user_id = as_int(request.args["user_id"])
        if user_id is None:
            return error("user_id must be a number", 400)
        sql += " WHERE l.user_id = %s"
        params.append(user_id)
    rows = fetch_all(
        sql + " ORDER BY l.created_at DESC, l.log_id DESC LIMIT %s",
        tuple(params + [limit]), role="admin",
    )
    return jsonify({"activity_log": rows})


@admin_bp.get("/reports/most-missed")
@admin_required
def most_missed():
    """Questions answered wrongly most often, across all students."""
    limit = as_int(request.args.get("limit", "10"))
    if limit is None or not 1 <= limit <= 100:
        return error("limit must be between 1 and 100", 400)
    rows = fetch_all(
        "SELECT q.question_id, t.topic_name, q.question_text, "
        "       COUNT(*) AS times_answered, "
        "       CAST(SUM(qa.is_correct = 0) AS UNSIGNED) AS times_wrong, "
        "       ROUND(100 * SUM(qa.is_correct = 0) / COUNT(*), 1) AS miss_rate "
        "FROM quiz_answers qa "
        "JOIN questions q ON q.question_id = qa.question_id "
        "JOIN topics t    ON t.topic_id    = q.topic_id "
        "GROUP BY q.question_id, t.topic_name, q.question_text "
        "HAVING SUM(qa.is_correct = 0) > 0 "
        "ORDER BY miss_rate DESC, times_wrong DESC, q.question_id LIMIT %s",
        (limit,), role="admin",
    )
    return jsonify({"most_missed": rows})
