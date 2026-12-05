// Keeps track of who is logged in. The token is stored in the browser (localStorage).
import { createContext, useContext, useEffect, useState } from "react";
import api from "./api.js";

const AuthContext = createContext(null);

export function AuthProvider({ children }) {
  const [user, setUser] = useState(null);
  const [loading, setLoading] = useState(Boolean(localStorage.getItem("sb_token")));

  // On first load: if a token is saved, ask the backend who it belongs to.
  useEffect(() => {
    if (!localStorage.getItem("sb_token")) return;
    api
      .get("/auth/me")
      .then((res) => setUser(res.data.user))
      .catch(() => localStorage.removeItem("sb_token"))
      .finally(() => setLoading(false));
  }, []);

  // The api file announces this when the token stops working.
  useEffect(() => {
    const onLogout = () => setUser(null);
    window.addEventListener("sb-logout", onLogout);
    return () => window.removeEventListener("sb-logout", onLogout);
  }, []);

  async function login(email, password) {
    const res = await api.post("/auth/login", { email, password });
    localStorage.setItem("sb_token", res.data.token);
    setUser(res.data.user);
  }

  async function register(fullName, email, password) {
    const res = await api.post("/auth/register", {
      full_name: fullName,
      email,
      password,
    });
    localStorage.setItem("sb_token", res.data.token);
    setUser(res.data.user);
  }

  function logout() {
    localStorage.removeItem("sb_token");
    setUser(null);
  }

  // Used by the Profile page after the name changes.
  function updateUser(newUser) {
    setUser(newUser);
  }

  return (
    <AuthContext.Provider value={{ user, loading, login, register, logout, updateUser }}>
      {children}
    </AuthContext.Provider>
  );
}

export function useAuth() {
  return useContext(AuthContext);
}
