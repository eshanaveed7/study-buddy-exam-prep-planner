import { useEffect, useState } from "react";
import api, { errorMessage } from "../api.js";
import AdminTabs from "../components/AdminTabs.jsx";
import { formatDateTime } from "../format.js";

export default function AdminOverview() {
  const [stats, setStats] = useState(null);
  const [missed, setMissed] = useState([]);
  const [log, setLog] = useState([]);
  const [error, setError] = useState("");

  useEffect(() => {
    Promise.all([
      api.get("/admin/stats"),
      api.get("/admin/reports/most-missed", { params: { limit: 10 } }),
      api.get("/admin/activity-log", { params: { limit: 20 } }),
    ])
      .then(([s, m, l]) => {
        setStats(s.data.stats);
        setMissed(m.data.most_missed);
        setLog(l.data.activity_log);
      })
      .catch((err) => setError(errorMessage(err)));
  }, []);

  if (!stats && !error) return <p className="center-note">Loading...</p>;

  const cards = stats && [
    ["Students", stats.students],
    ["Admins", stats.admins],
    ["Courses", stats.courses],
    ["Topics", stats.topics],
    ["Questions", stats.questions],
    ["Upcoming exams", stats.upcoming_exams],
    ["Quizzes taken", stats.quiz_attempts],
    ["Average quiz score", stats.avg_quiz_score === null ? "-" : `${Number(stats.avg_quiz_score)}%`],
    ["Study time", `${Math.round(Number(stats.study_minutes) / 60)} h`],
    ["Quizzes (last 7 days)", stats.quizzes_last_7_days],
    ["Study sessions (last 7 days)", stats.sessions_last_7_days],
  ];

  return (
    <div className="stack">
      <h1 className="h">Admin panel</h1>
      <AdminTabs />
      {error && <p className="error" role="alert">{error}</p>}

      {cards && (
        <section aria-label="Statistics" className="stat-grid">
          {cards.map(([label, value]) => (
            <div className="card" key={label}>
              <div className="sub">{label}</div>
              <div className="k small">{value}</div>
            </div>
          ))}
        </section>
      )}

      <section className="card" aria-label="Most-missed questions">
        <h2 className="t">Most-missed questions (all students)</h2>
        {missed.length === 0 ? (
          <p className="sub">No wrong answers recorded yet.</p>
        ) : (
          <div className="table-wrap">
            <table className="table">
              <thead><tr><th>Question</th><th>Topic</th><th>Wrong / answered</th><th>Miss rate</th></tr></thead>
              <tbody>
                {missed.map((m) => (
                  <tr key={m.question_id}>
                    <td>{m.question_text}</td><td>{m.topic_name}</td>
                    <td>{Number(m.times_wrong)} / {Number(m.times_answered)}</td>
                    <td className="weak">{Number(m.miss_rate)}%</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </section>

      <section className="card" aria-label="Activity log">
        <h2 className="t">Recent activity</h2>
        {log.length === 0 ? (
          <p className="sub">No activity yet.</p>
        ) : (
          <div className="table-wrap">
            <table className="table">
              <thead><tr><th>When</th><th>User</th><th>Action</th></tr></thead>
              <tbody>
                {log.map((row) => (
                  <tr key={row.log_id}>
                    <td>{formatDateTime(row.created_at)}</td>
                    <td>{row.full_name || "(deleted user)"}</td>
                    <td>{row.action}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </section>
    </div>
  );
}
