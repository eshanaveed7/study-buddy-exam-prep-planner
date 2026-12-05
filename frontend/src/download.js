import api from "./api.js";

// Downloads the quiz history as a CSV file. (A plain link cannot send the login token.)
export async function downloadQuizCsv() {
  const res = await api.get("/quiz/attempts/export.csv", { responseType: "blob" });
  const url = URL.createObjectURL(res.data);
  const link = document.createElement("a");
  link.href = url;
  link.download = "quiz_history.csv";
  document.body.appendChild(link);
  link.click();
  link.remove();
  URL.revokeObjectURL(url);
}
