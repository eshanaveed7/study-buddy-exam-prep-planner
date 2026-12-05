> Historical development notes; not current setup instructions. Test counts are historical expectations, not verified results. Run tests only against a dedicated test database.

# Stage 4: admin panel routes and student reports

## Add it to your project (about 2 minutes)
1. In the black window where the server runs, press **Ctrl+C** to stop it.
2. Unzip `study_buddy_backend_stage4.zip` into your `Study Buddy` backend folder.
   Choose **Yes to All** when it asks about replacing `app.py` and `admin.py`.
3. In that black window run:  `python app.py`   (the line should start with `(venv)`).
4. Open a SECOND Command Prompt in the same folder and run:  `python test_stage4.py`
   Expected last line:  `34 passed, 0 failed`.
   Your older tests should still pass: `python test_stage3.py` -> 50 passed, `python test_api.py` -> 34 passed.

## New files
`reports.py`, `test_stage4.py`. Changed: `admin.py` (more admin routes), `app.py` (registers reports).

## Admin endpoints (admin token needed, a student gets 403)
| Method | URL | Notes |
|---|---|---|
| GET | /api/admin/users | All users with course and quiz counts. Optional ?role=student or ?role=admin |
| PUT | /api/admin/users/<id>/role | {"role":"admin"} or {"role":"student"}. You cannot change your own role |
| DELETE | /api/admin/users/<id>?confirm=yes | Deletes a student and all their data. Not yourself, not another admin |
| GET | /api/admin/stats | Totals: students, admins, courses, topics, questions, exams, quizzes, average score, study minutes, last 7 days |
| GET | /api/admin/activity-log?limit=50&user_id=2 | Newest first, with the user's name |
| GET | /api/admin/reports/most-missed?limit=10 | Questions answered wrongly most often, all students |

## Student report endpoints (login token needed)
| Method | URL | Notes |
|---|---|---|
| GET | /api/reports/courses | For each course: quiz attempts, average score, study minutes |
| GET | /api/reports/weekly-summary | Last 7 days: study minutes, sessions, days studied, quizzes, average score, minutes per day |
| GET | /api/reports/most-missed?limit=10 | Your own most-missed questions with the correct answer |

## Report notes
- The role is read from the database on every request, so a role change works immediately
  (the test shows a student becoming an admin and losing it again without logging in again).
- Admin routes use the `studybuddy_admin` MySQL account, which is the only account allowed to
  change roles or delete users. The admin cannot lock themselves out (no self role change or delete).
- Deleting a user removes their courses, topics, quizzes and plans through the foreign keys
  (ON DELETE CASCADE); their activity-log rows stay but lose the user link (ON DELETE SET NULL).
- Statistics and reports are plain SQL (JOIN, GROUP BY, HAVING, subqueries) run by the database.
