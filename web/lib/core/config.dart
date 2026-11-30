/// API base URL. Override at build/run time:
///   flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:8000
const String kApiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'https://tiffin-task-1.onrender.com');
