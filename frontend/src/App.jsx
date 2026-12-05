import { Navigate, Route, Routes } from "react-router-dom";
import { useAuth } from "./auth.jsx";
import Layout from "./components/Layout.jsx";
import AdminOverview from "./pages/AdminOverview.jsx";
import AdminQuestions from "./pages/AdminQuestions.jsx";
import AdminUsers from "./pages/AdminUsers.jsx";
import Courses from "./pages/Courses.jsx";
import Dashboard from "./pages/Dashboard.jsx";
import Exams from "./pages/Exams.jsx";
import Flashcards from "./pages/Flashcards.jsx";
import Notifications from "./pages/Notifications.jsx";
import Quiz from "./pages/Quiz.jsx";
import QuizHistory from "./pages/QuizHistory.jsx";
import QuizReview from "./pages/QuizReview.jsx";
import Reports from "./pages/Reports.jsx";
import RevisionPlan from "./pages/RevisionPlan.jsx";
import StudyLog from "./pages/StudyLog.jsx";
import Login from "./pages/Login.jsx";
import Profile from "./pages/Profile.jsx";
import Register from "./pages/Register.jsx";

// Only logged-in users get past this. adminOnly pages also need the admin role.
function Protected({ children, adminOnly = false }) {
  const { user, loading } = useAuth();
  if (loading) return <p className="center-note">Loading...</p>;
  if (!user) return <Navigate to="/login" replace />;
  if (adminOnly && user.role !== "admin") return <Navigate to="/" replace />;
  return children;
}

// Login and register pages are skipped when you are already logged in.
function GuestOnly({ children }) {
  const { user, loading } = useAuth();
  if (loading) return <p className="center-note">Loading...</p>;
  return user ? <Navigate to="/" replace /> : children;
}

export default function App() {
  return (
    <Routes>
      <Route path="/login" element={<GuestOnly><Login /></GuestOnly>} />
      <Route path="/register" element={<GuestOnly><Register /></GuestOnly>} />
      <Route element={<Protected><Layout /></Protected>}>
        <Route path="/" element={<Dashboard />} />
        <Route path="/courses" element={<Courses />} />
        <Route path="/courses/:courseId" element={<Courses />} />
        <Route path="/exams" element={<Exams />} />
        <Route path="/profile" element={<Profile />} />
        <Route path="/quiz" element={<Quiz />} />
        <Route path="/quiz/history" element={<QuizHistory />} />
        <Route path="/quiz/attempts/:attemptId" element={<QuizReview />} />
        <Route path="/flashcards" element={<Flashcards />} />
        <Route path="/study-log" element={<StudyLog />} />
        <Route path="/revision-plan" element={<RevisionPlan />} />
        <Route path="/notifications" element={<Notifications />} />
        <Route path="/reports" element={<Reports />} />
        <Route path="/admin" element={<Protected adminOnly><AdminOverview /></Protected>} />
        <Route path="/admin/users" element={<Protected adminOnly><AdminUsers /></Protected>} />
        <Route path="/admin/questions" element={<Protected adminOnly><AdminQuestions /></Protected>} />
      </Route>
      <Route path="*" element={<Navigate to="/" replace />} />
    </Routes>
  );
}
