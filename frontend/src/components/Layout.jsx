import { useEffect, useState } from "react";
import { NavLink, Outlet, useLocation } from "react-router-dom";
import api from "../api.js";
import { useAuth } from "../auth.jsx";

const MENU = [
  { to: "/", label: "Dashboard", end: true },
  { to: "/courses", label: "Courses and Topics" },
  { to: "/exams", label: "Exams" },
  { to: "/quiz", label: "Quiz" },
  { to: "/flashcards", label: "Flashcards" },
  { to: "/revision-plan", label: "Revision Plan" },
  { to: "/study-log", label: "Study Log" },
  { to: "/notifications", label: "Notifications", badge: true },
  { to: "/reports", label: "Reports" },
  { to: "/profile", label: "Profile" },
];

export default function Layout() {
  const { user, logout } = useAuth();
  const location = useLocation();
  const [unread, setUnread] = useState(0);
  const items = user.role === "admin" ? [...MENU, { to: "/admin", label: "Admin" }] : MENU;

  // Unread count for the badge: refresh on every page change and when notifications change.
  useEffect(() => {
    let active = true;
    const refresh = () =>
      api.get("/notifications", { params: { limit: 1 } })
        .then((res) => active && setUnread(res.data.unread_count))
        .catch(() => {});
    refresh();
    window.addEventListener("sb-notifications-changed", refresh);
    return () => {
      active = false;
      window.removeEventListener("sb-notifications-changed", refresh);
    };
  }, [location.pathname]);

  return (
    <div className="app">
      <aside className="side">
        <div className="logo">Study Buddy</div>
        <nav aria-label="Main menu">
          {items.map((item) => (
            <NavLink
              key={item.to}
              to={item.to}
              end={item.end}
              className={({ isActive }) => (isActive ? "nav on" : "nav")}
            >
              {item.label}
              {item.badge && unread > 0 && (
                <span className="badge" title={`${unread} unread`}>{unread}</span>
              )}
            </NavLink>
          ))}
        </nav>
        <div className="side-foot">
          <div className="side-user">{user.full_name}</div>
          <button className="btn btn-light" onClick={logout}>Log out</button>
        </div>
      </aside>
      <main className="main">
        <Outlet />
      </main>
    </div>
  );
}
