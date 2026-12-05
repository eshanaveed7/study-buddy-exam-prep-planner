import { NavLink } from "react-router-dom";

export default function QuizTabs() {
  const tab = ({ isActive }) => (isActive ? "tab on" : "tab");
  return (
    <div className="tabs">
      <NavLink to="/quiz" end className={tab}>Take a quiz</NavLink>
      <NavLink to="/quiz/history" className={tab}>Quiz history</NavLink>
    </div>
  );
}
