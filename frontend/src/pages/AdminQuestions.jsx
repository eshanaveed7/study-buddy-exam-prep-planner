import { useCallback, useEffect, useRef, useState } from "react";
import api, { errorMessage } from "../api.js";
import AdminTabs from "../components/AdminTabs.jsx";
import QuestionForm from "../components/QuestionForm.jsx";

export default function AdminQuestions() {
  const [topics, setTopics] = useState(null);
  const [topicId, setTopicId] = useState("");
  const [questions, setQuestions] = useState([]);
  const [editing, setEditing] = useState(null);
  const [error, setError] = useState("");
  const [notice, setNotice] = useState("");

  const loadTopics = useCallback(async () => {
    try {
      const res = await api.get("/admin/topics");
      setTopics(res.data.topics);
    } catch (err) {
      setError(errorMessage(err));
    }
  }, []);

  const latest = useRef(0); // an old answer can never replace a newer one

  const loadQuestions = useCallback(async (id) => {
    const mine = ++latest.current;
    try {
      const res = await api.get("/admin/questions", { params: { topic_id: id } });
      if (mine === latest.current) setQuestions(res.data.questions);
    } catch (err) {
      if (mine === latest.current) setError(errorMessage(err));
    }
  }, []);

  useEffect(() => { loadTopics(); }, [loadTopics]);
  useEffect(() => {
    setEditing(null);
    setQuestions([]);
    latest.current++;
    if (topicId) loadQuestions(topicId);
  }, [topicId, loadQuestions]);

  async function add(values) {
    setError(""); setNotice("");
    try {
      await api.post("/admin/questions", { topic_id: Number(topicId), ...values });
      setNotice("Question added.");
      await Promise.all([loadQuestions(topicId), loadTopics()]);
    } catch (err) {
      setError(errorMessage(err));
    }
  }

  async function save(values) {
    setError(""); setNotice("");
    try {
      await api.put(`/admin/questions/${editing.question_id}`, values);
      setEditing(null);
      setNotice("Question updated.");
      await loadQuestions(topicId);
    } catch (err) {
      setError(errorMessage(err));
    }
  }

  async function remove(question) {
    if (!window.confirm("Delete this question?")) return;
    setError(""); setNotice("");
    try {
      await api.delete(`/admin/questions/${question.question_id}`);
      setNotice("Question deleted.");
      await Promise.all([loadQuestions(topicId), loadTopics()]);
    } catch (err) {
      setError(errorMessage(err));
    }
  }

  // Group the topics as "Course (owner)" for the drop-down.
  const groups = {};
  (topics || []).forEach((t) => {
    const key = `${t.course_name} (${t.owner})`;
    (groups[key] = groups[key] || []).push(t);
  });

  return (
    <div className="stack">
      <h1 className="h">Admin panel</h1>
      <AdminTabs />
      {error && <p className="error" role="alert">{error}</p>}
      {notice && <p className="notice" role="status">{notice}</p>}

      <section className="card" aria-label="Choose a topic">
        <h2 className="t">Question bank</h2>
        <label htmlFor="admin_topic">Topic</label>{" "}
        <select id="admin_topic" value={topicId} onChange={(e) => setTopicId(e.target.value)}>
          <option value="">Choose a topic</option>
          {Object.entries(groups).map(([label, list]) => (
            <optgroup key={label} label={label}>
              {list.map((t) => (
                <option key={t.topic_id} value={t.topic_id}>{t.topic_name} ({t.question_count} questions)</option>
              ))}
            </optgroup>
          ))}
        </select>
      </section>

      {topicId && (
        <>
          <section className="card" aria-label="Questions">
            <h2 className="t">Questions in this topic</h2>
            {questions.length === 0 && <p className="sub">No questions yet. Add the first one below.</p>}
            {questions.map((q) =>
              editing && editing.question_id === q.question_id ? (
                <div className="note-row" key={q.question_id}>
                  <QuestionForm idPrefix="edit" initial={q} submitLabel="Save question"
                                onSubmit={save} onCancel={() => setEditing(null)} />
                </div>
              ) : (
                <div className="note-row" key={q.question_id}>
                  <div>
                    <strong>{q.question_text}</strong>
                    <div className="sub">
                      A. {q.option_a} · B. {q.option_b}
                      {q.option_c ? ` · C. ${q.option_c}` : ""}{q.option_d ? ` · D. ${q.option_d}` : ""}
                    </div>
                    <div className="good">Correct answer: {q.correct_option}</div>
                  </div>
                  <div className="actions">
                    <button className="btn btn-light" aria-label={`Edit question ${q.question_id}`}
                            onClick={() => setEditing(q)}>Edit</button>
                    <button className="btn btn-danger" aria-label={`Delete question ${q.question_id}`}
                            onClick={() => remove(q)}>Delete</button>
                  </div>
                </div>
              )
            )}
          </section>

          <section className="card" aria-label="Add a question">
            <h2 className="t">Add a question</h2>
            <QuestionForm key={questions.length} idPrefix="new" initial={{}} submitLabel="Add question" onSubmit={add} />
          </section>
        </>
      )}
    </div>
  );
}
