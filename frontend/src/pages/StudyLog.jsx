import { useCallback, useEffect, useState } from "react";
import { Link } from "react-router-dom";
import api, { errorMessage } from "../api.js";
import { formatDate, mondayOf, toISO } from "../format.js";

export default function StudyLog() {
  const [topics, setTopics] = useState(null);
  const [sessions, setSessions] = useState([]);
  const [streak, setStreak] = useState(null);
  const [weekly, setWeekly] = useState([]);
  const [error, setError] = useState("");
  const [notice, setNotice] = useState("");

  const [topicId, setTopicId] = useState("");
  const [minutes, setMinutes] = useState("30");
  const [date, setDate] = useState(toISO(new Date()));

  const load = useCallback(async () => {
    try {
      const [t, s, st, w] = await Promise.all([
        api.get("/progress/topics"),
        api.get("/study-sessions", { params: { limit: 50 } }),
        api.get("/progress/streak"),
        api.get("/progress/weekly-hours"),
      ]);
      setTopics(t.data.topics);
      setSessions(s.data.sessions);
      setStreak(st.data.streak);
      setWeekly(w.data.weekly_hours);
    } catch (err) {
      setError(errorMessage(err));
    }
  }, []);

  useEffect(() => { load(); }, [load]);

  async function addSession(event) {
    event.preventDefault();
    setError(""); setNotice("");
    try {
      await api.post("/study-sessions", { topic_id: Number(topicId), duration_minutes: Number(minutes), session_date: date });
      setNotice("Study session saved.");
      await load();
    } catch (err) {
      setError(errorMessage(err));
    }
  }

  if (topics === null && !error) return <p className="center-note">Loading...</p>;

  const groups = {};
  (topics || []).forEach((topic) => {
    (groups[topic.course_name] = groups[topic.course_name] || []).push(topic);
  });
  const thisWeek = weekly.find((w) => w.week_start === mondayOf(new Date()));
  const days = (n) => `${n} ${n === 1 ? "day" : "days"}`;

  return (
    <div className="stack">
      <h1 className="h">Study Log</h1>
      {error && <p className="error" role="alert">{error}</p>}
      {notice && <p className="notice" role="status">{notice}</p>}

      <div className="row">
        <div className="card">
          <div className="sub">Study streak</div>
          <div className="k">{streak ? days(streak.current_streak) : "-"}</div>
          <div className="sub">Longest: {streak ? days(streak.longest_streak) : "-"}</div>
        </div>
        <div className="card">
          <div className="sub">Studied this week</div>
          <div className="k">{thisWeek ? Number(thisWeek.total_minutes) : 0} min</div>
          <div className="sub">{thisWeek ? `${thisWeek.sessions} sessions` : "No sessions yet"}</div>
        </div>
      </div>

      <section className="card" aria-label="Add a study session">
        <h2 className="t">Log a study session</h2>
        {topics && topics.length === 0 ? (
          <p className="sub">You have no topics yet. <Link to="/courses">Add a course and topics</Link> first.</p>
        ) : (
          <form className="inline-form" onSubmit={addSession}>
            <label htmlFor="log_topic">Topic</label>
            <select id="log_topic" value={topicId} required onChange={(e) => setTopicId(e.target.value)}>
              <option value="">Choose a topic</option>
              {Object.entries(groups).map(([course, list]) => (
                <optgroup key={course} label={course}>
                  {list.map((topic) => <option key={topic.topic_id} value={topic.topic_id}>{topic.topic_name}</option>)}
                </optgroup>
              ))}
            </select>
            <label htmlFor="log_minutes">Minutes</label>
            <input id="log_minutes" type="number" min="1" max="600" value={minutes} required
                   onChange={(e) => setMinutes(e.target.value)} />
            <label htmlFor="log_date">Date</label>
            <input id="log_date" type="date" max={toISO(new Date())} value={date} required
                   onChange={(e) => setDate(e.target.value)} />
            <button className="btn" type="submit">Save session</button>
          </form>
        )}
      </section>

      <section className="card" aria-label="Recent sessions">
        <h2 className="t">Recent sessions</h2>
        {sessions.length === 0 ? (
          <p className="sub">No study sessions yet.</p>
        ) : (
          <div className="table-wrap">
            <table className="table">
              <thead><tr><th>Date</th><th>Topic</th><th>Minutes</th></tr></thead>
              <tbody>
                {sessions.map((s) => (
                  <tr key={s.session_id}>
                    <td>{formatDate(s.session_date)}</td><td>{s.topic_name}</td><td>{s.duration_minutes}</td>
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
