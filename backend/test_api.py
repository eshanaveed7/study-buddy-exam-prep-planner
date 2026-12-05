"""Automatic check of the whole API. No Postman needed.

1. Start the server in one Command Prompt:   python app.py
2. Open a SECOND Command Prompt in this folder and run:   python test_api.py

Run only against a dedicated test database. Test records may remain.
Never reset a database containing important data.
"""
import json
import secrets
import sys
import urllib.error
import urllib.request
from datetime import date, timedelta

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
        raw = err.read()
        try:
            return err.code, json.loads(raw)
        except ValueError:
            return err.code, {"raw": raw[:200].decode(errors="replace")}


def check(label, condition, extra=""):
    global passed, failed
    if condition:
        passed += 1
        print("PASS  " + label)
    else:
        failed += 1
        print("FAIL  " + label + "  " + str(extra))


def register(tag):
    email = f"apitest_{tag}_{secrets.token_hex(3)}@example.com"
    status, data = call("POST", "/auth/register",
                        {"full_name": "API Test " + tag, "email": email, "password": "Secret123"})
    return status, data


try:
    status, _ = call("GET", "/health")
except Exception as exc:
    print("Cannot reach the server. Is `python app.py` running in another window?")
    print(exc)
    sys.exit(1)
check("health check", status == 200)

# ---- two temporary students -------------------------------------------------
st, a = register("a")
check("register student A", st == 201 and a["user"]["role"] == "student", a)
tok = a["token"]
st, b = register("b")
tok_b = b["token"]

# ---- no token ---------------------------------------------------------------
st, _ = call("GET", "/courses")
check("courses without token -> 401", st == 401)

# ---- courses ----------------------------------------------------------------
st, d = call("POST", "/courses", {"course_name": "Test Course", "course_code": "TC-101"}, tok)
check("create course -> 201", st == 201 and d["course"]["course_name"] == "Test Course", d)
cid = d["course"]["course_id"]
st, d = call("POST", "/courses", {"course_name": "test course"}, tok)
check("duplicate course name -> 409", st == 409, d)
st, d = call("POST", "/courses", {"course_code": "X"}, tok)
check("course without name -> 400", st == 400, d)
st, d = call("PUT", f"/courses/{cid}", {"course_code": "TC-202"}, tok)
check("update course code", st == 200 and d["course"]["course_code"] == "TC-202", d)
st, d = call("GET", "/courses", None, tok)
check("list courses (1 course, 0 topics)",
      st == 200 and len(d["courses"]) == 1 and d["courses"][0]["topic_count"] == 0, d)

# ---- topics -----------------------------------------------------------------
st, d = call("POST", f"/courses/{cid}/topics", {"topic_name": "Topic One", "difficulty": 3}, tok)
check("create topic -> 201 with stats", st == 201 and d["topic"]["status"] == "Not attempted"
      and d["topic"]["difficulty"] == 3, d)
t1 = d["topic"]["topic_id"]
st, d = call("POST", f"/courses/{cid}/topics", {"topic_name": "Topic Two"}, tok)
check("create topic with default difficulty 2", st == 201 and d["topic"]["difficulty"] == 2, d)
st, d = call("POST", f"/courses/{cid}/topics", {"topic_name": "topic one"}, tok)
check("duplicate topic -> 409", st == 409, d)
st, d = call("POST", f"/courses/{cid}/topics", {"topic_name": "Bad", "difficulty": 5}, tok)
check("difficulty 5 -> 400", st == 400, d)
st, d = call("PUT", f"/topics/{t1}", {"difficulty": 1, "topic_name": "Topic 1"}, tok)
check("update topic", st == 200 and d["topic"]["difficulty"] == 1 and d["topic"]["topic_name"] == "Topic 1", d)
st, d = call("GET", f"/courses/{cid}/topics", None, tok)
check("list topics (2)", st == 200 and len(d["topics"]) == 2, d)
st, d = call("DELETE", f"/topics/{t1}", None, tok)
check("delete topic", st == 200, d)
st, d = call("GET", f"/courses/{cid}/topics", None, tok)
check("deleted topic is hidden", len(d["topics"]) == 1, d)
st, d = call("POST", f"/courses/{cid}/topics", {"topic_name": "Topic 1", "difficulty": 2}, tok)
check("same name again restores the deleted topic", st == 201 and d.get("restored") is True, d)

# ---- exams ------------------------------------------------------------------
in10 = (date.today() + timedelta(days=10)).isoformat()
st, d = call("POST", "/exams", {"course_id": cid, "exam_type": "Midterm", "exam_date": in10}, tok)
check("create exam -> 201, 10 days remaining",
      st == 201 and d["exam"]["days_remaining"] == 10 and d["exam"]["exam_date"] == in10, d)
eid = d["exam"]["exam_id"]
st, d = call("POST", "/exams", {"course_id": cid, "exam_date": "10-12-2026"}, tok)
check("wrong date format -> 400", st == 400, d)
st, d = call("POST", "/exams", {"course_id": 999999, "exam_date": in10}, tok)
check("exam for unknown course -> 404", st == 404, d)
st, d = call("PUT", f"/exams/{eid}", {"exam_type": "Quiz"}, tok)
check("update exam type", st == 200 and d["exam"]["exam_type"] == "Quiz", d)
st, d = call("GET", "/exams", None, tok)
check("upcoming exams list", st == 200 and len(d["exams"]) == 1, d)
st, d = call("GET", f"/courses", None, tok)
check("course shows next exam date", d["courses"][0]["next_exam_date"] == in10, d)

# ---- another student cannot touch these rows --------------------------------
st, _ = call("GET", f"/courses/{cid}/topics", None, tok_b)
check("student B cannot list A's topics -> 404", st == 404)
st, _ = call("PUT", f"/courses/{cid}", {"course_name": "Hacked"}, tok_b)
check("student B cannot edit A's course -> 404", st == 404)
st, _ = call("DELETE", f"/exams/{eid}", None, tok_b)
check("student B cannot delete A's exam -> 404", st == 404)
st, _ = call("PUT", f"/topics/{t1}", {"difficulty": 3}, tok_b)
check("student B cannot edit A's topic -> 404", st == 404)
st, d = call("GET", "/courses", None, tok_b)
check("student B sees no courses", st == 200 and d["courses"] == [], d)

# ---- cleanup ---------------------------------------------------------------
st, d = call("DELETE", f"/exams/{eid}", None, tok)
check("delete exam", st == 200, d)
st, d = call("GET", "/exams", None, tok)
check("deleted exam is gone", d["exams"] == [], d)
st, d = call("DELETE", f"/courses/{cid}", None, tok)
check("delete course (soft delete)", st == 200, d)
st, d = call("GET", "/courses", None, tok)
check("deleted course is hidden", d["courses"] == [], d)
st, _ = call("GET", f"/courses/{cid}/topics", None, tok)
check("topics of a deleted course -> 404", st == 404)
st, d = call("POST", "/courses", {"course_name": "Test Course"}, tok)
check("same name again restores the deleted course", st == 201 and d.get("restored") is True, d)

print()
print(f"{passed} passed, {failed} failed")
sys.exit(1 if failed else 0)
