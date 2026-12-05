> Historical development notes; not current setup instructions. Test counts are historical expectations, not verified results. Run tests only against a dedicated test database.

# Front-end Part 2: Courses and Topics, Exams (with calendar), Profile

## Put the files into your project
1. Unzip `study_buddy_frontend_part2.zip`. Inside you will see a folder called `src`.
2. Open your front-end project folder (the one you open in VS Code) and open its own `src` folder.
3. Copy everything from the unzipped `src` folder into your project's `src` folder.
   When Windows asks, choose **Replace the files in the destination**.
   (`App.jsx`, `auth.jsx` and `styles.css` are replaced; the others are new.)
4. Make sure the backend window is running (`python app.py`) and the front-end is running
   (`npm run dev` in the VS Code terminal). The page reloads by itself.
5. Open http://localhost:5173 and press **Ctrl+F5** once.

## What to try
- **Courses and Topics:** add a course, click it, add topics with a difficulty, edit and delete them.
  Topics show the average score, attempts, last studied date and status from your quizzes.
- **Exams:** add an exam for a course, see "in N days", tick "Show past exams", edit or delete an exam.
  The calendar below shows the exams in each month (use the < > buttons).
- **Profile:** change your name or your password.

## Notes for the report
- Every page talks to the Flask API with a token; data comes from MySQL (views, triggers, procedures).
- Deleting a course or topic is a soft delete in the database; adding the same name again restores it.
- Forms check the input in the browser, and the backend checks it again.
