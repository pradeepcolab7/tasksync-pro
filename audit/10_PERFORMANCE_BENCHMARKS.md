# 10 — Performance Benchmarks

Measured via `flutter test test/performance_benchmark_test.dart --reporter expanded` (`AppDatabase(NativeDatabase.memory())`):

| Dataset Size | Batch Insert (`ms`) | Full Select Query (`ms`) | Title Search Filter (`ms`) | Matched Rows |
| :--- | :--- | :--- | :--- | :--- |
| `10` tasks | `53 ms` | `9 ms` | `0 ms` | `1` |
| `100` tasks | `8 ms` | `3 ms` | `0 ms` | `11` |
| `1,000` tasks | `27 ms` | `30 ms` | `0 ms` | `111` |
| `10,000` tasks | `139 ms` | `101 ms` | `2 ms` | `1,111` |

- **Icon Tree-Shaking**: `MaterialIcons-Regular.otf` reduced from `1,645,184` bytes to `13,196` bytes (`99.2%` reduction) during `flutter build web --release`.
