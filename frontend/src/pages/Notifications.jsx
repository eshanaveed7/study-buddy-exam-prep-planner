import { useCallback, useEffect, useState } from "react";
import api, { errorMessage } from "../api.js";
import { formatDateTime } from "../format.js";

const TYPE_LABEL = {
  exam_added: "Exam added",
  exam_reminder: "Exam reminder",
  topic_reminder: "Study reminder",
  weak_topic: "Weak topic",
};

// Tells the side menu to refresh its unread badge.
const announce = () => window.dispatchEvent(new Event("sb-notifications-changed"));

export default function Notifications() {
  const [items, setItems] = useState(null);
  const [unread, setUnread] = useState(0);
  const [onlyUnread, setOnlyUnread] = useState(false);
  const [error, setError] = useState("");

  const load = useCallback(async () => {
    try {
      const res = await api.get("/notifications", { params: { limit: 100 } });
      setItems(res.data.notifications);
      setUnread(res.data.unread_count);
      announce();
    } catch (err) {
      setError(errorMessage(err));
    }
  }, []);

  useEffect(() => { load(); }, [load]);

  async function run(request) {
    setError("");
    try {
      await request();
      await load();
    } catch (err) {
      setError(errorMessage(err));
    }
  }

  if (items === null && !error) return <p className="center-note">Loading...</p>;

  const shown = (items || []).filter((n) => !onlyUnread || !n.is_read);

  return (
    <div className="stack">
      <h1 className="h">Notifications</h1>
      {error && <p className="error" role="alert">{error}</p>}

      <section className="card" aria-label="Notifications">
        <div className="panel-head">
          <div className="sub" role="status">{unread} unread</div>
          <div className="actions">
            <label className="check">
              <input type="checkbox" checked={onlyUnread} onChange={(e) => setOnlyUnread(e.target.checked)} />
              Show unread only
            </label>
            <button className="btn btn-light" disabled={unread === 0}
                    onClick={() => run(() => api.put("/notifications/read-all"))}>
              Mark all as read
            </button>
          </div>
        </div>

        {shown.length === 0 ? (
          <p className="sub">{onlyUnread ? "No unread notifications." : "No notifications yet."}</p>
        ) : (
          shown.map((n) => (
            <div className={n.is_read ? "note-row" : "note-row unread"} key={n.notification_id}>
              <div>
                <div className="note-meta">{TYPE_LABEL[n.type] || "Notice"} · {formatDateTime(n.created_at)}</div>
                <div>{n.message}</div>
              </div>
              <div className="actions">
                {!n.is_read && (
                  <button className="btn btn-light" aria-label={`Mark as read: ${n.message}`}
                          onClick={() => run(() => api.put(`/notifications/${n.notification_id}/read`))}>
                    Mark as read
                  </button>
                )}
                <button className="btn btn-danger" aria-label={`Delete: ${n.message}`}
                        onClick={() => run(() => api.delete(`/notifications/${n.notification_id}`))}>
                  Delete
                </button>
              </div>
            </div>
          ))
        )}
      </section>
    </div>
  );
}
