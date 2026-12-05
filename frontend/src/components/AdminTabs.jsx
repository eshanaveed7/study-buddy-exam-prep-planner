import { NavLink } from "react-router-dom";

export default function AdminTabs() {
  const tab = ({ isActive }) => (isActive ? "tab on" : "tab");
  return (
    <div className="tabs">
      <NavLink to="/admin" end className={tab}>Overview</NavLink>
      <NavLink to="/admin/users" className={tab}>Users</NavLink>
      <NavLink to="/admin/questions" className={tab}>Question bank</NavLink>
    </div>
  );
}
