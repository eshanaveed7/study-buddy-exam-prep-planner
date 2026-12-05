import { useState } from "react";
import { Link } from "react-router-dom";
import { errorMessage } from "../api.js";
import { useAuth } from "../auth.jsx";

export default function Register() {
  const { register } = useAuth();
  const [fullName, setFullName] = useState("");
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);

  async function handleSubmit(event) {
    event.preventDefault();
    setError("");
    if (password.length < 8) {
      setError("Password must be at least 8 characters");
      return;
    }
    setBusy(true);
    try {
      await register(fullName.trim(), email.trim(), password);
    } catch (err) {
      setError(errorMessage(err));
      setBusy(false);
    }
  }

  return (
    <div className="auth-page">
      <form className="card auth-card" onSubmit={handleSubmit}>
        <h1 className="h">Create your account</h1>
        <p className="sub">It takes less than a minute.</p>

        <label htmlFor="full_name">Full name</label>
        <input id="full_name" value={fullName} required autoComplete="name"
               onChange={(e) => setFullName(e.target.value)} />

        <label htmlFor="email">Email</label>
        <input id="email" type="email" value={email} required autoComplete="email"
               onChange={(e) => setEmail(e.target.value)} />

        <label htmlFor="password">Password (at least 8 characters)</label>
        <input id="password" type="password" value={password} required autoComplete="new-password"
               onChange={(e) => setPassword(e.target.value)} />

        {error && <p className="error" role="alert">{error}</p>}

        <button className="btn" type="submit" disabled={busy}>
          {busy ? "Creating account..." : "Create account"}
        </button>
        <p className="sub">Already registered? <Link to="/login">Log in</Link></p>
      </form>
    </div>
  );
}
