
# Study Buddy — Backend

The REST API backend for Study Buddy, an exam preparation
and study management platform built using Python, Flask
and MySQL.

## Technology Stack

- Python
- Flask
- MySQL
- MySQL Connector/Python
- JWT Authentication
- Bcrypt Password Hashing
- Flask-CORS
- Python-dotenv

## Features

- User registration and authentication
- Role-based access control
- Course and topic management
- Exam scheduling
- Quiz generation and assessment
- Flashcards and bookmarks
- Study session tracking
- Exam readiness calculation
- Weak topic identification
- Personalized revision planning
- Automated notifications
- Student performance reports
- Admin dashboard and user management
- Question bank management
- CSV export

## Project Structure

| File | Responsibility |
|---|---|
| app.py | Flask application and route registration |
| config.py | Environment configuration |
| db.py | Database connections and query execution |
| auth.py | Authentication and authorization |
| helpers.py | Input validation |
| courses.py | Course management |
| topics.py | Topic management |
| exams.py | Exam scheduling |
| quiz.py | Quiz engine and bookmarks |
| study.py | Study tracking and progress |
| plan.py | Revision planning |
| notifications.py | Notification management |
| reports.py | Student analytics and reports |
| admin.py | Administrative operations |
| requirements.txt | Python dependencies |

## Prerequisites

- Python 3
- MySQL 8.0.16 or newer
- MySQL Workbench (optional)
- Installed Study Buddy database

Refer to `../database/README.md` for database setup.

Configure strong database passwords before running the
database installation script.

WARNING: The database installer resets existing data.
Use it only for a fresh installation or intentional reset.

## Installation (Windows CMD)

Navigate to the backend directory:

```bash
cd backend
```

Create a virtual environment:

```bash
python -m venv venv
```

Activate the environment:

```bash
venv\Scripts\activate
```

Install dependencies:

```bash
pip install -r requirements.txt
```

Create the environment configuration file:

```bash
copy .env.example .env
```

Generate a JWT secret:

```bash
python -c "import secrets; print(secrets.token_hex(32))"
```

Open `.env` and configure the database credentials and
JWT secret.

Never commit the actual `.env` file to GitHub.

## Running the Backend

```bash
python app.py
```

The development server runs at:

http://127.0.0.1:5000

## Health Check

Open:

http://127.0.0.1:5000/api/health

Expected response:

```json
{
  "database": {
    "admin": {
      "ok": true
    },
    "student": {
      "ok": true
    }
  },
  "status": "ok"
}
```

## API Overview

| Endpoint | Purpose |
|---|---|
| /api/auth | Authentication and profiles |
| /api/courses | Course management |
| /api/topics | Topic management and quizzes |
| /api/exams | Exam management |
| /api/quiz/attempts | Quiz history and export |
| /api/bookmarks | Flashcards |
| /api/study-sessions | Study tracking |
| /api/progress | Performance analytics |
| /api/dashboard | Student dashboard |
| /api/revision-plan | Revision plan updates |
| /api/notifications | Notifications |
| /api/reports | Student reports |
| /api/admin | Administrative operations |
| /api/health | Database connectivity check |

Protected endpoints require an authorization header:

```
Authorization: Bearer YOUR_TOKEN
```

Admin endpoints require an authenticated admin account.

## Security Features

- Bcrypt password hashing
- JWT-based authentication
- Token expiration
- Role-based authorization
- Parameterized database query support
- Separate student and admin database accounts
- Environment-based credential management
- Restricted CORS origin
- Input validation
- Generic API error responses

## Database Integration

The backend integrates MySQL features including:

- Relational tables and foreign keys
- Views
- Triggers
- Stored procedures
- Transactions and rollback
- Scheduled events
- Database roles and privileges
- Connection pooling

## Automated Testing

The project includes three API integration test scripts:

```bash
python test_api.py
python test_stage3.py
python test_stage4.py
```

Start the backend before running the tests.

Run tests only against a dedicated test database containing
the expected demonstration data.

Tests create and modify database records. Some temporary
records may remain after execution.

## Limitations

This application is intended for academic and portfolio
demonstration.

Additional security hardening, rate limiting, production
server configuration and deployment testing are required
before production use.

## Application Screenshots

### Login Page
![Login Page](screenshots/login.png)

### Student Dashboard
![Student Dashboard](screenshots/student-dashboard.png)

### Courses and Topics
![Courses and Topics](screenshots/courses.png)

### Exam Calendar
![Exam Calendar](screenshots/exam-calendar.png)

### Quiz Interface
![Quiz Interface](screenshots/quiz.png)

### Personalized Revision Planner
![Revision Planner](screenshots/revision-plan.png)

### Performance Analytics
![Performance Reports](screenshots/reports.png)

### Admin Dashboard
![Admin Dashboard](screenshots/admin-dashboard.png)

### Question Bank Management
![Question Bank](screenshots/question-bank.png)

### Entity Relationship Diagram
![ER Diagram](screenshots/er-diagram.png)
