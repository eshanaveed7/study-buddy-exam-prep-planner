"""Notifications created by the triggers and the daily reminder event."""
from flask import Blueprint, g, jsonify, request

from auth import error, token_required
from db import execute, fetch_all, fetch_one
from helpers import as_int

notifications_bp = Blueprint("notifications", __name__, url_prefix="/api/notifications")


def _own(notification_id):
    return fetch_one(
        "SELECT notification_id FROM notifications "
        "WHERE notification_id = %s AND user_id = %s",
        (notification_id, g.user["user_id"]),
    )


@notifications_bp.get("")
@token_required
def list_notifications():
    """Newest first. Add ?unread=1 for unread only."""
    limit = as_int(request.args.get("limit", "50"))
    if limit is None or not 1 <= limit <= 200:
        return error("limit must be between 1 and 200", 400)
    sql = (
        "SELECT notification_id, message, type, is_read, created_at "
        "FROM notifications WHERE user_id = %s"
    )
    if request.args.get("unread") == "1":
        sql += " AND is_read = 0"
    rows = fetch_all(
        sql + " ORDER BY created_at DESC, notification_id DESC LIMIT %s",
        (g.user["user_id"], limit),
    )
    unread = fetch_one(
        "SELECT COUNT(*) AS n FROM notifications WHERE user_id = %s AND is_read = 0",
        (g.user["user_id"],),
    )
    return jsonify({"notifications": rows, "unread_count": unread["n"]})


@notifications_bp.put("/read-all")
@token_required
def read_all():
    _, changed = execute(
        "UPDATE notifications SET is_read = 1 WHERE user_id = %s AND is_read = 0",
        (g.user["user_id"],),
    )
    return jsonify({"marked_read": changed})


@notifications_bp.put("/<int:notification_id>/read")
@token_required
def mark_read(notification_id):
    if _own(notification_id) is None:
        return error("Notification not found", 404)
    execute(
        "UPDATE notifications SET is_read = 1 WHERE notification_id = %s AND user_id = %s",
        (notification_id, g.user["user_id"]),
    )
    return jsonify({"message": "Marked as read"})


@notifications_bp.delete("/<int:notification_id>")
@token_required
def delete_notification(notification_id):
    if _own(notification_id) is None:
        return error("Notification not found", 404)
    execute(
        "DELETE FROM notifications WHERE notification_id = %s AND user_id = %s",
        (notification_id, g.user["user_id"]),
    )
    return jsonify({"message": "Notification deleted"})
