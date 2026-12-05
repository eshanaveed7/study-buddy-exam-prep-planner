import { useEffect, useRef, useState } from "react";
import { Link } from "react-router-dom";
import api, { errorMessage } from "../api.js";
import QuizTabs from "../components/QuizTabs.jsx";
import { OPTION_LETTERS, optionText } from "../format.js";

const SECONDS_PER_QUESTION = 60;

function clock(total) {
  const seconds = Math.max(0, total);
  return `${Math.floor(seconds / 60)}:${String(seconds % 60).padStart(2, "0")}`;
}

export default function Quiz() {
  const [topics, setTopics] = useState(null);
  const [error, setError] = useState("");
  const [topicId, setTopicId] = useState("");
  const [count, setCount] = useState("10");
  const [phase, setPhase] = useState("setup"); // setup, running or result
  const [questions, setQuestions] = useState([]);
  const [index, setIndex] = useState(0);
  const [answers, setAnswers] = useState({});
  const [secondsLeft, setSecondsLeft] = useState(0);
  const [result, setResult] = useState(null);
  const [busy, setBusy] = useState(false);

  // Refs hold the latest values, so the timer can submit without stale data.
  const questionsRef = useRef([]);
  const answersRef = useRef({});
  const topicRef = useRef("");
  const submittingRef = useRef(false);

  useEffect(() => {
    api.get("/progress/topics")
      .then((res) => setTopics(res.data.topics))
      .catch((err) => setError(errorMessage(err)));
  }, []);

  // Count down once per second while the quiz is running.
  useEffect(() => {
    if (phase !== "running") return;
    const timer = setInterval(() => setSecondsLeft((s) => s - 1), 1000);
    return () => clearInterval(timer);
  }, [phase]);

  // When the time is up, send what has been answered.
  useEffect(() => {
    if (phase === "running" && secondsLeft <= 0) submit(true);
  }, [secondsLeft, phase]); // eslint-disable-line react-hooks/exhaustive-deps

  async function start(event) {
    event.preventDefault();
    setError("");
    setBusy(true);
    try {
      const res = await api.get(`/topics/${topicId}/quiz`, { params: { limit: Number(count) } });
      const list = res.data.questions;
      questionsRef.current = list;
      topicRef.current = topicId;
      answersRef.current = {};
      submittingRef.current = false;
      setQuestions(list);
      setAnswers({});
      setIndex(0);
      setSecondsLeft(list.length * SECONDS_PER_QUESTION);
      setPhase("running");
    } catch (err) {
      setError(errorMessage(err));
    }
    setBusy(false);
  }

  function choose(question, letter) {
    const next = { ...answersRef.current, [question.question_id]: letter };
    answersRef.current = next;
    setAnswers(next);
  }

  async function submit(auto = false) {
    if (submittingRef.current) return;
    const unanswered = questionsRef.current.filter((q) => !answersRef.current[q.question_id]).length;
    if (!auto && unanswered > 0 &&
        !window.confirm(`You left ${unanswered} ${unanswered === 1 ? "question" : "questions"} unanswered. Finish anyway?`)) {
      return;
    }
    submittingRef.current = true;
    try {
      const res = await api.post(`/topics/${topicRef.current}/quiz`, {
        answers: questionsRef.current.map((q) => ({
          question_id: q.question_id,
          selected: answersRef.current[q.question_id] || null,
        })),
      });
      setResult({ ...res.data.result, auto });
      setPhase("result");
    } catch (err) {
      setError(errorMessage(err));
      submittingRef.current = false;
      if (auto) setPhase("setup");
    }
  }

  function reset() {
    setPhase("setup");
    setResult(null);
    setError("");
  }

  // Group the topics by course for the drop-down list.
  const groups = {};
  (topics || []).forEach((topic) => {
    (groups[topic.course_name] = groups[topic.course_name] || []).push(topic);
  });

  if (phase === "running") {
    const question = questions[index];
    const last = index === questions.length - 1;
    return (
      <div className="stack">
        <div className="panel-head">
          <div>
            <h1 className="h">Quiz</h1>
            <div className="sub">Question {index + 1} of {questions.length}</div>
          </div>
          <div className={secondsLeft <= 30 ? "timer low" : "timer"} role="timer" aria-label="Time left">
            Time left {clock(secondsLeft)}
          </div>
        </div>
        <div className="bar" aria-hidden="true"><i style={{ width: `${((index + 1) / questions.length) * 100}%` }} /></div>
        {error && <p className="error" role="alert">{error}</p>}

        <div className="card quiz-card">
          <h2 className="question">{question.question_text}</h2>
          <div className="options">
            {OPTION_LETTERS.map((letter) => {
              const text = optionText(question, letter);
              if (!text) return null;
              const chosen = answers[question.question_id] === letter;
              return (
                <button key={letter} type="button" aria-pressed={chosen}
                        className={chosen ? "option chosen" : "option"}
                        onClick={() => choose(question, letter)}>
                  {letter}. {text}
                </button>
              );
            })}
          </div>
        </div>

        <div className="actions spread">
          <button className="btn btn-light" disabled={index === 0} onClick={() => setIndex(index - 1)}>Previous</button>
          {last ? (
            <button className="btn" onClick={() => submit(false)}>Finish quiz</button>
          ) : (
            <button className="btn" onClick={() => setIndex(index + 1)}>Next</button>
          )}
        </div>
      </div>
    );
  }

  if (phase === "result") {
    return (
      <div className="stack">
        <h1 className="h">Quiz result</h1>
        <div className="card center">
          {result.auto && <p className="notice">Time ran out, so your answers were sent automatically.</p>}
          <div className="big-score">{Number(result.score)}%</div>
          <p>{Number(result.correct_answers)} of {Number(result.total_questions)} correct</p>
          <div className="actions center-actions">
            <Link className="btn" to={`/quiz/attempts/${result.attempt_id}`}>Review answers</Link>
            <button className="btn btn-light" onClick={reset}>Take another quiz</button>
          </div>
        </div>
      </div>
    );
  }

  return (
    <div className="stack">
      <h1 className="h">Quiz</h1>
      <QuizTabs />
      {error && <p className="error" role="alert">{error}</p>}
      <section className="card" aria-label="Start a quiz">
        <h2 className="t">Start a quiz</h2>
        {topics && topics.length === 0 ? (
          <p className="sub">You have no topics yet. <Link to="/courses">Add a course and topics</Link> first.</p>
        ) : (
          <form className="stack-form narrow" onSubmit={start}>
            <label htmlFor="quiz_topic">Topic</label>
            <select id="quiz_topic" value={topicId} required onChange={(e) => setTopicId(e.target.value)}>
              <option value="">Choose a topic</option>
              {Object.entries(groups).map(([course, list]) => (
                <optgroup key={course} label={course}>
                  {list.map((topic) => (
                    <option key={topic.topic_id} value={topic.topic_id}>{topic.topic_name}</option>
                  ))}
                </optgroup>
              ))}
            </select>
            <label htmlFor="quiz_count">Number of questions</label>
            <select id="quiz_count" value={count} onChange={(e) => setCount(e.target.value)}>
              <option value="5">5</option><option value="10">10</option><option value="20">20</option>
            </select>
            <p className="sub">You get 1 minute per question. If the time runs out, your answers are sent automatically.</p>
            <button className="btn" type="submit" disabled={busy}>{busy ? "Loading..." : "Start quiz"}</button>
          </form>
        )}
      </section>
    </div>
  );
}
