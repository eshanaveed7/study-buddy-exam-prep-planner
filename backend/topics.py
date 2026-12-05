"""Topics inside a course: list (with quiz statistics), create, edit, delete (soft)."""
from flask import Blueprint, g, jsonify, request
from mysql.connector import errors as mysql_errors

from auth import error, token_required
from courses import own_course
from db import execute, fetch_all, fetch_one
from helpers import as_int, clean_text

topics_bp = Blueprint("topics", __name__, url_prefix="/api")

TOPIC_VIEW_SQL = (
    "SELECT topic_id, course_id, topic_name, difficulty, avg_score, "
    "       attempts_count, last_studied, status "
    "FROM v_topic_performance WHERE user_id = %s AND topic_id = %s"
)


def own_topic(topic_id):
    """The topic with its statistics, only if it belongs to the logged-in student."""
    return fetch_one(TOPIC_VIEW_SQL, (g.user["user_id"], topic_id))


@topics_bp.get("/courses/<int:course_id>/topics")
@token_required
def list_topics(course_id):
    if own_course(course_id) is None:
        return error("Course not found", 404)
    rows = fetch_all(
        "SELECT topic_id, course_id, topic_name, difficulty, avg_score, "
        "       attempts_count, last_studied, status "
        "FROM v_topic_performance WHERE user_id = %s AND course_id = %s "
        "ORDER BY topic_name",
        (g.user["user_id"], course_id),
    )
    return jsonify({"topics": rows})


@topics_bp.post("/courses/<int:course_id>/topics")
@token_required
def create_topic(course_id):
    if own_course(course_id) is None:
        return error("Course not found", 404)
    body = request.get_json(silent=True) or {}
    name = clean_text(body.get("topic_name"), 150)
    if name is None:
        return error("topic_name is required (max 150 characters)", 400)
    difficulty = 2
    if "difficulty" in body:
        difficulty = as_int(body["difficulty"])
        if difficulty not in (1, 2, 3):
            return error("difficulty must be 1 (easy), 2 (medium) or 3 (hard)", 400)

    existing = fetch_one(
        "SELECT topic_id, is_deleted FROM topics WHERE course_id = %s AND topic_name = %s",
        (course_id, name),
    )
    if existing and not existing["is_deleted"]:
        return error("This course already has a topic with this name", 409)
    if existing:  # a deleted topic with the same name: bring it back
        execute(
            "UPDATE topics SET is_deleted = 0, difficulty = %s WHERE topic_id = %s",
            (difficulty, existing["topic_id"]),
        )
        return jsonify({"topic": own_topic(existing["topic_id"]), "restored": True}), 201

    try:
        topic_id, _ = execute(
            "INSERT INTO topics (course_id, topic_name, difficulty) VALUES (%s, %s, %s)",
            (course_id, name, difficulty),
        )
    except mysql_errors.IntegrityError as exc:
        if exc.errno == 1062:
            return error("This course already has a topic with this name", 409)
        raise
    return jsonify({"topic": own_topic(topic_id), "restored": False}), 201


@topics_bp.put("/topics/<int:topic_id>")
@token_required
def update_topic(topic_id):
    topic = own_topic(topic_id)
    if topic is None:
        return error("Topic not found", 404)
    body = request.get_json(silent=True) or {}
    changes, values = [], []

    if "topic_name" in body:
        name = clean_text(body["topic_name"], 150)
        if name is None:
            return error("topic_name must be 1-150 characters", 400)
        changes.append("topic_name = %s")
        values.append(name)
    if "difficulty" in body:
        difficulty = as_int(body["difficulty"])
        if difficulty not in (1, 2, 3):
            return error("difficulty must be 1 (easy), 2 (medium) or 3 (hard)", 400)
        changes.append("difficulty = %s")
        values.append(difficulty)
    if not changes:
        return error("Nothing to update", 400)

    try:
        execute(
            "UPDATE topics SET " + ", ".join(changes) + " WHERE topic_id = %s",
            (*values, topic_id),
        )
    except mysql_errors.IntegrityError as exc:
        if exc.errno == 1062:
            return error("This course already has a topic with this name", 409)
        raise
    return jsonify({"topic": own_topic(topic_id)})


@topics_bp.delete("/topics/<int:topic_id>")
@token_required
def delete_topic(topic_id):
    if own_topic(topic_id) is None:
        return error("Topic not found", 404)
    execute("UPDATE topics SET is_deleted = 1 WHERE topic_id = %s", (topic_id,))
    return jsonify({"message": "Topic deleted"})
