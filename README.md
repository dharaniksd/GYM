# GYM – Workout Tracker

A native iOS + iPadOS workout-tracking app built with **SwiftUI** and **SwiftData**.

---

## Features

| Feature | Details |
|---|---|
| **Exercise Library** | 10 predefined exercises (with images + YouTube demo videos). Users can add, edit, and delete their own exercises. |
| **Exercise Media** | Supports external image URLs, user-uploaded local images (PhotosPicker → Documents/), and embedded YouTube videos via WKWebView. |
| **YouTube Embed** | Uses `youtube-nocookie.com/embed/{videoId}`. Graceful fallback to "Open in YouTube" when embed fails. Includes a helper to extract video IDs from pasted URLs. |
| **Workout Templates** | Create named routines (e.g., "Push Day") with exercises and default sets/reps. |
| **Daily Logging** | Start a workout from a template or a quick-start. Log sets with weight (kg) and reps. Built-in session timer. |
| **History** | Past sessions grouped by date with exercise + set detail view. |
| **iPad Support** | `NavigationSplitView` sidebar on iPad; standard navigation stack on iPhone. |
| **iCloud Backup** | Local-first SwiftData storage. Data is automatically included in iCloud device backups—no account required. |
| **Settings** | Explains backup behavior and privacy. |

---

## Requirements

| Requirement | Version |
|---|---|
| iOS / iPadOS | 17.0+ |
| Xcode | 15.4+ |
| Swift | 5.9+ |
| macOS (build machine) | Ventura 13+ |

---

## Build & Run

1. **Clone the repository**
   ```bash
   git clone https://github.com/dharani-ksd/GYM.git
   cd GYM
   ```

2. **Open in Xcode**
   ```bash
   open GYM.xcodeproj
   ```

3. **Select a target**
   - Choose an **iPhone** or **iPad** simulator (iOS 17+), or a connected device.

4. **Build & Run**
   - Press **⌘R** (or click the ▶ button).
   - Seed data (10 exercises + 3 templates) is inserted on first launch.

> **No CocoaPods, SPM packages, or additional setup is required.** All dependencies are Apple frameworks (SwiftUI, SwiftData, PhotosUI, WebKit).

---

## Project Structure

```
GYM/
├── GYM.xcodeproj/
└── GYM/
    ├── GYMApp.swift              – App entry point, ModelContainer setup
    ├── SeedData.swift            – Inserts predefined exercises & templates on first launch
    ├── Models/
    │   ├── Exercise.swift
    │   ├── ExerciseMedia.swift   – Supports local image, remote image, YouTube video
    │   ├── WorkoutTemplate.swift
    │   ├── TemplateItem.swift
    │   ├── WorkoutSession.swift
    │   ├── SessionExercise.swift
    │   └── SetEntry.swift
    ├── Views/
    │   ├── RootView.swift        – NavigationSplitView (iPad sidebar / iPhone stack)
    │   ├── Today/
    │   │   └── TodayView.swift   – Start workout (quick or from template)
    │   ├── Exercises/
    │   │   ├── ExercisesView.swift
    │   │   ├── ExerciseDetailView.swift
    │   │   └── AddEditExerciseView.swift
    │   ├── Templates/
    │   │   └── TemplatesView.swift  – Includes TemplateDetailView & AddEditTemplateView
    │   ├── Session/
    │   │   └── ActiveSessionView.swift
    │   ├── History/
    │   │   ├── HistoryView.swift
    │   │   └── SessionDetailView.swift
    │   └── Settings/
    │       └── SettingsView.swift
    ├── Helpers/
    │   ├── YouTubeHelper.swift   – Extract videoId from any YouTube URL format
    │   └── MediaHelper.swift     – Save/load images from app Documents directory
    ├── WebView/
    │   └── YouTubeWebView.swift  – WKWebView wrapper + fallback UI
    └── Assets.xcassets/
```

---

## Data Persistence & iCloud Backup

All data is stored **locally** using **SwiftData** (backed by SQLite). No cloud account is required.

If the user has **iCloud Backup** enabled (`Settings → [Your Name] → iCloud → iCloud Backup`), the app's data and uploaded media files are automatically included in every device backup.

To restore: sign into the same Apple ID on a new/reset device and restore from iCloud Backup.

---

## Adding Your Own Exercises

1. Open the **Exercises** tab.
2. Tap **+** → fill in name, muscle group, equipment, instructions.
3. Attach images: pick from Photos or paste a remote URL.
4. Add a YouTube demo: paste any YouTube URL (the app extracts the video ID automatically).
5. Save.

---

## License

This project is released for personal use. Exercise video IDs link to YouTube via the official embed player; all videos remain the property of their respective owners.
