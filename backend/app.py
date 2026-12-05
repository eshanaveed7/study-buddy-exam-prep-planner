
"""Study Buddy backend: run with python app.py."""

from datetime import date, datetime
from decimal import Decimal

from flask import Flask, jsonify
from flask.json.provider import DefaultJSONProvider
from flask_cors import CORS

from auth import auth_bp
from config import Config
from courses import courses_bp
from db import fetch_one
from admin import admin_bp
from exams import exams_bp
from notifications import notifications_bp
from plan import plan_bp
from quiz import quiz_bp
from reports import reports_bp
from study import study_bp
from topics import topics_bp


def _json_default(value):
    """Convert dates and decimals into JSON-compatible values."""
    if isinstance(value, (datetime, date)):
        return value.isoformat()

    if isinstance(value, Decimal):
        return float(value)

    return DefaultJSONProvider.default(value)


class AppJSONProvider(DefaultJSONProvider):
    default = staticmethod(_json_default)


def create_app():

    # Validate JWT configuration
    if not Config.JWT_SECRET:
        raise RuntimeError(
            "JWT_SECRET is empty. Copy .env.example to .env "
            "and set JWT_SECRET (see the comment inside the file)."
        )

    # Initialize Flask application
    app = Flask(__name__)
    app.json = AppJSONProvider(app)

    # Configure CORS
    CORS(app, origins=[Config.FRONTEND_ORIGIN])

    # Register application blueprints
    app.register_blueprint(auth_bp)
    app.register_blueprint(courses_bp)
    app.register_blueprint(topics_bp)
    app.register_blueprint(exams_bp)
    app.register_blueprint(quiz_bp)
    app.register_blueprint(study_bp)
    app.register_blueprint(plan_bp)
    app.register_blueprint(notifications_bp)
    app.register_blueprint(reports_bp)
    app.register_blueprint(admin_bp)

    # Database health check
    @app.get("/api/health")
    def health():
        """Check database connectivity without exposing credentials."""

        status = {}

        for role in ("student", "admin"):
            try:
                fetch_one("SELECT 1 AS connected", role=role)

                status[role] = {
                    "ok": True
                }

            except Exception:
                app.logger.exception(
                    "Database health check failed for %s role", role
                )

                status[role] = {
                    "ok": False,
                    "error": "Database connection failed"
                }

        ok = all(item["ok"] for item in status.values())

        return jsonify({
            "status": "ok" if ok else "problem",
            "database": status
        }), (200 if ok else 500)

    # Error handlers
    @app.errorhandler(404)
    def not_found(_):
        return jsonify({"error": "Not found"}), 404

    @app.errorhandler(405)
    def not_allowed(_):
        return jsonify({"error": "Method not allowed"}), 405

    @app.errorhandler(500)
    def server_error(_):
        return jsonify({"error": "Server error"}), 500

    return app


app = create_app()


if __name__ == "__main__":
    app.run(
        host="127.0.0.1",
        port=5000,
        debug=False
    )
