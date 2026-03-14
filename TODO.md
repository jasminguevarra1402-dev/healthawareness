# Offline Login Implementation Plan

## Tasks:
- [x] Add sqflite and path dependencies to pubspec.yaml
- [x] Create lib/database/database_helper.dart (SQLite helper)
- [x] Modify lib/repositories/auth_repository.dart (add SQLite caching)
- [x] Modify lib/main.dart (check for cached user on startup) - Handled by splash_page.dart
- [x] Modify lib/controllers/auth_controller.dart (add logout method)
- [x] Run flutter pub get to install dependencies
- [ ] Test the implementation
