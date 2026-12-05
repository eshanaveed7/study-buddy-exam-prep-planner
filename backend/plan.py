"""Revision plan: generate (stored procedure), view and mark days done."""
from flask import Blueprint, g, jsonify, request
from mysql.connector import errors as mysql_errors

from auth import error, token_required
from db import call_proc, execute, fetch_all, fetch_one
from exams import own_exam
from helpers import as_int, proc_error

plan_bp = Blueprint("plan", __name__, url_prefix="/api")

STATUSES = ("pending", "done", "skipped")


def _plan_rows(user_id, exam_id):
    return fetch_all(
        "SELECT rp.plan_id, rp.plan_date, rp.topic_id, t.topic_name, "
        "       rp.planned_minutes, rp.status "
        "FROM revision_plan rp JOIN topics t ON t.topic_id = rp.topic_id "
        "WHERE rp.user_id = %s AND rp.exam_id = %s "
        "ORDER BY rp.plan_date, rp.planned_minutes DESC, t.topic_name",
        (user_id, exam_id),
    )


def _plan_response(rows):
    days = {row["plan_date"] for row in rows}
    return {
        "plan": rows,
        "summary": {
            "days": len(days),
            "total_minutes": sum(row["planned_minutes"] for row in rows),
            "done_minutes": sum(r["planned_minutes"] for r in rows if r["status"] == "done"),
        },
    }


@plan_bp.post("/exams/<int:exam_id>/revision-plan")
@token_required
def generate_plan(exam_id):
    """Body (optional): {"daily_minutes": 120}. Replaces the pending rows of this exam."""
    body = request.get_json(silent=True) or {}
    minutes = 120
    if "daily_minutes" in body:
        minutes = as_int(body["daily_minutes"])
        if minutes is None or not 30 <= minutes <= 600:
            return error("daily_minutes must be between 30 and 600", 400)
    try:
        call_proc(
            "CALL generate_revision_plan(%s, %s, %s)",
            (g.user["user_id"], exam_id, minutes),
        )
    except mysql_errors.DatabaseError as exc:
        problem = proc_error(exc)
        if problem:
            return error(*problem)
        raise
    return jsonify(_plan_response(_plan_rows(g.user["user_id"], exam_id))), 201


@plan_bp.get("/exams/<int:exam_id>/revision-plan")
@token_required
def get_plan(exam_id):
    if own_exam(exam_id) is None:
        return error("Exam not found", 404)
    return jsonify(_plan_response(_plan_rows(g.user["user_id"], exam_id)))


@plan_bp.put("/revision-plan/<int:plan_id>")
@token_required
def update_plan_item(plan_id):
    """Body: {"status": "pending" | "done" | "skipped"}."""
    body = request.get_json(silent=True) or {}
    status = body.get("status")
    if status not in STATUSES:
        return error("status must be pending, done or skipped", 400)
    row = fetch_one(
        "SELECT plan_id FROM revision_plan WHERE plan_id = %s AND user_id = %s",
        (plan_id, g.user["user_id"]),
    )
    if row is None:
        return error("Plan item not found", 404)
    execute(
        "UPDATE revision_plan SET status = %s WHERE plan_id = %s AND user_id = %s",
        (status, plan_id, g.user["user_id"]),
    )
    item = fetch_one(
        "SELECT rp.plan_id, rp.plan_date, rp.topic_id, t.topic_name, "
        "       rp.planned_minutes, rp.status "
        "FROM revision_plan rp JOIN topics t ON t.topic_id = rp.topic_id "
        "WHERE rp.plan_id = %s",
        (plan_id,),
    )
    return jsonify({"item": item})
