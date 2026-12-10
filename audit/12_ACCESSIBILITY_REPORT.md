# 12 — Accessibility Audit (WCAG 2.2 AA Targets)

- **Contrast**: Dark theme uses `#F8FAFC` / `#94A3B8` on `#0A0E1A` / `#13192D` (`#06201E` text on `#2DD4BF` primary CTA); Light theme uses `#0F172A` / `#64748B` on `#F8FAFC` / `#FFFFFF`.
- **Non-Color Indicators**: Task priority uses explicit text badges (`CRITICAL`, `URGENT`, `HIGH`, `MEDIUM`, `LOW`), strikethrough + checkbox state for completion, and icon+label navigation.
- **Tooltips & Labels**: Sidebar destinations, action buttons (`Delete Goal`, `Delete Habit`, `Delete Manuscript`, `Edit Task`, `Global Search`, `Notifications`), and form inputs have explicit `tooltip` / `labelText` / `errorText`.
- **Text Scaling**: User-configurable font scale (`0.85x`–`1.35x`) persisted via `SettingsPersistence` and applied via `MediaQuery.textScaler`.
- **Remaining**: Full screen-reader (NVDA/VoiceOver) and keyboard-only Tab-order sweep across CanvasKit semantics was not separately automated beyond standard Material widget semantics.
