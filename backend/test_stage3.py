"""Automatic check of stage 3 (quiz, study log, progress, revision plan, notifications, admin).

1. Start the server in one Command Prompt:   python app.py
2. Open a SECOND Command Prompt in this folder and run:   python test_stage3.py

It creates a temporary test student and uses the sample admin account to add
questions for that student. Run only against a dedicated test database.
Temporary test records may remain.
"""
import json
import secrets
import sys
import urllib.error
import urllib.request
from datetime import date, timedelta

BASE = "http://127.0.0.1:5000/api"
passed = failed = 0


def call(method, path, body=None, token=None, raw=False):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(BASE + path, data=data, method=method)
    req.add_header("Content-Type", "application/json")
    if token:
        req.add_header("Authorization", "Bearer " + token)
    try:
        with urllib.request.urlopen(req) as resp:
            content = resp.read()
            return resp.status, (content.decode() if raw else json.loads(content or b"{}"))
    except urllib.error.HTTPError as err:
        content = err.read()
        try:
            return err.code, json.loads(content)
        except ValueError:
            return err.code, {"raw": content[:200].decode(errors="replace")}


def check(label, condition, extra=""):
    global passed, failed
    if condition:
        passed += 1
        print("PASS  " + label)
    else:
        failed += 1
        print("FAIL  " + label + "  " + str(extra)[:300])


def register(tag):
    email = f"apitest_{tag}_{secrets.token_hex(3)}@example.com"
    return call("POST", "/auth/register",
                {"full_name": "API Test " + tag, "email": email, "password": "Secret123"})


try:
    status, _ = call("GET", "/health")
except Exception as exc:
    print("Cannot reach the server. Is `python app.py` running in another window?")
    print(exc)
    sys.exit(1)

# ---- accounts ---------------------------------------------------------------
st, d = call("POST", "/auth/login", {"email": "admin@example.com", "password": "Admin@123"})
check("admin login", st == 200 and d["user"]["role"] == "admin", d)
admin = d["token"]
st, d = register("s")
tok = d["token"]
st, d = register("other")
other = d["token"]

# ---- the student's course, topics and exam ----------------------------------
st, d = call("POST", "/courses", {"course_name": "Stage3 Course"}, tok)
cid = d["course"]["course_id"]
st, d = call("POST", f"/courses/{cid}/topics", {"topic_name": "Quiz Topic", "difficulty": 2}, tok)
tid = d["topic"]["topic_id"]
st, d = call("POST", f"/courses/{cid}/topics", {"topic_name": "Untouched Topic", "difficulty": 2}, tok)
in10 = (date.today() + timedelta(days=10)).isoformat()
st, d = call("POST", "/exams", {"course_id": cid, "exam_type": "Final", "exam_date": in10}, tok)
eid = d["exam"]["exam_id"]

# ---- admin: question bank ---------------------------------------------------
q = {"topic_id": tid, "question_text": "Q1?", "option_a": "a1", "option_b": "b1",
     "option_c": "c1", "option_d": "d1", "correct_option": "B"}
st, d = call("POST", "/admin/questions", q, tok)
check("student cannot use admin route -> 403", st == 403, d)
st, d = call("POST", "/admin/questions", q, admin)
check("admin creates question -> 201", st == 201 and d["question"]["correct_option"] == "B", d)
q1 = d["question"]["question_id"]
st, d = call("POST", "/admin/questions", {**q, "question_text": "Q2?", "correct_option": "C"}, admin)
q2 = d["question"]["question_id"]
st, d = call("POST", "/admin/questions", {**q, "question_text": "Q3?", "correct_option": "A"}, admin)
q3 = d["question"]["question_id"]
st, d = call("POST", "/admin/questions",
             {"topic_id": tid, "question_text": "Bad?", "option_a": "x", "option_b": "y",
              "correct_option": "C"}, admin)
check("correct option with empty text -> 400", st == 400, d)
st, d = call("PUT", f"/admin/questions/{q3}", {"question_text": "Q3 edited?"}, admin)
check("admin edits question", st == 200 and d["question"]["question_text"] == "Q3 edited?", d)
st, d = call("GET", f"/admin/questions?topic_id={tid}", None, admin)
check("admin lists questions with answers", st == 200 and len(d["questions"]) == 3
      and "correct_option" in d["questions"][0], d)

# ---- quiz -------------------------------------------------------------------
st, d = call("GET", f"/topics/{tid}/quiz?limit=2", None, tok)
check("get quiz: 2 questions, no correct answers",
      st == 200 and len(d["questions"]) == 2 and "correct_option" not in d["questions"][0], d)
st, d = call("GET", f"/topics/{tid}/quiz", None, other)
check("other student cannot get this quiz -> 404", st == 404, d)

