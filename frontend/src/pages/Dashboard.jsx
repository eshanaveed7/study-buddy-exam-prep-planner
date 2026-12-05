import { useCallback, useEffect, useState } from "react";
import { Link } from "react-router-dom";
import { Bar, BarChart, CartesianGrid, ResponsiveContainer, Tooltip, XAxis, YAxis } from "recharts";
import api, { errorMessage } from "../api.js";
import { useAuth } from "../auth.jsx";

function formatDate(isoDate) {
  return new Date(`${isoDate}T00:00:00`).toLocaleDateString("en-GB", {
    day: "numeric", month: "short", year: "numeric",
  });
}

function shortDate(isoDate) {
  return new Date(`${isoDate}T00:00:00`).toLocaleDateString("en-GB", { day: "numeric", month: "short" });
}

// "2026-11-30" style date of the Monday of the current week (weeks start on Monday)
function thisMonday() {
  const now = new Date();
  now.setDate(now.getDate() - ((now.getDay() + 6) % 7));
  const pad = (n) => String(n).padStart(2, "0");
  return `${now.getFullYear()}-${pad(now.getMonth() + 1)}-${pad(now.getDate())}`;
}

const LEVEL_CLASS = { Ready: "good", "Getting there": "mid", "Needs work": "weak" };

