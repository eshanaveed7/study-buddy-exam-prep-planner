// All requests to the Flask backend go through this one axios instance.
import axios from "axios";

const api = axios.create({
  baseURL: import.meta.env.VITE_API_URL || "http://127.0.0.1:5000/api",
  timeout: 15000,
});

// Send the login token with every request.
api.interceptors.request.use((config) => {
  const token = localStorage.getItem("sb_token");
  if (token) config.headers.Authorization = `Bearer ${token}`;
  return config;
});

// If the token has expired (or the user was deleted), log out.
api.interceptors.response.use(
  (response) => response,
  (error) => {
    if (error.response?.status === 401 && localStorage.getItem("sb_token")) {
      localStorage.removeItem("sb_token");
      window.dispatchEvent(new Event("sb-logout"));
    }
    return Promise.reject(error);
  }
);

// A readable message for any failed request.
export function errorMessage(error) {
  if (error.response?.data?.error) return error.response.data.error;
  if (!error.response) return "Cannot reach the server. Is the backend running?";
  return "Something went wrong. Please try again.";
}

export default api;
