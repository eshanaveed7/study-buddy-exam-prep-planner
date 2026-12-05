import { useCallback, useEffect, useState } from "react";
import { Link } from "react-router-dom";
import api, { errorMessage } from "../api.js";
import ExamCalendar from "../components/ExamCalendar.jsx";
import { daysText, formatDate, toISO } from "../format.js";

export default function Exams() {
  const [courses, setCourses] = useState(null);
  const [exams, setExams] = useState(null);
  const [error, setError] = useState("");
  const [showPast, setShowPast] = useState(false);

  const [courseId, setCourseId] = useState("");
  const [examType, setExamType] = useState("Final");
  const [examDate, setExamDate] = useState(toISO(new Date()));
  const [editing, setEditing] = useState(null); // {exam_id, exam_type, exam_date}

  const load = useCallback(async () => {
    try {
      const [courseRes, examRes] = await Promise.all([
        api.get("/courses"),
        api.get("/exams", { params: { include_past: 1 } }),
      ]);
      setCourses(courseRes.data.courses);
      setExams(examRes.data.exams);
    } catch (err) {
      setError(errorMessage(err));
    }
  }, []);

  useEffect(() => { load(); }, [load]);

  async function addExam(event) {
    event.preventDefault();
    setError("");
    try {
      await api.post("/exams", { course_id: Number(courseId), exam_type: examType, exam_date: examDate });
      await load();
    } catch (err) {
      setError(errorMessage(err));
    }
  }

  async function saveExam(event) {
    event.preventDefault();
    setError("");
    try {
      await api.put(`/exams/${editing.exam_id}`, { exam_type: editing.exam_type, exam_date: editing.exam_date });
      setEditing(null);
      await load();
    } catch (err) {
      setError(errorMessage(err));
    }
  }

  async function deleteExam(exam) {
    if (!window.confirm(`Delete the ${exam.course_name} ${exam.exam_type} exam?`)) return;
    setError("");
    try {
      await api.delete(`/exams/${exam.exam_id}`);
      await load();
    } catch (err) {
      setError(errorMessage(err));
    }
  }

  if (exams === null && !error) return <p className="center-note">Loading your exams...</p>;

  const visible = (exams || []).filter((exam) => showPast || exam.days_remaining >= 0);

  return (
    <div className="stack">
      <h1 className="h">Exams</h1>
      {error && <p className="error" role="alert">{error}</p>}

      <section className="card" aria-label="Add an exam">
        <h2 className="t">Add an exam</h2>
        {courses && courses.length === 0 ? (
          <p className="sub">You need a course first. <Link to="/courses">Add a course</Link></p>
        ) : (
          <form className="inline-form" onSubmit={addExam}>
            <label htmlFor="exam_course">Course</label>
            <select id="exam_course" value={courseId} required onChange={(e) => setCourseId(e.target.value)}>
              <option value="">Choose a course</option>
              {(courses || []).map((course) => (
                <option key={course.course_id} value={course.course_id}>{course.course_name}</option>
              ))}
            </select>
            <label htmlFor="exam_type">Exam type</label>
            <input id="exam_type" list="exam_types" value={examType} required maxLength={30}
                   onChange={(e) => setExamType(e.target.value)} />
            <datalist id="exam_types">
              <option value="Quiz" /><option value="Midterm" /><option value="Final" /><option value="Viva" />
            </datalist>
            <label htmlFor="exam_date">Date</label>
            <input id="exam_date" type="date" value={examDate} required onChange={(e) => setExamDate(e.target.value)} />
            <button className="btn" type="submit">Add exam</button>
          </form>
        )}
      </section>

      <section className="card" aria-label="Your exams">
        <div className="panel-head">
          <h2 className="t">Your exams</h2>
          <label className="check">
            <input type="checkbox" checked={showPast} onChange={(e) => setShowPast(e.target.checked)} />
            Show past exams
          </label>
        </div>
        {visible.length === 0 ? (
          <p className="sub">No exams to show.</p>
        ) : (
          <div className="table-wrap">
            <table className="table">
              <thead>
                <tr><th>Course</th><th>Type</th><th>Date</th><th>When</th><th>Actions</th></tr>
              </thead>
              <tbody>
                {visible.map((exam) =>
                  editing && editing.exam_id === exam.exam_id ? (
                    <tr key={exam.exam_id}>
                      <td colSpan={5}>
                        <form className="inline-form" onSubmit={saveExam}>
                          <input aria-label="Edit exam type" value={editing.exam_type} required maxLength={30}
                                 onChange={(e) => setEditing({ ...editing, exam_type: e.target.value })} />
                          <input aria-label="Edit exam date" type="date" value={editing.exam_date} required
                                 onChange={(e) => setEditing({ ...editing, exam_date: e.target.value })} />
                          <button className="btn" type="submit">Save</button>
                          <button className="btn btn-light" type="button" onClick={() => setEditing(null)}>Cancel</button>
                        </form>
                      </td>
                    </tr>
                  ) : (
                    <tr key={exam.exam_id}>
                      <td>{exam.course_name}</td>
                      <td>{exam.exam_type}</td>
                      <td>{formatDate(exam.exam_date)}</td>
                      <td className={exam.days_remaining < 0 ? "muted" : exam.days_remaining <= 7 ? "weak" : ""}>
                        {daysText(exam.days_remaining)}
                      </td>
                      <td className="actions">
                        <button className="btn btn-light" aria-label={`Edit ${exam.course_name} ${exam.exam_type}`}
                                onClick={() => setEditing({ exam_id: exam.exam_id, exam_type: exam.exam_type, exam_date: exam.exam_date })}>
                          Edit
                        </button>
                        <button className="btn btn-danger" aria-label={`Delete ${exam.course_name} ${exam.exam_type}`}
                                onClick={() => deleteExam(exam)}>
                          Delete
                        </button>
                      </td>
                    </tr>
                  )
                )}
              </tbody>
            </table>
          </div>
        )}
      </section>

      <section className="card" aria-label="Exam calendar">
        <ExamCalendar exams={exams || []} />
      </section>
    </div>
  );
}
