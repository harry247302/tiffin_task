/// Backend base URL. Override at build/run time:
///   flutter run --dart-define=API_BASE_URL=http://103.176.85.173:8000
/// (Android emulator talking to a local backend: http://10.0.2.2:8000)
const String kBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://103.176.85.173:8000',
);
