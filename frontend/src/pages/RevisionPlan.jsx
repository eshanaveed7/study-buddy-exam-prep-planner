import { useCallback, useEffect, useRef, useState } from "react";
import { Link, useSearchParams } from "react-router-dom";
import api, { errorMessage } from "../api.js";
import { formatDate, formatDay, toISO } from "../format.js";

const LEVEL_CLASS = { Ready: "good", "Getting there": "mid", "Needs work": "weak" };

export default function RevisionPlan() {
  const [params, setParams] = useSearchParams();
  const [exams, setExams] = useState(null);
  const [plan, setPlan] = useState([]);
  const [readiness, setReadiness] = useState(null);
  const [error, setError] = useState("");
  const [notice, setNotice] = useState("");
  const [minutes, setMinutes] = useState("120");
  const [busy, setBusy] = useState(false);

  const examId = Number(params.get("exam")) || (exams && exams[0] ? exams[0].exam_id : null);

  useEffect(() => {
    api.get("/exams")
      .then((res) => setExams(res.data.exams))
      .catch((err) => setError(errorMessage(err)));
  }, []);

  const latest = useRef(0); // an old answer can never replace a newer one

  const loadPlan = useCallback(async (id) => {
    const mine = ++latest.current;
    setPlan([]); setReadiness(null);
    try {
      const [planRes, readyRes] = await Promise.all([
        api.get(`/exams/${id}/revision-plan`),
        api.get(`/progress/readiness/${id}`),
      ]);
      if (mine !== latest.current) return;
      setPlan(planRes.data.plan);
      setReadiness(readyRes.data.readiness);
    } catch (err) {
      if (mine === latest.current) setError(errorMessage(err));
    }
  }, []);

  useEffect(() => {
    setError(""); setNotice("");
    if (examId) loadPlan(examId);
  }, [examId, loadPlan]);

  async function generate(event) {
    event.preventDefault();
    setError(""); setNotice(""); setBusy(true);
    try {
      const res = await api.post(`/exams/${examId}/revision-plan`, { daily_minutes: Number(minutes) });
      setPlan(res.data.plan);
      setNotice(`Plan ready: ${res.data.summary.days} days, ${res.data.summary.total_minutes} minutes in total.`);
    } catch (err) {
      setError(errorMessage(err));
    }
    setBusy(false);
  }

  async function setStatus(item, status) {
    setError("");
    try {
      await api.put(`/revision-plan/${item.plan_id}`, { status });
      setPlan((old) => old.map((p) => (p.plan_id === item.plan_id ? { ...p, status } : p)));
    } catch (err) {
      setError(errorMessage(err));
    }
  }

  if (exams === null && !error) return <p className="center-note">Loading...</p>;

  const exam = exams && exams.find((e) => e.exam_id === examId);
  const total = plan.reduce((sum, p) => sum + p.planned_minutes, 0);
  const done = plan.filter((p) => p.status === "done").reduce((sum, p) => sum + p.planned_minutes, 0);
  const todayISO = toISO(new Date());
  const days = {};
  plan.forEach((p) => (days[p.plan_date] = days[p.plan_date] || []).push(p));

  return (
    <div className="stack">
      <h1 className="h">Revision Plan</h1>
      {error && <p className="error" role="alert">{error}</p>}
      {notice && <p className="notice" role="status">{notice}</p>}

      {exams && exams.length === 0 ? (
        <div className="card">
          <p>You have no upcoming exams.</p>
          <p className="sub"><Link to="/exams">Add an exam</Link> to get a revision plan.</p>
        </div>
      ) : (
        <>
          <section className="card" aria-label="Choose an exam">
            <form className="inline-form" onSubmit={generate}>
              <label htmlFor="plan_exam">Exam</label>
              <select id="plan_exam" value={examId || ""} onChange={(e) => setParams({ exam: e.target.value })}>
                {(exams || []).map((e) => (
                  <option key={e.exam_id} value={e.exam_id}>
                    {e.course_name} {e.exam_type} ({formatDate(e.exam_date)})
                  </option>
                ))}
              </select>
              <label htmlFor="plan_minutes">Study minutes per day</label>
              <input id="plan_minutes" type="number" min="30" max="600" step="30" value={minutes} required
                     onChange={(e) => setMinutes(e.target.value)} />
              <button className="btn" type="submit" disabled={busy}>
                {busy ? "Creating..." : plan.length > 0 ? "Regenerate plan" : "Generate plan"}
              </button>
            </form>
            <p className="sub top-gap">
              Weak and hard topics get more time. Exams that are close get extra time each day.
              Days you already marked done are kept when you regenerate.
            </p>
          </section>

          {exam && readiness && (
            <div className="row">
              <div className="card">
                <div className="sub">Exam readiness</div>
                <div className="k">{Math.round(readiness.readiness_pct)}%</div>
                <div className={`sub ${LEVEL_CLASS[readiness.readiness_level] || ""}`}>{readiness.readiness_level}</div>
              </div>
              <div className="card">
                <div className="sub">Topics attempted</div>
                <div className="k">{Number(readiness.topics_attempted)} of {Number(readiness.topics_total)}</div>
                <div className="sub">{readiness.days_remaining} days until the exam</div>
              </div>
              <div className="card">
                <div className="sub">Plan progress</div>
                <div className="k">{total > 0 ? Math.round((done / total) * 100) : 0}%</div>
                <div className="sub">{done} of {total} minutes done</div>
              </div>
            </div>
          )}

          <section className="card" aria-label="Plan">
            <h2 className="t">Day by day</h2>
            {plan.length === 0 ? (
              <p className="sub">No plan yet for this exam. Press "Generate plan".</p>
            ) : (
              Object.entries(days).map(([date, items]) => (
                <div className={date === todayISO ? "plan-day today" : "plan-day"} key={date}>
                  <h3 className="day-title">
                    {formatDay(date)}{date === todayISO ? " (today)" : ""}
                    <span className="sub"> · {items.reduce((s, p) => s + p.planned_minutes, 0)} min</span>
                  </h3>
                  {items.map((item) => (
                    <div className="plan-row" key={item.plan_id}>
                      <span className={item.status === "done" ? "struck" : ""}>{item.topic_name}</span>
                      <span className="sub">{item.planned_minutes} min</span>
                      <span className="actions">
                        {item.status === "pending" ? (
                          <>
                            <button className="btn btn-light" aria-label={`Mark ${item.topic_name} on ${formatDay(date)} done`}
                                    onClick={() => setStatus(item, "done")}>Done</button>
                            <button className="btn btn-light" aria-label={`Skip ${item.topic_name} on ${formatDay(date)}`}
                                    onClick={() => setStatus(item, "skipped")}>Skip</button>
                          </>
                        ) : (
                          <>
                            <span className={item.status === "done" ? "good" : "muted"}>
                              {item.status === "done" ? "Done" : "Skipped"}
                            </span>
                            <button className="btn btn-light" aria-label={`Undo ${item.topic_name} on ${formatDay(date)}`}
                                    onClick={() => setStatus(item, "pending")}>Undo</button>
                          </>
                        )}
                      </span>
                    </div>
                  ))}
                </div>
              ))
            )}
          </section>
        </>
      )}
    </div>
  );
}
