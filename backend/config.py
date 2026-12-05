"""Settings read from the .env file."""
import os
from dotenv import load_dotenv

load_dotenv()


class Config:
    DB_HOST = os.getenv("DB_HOST", "127.0.0.1")
    DB_PORT = int(os.getenv("DB_PORT", "3306"))
    DB_NAME = os.getenv("DB_NAME", "study_buddy")

    DB_STUDENT_USER = os.getenv("DB_STUDENT_USER", "studybuddy_student")
    DB_STUDENT_PASSWORD = os.getenv("DB_STUDENT_PASSWORD", "")
    DB_ADMIN_USER = os.getenv("DB_ADMIN_USER", "studybuddy_admin")
    DB_ADMIN_PASSWORD = os.getenv("DB_ADMIN_PASSWORD", "")

    JWT_SECRET = os.getenv("JWT_SECRET", "")
    JWT_EXPIRE_HOURS = int(os.getenv("JWT_EXPIRE_HOURS", "8"))

    FRONTEND_ORIGIN = os.getenv("FRONTEND_ORIGIN", "http://localhost:5173")
