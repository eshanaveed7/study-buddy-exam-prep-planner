import { useEffect, useState } from "react";
import { Link } from "react-router-dom";
import api, { errorMessage } from "../api.js";
import { OPTION_LETTERS, optionText } from "../format.js";

export default function Flashcards() {
  const [cards, setCards] = useState(null);
  const [index, setIndex] = useState(0);
  const [flipped, setFlipped] = useState(false);
  const [error, setError] = useState("");

  useEffect(() => {
    api.get("/bookmarks")
      .then((res) => setCards(res.data.bookmarks))
      .catch((err) => setError(errorMessage(err)));
  }, []);

  function go(step) {
    setFlipped(false);
    setIndex((index + step + cards.length) % cards.length);
  }

  function shuffle() {
    const copy = [...cards];
    for (let i = copy.length - 1; i > 0; i--) {
      const j = Math.floor(Math.random() * (i + 1));
      [copy[i], copy[j]] = [copy[j], copy[i]];
    }
    setCards(copy);
    setIndex(0);
    setFlipped(false);
  }

  async function remove(card) {
    setError("");
    try {
      await api.delete(`/questions/${card.question_id}/bookmark`);
      const rest = cards.filter((c) => c.question_id !== card.question_id);
      setCards(rest);
      setIndex(Math.min(index, Math.max(0, rest.length - 1)));
      setFlipped(false);
    } catch (err) {
      setError(errorMessage(err));
    }
  }

  if (cards === null && !error) return <p className="center-note">Loading flashcards...</p>;

  const card = cards && cards[index];
  return (
    <div className="stack">
      <h1 className="h">Flashcards</h1>
      {error && <p className="error" role="alert">{error}</p>}

      {cards && cards.length === 0 && (
        <div className="card">
          <p>No bookmarks yet.</p>
          <p className="sub">
            Open an answer review and press "Bookmark for flashcards" on questions you want to practise.{" "}
            <Link to="/quiz/history">Go to quiz history</Link>
          </p>
        </div>
      )}

      {card && (
        <>
          <div className="sub">Card {index + 1} of {cards.length} · {card.topic_name}</div>
          <div className="card quiz-card">
            <h2 className="question">{card.question_text}</h2>
            <ul className="review-options">
              {OPTION_LETTERS.map((letter) => {
                const text = optionText(card, letter);
                if (!text) return null;
                const show = flipped && letter === card.correct_option;
                return (
                  <li key={letter} className={show ? "review-opt correct" : "review-opt"}>
                    {letter}. {text}
                  </li>
                );
              })}
            </ul>
            {flipped && <p className="good">Correct answer: {card.correct_option}</p>}
          </div>
          <div className="actions spread">
            <button className="btn btn-light" onClick={() => go(-1)} disabled={cards.length < 2}>Previous</button>
            <button className="btn" onClick={() => setFlipped(!flipped)}>{flipped ? "Hide answer" : "Show answer"}</button>
            <button className="btn btn-light" onClick={() => go(1)} disabled={cards.length < 2}>Next</button>
          </div>
          <div className="actions">
            <button className="btn btn-light" onClick={shuffle} disabled={cards.length < 2}>Shuffle</button>
            <button className="btn btn-danger" onClick={() => remove(card)}>Remove bookmark</button>
          </div>
        </>
      )}
    </div>
  );
}
