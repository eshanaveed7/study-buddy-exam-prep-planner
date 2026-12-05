import { useState } from "react";
import api, { errorMessage } from "../api.js";
import { useAuth } from "../auth.jsx";

export default function Profile() {
  const { user, updateUser } = useAuth();

  const [fullName, setFullName] = useState(user.full_name);
  const [nameMsg, setNameMsg] = useState({ type: "", text: "" });

  const [currentPassword, setCurrentPassword] = useState("");
  const [newPassword, setNewPassword] = useState("");
  const [confirmPassword, setConfirmPassword] = useState("");
  const [passwordMsg, setPasswordMsg] = useState({ type: "", text: "" });

  async function saveName(event) {
    event.preventDefault();
    setNameMsg({ type: "", text: "" });
    try {
      const res = await api.put("/auth/me", { full_name: fullName });
      updateUser(res.data.user);
      setNameMsg({ type: "ok", text: "Name updated." });
    } catch (err) {
      setNameMsg({ type: "error", text: errorMessage(err) });
    }
  }

  async function savePassword(event) {
    event.preventDefault();
    setPasswordMsg({ type: "", text: "" });
    if (newPassword.length < 8) {
      setPasswordMsg({ type: "error", text: "New password must be at least 8 characters" });
      return;
    }
    if (newPassword !== confirmPassword) {
      setPasswordMsg({ type: "error", text: "The two new passwords do not match" });
      return;
    }
    try {
      await api.put("/auth/me", { current_password: currentPassword, new_password: newPassword });
      setCurrentPassword(""); setNewPassword(""); setConfirmPassword("");
      setPasswordMsg({ type: "ok", text: "Password changed." });
    } catch (err) {
      setPasswordMsg({ type: "error", text: errorMessage(err) });
    }
  }

  return (
    <div className="stack">
      <h1 className="h">Profile</h1>

      <section className="card" aria-label="Account">
        <h2 className="t">Account</h2>
        <p><strong>Email:</strong> {user.email}</p>
        <p><strong>Role:</strong> {user.role}</p>
      </section>

      <section className="card" aria-label="Change name">
        <form className="stack-form narrow" onSubmit={saveName}>
          <h2 className="t">Change your name</h2>
          <label htmlFor="profile_name">Full name</label>
          <input id="profile_name" value={fullName} required maxLength={100}
                 onChange={(e) => setFullName(e.target.value)} />
          {nameMsg.text && (
            <p className={nameMsg.type === "ok" ? "good" : "error"} role="status">{nameMsg.text}</p>
          )}
          <button className="btn" type="submit">Save name</button>
        </form>
      </section>

      <section className="card" aria-label="Change password">
        <form className="stack-form narrow" onSubmit={savePassword}>
          <h2 className="t">Change your password</h2>
          <label htmlFor="current_password">Current password</label>
          <input id="current_password" type="password" value={currentPassword} required autoComplete="current-password"
                 onChange={(e) => setCurrentPassword(e.target.value)} />
          <label htmlFor="new_password">New password (at least 8 characters)</label>
          <input id="new_password" type="password" value={newPassword} required autoComplete="new-password"
                 onChange={(e) => setNewPassword(e.target.value)} />
          <label htmlFor="confirm_password">Repeat the new password</label>
          <input id="confirm_password" type="password" value={confirmPassword} required autoComplete="new-password"
                 onChange={(e) => setConfirmPassword(e.target.value)} />
          {passwordMsg.text && (
            <p className={passwordMsg.type === "ok" ? "good" : "error"} role="status">{passwordMsg.text}</p>
          )}
          <button className="btn" type="submit">Change password</button>
        </form>
      </section>
    </div>
  );
}