export default function Dashboard() {
  const { user } = useAuth();
  const [data, setData] = useState(null);
  const [error, setError] = useState("");
  const [notice, setNotice] = useState("");
  const [busy, setBusy] = useState(false);

  const load = useCallback(() => {
    api.get("/dashboard")
      .then((res) => setData(res.data))
      .catch((err) => setError(errorMessage(err)));
  }, []);

  useEffect(load, [load]);

  async function generatePlan() {
    setNotice("");
    setBusy(true);
    try {
      const res = await api.post(`/exams/${data.next_exam.exam_id}/revision-plan`, { daily_minutes: 120 });
      setNotice(`Revision plan created: ${res.data.summary.days} days, ${res.data.summary.total_minutes} minutes.`);
      load();
    } catch (err) {
      setNotice(errorMessage(err));
    }
    setBusy(false);
  }

  async function markDone(item) {
    try {
      await api.put(`/revision-plan/${item.plan_id}`, { status: "done" });
      setData((old) => ({
        ...old,
        today_plan: old.today_plan.map((p) => (p.plan_id === item.plan_id ? { ...p, status: "done" } : p)),
      }));
    } catch (err) {
      setNotice(errorMessage(err));
    }
  }

  if (error) return <p className="error" role="alert">{error}</p>;
  if (!data) return <p className="center-note">Loading your dashboard...</p>;

  const { streak, next_exam: exam, readiness, weak_topics: weak, weekly_hours: weekly, today_plan: plan } = data;
  const thisWeek = weekly.find((w) => w.week_start === thisMonday());
  const chartData = weekly.map((w) => ({ week: shortDate(w.week_start), hours: Number(w.study_hours) }));

  return (
    <div className="stack">
      <div>
        <h1 className="h">Welcome back, {user.full_name.split(" ")[0]}</h1>
        <div className="sub">
          {exam
            ? `${exam.days_remaining} days until your ${exam.course_name} ${exam.exam_type}`
            : "No upcoming exams yet."}
        </div>
      </div>

      {notice && <p className="notice" role="status">{notice}</p>}

      <div className="row">
        <div className="card">
          <div className="sub">Study streak</div>
          <div className="k">{streak.current_streak} {streak.current_streak === 1 ? "day" : "days"}</div>
          <div className="sub">Longest: {streak.longest_streak} days</div>
        </div>
        <div className="card">
          <div className="sub">Next exam</div>
          {exam ? (
            <>
              <div className="k small">{exam.course_name}</div>
              <div className="sub">{exam.exam_type} · {formatDate(exam.exam_date)} · {exam.days_remaining} days left</div>
            </>
          ) : (
            <>
              <div className="k small">None yet</div>
              <div className="sub"><Link to="/exams">Add an exam</Link></div>
            </>
          )}
        </div>
        <div className="card">
          <div className="sub">Exam readiness</div>
          {readiness ? (
            <>
              <div className="k">{Math.round(readiness.readiness_pct)}%</div>
              <div className={`sub ${LEVEL_CLASS[readiness.readiness_level] || ""}`}>{readiness.readiness_level}</div>
            </>
          ) : (
            <div className="k">-</div>
          )}
        </div>
        <div className="card">
          <div className="sub">Studied this week</div>
          <div className="k">{thisWeek ? Number(thisWeek.study_hours).toFixed(1) : "0.0"} h</div>
          <div className="sub">{thisWeek ? `${thisWeek.sessions} sessions` : "No sessions yet"}</div>
        </div>
      </div>

      <div className="row">
        <div className="card">
          <h2 className="t">Weekly study hours</h2>
          {chartData.length === 0 ? (
            <p className="sub">Log your first study session to see this chart.</p>
          ) : (
            <div style={{ width: "100%", height: 240 }}>
              <ResponsiveContainer>
                <BarChart data={chartData}>
                  <CartesianGrid strokeDasharray="3 3" vertical={false} />
                  <XAxis dataKey="week" />
                  <YAxis />
                  <Tooltip formatter={(value) => [`${value} h`, "Studied"]} />
                  <Bar dataKey="hours" fill="#3B5BDB" radius={[6, 6, 0, 0]} />
                </BarChart>
              </ResponsiveContainer>
            </div>
          )}
        </div>

        <div className="card">
          <h2 className="t">Weakest topics</h2>
          {weak.length === 0 ? (
            <p className="sub">Take a quiz to find out which topics need work.</p>
          ) : (
            weak.map((topic) => (
              <div className="topic-row" key={`${topic.course_name}-${topic.topic_name}`}>
                <div className="topic-head">
                  <span>{topic.topic_name} <span className="sub">({topic.course_name})</span></span>
                  <span className={topic.status === "Weak" ? "weak" : "mid"}>{Math.round(topic.avg_score)}%</span>
                </div>
                <div className="bar"><i style={{ width: `${Math.max(2, topic.avg_score)}%` }} /></div>
              </div>
            ))
          )}
          {exam && (
            <button className="btn" onClick={generatePlan} disabled={busy}>
              {busy ? "Creating plan..." : "Generate revision plan"}
            </button>
          )}
        </div>
      </div>

      <div className="card">
        <h2 className="t">Today's revision plan</h2>
        {plan.length === 0 ? (
          <p className="sub">
            {exam ? "Nothing planned for today. Use \"Generate revision plan\" above." : "Add an exam to get a revision plan."}
          </p>
        ) : (
          plan.map((item) => (
            <div className="plan-row" key={item.plan_id}>
              <span>{item.topic_name}</span>
              <span className="sub">{item.planned_minutes} min</span>
              {item.status === "done" ? (
                <span className="good">Done</span>
              ) : (
                <button className="btn btn-light" onClick={() => markDone(item)}>Mark done</button>
              )}
            </div>
          ))
        )}
      </div>

      {data.unread_notifications > 0 && (
        <p className="sub">
          You have {data.unread_notifications} unread {data.unread_notifications === 1 ? "notification" : "notifications"}.{" "}
          <Link to="/notifications">Open</Link>
        </p>
      )}
      {courses_hint(weak, exam)}
    </div>
  );
}

// A friendly hint for brand-new accounts that have nothing yet.
function courses_hint(weak, exam) {
  if (weak.length === 0 && !exam) {
    return (
      <div className="card">
        <h2 className="t">Get started</h2>
        <p>Add your first course, then its topics and exam dates. <Link to="/courses">Go to Courses</Link></p>
      </div>
    );
  }
  return null;
}
