# Study Buddy - Exam Prep Planner: Database package
Database Management System project, University of Lahore. MySQL 8.0.16 or newer.

## What is in this folder
| File | What it does |
|---|---|
| `00_install_all.sql` | **Everything in one script**: tables, sample data, views, triggers, procedures, events, security |
| `01_schema.sql` | Database and 13 tables, constraints, indexes |
| `02_sample_data.sql` | Test data for every table |
| `03_views.sql` | `v_upcoming_exams`, `v_topic_performance`, `v_weekly_study_hours` (+ test queries) |
| `04_triggers.sql` | 9 triggers + helper procedure `refresh_topic_stats` (+ 4 tests) |
| `05_procedures.sql` | `get_weak_topics`, `calculate_readiness`, `generate_revision_plan`, `save_quiz_attempt` (transaction), `get_study_streak` |
| `05b_procedures_tests.sql` | Test calls for the procedures |
| `06_events.sql` | Daily reminders: `send_exam_reminders`, `send_topic_reminders`, event `ev_daily_reminders` (+ tests) |
| `07_security.sql` | MySQL roles and users with limited privileges |
| `08_queries.sql` | JOIN, GROUP BY, HAVING, subquery, CTE, transaction examples |
| `09_verify.sql` | Checks that every object and row count is right |
| `backup.bat`, `restore.bat` | Backup and restore with mysqldump (Windows) |
| `docs/er_diagram.dbml` | Source of the ER diagram (paste into dbdiagram.io) |
| `docs/normalization.md` | Normalization to 3NF, ready for the report |


## Quick Start

1. Install MySQL 8.0.16 or newer and MySQL Workbench.
2. Connect to your local MySQL instance as root.
3. Open `00_install_all.sql`.
4. Replace the database password placeholders with your own
   strong passwords.
5. Execute the complete SQL script.
6. Run `09_verify.sql` to verify the database installation.
7. Configure the matching database credentials in `backend/.env`.

**Warning:** Running the installation script again resets
the database and deletes existing records.

Use this script only for a fresh installation or an
intentional development database reset.


### Step by step (to show each part, or to find a problem)
Replace password placeholders in `07_security.sql` before executing it. Run the files in this order, each with the first lightning bolt: `01_schema`, `02_sample_data`,
`03_views`, `04_triggers`, `05_procedures`, `06_events`, `07_security`. The test sections at the
bottom of some files are separated by a line saying `TESTS BELOW`: run those one statement at
a time with **Ctrl+Enter**, or select a block and press **Ctrl+Shift+Enter**.

## What to expect from the tests
Today's date matters for some results (written for 29 November 2026).

| Where | Test | Expected |
|---|---|---|
| `04_triggers` | Test 1: score 150 | **Red error** "Invalid score..." (the trigger works) |
| `04_triggers` | Test 2 | Topic 6: 33.33 and 2 attempts becomes 55.55 and 3, then rolls back |
| `04_triggers` | Tests 3 and 4 | New exam creates a notification and 2 log rows; new topic gets a stats row |
| `05b` | Test 1 | Software Testing 0, Triggers and Procedures 33.33, Transactions 44.44 |
| `05b` | Test 2 | DBMS Final readiness **57.69**, Data Structures Final **61.11** |
| `05b` | Test 3 | Revision plan; total minutes = days left x 120 (1320 on 29 Nov) |
| `05b` | Test 3b | 5 days, 750 minutes, **150 per day** (closer exam, more time) |
| `05b` | Test 4 | Quiz saved: score 100, 3 of 3 (changes the Transactions average to 58.33) |
| `05b` | Test 5 | **Red error** "Some answers do not belong to this topic"; nothing saved |
| `05b` | Test 6 | longest streak 9; current streak 0 unless you run it on 18-19 Nov |
| `06_events` | Test A | 1 reminder created, second run creates 0 (no duplicates) |
| `06_events` | Test B | 13 topic reminders on 29 Nov (varies by date) |

Test 4 in `05b` saves a real attempt. Run procedure tests only on a disposable database.

## Accounts

### Demo application accounts

These accounts are provided for local demonstration and testing only.
Passwords are stored as bcrypt hashes.

| Role | Email | Demo password |
|---|---|---|
| Student | student1@example.com | Student@123 |
| Student | student2@example.com | Student@123 |
| Admin | admin@example.com | Admin@123 |

Do not use these demonstration accounts in production.

### MySQL database accounts

The database security script creates two accounts:

- `studybuddy_student`: Restricted permissions for student operations.
- `studybuddy_admin`: Additional permissions for managing questions and users.

Replace the placeholder passwords in `07_security.sql` or
`00_install_all.sql` before installation.

Configure the corresponding credentials in `backend/.env`
using `.env.example` as a template.

Never commit actual database passwords or JWT secrets.


## Backup and restore (Windows)
- **Backup:** double-click `backup.bat`, enter the root password. A timestamped file appears in `backups\`
  (it includes tables, data, routines, triggers and events).
- **Restore:** `restore.bat backups\study_buddy_<date>.sql` (replaces current data).
- If it says mysqldump was not found, edit the `MYSQL_BIN` line at the top of both files to your MySQL `bin` folder.

## Screenshots for the report
1. ER diagram (dbdiagram.io export) and the normalization text
2. `SHOW TABLES` (13 tables) and one table structure (`DESCRIBE users;`)
3. Queries from `08_queries.sql`: one JOIN, GROUP BY with HAVING, subquery, CTE
4. The three views and their results
5. The trigger tests, especially the red "Invalid score" error
6. Procedure results: weak topics, readiness, revision plan, quiz transaction and its rollback error
7. Reminder events (`SHOW EVENTS`) and Test A
8. `SHOW GRANTS` for the roles and one "command denied" error
9. A backup file created by `backup.bat`

## Common problems
- **Error 1175 (safe update mode):** an UPDATE or DELETE without a key is blocked. Add `LIMIT` or use the primary key.
- **Error 1305 or 1449:** Check whether the required
  procedure, trigger or database account exists.
  Review the installation order and database permissions.
  Do not reset an existing database without a backup.
- **Reminder event does not run:** `SHOW VARIABLES LIKE 'event_scheduler';` must say ON. To keep it ON after a restart, add `event_scheduler=ON` under `[mysqld]` in MySQL's `my.ini`.
- **Error about CHECK or JSON_TABLE:** your MySQL is older than 8.0.16. Install a current MySQL 8.

## Next: backend and front-end
Flask connects with `studybuddy_student` (and `studybuddy_admin` for the admin panel), always with
parameterised queries, and calls the procedures with `CALL`. React shows the dashboard, quiz and plan screens.
