import { useEffect, useState } from "react";
import { Link, useParams } from "react-router-dom";
import api, { errorMessage } from "../api.js";
import { OPTION_LETTERS, formatDateTime, optionText } from "../format.js";

export default function QuizReview() {
  const { attemptId } = useParams();
  const [data, setData] = useState(null);
  const [bookmarked, setBookmarked] = useState(new Set());
  const [error, setError] = useState("");

  useEffect(() => {
    Promise.all([api.get(`/quiz/attempts/${attemptId}`), api.get("/bookmarks")])
      .then(([review, marks]) => {
        setData(review.data);
        setBookmarked(new Set(marks.data.bookmarks.map((b) => b.question_id)));
      })
      .catch((err) => setError(errorMessage(err)));
  }, [attemptId]);

  async function toggleBookmark(questionId) {
    setError("");
    const has = bookmarked.has(questionId);
    try {
      if (has) await api.delete(`/questions/${questionId}/bookmark`);
      else await api.post(`/questions/${questionId}/bookmark`);
      const next = new Set(bookmarked);
      if (has) next.delete(questionId); else next.add(questionId);
      setBookmarked(next);
    } catch (err) {
      setError(errorMessage(err));
    }
  }

  if (error && !data) {
    return (
      <div className="stack">
        <h1 className="h">Answer review</h1>
        <p className="error" role="alert">{error}</p>
        <Link to="/quiz/history">Back to quiz history</Link>
      </div>
    );
  }
  if (!data) return <p className="center-note">Loading...</p>;

  const { attempt, answers } = data;
  return (
    <div className="stack">
      <div>
        <h1 className="h">Answer review</h1>
        <div className="sub">
          {attempt.topic_name} · {formatDateTime(attempt.attempted_at)} · Score {Number(attempt.score)}%
        </div>
      </div>
      <p className="sub"><Link to="/quiz/history">Back to quiz history</Link></p>
      {error && <p className="error" role="alert">{error}</p>}

      {answers.map((answer, i) => {
        const verdict = answer.selected_option === null ? "Not answered" : answer.is_correct ? "Correct" : "Wrong";
        return (
          <section className="card" key={answer.question_id} aria-label={`Question ${i + 1}`}>
            <div className="panel-head">
              <h2 className="question">{i + 1}. {answer.question_text}</h2>
              <span className={verdict === "Correct" ? "good" : verdict === "Wrong" ? "weak" : "muted"}>{verdict}</span>
            </div>
            <ul className="review-options">
              {OPTION_LETTERS.map((letter) => {
                const text = optionText(answer, letter);
                if (!text) return null;
                const isCorrect = letter === answer.correct_option;
                const isChosen = letter === answer.selected_option;
                const cls = isCorrect ? "review-opt correct" : isChosen ? "review-opt wrong" : "review-opt";
                return (
                  <li key={letter} className={cls}>
                    {letter}. {text}
                    {isCorrect && <strong> (correct answer)</strong>}
                    {isChosen && <strong> (your answer)</strong>}
                  </li>
                );
              })}
            </ul>
            <button className="btn btn-light" aria-pressed={bookmarked.has(answer.question_id)}
                    aria-label={`Bookmark question ${i + 1}`}
                    onClick={() => toggleBookmark(answer.question_id)}>
              {bookmarked.has(answer.question_id) ? "Bookmarked (click to remove)" : "Bookmark for flashcards"}
            </button>
          </section>
        );
      })}
    </div>
  );
}
