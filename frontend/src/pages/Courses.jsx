import { useCallback, useEffect, useRef, useState } from "react";
import { Link, useNavigate, useParams } from "react-router-dom";
import api, { errorMessage } from "../api.js";
import { DIFFICULTY, STATUS_CLASS, formatDate } from "../format.js";

export default function Courses() {
  const { courseId } = useParams();
  const navigate = useNavigate();
  const selectedId = courseId ? Number(courseId) : null;

  const [courses, setCourses] = useState(null);
  const [topics, setTopics] = useState(null);
  const [error, setError] = useState("");
  const [notice, setNotice] = useState("");

  const [newName, setNewName] = useState("");
  const [newCode, setNewCode] = useState("");
  const [editingCourse, setEditingCourse] = useState(false);
  const [courseName, setCourseName] = useState("");
  const [courseCode, setCourseCode] = useState("");

  const [topicName, setTopicName] = useState("");
  const [topicDifficulty, setTopicDifficulty] = useState("2");
  const [editingTopic, setEditingTopic] = useState(null); // {topic_id, topic_name, difficulty}

  const loadCourses = useCallback(async () => {
    try {
      const res = await api.get("/courses");
      setCourses(res.data.courses);
    } catch (err) {
      setError(errorMessage(err));
    }
  }, []);

  const latestTopics = useRef(0); // an old answer can never replace a newer one

  const loadTopics = useCallback(async (id) => {
    const mine = ++latestTopics.current;
    try {
      const res = await api.get(`/courses/${id}/topics`);
      if (mine === latestTopics.current) setTopics(res.data.topics);
    } catch (err) {
      if (mine === latestTopics.current) {
        setError(errorMessage(err));
        setTopics([]);
      }
    }
  }, []);

  useEffect(() => { loadCourses(); }, [loadCourses]);

  useEffect(() => {
    setTopics(null);
    setEditingTopic(null);
    setEditingCourse(false);
    latestTopics.current++;
    if (selectedId) loadTopics(selectedId);
  }, [selectedId, loadTopics]);

  const selected = courses ? courses.find((c) => c.course_id === selectedId) : null;

  function clearMessages() { setError(""); setNotice(""); }

  // ---- courses ----
  async function addCourse(event) {
    event.preventDefault();
    clearMessages();
    try {
      const res = await api.post("/courses", { course_name: newName, course_code: newCode });
      setNewName(""); setNewCode("");
      if (res.data.restored) setNotice("A deleted course with this name was restored.");
      await loadCourses();
      navigate(`/courses/${res.data.course.course_id}`);
    } catch (err) {
      setError(errorMessage(err));
    }
  }

  function startEditCourse() {
    setCourseName(selected.course_name);
    setCourseCode(selected.course_code || "");
    setEditingCourse(true);
  }

  async function saveCourse(event) {
    event.preventDefault();
    clearMessages();
    try {
      await api.put(`/courses/${selectedId}`, { course_name: courseName, course_code: courseCode });
      setEditingCourse(false);
      await loadCourses();
    } catch (err) {
      setError(errorMessage(err));
    }
  }

  async function deleteCourse() {
    if (!window.confirm(`Delete the course "${selected.course_name}"? You can add it again later.`)) return;
    clearMessages();
    try {
      await api.delete(`/courses/${selectedId}`);
      navigate("/courses");
      await loadCourses();
    } catch (err) {
      setError(errorMessage(err));
    }
  }

  // ---- topics ----
  async function addTopic(event) {
    event.preventDefault();
    clearMessages();
    try {
      const res = await api.post(`/courses/${selectedId}/topics`, {
        topic_name: topicName,
        difficulty: Number(topicDifficulty),
      });
      setTopicName("");
      if (res.data.restored) setNotice("A deleted topic with this name was restored.");
      await Promise.all([loadTopics(selectedId), loadCourses()]);
    } catch (err) {
      setError(errorMessage(err));
    }
  }

  async function saveTopic(event) {
    event.preventDefault();
    clearMessages();
    try {
      await api.put(`/topics/${editingTopic.topic_id}`, {
        topic_name: editingTopic.topic_name,
        difficulty: Number(editingTopic.difficulty),
      });
      setEditingTopic(null);
      await loadTopics(selectedId);
    } catch (err) {
      setError(errorMessage(err));
    }
  }

  async function deleteTopic(topic) {
    if (!window.confirm(`Delete the topic "${topic.topic_name}"?`)) return;
    clearMessages();
    try {
      await api.delete(`/topics/${topic.topic_id}`);
      await Promise.all([loadTopics(selectedId), loadCourses()]);
    } catch (err) {
      setError(errorMessage(err));
    }
  }

  if (courses === null && !error) return <p className="center-note">Loading your courses...</p>;

  return (
    <div className="stack">
      <h1 className="h">Courses and Topics</h1>
      {error && <p className="error" role="alert">{error}</p>}
      {notice && <p className="notice" role="status">{notice}</p>}

      <div className="split">
        <section className="card" aria-label="Your courses">
          <h2 className="t">Your courses</h2>
          {courses && courses.length === 0 && <p className="sub">No courses yet. Add your first one below.</p>}
          <ul className="course-list">
            {(courses || []).map((course) => (
              <li key={course.course_id}>
                <Link
                  to={`/courses/${course.course_id}`}
                  className={course.course_id === selectedId ? "course-item on" : "course-item"}
                >
                  <strong>{course.course_name}</strong>
                  <span className="sub">
                    {course.course_code ? `${course.course_code} · ` : ""}
                    {course.topic_count} {course.topic_count === 1 ? "topic" : "topics"}
                    {course.next_exam_date ? ` · exam ${formatDate(course.next_exam_date)}` : ""}
                  </span>
                </Link>
              </li>
            ))}
          </ul>

          <form className="stack-form" onSubmit={addCourse}>
            <h3 className="t">Add a course</h3>
            <label htmlFor="new_course_name">Course name</label>
            <input id="new_course_name" value={newName} required maxLength={100}
                   onChange={(e) => setNewName(e.target.value)} />
            <label htmlFor="new_course_code">Course code (optional)</label>
            <input id="new_course_code" value={newCode} maxLength={20}
                   onChange={(e) => setNewCode(e.target.value)} />
            <button className="btn" type="submit">Add course</button>
          </form>
        </section>

        <section className="card" aria-label="Topics">
          {!selectedId && <p className="sub">Select a course on the left to see and manage its topics.</p>}

          {selectedId && courses && !selected && (
            <p className="sub">This course was not found. <Link to="/courses">Back to courses</Link></p>
          )}

          {selected && (
            <>
              {editingCourse ? (
                <form className="inline-form" onSubmit={saveCourse}>
                  <label htmlFor="edit_course_name">Course name</label>
                  <input id="edit_course_name" value={courseName} required maxLength={100}
                         onChange={(e) => setCourseName(e.target.value)} />
                  <label htmlFor="edit_course_code">Course code</label>
                  <input id="edit_course_code" value={courseCode} maxLength={20}
                         onChange={(e) => setCourseCode(e.target.value)} />
                  <button className="btn" type="submit">Save</button>
                  <button className="btn btn-light" type="button" onClick={() => setEditingCourse(false)}>Cancel</button>
                </form>
              ) : (
                <div className="panel-head">
                  <div>
                    <h2 className="t">{selected.course_name}</h2>
                    <div className="sub">{selected.course_code || "No course code"}</div>
                  </div>
                  <div className="actions">
                    <button className="btn btn-light" onClick={startEditCourse}>Edit course</button>
                    <button className="btn btn-danger" onClick={deleteCourse}>Delete course</button>
                  </div>
                </div>
              )}

              <h3 className="t">Topics</h3>
              {topics === null && <p className="sub">Loading topics...</p>}
              {topics && topics.length === 0 && <p className="sub">No topics yet. Add the first one below.</p>}
              {topics && topics.length > 0 && (
                <div className="table-wrap">
                  <table className="table">
                    <thead>
                      <tr>
                        <th>Topic</th><th>Difficulty</th><th>Average score</th>
                        <th>Attempts</th><th>Last studied</th><th>Status</th><th>Actions</th>
                      </tr>
                    </thead>
                    <tbody>
                      {topics.map((topic) =>
                        editingTopic && editingTopic.topic_id === topic.topic_id ? (
                          <tr key={topic.topic_id}>
                            <td colSpan={7}>
                              <form className="inline-form" onSubmit={saveTopic}>
                                <input aria-label="Edit topic name" value={editingTopic.topic_name} required maxLength={150}
                                       onChange={(e) => setEditingTopic({ ...editingTopic, topic_name: e.target.value })} />
                                <select aria-label="Edit difficulty" value={editingTopic.difficulty}
                                        onChange={(e) => setEditingTopic({ ...editingTopic, difficulty: e.target.value })}>
                                  <option value="1">Easy</option>
                                  <option value="2">Medium</option>
                                  <option value="3">Hard</option>
                                </select>
                                <button className="btn" type="submit">Save</button>
                                <button className="btn btn-light" type="button" onClick={() => setEditingTopic(null)}>Cancel</button>
                              </form>
                            </td>
                          </tr>
                        ) : (
                          <tr key={topic.topic_id}>
                            <td>{topic.topic_name}</td>
                            <td>{DIFFICULTY[topic.difficulty]}</td>
                            <td>{topic.attempts_count > 0 ? `${Math.round(topic.avg_score)}%` : "-"}</td>
                            <td>{topic.attempts_count}</td>
                            <td>{formatDate(topic.last_studied)}</td>
                            <td className={STATUS_CLASS[topic.status]}>{topic.status}</td>
                            <td className="actions">
                              <button className="btn btn-light" aria-label={`Edit ${topic.topic_name}`}
                                      onClick={() => setEditingTopic({ topic_id: topic.topic_id, topic_name: topic.topic_name, difficulty: String(topic.difficulty) })}>
                                Edit
                              </button>
                              <button className="btn btn-danger" aria-label={`Delete ${topic.topic_name}`}
                                      onClick={() => deleteTopic(topic)}>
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

              <form className="inline-form top-gap" onSubmit={addTopic}>
                <label htmlFor="topic_name">Topic name</label>
                <input id="topic_name" value={topicName} required maxLength={150}
                       onChange={(e) => setTopicName(e.target.value)} />
                <label htmlFor="topic_difficulty">Difficulty</label>
                <select id="topic_difficulty" value={topicDifficulty}
                        onChange={(e) => setTopicDifficulty(e.target.value)}>
                  <option value="1">Easy</option>
                  <option value="2">Medium</option>
                  <option value="3">Hard</option>
                </select>
                <button className="btn" type="submit">Add topic</button>
              </form>
            </>
          )}
        </section>
      </div>
    </div>
  );
}
