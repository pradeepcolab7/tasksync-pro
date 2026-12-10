# 11 — PWA & Offline Functionality Audit

- **Base Href**: `--base-href=/tasksync-pro/` configured in `scripts/10_BUILD_WEB_RELEASE.bat` and `build/web/index.html`.
- **Manifest & Metadata**: Updated `web/index.html` (`TaskSync Pro`, `#4F46E5` theme-color) and `web/manifest.json` (`name: "TaskSync Pro"`, `background_color: "#F8FAFC"`, `theme_color: "#4F46E5"`).
- **Routing**: Hash-based `GoRouter` (`/#/dashboard`, `/#/tasks`, etc.) works directly on GitHub Pages without 404s.
- **Database Worker**: `drift_worker.js` and `sqlite3.wasm` verified loading (`HTTP 200`) and persisting local tasks, notes, goals, habits, and manuscripts across browser reloads.
- **Service Worker**: GitHub Pages currently serves Flutter's self-unregistering `flutter_service_worker.js` stub with `Cache-Control: max-age=600`. Local data creation/editing works offline via Drift SQLite; full offline app-shell caching would require enabling a custom/Workbox service worker if desired.
