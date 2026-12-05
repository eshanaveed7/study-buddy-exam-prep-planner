"""Automatic check of stage 4 (admin panel routes and student reports).

1. Start the server in one Command Prompt:   python app.py
2. Open a SECOND Command Prompt in this folder and run:   python test_stage4.py

It creates temporary test students and deletes them at the end.
Run only against a dedicated test database. Cleanup may not complete on failure.
"""
import json
import secrets
import sys
import urllib.error
import urllib.request
from datetime import date

BASE = "http://127.0.0.1:5000/api"
passed = failed = 0


def call(method, path, body=None, token=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(BASE + path, data=data, method=method)
    req.add_header("Content-Type", "application/json")
    if token:
        req.add_header("Authorization", "Bearer " + token)
    try:
        with urllib.request.urlopen(req) as resp:
            return resp.status, json.loads(resp.read() or b"{}")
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
    call("GET", "/health")
except Exception as exc:
    print("Cannot reach the server. Is `python app.py` running in another window?")
    print(exc)
    sys.exit(1)

st, d = call("POST", "/auth/login", {"email": "admin@example.com", "password": "Admin@123"})
admin = d["token"]
admin_id = d["user"]["user_id"]
st, d = register("s")
tok, sid = d["token"], d["user"]["user_id"]
st, d = register("victim")
victim_id, victim_tok = d["user"]["user_id"], d["token"]

# ---- students are blocked ----------------------------------------------------
for path in ("/admin/users", "/admin/stats", "/admin/activity-log", "/admin/reports/most-missed", "/admin/topics"):
    st, d = call("GET", path, None, tok)
    check(f"student cannot open {path} -> 403", st == 403, d)

# ---- users -------------------------------------------------------------------
st, d = call("GET", "/admin/users", None, admin)
emails = {u["email"] for u in d["users"]}
check("admin lists users (sample users and the test students)",
      st == 200 and "student1@example.com" in emails and "admin@example.com" in emails
      and all("courses" in u and "quiz_attempts" in u for u in d["users"]), d)
st, d = call("GET", "/admin/users?role=admin", None, admin)
check("filter by role=admin", st == 200 and all(u["role"] == "admin" for u in d["users"]), d)
st, d = call("GET", "/admin/users?role=teacher", None, admin)
check("invalid role filter -> 400", st == 400, d)

# ---- role changes ------------------------------------------------------------
st, d = call("PUT", f"/admin/users/{sid}/role", {"role": "admin"}, admin)
check("make the test student an admin", st == 200 and d["user"]["role"] == "admin", d)
st, d = call("GET", "/admin/stats", None, tok)
check("that user can now use admin routes (role is read from the database)", st == 200, d)
st, d = call("PUT", f"/admin/users/{sid}/role", {"role": "student"}, admin)
check("change back to student", st == 200 and d["user"]["role"] == "student", d)
st, d = call("GET", "/admin/stats", None, tok)
check("and loses admin access again -> 403", st == 403, d)
st, d = call("PUT", f"/admin/users/{admin_id}/role", {"role": "student"}, admin)
check("admin cannot change their own role -> 400", st == 400, d)
st, d = call("PUT", f"/admin/users/{sid}/role", {"role": "teacher"}, admin)
check("invalid role -> 400", st == 400, d)
st, d = call("PUT", "/admin/users/999999/role", {"role": "admin"}, admin)
check("unknown user -> 404", st == 404, d)

# ---- delete user -------------------------------------------------------------
st, d = call("DELETE", f"/admin/users/{victim_id}", None, admin)
check("delete without confirm -> 400", st == 400 and "confirm" in d.get("error", ""), d)
st, d = call("DELETE", f"/admin/users/{admin_id}?confirm=yes", None, admin)
check("admin cannot delete themselves -> 400", st == 400, d)
st, d = call("DELETE", f"/admin/users/{victim_id}?confirm=yes", None, admin)
check("delete a student with ?confirm=yes", st == 200, d)
st, d = call("GET", "/admin/users", None, admin)
check("deleted user is gone", victim_id not in {u["user_id"] for u in d["users"]}, d)
st, d = call("GET", "/auth/me", None, victim_tok)
check("the deleted user's old token no longer works -> 401", st == 401, d)

# ---- stats and logs ----------------------------------------------------------
st, d = call("GET", "/admin/stats", None, admin)
s = d.get("stats", {})
keys = {"students", "admins", "courses", "topics", "questions", "upcoming_exams",
        "quiz_attempts", "avg_quiz_score", "study_minutes", "quizzes_last_7_days",
        "sessions_last_7_days"}
check("stats has every number", st == 200 and keys <= set(s), s)
check("stats match the sample data (>= 3 users, 38+ questions)",
      s["students"] >= 2 and s["admins"] >= 1 and s["questions"] >= 38, s)
st, d = call("GET", "/admin/activity-log?limit=5", None, admin)
check("activity log returns the newest 5", st == 200 and len(d["activity_log"]) == 5, d)
st, d = call("GET", "/admin/activity-log?user_id=2&limit=100", None, admin)
check("activity log filtered by user", st == 200 and len(d["activity_log"]) > 0
      and all(r["user_id"] == 2 for r in d["activity_log"]), d)
check("log rows include the user name", d["activity_log"][0]["full_name"] == "Demo Student One", d)
st, d = call("GET", "/admin/activity-log?limit=0", None, admin)
check("limit 0 -> 400", st == 400, d)
st, d = call("GET", "/admin/reports/most-missed?limit=3", None, admin)
mm = d.get("most_missed", [])
check("admin most-missed questions (sorted by miss rate)", st == 200 and len(mm) > 0
      and all(mm[i]["miss_rate"] >= mm[i + 1]["miss_rate"] for i in range(len(mm) - 1)), d)

st, d = call("GET", "/admin/topics", None, admin)
tr = [t for t in d.get("topics", []) if t["topic_name"] == "Transactions"]
check("admin topic list: Transactions has 3 questions and an owner",
      st == 200 and len(tr) == 1 and tr[0]["question_count"] == 3 and tr[0]["owner"] == "Demo Student One", d)

# ---- student reports ---------------------------------------------------------
st, d = call("POST", "/courses", {"course_name": "Report Course"}, tok)
cid = d["course"]["course_id"]
st, d = call("POST", f"/courses/{cid}/topics", {"topic_name": "Report Topic"}, tok)
tid = d["topic"]["topic_id"]
q = {"topic_id": tid, "option_a": "a", "option_b": "b", "option_c": "c", "option_d": "d"}
qs = []
for text, correct in (("R1?", "A"), ("R2?", "B"), ("R3?", "C")):
    st, d = call("POST", "/admin/questions", {**q, "question_text": text, "correct_option": correct}, admin)
    qs.append(d["question"]["question_id"])
st, d = call("GET", "/reports/courses", None, tok)
check("course report before any quiz: 0 attempts, no average",
      st == 200 and d["courses"][0]["quiz_attempts"] == 0 and d["courses"][0]["avg_score"] is None, d)
st, d = call("POST", f"/topics/{tid}/quiz",
             {"answers": [{"question_id": qs[0], "selected": "A"},
                          {"question_id": qs[1], "selected": "B"},
                          {"question_id": qs[2], "selected": "D"}]}, tok)
check("student takes a quiz (2 of 3)", st == 201 and d["result"]["score"] == 66.67, d)
st, d = call("POST", "/study-sessions", {"topic_id": tid, "duration_minutes": 45}, tok)
st, d = call("GET", "/reports/courses", None, tok)
c = d["courses"][0]
check("course report: 1 attempt, 66.67 average, 45 study minutes",
      c["quiz_attempts"] == 1 and c["avg_score"] == 66.67 and c["study_minutes"] == 45, d)
st, d = call("GET", "/reports/weekly-summary", None, tok)
w = d.get("summary", {})
check("weekly summary: 45 minutes, 1 session, 1 day, 1 quiz, 66.67",
      w.get("study_minutes") == 45 and w.get("sessions") == 1 and w.get("days_studied") == 1
      and w.get("quizzes_taken") == 1 and w.get("avg_score") == 66.67
      and w["per_day"][0]["session_date"] == date.today().isoformat(), d)
st, d = call("GET", "/reports/most-missed", None, tok)
m = d.get("most_missed", [])
check("my most-missed: the one wrong question, 100% miss rate, with correct answer",
      st == 200 and len(m) == 1 and m[0]["question_text"] == "R3?" and m[0]["miss_rate"] == 100
      and m[0]["correct_option"] == "C", d)
st, d = call("GET", "/reports/most-missed?limit=0", None, tok)
check("limit 0 -> 400", st == 400, d)
st, d = register("empty")
empty_id = d["user"]["user_id"]
st, d = call("GET", "/reports/weekly-summary", None, d["token"])
check("new student with no data: weekly summary is all zeros",
      d["summary"]["study_minutes"] == 0 and d["summary"]["quizzes_taken"] == 0
      and d["summary"]["per_day"] == [], d)

# ---- cleanup: delete the temporary students ----------------------------------
for user_id in (sid, empty_id):
    call("DELETE", f"/admin/users/{user_id}?confirm=yes", None, admin)
st, d = call("GET", "/admin/users", None, admin)
leftovers = [u for u in d["users"] if u["user_id"] in (sid, victim_id, empty_id)]
check("all temporary students of this test are removed", leftovers == [], leftovers)

print()
print(f"{passed} passed, {failed} failed")
sys.exit(1 if failed else 0)
