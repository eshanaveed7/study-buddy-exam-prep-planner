"""Register, login, current user and profile update."""
import re
from datetime import datetime, timedelta, timezone
from functools import wraps

import bcrypt
import jwt
from flask import Blueprint, g, jsonify, request
from mysql.connector import errors as mysql_errors

from config import Config
from db import execute, fetch_one

auth_bp = Blueprint("auth", __name__, url_prefix="/api/auth")

EMAIL_RE = re.compile(r"^[^@\s]+@[^@\s]+\.[^@\s]+$")


def error(message, status):
    return jsonify({"error": message}), status


def hash_password(password):
    return bcrypt.hashpw(password.encode("utf-8"), bcrypt.gensalt()).decode("utf-8")


def check_password(password, stored_hash):
    try:
        return bcrypt.checkpw(password.encode("utf-8"), stored_hash.encode("utf-8"))
    except ValueError:
        return False


def password_problem(password):
    """Return a message if the password is not acceptable, otherwise None."""
    if not isinstance(password, str) or len(password) < 8:
        return "Password must be at least 8 characters"
    if len(password.encode("utf-8")) > 72:  # bcrypt only uses the first 72 bytes
        return "Password must be at most 72 bytes"
    return None


def make_token(user):
    now = datetime.now(timezone.utc)
    payload = {
        "uid": user["user_id"],
        "iat": now,
        "exp": now + timedelta(hours=Config.JWT_EXPIRE_HOURS),
    }
    return jwt.encode(payload, Config.JWT_SECRET, algorithm="HS256")


def public_user(row):
    return {
        "user_id": row["user_id"],
        "full_name": row["full_name"],
        "email": row["email"],
        "role": row["role"],
    }


def token_required(view):
    """Protect a route: needs 'Authorization: Bearer <token>'.
    The user (and role) is re-read from the database on every request."""

    @wraps(view)
    def wrapper(*args, **kwargs):
        header = request.headers.get("Authorization", "")
        if not header.startswith("Bearer "):
            return error("Missing token", 401)
        try:
            data = jwt.decode(header[7:], Config.JWT_SECRET, algorithms=["HS256"])
        except jwt.ExpiredSignatureError:
            return error("Token expired, please log in again", 401)
        except jwt.InvalidTokenError:
            return error("Invalid token", 401)
        user = fetch_one(
            "SELECT user_id, full_name, email, role FROM users WHERE user_id = %s",
            (data.get("uid"),),
        )
        if user is None:
            return error("User no longer exists", 401)
        g.user = user
        return view(*args, **kwargs)

    return wrapper


def admin_required(view):
    """Protect an admin-only route (used in a later step)."""

    @wraps(view)
    @token_required
    def wrapper(*args, **kwargs):
        if g.user["role"] != "admin":
            return error("Admin access required", 403)
        return view(*args, **kwargs)

    return wrapper


@auth_bp.post("/register")
def register():
    body = request.get_json(silent=True) or {}
    full_name = str(body.get("full_name", "")).strip()
    email = str(body.get("email", "")).strip().lower()
    password = body.get("password", "")

    if not full_name or len(full_name) > 100:
        return error("Full name is required (max 100 characters)", 400)
    if not EMAIL_RE.match(email) or len(email) > 150:
        return error("A valid email is required", 400)
    problem = password_problem(password)
    if problem:
        return error(problem, 400)

    try:
        user_id, _ = execute(
            "INSERT INTO users (full_name, email, password_hash) VALUES (%s, %s, %s)",
            (full_name, email, hash_password(password)),
        )
    except mysql_errors.IntegrityError as exc:
        if exc.errno == 1062:  # duplicate email
            return error("This email is already registered", 409)
        raise

    user = fetch_one(
        "SELECT user_id, full_name, email, role FROM users WHERE user_id = %s",
        (user_id,),
    )
    return jsonify({"user": public_user(user), "token": make_token(user)}), 201


@auth_bp.post("/login")
def login():
    body = request.get_json(silent=True) or {}
    email = str(body.get("email", "")).strip().lower()
    password = body.get("password", "")

    row = fetch_one(
        "SELECT user_id, full_name, email, role, password_hash "
        "FROM users WHERE email = %s",
        (email,),
    )
    # Same message for "no such email" and "wrong password"
    if row is None or not isinstance(password, str) or not check_password(
        password, row["password_hash"]
    ):
        return error("Invalid email or password", 401)

    return jsonify({"user": public_user(row), "token": make_token(row)})


@auth_bp.get("/me")
@token_required
def me():
    return jsonify({"user": public_user(g.user)})


@auth_bp.put("/me")
@token_required
def update_profile():
    """Change the name and/or the password. A new password needs the current one."""
    body = request.get_json(silent=True) or {}
    changed = False

    if "full_name" in body:
        full_name = str(body["full_name"]).strip()
        if not full_name or len(full_name) > 100:
            return error("Full name is required (max 100 characters)", 400)
        execute(
            "UPDATE users SET full_name = %s WHERE user_id = %s",
            (full_name, g.user["user_id"]),
        )
        changed = True

    if "new_password" in body:
        problem = password_problem(body["new_password"])
        if problem:
            return error(problem, 400)
        row = fetch_one(
            "SELECT password_hash FROM users WHERE user_id = %s",
            (g.user["user_id"],),
        )
        current = body.get("current_password", "")
        if not isinstance(current, str) or not check_password(
            current, row["password_hash"]
        ):
            return error("Current password is incorrect", 400)
        execute(
            "UPDATE users SET password_hash = %s WHERE user_id = %s",
            (hash_password(body["new_password"]), g.user["user_id"]),
        )
        changed = True

    if not changed:
        return error("Nothing to update", 400)

    user = fetch_one(
        "SELECT user_id, full_name, email, role FROM users WHERE user_id = %s",
        (g.user["user_id"],),
    )
    return jsonify({"user": public_user(user)})
