import { useState } from "react";
import { Link } from "react-router-dom";
import { errorMessage } from "../api.js";
import { useAuth } from "../auth.jsx";

export default function Login() {
  const { login } = useAuth();
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);

  async function handleSubmit(event) {
    event.preventDefault();
    setError("");
    setBusy(true);
    try {
      await login(email.trim(), password);
    } catch (err) {
      setError(errorMessage(err));
      setBusy(false);
    }
  }

  return (
    <div className="auth-page">
      <form className="card auth-card" onSubmit={handleSubmit}>
        <h1 className="h">Study Buddy</h1>
        <p className="sub">Log in to plan your exam preparation.</p>

        <label htmlFor="email">Email</label>
        <input id="email" type="email" value={email} required autoComplete="email"
               onChange={(e) => setEmail(e.target.value)} />

        <label htmlFor="password">Password</label>
        <input id="password" type="password" value={password} required autoComplete="current-password"
               onChange={(e) => setPassword(e.target.value)} />

        {error && <p className="error" role="alert">{error}</p>}

        <button className="btn" type="submit" disabled={busy}>
          {busy ? "Logging in..." : "Log in"}
        </button>
        <p className="sub">New here? <Link to="/register">Create an account</Link></p>
      </form>
    </div>
  );
}