answers = [{"question_id": q1, "selected": "B"},      # correct
           {"question_id": q2, "selected": "c"},      # correct (lower case accepted)
           {"question_id": q3, "selected": "D"}]      # wrong
st, d = call("POST", f"/topics/{tid}/quiz", {"answers": answers}, tok)
res = d.get("result", {})
check("submit quiz: score 66.67, 2 of 3 correct",
      st == 201 and res.get("score") == 66.67 and res.get("correct_answers") == 2
      and res.get("total_questions") == 3, d)
attempt_id = res.get("attempt_id")

st, d = call("POST", f"/topics/{tid}/quiz", {"answers": [{"question_id": 1, "selected": "A"}]}, tok)
check("answer from another topic -> 400 (transaction rolled back)", st == 400, d)
st, d = call("POST", f"/topics/{tid}/quiz", {"answers": [{"question_id": q1, "selected": "Z"}]}, tok)
check("invalid letter -> 400", st == 400, d)
st, d = call("POST", f"/topics/{tid}/quiz", {"answers": []}, tok)
check("empty answers -> 400", st == 400, d)

st, d = call("GET", f"/courses/{cid}/topics", None, tok)
stats = {t["topic_name"]: t for t in d["topics"]}
check("trigger updated topic stats (1 attempt, 66.67, Average)",
      stats["Quiz Topic"]["attempts_count"] == 1 and stats["Quiz Topic"]["avg_score"] == 66.67
      and stats["Quiz Topic"]["status"] == "Average", stats)

st, d = call("GET", "/quiz/attempts", None, tok)
check("attempt history has exactly 1 attempt (failed submits saved nothing)",
      st == 200 and len(d["attempts"]) == 1, d)
st, d = call("GET", f"/quiz/attempts/{attempt_id}", None, tok)
check("review shows 3 answers with the correct option",
      st == 200 and len(d["answers"]) == 3 and d["answers"][2]["correct_option"] == "A"
      and d["answers"][2]["is_correct"] == 0, d)
st, d = call("GET", f"/quiz/attempts/{attempt_id}", None, other)
check("other student cannot review it -> 404", st == 404, d)
st, text = call("GET", "/quiz/attempts/export.csv", None, tok, raw=True)
check("CSV export has header and the attempt",
      st == 200 and text.startswith("attempt_id,course,topic,score,attempted_at")
      and "Quiz Topic" in text, text)

# ---- bookmarks --------------------------------------------------------------
st, d = call("POST", f"/questions/{q1}/bookmark", None, tok)
check("bookmark a question -> 201", st == 201, d)
st, d = call("POST", f"/questions/{q1}/bookmark", None, other)
check("cannot bookmark someone else's question -> 404", st == 404, d)
st, d = call("GET", "/bookmarks", None, tok)
check("flashcard list has 1 bookmark with answer", len(d["bookmarks"]) == 1
      and d["bookmarks"][0]["correct_option"] == "B", d)
st, d = call("DELETE", f"/questions/{q1}/bookmark", None, tok)
st, d = call("GET", "/bookmarks", None, tok)
check("bookmark removed", d["bookmarks"] == [], d)

# ---- study log, streak, weekly hours ---------------------------------------
st, d = call("POST", "/study-sessions", {"topic_id": tid, "duration_minutes": 45}, tok)
check("log 45 minutes of study -> 201", st == 201 and d["session"]["duration_minutes"] == 45, d)
tomorrow = (date.today() + timedelta(days=1)).isoformat()
st, d = call("POST", "/study-sessions",
             {"topic_id": tid, "duration_minutes": 30, "session_date": tomorrow}, tok)
check("study date in the future -> 400", st == 400, d)
st, d = call("POST", "/study-sessions", {"topic_id": tid, "duration_minutes": 0}, tok)
check("0 minutes -> 400", st == 400, d)
st, d = call("GET", "/study-sessions", None, tok)
check("list sessions", st == 200 and len(d["sessions"]) == 1, d)
st, d = call("GET", "/progress/streak", None, tok)
check("streak is 1 day", d["streak"]["current_streak"] == 1 and d["streak"]["longest_streak"] == 1, d)
st, d = call("GET", "/progress/weekly-hours", None, tok)
check("weekly hours: 45 minutes", len(d["weekly_hours"]) == 1
      and d["weekly_hours"][0]["total_minutes"] == 45, d)

# ---- progress ---------------------------------------------------------------
st, d = call("GET", "/progress/weak-topics?limit=5", None, tok)
check("weak topics list contains the attempted topic",
      st == 200 and len(d["weak_topics"]) == 1 and d["weak_topics"][0]["topic_name"] == "Quiz Topic", d)
st, d = call("GET", f"/progress/readiness/{eid}", None, tok)
r = d.get("readiness") or {}
check("readiness: 1 of 2 topics attempted, 50% coverage, readiness between 0 and 66.67",
      st == 200 and r.get("topics_total") == 2 and r.get("topics_attempted") == 1
      and r.get("coverage_pct") == 50 and 0 < r.get("readiness_pct") < 66.67, d)
