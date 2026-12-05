> Historical development notes; not current setup instructions. Test counts are historical expectations, not verified results. Run tests only against a dedicated test database.

# Stage 2: courses, topics and exams

## How to add it to your running project (about 2 minutes)
1. In the black window where the server runs, press **Ctrl+C** to stop it.
2. Copy these files into your `Study Buddy` backend folder (next to `app.py`).
   When Windows asks, choose **Replace** for `app.py`:
   `app.py` (replaces the old one), `courses.py`, `topics.py`, `exams.py`, `helpers.py`, `test_api.py`
3. Start the server again:  `python app.py`   (the venv should still be active; if the line does not
   start with `(venv)`, run `venv\Scripts\activate` first).
4. Open a SECOND Command Prompt in the same folder, activate nothing, and run:  `python test_api.py`
   You should see a list of PASS lines and `34 passed, 0 failed` at the end.

## Endpoints (all need the login token: Authorization: Bearer <token>)
| Method | URL | Body (JSON) | Meaning |
|---|---|---|---|
| GET | /api/courses | | Your courses with topic count and next exam date |
| POST | /api/courses | course_name, course_code (optional) | Add a course |
| PUT | /api/courses/<id> | course_name and/or course_code | Edit a course |
| DELETE | /api/courses/<id> | | Soft delete (hidden, not removed) |
| GET | /api/courses/<id>/topics | | Topics with average score, attempts and status |
| POST | /api/courses/<id>/topics | topic_name, difficulty 1-3 (default 2) | Add a topic |
| PUT | /api/topics/<id> | topic_name and/or difficulty | Edit a topic |
| DELETE | /api/topics/<id> | | Soft delete |
| GET | /api/exams | | Upcoming exams (add ?include_past=1 for all) |
| POST | /api/exams | course_id, exam_date (YYYY-MM-DD), exam_type (default Final) | Add an exam |
| PUT | /api/exams/<id> | exam_type and/or exam_date | Edit an exam |
| DELETE | /api/exams/<id> | | Delete an exam |

## What to mention in the report
- Every query is limited to the logged-in student (`user_id`), so one student can never read or change
  another student's data. Asking for someone else's row gives 404, not an error that leaks information.
- Deleting a course or topic is a soft delete (`is_deleted = 1`); the views hide those rows.
  Adding the same name again restores the deleted row instead of failing on the UNIQUE constraint.
- Adding an exam fires the database trigger that creates the "New exam added" notification and
  a row in the activity log. Adding a topic fires the trigger that creates its `topic_stats` row.
- Dates are sent as `YYYY-MM-DD`; invalid dates, difficulty outside 1-3 and over-long text give 400.
