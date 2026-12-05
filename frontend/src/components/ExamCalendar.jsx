import { useState } from "react";
import { toISO } from "../format.js";

const WEEKDAYS = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"];

// A month grid. Exam days show the course and exam type.
export default function ExamCalendar({ exams }) {
  const now = new Date();
  const [month, setMonth] = useState(new Date(now.getFullYear(), now.getMonth(), 1));

  const year = month.getFullYear();
  const monthIndex = month.getMonth();
  const daysInMonth = new Date(year, monthIndex + 1, 0).getDate();
  const offset = (month.getDay() + 6) % 7; // weeks start on Monday
  const todayISO = toISO(now);

  const byDate = {};
  exams.forEach((exam) => {
    (byDate[exam.exam_date] = byDate[exam.exam_date] || []).push(exam);
  });

  const cells = [];
  for (let i = 0; i < offset; i++) cells.push(null);
  for (let d = 1; d <= daysInMonth; d++) cells.push(d);

  const title = month.toLocaleDateString("en-GB", { month: "long", year: "numeric" });
  const move = (step) => setMonth(new Date(year, monthIndex + step, 1));

  return (
    <div>
      <div className="cal-head">
        <button className="btn btn-light" onClick={() => move(-1)} aria-label="Previous month">&lt;</button>
        <h2 className="t" aria-live="polite">{title}</h2>
        <button className="btn btn-light" onClick={() => move(1)} aria-label="Next month">&gt;</button>
      </div>
      <div className="cal-grid">
        {WEEKDAYS.map((day) => (
          <div className="cal-weekday" key={day}>{day}</div>
        ))}
        {cells.map((day, index) => {
          if (day === null) return <div className="cal-cell empty" key={`e${index}`} />;
          const iso = `${year}-${String(monthIndex + 1).padStart(2, "0")}-${String(day).padStart(2, "0")}`;
          return (
            <div className={iso === todayISO ? "cal-cell today" : "cal-cell"} key={iso}>
              <span className="cal-day">{day}</span>
              {(byDate[iso] || []).map((exam) => (
                <div className="cal-exam" key={exam.exam_id}>{exam.course_name}: {exam.exam_type}</div>
              ))}
            </div>
          );
        })}
      </div>
    </div>
  );
}
