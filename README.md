# Study Buddy — Exam Prep Planner

An academic full-stack study management project for organizing courses, preparing for exams, tracking learning progress and managing quizzes. Developed as a Database Management Systems project at the University of Lahore.

## Features

| Student portal | Administration |
|---|---|
| Courses, topics and exam scheduling | Question bank management |
| Quizzes, answer review and bookmarks | User and role management |
| Study sessions, streaks and readiness | Platform statistics and activity logs |
| Revision plans and notifications | Most-missed question reports |
| Course analytics and CSV quiz export | Role-protected API routes |

## Architecture

```mermaid
flowchart TD
    A[React / Vite frontend] <-->|REST API / JWT| B[Python / Flask backend]
    B <-->|Parameterized SQL / stored procedures| C[(MySQL 8)]
```

## Technology stack

- Frontend: React, Vite, React Router, Axios, Recharts
- Backend: Python, Flask, JWT, bcrypt, MySQL Connector/Python
- Database: MySQL, relational schema, views, triggers, stored procedures, transactions, scheduled events and database roles

## Database design

The database package includes 13 tables, a 3NF normalization document and a DBML ER diagram source. See [ER diagram source](docs/er_diagram.dbml), [normalization notes](docs/normalization.md) and [database documentation](database/README.md).

## Local setup (Windows CMD)

Prerequisites: MySQL 8.0.16+, Python 3, Node.js compatible with Vite 5 (18 or 20+), npm.

1. On a fresh development MySQL instance, open `database/00_install_all.sql` in MySQL Workbench. Replace both database password placeholders locally, then execute. Verify with `database/09_verify.sql`. **Warning: the installer resets existing data. Never run it against a database you need to preserve.** Do not commit the edited credentials.
2. From the repository root, configure the backend:

```cmd
cd backend
python -m venv venv
venv\Scripts\activate
pip install -r requirements.txt
copy .env.example .env
python -c "import secrets; print(secrets.token_hex(32))"
```

Set the generated JWT secret and matching database credentials in `.env`. Start the backend with `python app.py`. Check http://127.0.0.1:5000/api/health.

3. In a separate terminal, from the repository root:

```cmd
cd frontend
npm ci
npm run dev
```

Open http://localhost:5173. The frontend source must be present in `frontend/src/`.

## Local demo accounts

| Role | Email | Password |
|---|---|---|
| Student | student1@example.com | Student@123 |
| Student | student2@example.com | Student@123 |
| Admin | admin@example.com | Admin@123 |

These accounts are for fresh local demo installations only. Never use them in production.

## API and testing

See [backend documentation](backend/README.md). Integration scripts cover authentication, ownership checks, course management, quizzes, revision planning and admin reporting. Run `test_api.py`, `test_stage3.py` and `test_stage4.py` with Python while the backend is running, **only against a disposable test database**. Tests can leave records behind. No current passing test results are claimed.

## Security and limitations

The backend implements bcrypt hashing, expiring JWTs, role checks, parameterized queries and separate database accounts. This is a local academic demonstration, not a production-hardened service. Additional security review, rate limiting, deployment configuration and dependency updates are needed before public hosting. Never commit `.env`, database dumps or real credentials.

## Project layout

- `backend/` — Flask API and integration tests
- `database/` — SQL schema, sample data, routines and security configuration
- `frontend/` — React/Vite project
- `docs/` — database design documentation


## Application Screenshots

### Login Page
![Login](screenshots/login.PNG)

### Student Dashboard
![Student Dashboard](screenshots/student-dashboard.PNG)

### Courses and Topics
![Courses](screenshots/courses.PNG)

### Exam Calendar
![Exam Calendar](screenshots/exam-calendar.PNG)

### Quiz Interface
![Quiz](screenshots/quiz.PNG)

### Revision Planner
![Revision Planner](screenshots/revision-plan.PNG)

### Performance Analytics
![Reports](screenshots/reports.PNG)

### Student Profile
![Profile](screenshots/profile.PNG)

### Admin Dashboard
![Admin Dashboard](screenshots/admin-dashboard.PNG)

### Question Bank Management
![Question Bank](screenshots/question-bank.PNG)