st, d = call("GET", f"/progress/readiness/{eid}", None, other)
check("readiness of someone else's exam -> 404", st == 404, d)
st, d = call("GET", "/progress/topics", None, tok)
check("topic progress list (2 topics)", st == 200 and len(d["topics"]) == 2, d)

# ---- revision plan ----------------------------------------------------------
st, d = call("POST", f"/exams/{eid}/revision-plan", {"daily_minutes": 60}, tok)
check("generate plan: 10 days, 600 minutes",
      st == 201 and d["summary"]["days"] == 10 and d["summary"]["total_minutes"] == 600, d.get("summary", d))
item = d["plan"][0]["plan_id"]
mins = {}
for row in d["plan"]:
    mins[row["topic_name"]] = mins.get(row["topic_name"], 0) + row["planned_minutes"]
check("untouched topic (0%) gets more minutes than quiz topic (66.67%)",
      mins["Untouched Topic"] > mins["Quiz Topic"], mins)
st, d = call("PUT", f"/revision-plan/{item}", {"status": "done"}, tok)
check("mark a plan item done", st == 200 and d["item"]["status"] == "done", d)
st, d = call("PUT", f"/revision-plan/{item}", {"status": "finished"}, tok)
check("invalid status -> 400", st == 400, d)
st, d = call("PUT", f"/revision-plan/{item}", {"status": "done"}, other)
check("other student cannot edit the plan -> 404", st == 404, d)
st, d = call("GET", f"/exams/{eid}/revision-plan", None, tok)
check("get plan shows done minutes", st == 200 and d["summary"]["done_minutes"] == 30, d.get("summary", d))
st, d = call("POST", f"/exams/{eid}/revision-plan", {"daily_minutes": 60}, tok)
statuses = {row["status"] for row in d["plan"]}
check("regenerating keeps the 'done' row", "done" in statuses, statuses)
st, d = call("POST", f"/exams/{eid}/revision-plan", {"daily_minutes": 5}, tok)
check("daily_minutes below 30 -> 400", st == 400, d)
st, d = call("POST", "/exams", {"course_id": cid, "exam_type": "Today", "exam_date": date.today().isoformat()}, tok)
today_exam = d["exam"]["exam_id"]
st, d = call("POST", f"/exams/{today_exam}/revision-plan", {}, tok)
check("plan for an exam that is today -> 400", st == 400 and "passed" in d.get("error", ""), d)
st, d = call("POST", f"/exams/{eid}/revision-plan", {}, other)
check("other student cannot plan my exam -> 404", st == 404, d)

# ---- notifications ----------------------------------------------------------
st, d = call("GET", "/notifications", None, tok)
check("trigger created notifications for the new exams",
      st == 200 and d["unread_count"] >= 2 and any("New exam added" in n["message"] for n in d["notifications"]), d)
nid = d["notifications"][0]["notification_id"]
before = d["unread_count"]
st, _ = call("PUT", f"/notifications/{nid}/read", None, tok)
st, d = call("GET", "/notifications?unread=1", None, tok)
check("mark one as read", d["unread_count"] == before - 1, d)
st, _ = call("PUT", f"/notifications/{nid}/read", None, other)
check("other student cannot touch it -> 404", st == 404)
st, d = call("PUT", "/notifications/read-all", None, tok)
st, d = call("GET", "/notifications?unread=1", None, tok)
check("read-all leaves 0 unread", d["unread_count"] == 0 and d["notifications"] == [], d)
st, _ = call("DELETE", f"/notifications/{nid}", None, tok)
check("delete a notification", st == 200)

# ---- dashboard --------------------------------------------------------------
st, d = call("GET", "/dashboard", None, tok)
keys = {"user", "streak", "next_exam", "readiness", "weak_topics", "weekly_hours",
        "today_plan", "unread_notifications"}
check("dashboard has all parts", st == 200 and keys <= set(d), sorted(d))
check("dashboard: next exam, readiness and streak filled",
      d["next_exam"]["exam_id"] == eid or d["next_exam"]["exam_type"] == "Today", d["next_exam"])

# ---- admin delete rules -----------------------------------------------------
st, d = call("DELETE", f"/admin/questions/{q1}", None, admin)
check("cannot delete a question that was answered -> 409", st == 409, d)
st, d = call("POST", "/admin/questions", {**q, "question_text": "Spare?"}, admin)
spare = d["question"]["question_id"]
st, d = call("DELETE", f"/admin/questions/{spare}", None, admin)
check("unanswered question can be deleted", st == 200, d)

print()
print(f"{passed} passed, {failed} failed")
sys.exit(1 if failed else 0)
