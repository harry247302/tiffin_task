# TiffinHub web (Flutter Web)

Frontend for the FastAPI backend in `../backend`. Flutter Web, Riverpod, GoRouter, Dio, Flutter Secure Storage, WebSocket realtime.

## Run

```
flutter pub get
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:8000
flutter build web --dart-define=API_BASE_URL=https://your-api-host
```

`API_BASE_URL` defaults to `http://localhost:8000`. The backend must allow the web origin in `CORS_ORIGINS`.
When hosting the build, serve `index.html` for every path (the app uses clean URLs such as `/plans/3`).

Admin access: put the admin's email in the backend `ADMIN_EMAILS` setting; `/auth/me` then returns `is_admin: true`.

## Structure

```
lib/core/        api client (Dio), auth + secure storage, data (models, services, providers, realtime), theme, widgets
lib/features/    auth, shell, dashboard, plans, menu, subscriptions, deliveries, customers, profile
lib/routing/     GoRouter config + guards
```

Every REST call is one method in `core/data/services.dart`. Realtime events bump per-topic counters
(`core/data/realtime.dart`); data providers watch their topic and refetch.

## Backend limitations the UI works around

- No global deliveries endpoint: the Deliveries page gathers `GET /subscriptions/{id}/deliveries` for each non-pending subscription.
- Subscriptions carry only `user_id`; customer names come from `/admin/users` (admins only), others see "Customer #id".
- `/admin/users` returns id, name, email and role only (no registration date or account status).
- Menu write endpoints are owner-only, so admins see other providers' menus read-only.
- Pause takes no dates; there is no "preparing" delivery status (statuses: scheduled, out_for_delivery, delivered, missed, cancelled).
- `/admin/subscriptions` is not paginated server-side; tables paginate client-side (user list is fetched with `limit=200`).
- Revenue is a single `active_revenue` figure, so there is no revenue chart.
