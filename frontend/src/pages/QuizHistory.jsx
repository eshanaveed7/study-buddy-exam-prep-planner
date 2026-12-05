import { useEffect, useState } from "react";
import { Link } from "react-router-dom";
import api, { errorMessage } from "../api.js";
import QuizTabs from "../components/QuizTabs.jsx";
import { downloadQuizCsv } from "../download.js";
import { formatDateTime } from "../format.js";

export default function QuizHistory() {
  const [attempts, setAttempts] = useState(null);
  const [error, setError] = useState("");

  useEffect(() => {
    api.get("/quiz/attempts", { params: { limit: 100 } })
      .then((res) => setAttempts(res.data.attempts))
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

  return (
    <div className="stack">
      <h1 className="h">Quiz</h1>
      <QuizTabs />
      {error && <p className="error" role="alert">{error}</p>}
      <section className="card" aria-label="Quiz history">
        <div className="panel-head">
          <h2 className="t">Quiz history</h2>
          <button className="btn btn-light" onClick={download}>Download CSV</button>
        </div>
        {attempts === null && !error && <p className="sub">Loading...</p>}
        {attempts && attempts.length === 0 && (
          <p className="sub">No quizzes yet. <Link to="/quiz">Take your first quiz</Link></p>
        )}
        {attempts && attempts.length > 0 && (
          <div className="table-wrap">
            <table className="table">
              <thead><tr><th>Date</th><th>Course</th><th>Topic</th><th>Score</th><th>Answers</th></tr></thead>
              <tbody>
                {attempts.map((attempt) => (
                  <tr key={attempt.attempt_id}>
                    <td>{formatDateTime(attempt.attempted_at)}</td>
                    <td>{attempt.course_name}</td>
                    <td>{attempt.topic_name}</td>
                    <td>{attempt.score === null ? "-" : `${Number(attempt.score)}%`}</td>
                    <td><Link to={`/quiz/attempts/${attempt.attempt_id}`}>Review</Link></td>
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
