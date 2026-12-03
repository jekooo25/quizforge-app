# Quizforge — offline presentation build

This copy is a self-contained Godot **4.7.2** presentation build. It does not
need Python, a sharing server, a question-generation server, an API key, or an
Internet connection.

## How to test

1. Open this folder in Godot 4.7.2.
2. Press **F5** to run the project in its landscape window (1280 × 562).
3. On the login screen, enter any non-empty username and password. Login is a
   local presentation mock; no account is sent anywhere.
4. From Home, open **My quiz library**.
5. Choose **Upload reviewer**, select any supported non-empty file, and press
   **Generate questions**.
6. The app prepares a local **Science basics** quiz with 10 questions. Review
   it, press **Save to My quizzes**, then open it and play the battle.

The selected file is used only to satisfy the file-picker step. Its contents
are not uploaded or read by an AI service in this build.

## What works offline

- title, login mock, loading screen, and Home navigation;
- My quiz library, quiz cards, editing, and local saves;
- the upload-to-preview flow with the fixed 10-question science demo;
- quiz battle, results, practice of missed questions, and local progress;
- local presentation styling and the desktop export preset.

Saving writes only to Godot's per-user `user://` folder on that laptop. The
repository never contains a player's login, quiz saves, or scores.

## Presentation notes

The local science quiz is deliberately fixed so the demo is repeatable. If the
same demo is saved again, it updates the existing **Science basics** entry
instead of adding duplicates. The question-generation API path is kept in the
source for later work, but local mock generation is enabled by default in
`scripts/screens/generation_screen.gd`.

The old server, test data, secrets, add-ons, and legacy role-specific files are
not part of this repository. No server needs to be started before presenting.

## Export

Use the **Desktop Presentation** preset in Godot's Project → Export window.
The project is configured for a 1280 × 562 landscape presentation window.
