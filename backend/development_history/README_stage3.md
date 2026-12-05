> Historical development notes; not current setup instructions. Test counts are historical expectations, not verified results. Run tests only against a dedicated test database.

# Stage 3: quiz, study log, progress, revision plan, notifications, admin questions

## Add it to your project (about 2 minutes)
1. In the black window where the server runs, press **Ctrl+C** to stop it.
2. Unzip `study_buddy_backend_stage3.zip` into your `Study Buddy` backend folder.
   Choose **Yes to All** when Windows/WinRAR asks about replacing `app.py`, `db.py` and `helpers.py`.
3. Start the server again:  `python app.py`
4. In a SECOND Command Prompt in the same folder run:  `python test_stage3.py`
   Expected last line:  `50 passed, 0 failed`.
   (`python test_api.py` from stage 2 should still say `34 passed, 0 failed`.)

## New files
`quiz.py`, `study.py`, `plan.py`, `notifications.py`, `admin.py`, `test_stage3.py`
Changed: `app.py` (registers the new routes), `db.py` (adds `call_proc` for stored procedures), `helpers.py`.

## Endpoints (all need the token; /api/admin/* need an admin token)
### Quiz and bookmarks
| Method | URL | Notes |
|---|---|---|
| GET | /api/topics/<id>/quiz?limit=10 | Random questions, correct answers NOT included |
| POST | /api/topics/<id>/quiz | Body {"answers":[{"question_id":10,"selected":"B"}]} - calls `save_quiz_attempt` (transaction) |
| GET | /api/quiz/attempts | Quiz history |
| GET | /api/quiz/attempts/<id> | Answer review with correct answers |
| GET | /api/quiz/attempts/export.csv | CSV download of the history |
| GET | /api/bookmarks | Flashcards (bookmarked questions with answers) |
| POST / DELETE | /api/questions/<id>/bookmark | Add / remove a bookmark |
### Study log and progress
| Method | URL | Notes |
|---|---|---|
| POST | /api/study-sessions | {"topic_id":4,"duration_minutes":45,"session_date":"2026-11-30" (optional)} |
| GET | /api/study-sessions | List |
| GET | /api/progress/topics | All topics with score and status (view) |
| GET | /api/progress/weak-topics?limit=5 | Calls `get_weak_topics` |
| GET | /api/progress/readiness/<exam_id> | Calls `calculate_readiness` |
| GET | /api/progress/streak | Calls `get_study_streak` |
| GET | /api/progress/weekly-hours | View `v_weekly_study_hours` |
| GET | /api/dashboard | Everything the dashboard page needs in one request |
### Revision plan
| Method | URL | Notes |
|---|---|---|
| POST | /api/exams/<id>/revision-plan | {"daily_minutes":120} - calls `generate_revision_plan` |
| GET | /api/exams/<id>/revision-plan | Plan with summary (days, total and done minutes) |
| PUT | /api/revision-plan/<plan_id> | {"status":"done"} (pending, done or skipped) |
### Notifications
| Method | URL | Notes |
|---|---|---|
| GET | /api/notifications?unread=1 | Newest first, with unread_count |
| PUT | /api/notifications/<id>/read | Mark one as read |
| PUT | /api/notifications/read-all | Mark all as read |
| DELETE | /api/notifications/<id> | Delete |
### Admin (uses the studybuddy_admin MySQL account)
| Method | URL | Notes |
|---|---|---|
| GET | /api/admin/questions?topic_id=4 | Includes the correct answer |
| POST | /api/admin/questions | topic_id, question_text, option_a..d, correct_option |
| PUT | /api/admin/questions/<id> | Change any field |
| DELETE | /api/admin/questions/<id> | Refused (409) if the question was already answered |

## Report notes
- The quiz is saved by the stored procedure inside ONE database transaction. If any answer is invalid,
  ROLLBACK removes the whole attempt (the test proves that nothing is saved).
- The student never receives the correct answers until after the quiz is saved (review route).
- Dashboard numbers come from the database: streak, readiness, weak topics and weekly hours are
  computed by the stored procedures and views, not by Python code.
- Admin routes use the `studybuddy_admin` MySQL account; a student token gets 403.
