import { useEffect, useState } from "react";
import { Bar, BarChart, CartesianGrid, ResponsiveContainer, Tooltip, XAxis, YAxis } from "recharts";
import api, { errorMessage } from "../api.js";
import { downloadQuizCsv } from "../download.js";
import { formatDay } from "../format.js";

export default function Reports() {
  const [courses, setCourses] = useState(null);
  const [week, setWeek] = useState(null);
  const [missed, setMissed] = useState(null);
  const [error, setError] = useState("");

  useEffect(() => {
    Promise.all([
      api.get("/reports/courses"),
      api.get("/reports/weekly-summary"),
      api.get("/reports/most-missed", { params: { limit: 10 } }),
    ])
      .then(([c, w, m]) => {
        setCourses(c.data.courses);
        setWeek(w.data.summary);
        setMissed(m.data.most_missed);
      })
      .catch((err) => setError(errorMessage(err)));
  }, []);

  async function download() {
    setError("");
    try {
      await downloadQuizCsv();
    } catch (err) {
      setError(errorMessage(err));
    }
  }

  if (!courses && !error) return <p className="center-note">Loading your reports...</p>;
  if (!courses) return <p className="error" role="alert">{error}</p>;

  const courseChart = courses
    .filter((c) => c.avg_score !== null)
    .map((c) => ({ course: c.course_name, score: Number(c.avg_score) }));
  const dayChart = week.per_day.map((d) => ({ day: formatDay(d.session_date), minutes: Number(d.minutes) }));

  return (
    <div className="stack">
      <div className="panel-head">
        <h1 className="h">Reports</h1>
        <button className="btn btn-light" onClick={download}>Download quiz history (CSV)</button>
      </div>
      {error && <p className="error" role="alert">{error}</p>}

      <section aria-label="Weekly summary" className="stack">
        <h2 className="t">Last 7 days</h2>
        <div className="row">
          <div className="card"><div className="sub">Study time</div><div className="k">{Number(week.study_minutes)} min</div><div className="sub">{Number(week.sessions)} sessions</div></div>
          <div className="card"><div className="sub">Days studied</div><div className="k">{Number(week.days_studied)} of 7</div></div>
          <div className="card"><div className="sub">Quizzes taken</div><div className="k">{Number(week.quizzes_taken)}</div></div>
          <div className="card"><div className="sub">Average quiz score</div><div className="k">{week.avg_score === null ? "-" : `${Number(week.avg_score)}%`}</div></div>
        </div>
        {dayChart.length > 0 && (
          <div className="card">
            <h3 className="t">Minutes studied per day</h3>
            <div style={{ width: "100%", height: 220 }}>
              <ResponsiveContainer>
                <BarChart data={dayChart}>
                  <CartesianGrid strokeDasharray="3 3" vertical={false} />
                  <XAxis dataKey="day" /><YAxis />
                  <Tooltip formatter={(v) => [`${v} min`, "Studied"]} />
                  <Bar dataKey="minutes" fill="#3B5BDB" radius={[6, 6, 0, 0]} />
                </BarChart>
              </ResponsiveContainer>
            </div>
          </div>
        )}
      </section>

      <section className="card" aria-label="Course performance">
        <h2 className="t">Course performance</h2>
        {courses.length === 0 ? (
          <p className="sub">No courses yet.</p>
        ) : (
          <div className="table-wrap">
            <table className="table">
              <thead><tr><th>Course</th><th>Quiz attempts</th><th>Average score</th><th>Study time</th></tr></thead>
              <tbody>
                {courses.map((c) => (
                  <tr key={c.course_id}>
                    <td>{c.course_name}</td>
                    <td>{c.quiz_attempts}</td>
                    <td>{c.avg_score === null ? "-" : `${Number(c.avg_score)}%`}</td>
                    <td>{Number(c.study_minutes)} min</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
        {courseChart.length > 0 && (
          <div style={{ width: "100%", height: 240, marginTop: 16 }}>
            <ResponsiveContainer>
              <BarChart data={courseChart}>
                <CartesianGrid strokeDasharray="3 3" vertical={false} />
                <XAxis dataKey="course" /><YAxis domain={[0, 100]} />
                <Tooltip formatter={(v) => [`${v}%`, "Average score"]} />
                <Bar dataKey="score" fill="#3B5BDB" radius={[6, 6, 0, 0]} />
              </BarChart>
            </ResponsiveContainer>
          </div>
        )}
      </section>

      <section className="card" aria-label="Most-missed questions">
        <h2 className="t">Most-missed questions</h2>
        {missed.length === 0 ? (
          <p className="sub">You have not missed any questions yet. Take a quiz first.</p>
        ) : (
          <div className="table-wrap">
            <table className="table">
              <thead><tr><th>Question</th><th>Topic</th><th>Wrong / answered</th><th>Miss rate</th><th>Correct answer</th></tr></thead>
              <tbody>
                {missed.map((m) => (
                  <tr key={m.question_id}>
                    <td>{m.question_text}</td>
                    <td>{m.topic_name}</td>
                    <td>{Number(m.times_wrong)} / {Number(m.times_answered)}</td>
                    <td className="weak">{Number(m.miss_rate)}%</td>
                    <td>{m.correct_option}</td>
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
