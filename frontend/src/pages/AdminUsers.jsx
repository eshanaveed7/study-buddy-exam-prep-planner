import { useCallback, useEffect, useRef, useState } from "react";
import api, { errorMessage } from "../api.js";
import AdminTabs from "../components/AdminTabs.jsx";
import { useAuth } from "../auth.jsx";
import { formatDate } from "../format.js";

export default function AdminUsers() {
  const { user: me } = useAuth();
  const [users, setUsers] = useState(null);
  const [filter, setFilter] = useState("");
  const [error, setError] = useState("");
  const [notice, setNotice] = useState("");

  const latest = useRef(0); // numbers the requests, so an old answer can never replace a newer one

  const load = useCallback(async () => {
    const mine = ++latest.current;
    try {
      const res = await api.get("/admin/users", { params: filter ? { role: filter } : {} });
      if (mine === latest.current) setUsers(res.data.users);
    } catch (err) {
      if (mine === latest.current) setError(errorMessage(err));
    }
  }, [filter]);

  useEffect(() => { load(); }, [load]);

  async function changeRole(user, role) {
    setError(""); setNotice("");
    try {
      await api.put(`/admin/users/${user.user_id}/role`, { role });
      setNotice(`${user.full_name} is now ${role === "admin" ? "an admin" : "a student"}.`);
      await load();
    } catch (err) {
      setError(errorMessage(err));
    }
  }

  async function remove(user) {
    if (!window.confirm(`Delete ${user.full_name} and ALL of their data (courses, quizzes, plans)? This cannot be undone.`)) return;
    setError(""); setNotice("");
    try {
      await api.delete(`/admin/users/${user.user_id}`, { params: { confirm: "yes" } });
      setNotice(`${user.full_name} was deleted.`);
      await load();
    } catch (err) {
      setError(errorMessage(err));
    }
  }

  return (
    <div className="stack">
      <h1 className="h">Admin panel</h1>
      <AdminTabs />
      {error && <p className="error" role="alert">{error}</p>}
      {notice && <p className="notice" role="status">{notice}</p>}

      <section className="card" aria-label="Users">
        <div className="panel-head">
          <h2 className="t">Users</h2>
          <div className="actions">
            <label htmlFor="role_filter">Show</label>
            <select id="role_filter" value={filter} onChange={(e) => setFilter(e.target.value)}>
              <option value="">All users</option>
              <option value="student">Students</option>
              <option value="admin">Admins</option>
            </select>
          </div>
        </div>
        {users === null ? (
          <p className="sub">Loading...</p>
        ) : (
          <div className="table-wrap">
            <table className="table">
              <thead>
                <tr><th>Name</th><th>Email</th><th>Role</th><th>Courses</th><th>Quizzes</th><th>Joined</th><th>Actions</th></tr>
              </thead>
              <tbody>
                {users.map((u) => (
                  <tr key={u.user_id}>
                    <td>{u.full_name}{u.user_id === me.user_id ? " (you)" : ""}</td>
                    <td>{u.email}</td>
                    <td>{u.role}</td>
                    <td>{u.courses}</td>
                    <td>{u.quiz_attempts}</td>
                    <td>{formatDate(u.created_at && u.created_at.slice(0, 10))}</td>
                    <td className="actions">
                      {u.user_id !== me.user_id && (
                        <>
                          {u.role === "student" ? (
                            <button className="btn btn-light" aria-label={`Make ${u.full_name} an admin`}
                                    onClick={() => changeRole(u, "admin")}>Make admin</button>
                          ) : (
                            <button className="btn btn-light" aria-label={`Make ${u.full_name} a student`}
                                    onClick={() => changeRole(u, "student")}>Make student</button>
                          )}
                          {u.role === "student" && (
                            <button className="btn btn-danger" aria-label={`Delete ${u.full_name}`}
                                    onClick={() => remove(u)}>Delete</button>
                          )}
                        </>
                      )}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
        <p className="sub top-gap">
          You cannot change or delete your own account. To delete an admin, make them a student first.
        </p>
      </section>
    </div>
  );
}
