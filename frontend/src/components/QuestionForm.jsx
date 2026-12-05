import { useState } from "react";

// Used both to add a question and to edit one.
export default function QuestionForm({ initial, submitLabel, onSubmit, onCancel, idPrefix }) {
  const [values, setValues] = useState({
    question_text: initial.question_text || "",
    option_a: initial.option_a || "",
    option_b: initial.option_b || "",
    option_c: initial.option_c || "",
    option_d: initial.option_d || "",
    correct_option: initial.correct_option || "A",
  });
  const set = (key) => (e) => setValues({ ...values, [key]: e.target.value });

  function submit(event) {
    event.preventDefault();
    onSubmit(values);
  }

  return (
    <form className="stack-form" onSubmit={submit}>
      <label htmlFor={`${idPrefix}_text`}>Question</label>
      <textarea id={`${idPrefix}_text`} rows={3} value={values.question_text} required maxLength={5000}
                onChange={set("question_text")} />
      {["a", "b", "c", "d"].map((letter) => (
        <div key={letter} className="stack-form">
          <label htmlFor={`${idPrefix}_${letter}`}>
            Option {letter.toUpperCase()}{letter === "c" || letter === "d" ? " (optional)" : ""}
          </label>
          <input id={`${idPrefix}_${letter}`} value={values[`option_${letter}`]} maxLength={255}
                 required={letter === "a" || letter === "b"} onChange={set(`option_${letter}`)} />
        </div>
      ))}
      <label htmlFor={`${idPrefix}_correct`}>Correct answer</label>
      <select id={`${idPrefix}_correct`} value={values.correct_option} onChange={set("correct_option")}>
        <option value="A">A</option><option value="B">B</option>
        <option value="C">C</option><option value="D">D</option>
      </select>
      <div className="actions">
        <button className="btn" type="submit">{submitLabel}</button>
        {onCancel && <button className="btn btn-light" type="button" onClick={onCancel}>Cancel</button>}
      </div>
    </form>
  );
}
