# Farm Management System

FarmMS is a Flutter client with a Java 21 Spring Boot REST API. Spring JDBC uses the relational tables in [schema.sql](backend/src/main/resources/schema.sql). H2 stores local data in `backend/data/farm.mv.db` when the server runs from the backend directory.

## Run locally

Use Java 21, Flutter with Dart 3.10 or newer, and an Android emulator. The repository includes the Maven wrapper and mobile platform projects. No separate H2 server, global Maven or Node.js installation is needed.

From the repository root, start the server in one terminal.

```sh
cd backend
# On macOS with Android Studio, use its bundled Java 21 if your default Java is older.
export JAVA_HOME="/Applications/Android Studio.app/Contents/jbr/Contents/Home"
./mvnw spring-boot:run
```

Start the Android app in another terminal.

```sh
cd mobile
flutter pub get
flutter devices
flutter run -d emulator-5554
```

Replace the emulator ID if needed. The API binds to `127.0.0.1:8080`. The Android emulator reaches the Mac at `http://10.0.2.2:8080`. To target a different server use `--dart-define=API_URL=https://your-host` without a trailing slash or API path. Cleartext HTTP is enabled only in the Android debug manifest. iOS requires a complete Xcode installation and an accessible API endpoint.

## First session

1. Create an account with your name, email and a password of at least eight characters. The app keeps the session in memory. Sign in again after closing the app or after eight hours of inactivity.
2. Add a farm. Tap its name to switch farms or edit the farm. Owners can delete an empty farm.
3. Open **Records** to add fields and seasons, link crops to fields and enter harvests. Areas use hectares. Quantities support three decimal places.
4. Register livestock by tag and log health checks. The dashboard shows upcoming and overdue follow-ups from the latest check for each active animal.
5. Create inventory items and use **Stock movements** to enter deliveries and withdrawals. The server rejects changes that would make any running balance negative. Unit changes are blocked after the first movement.
6. Add activities and assign tasks to farm members. Use the checkbox to complete or reopen a task.
7. Enter income and expenses in **Finances**. NPR is the editable default. **Reports** groups transactions by currency and category and harvests by crop and unit. Both dates in a report range are included.

Under **Records → Team**, owners can add a registered email as an editor or viewer, change access, or remove a member. Editors can manage operational records. Viewers can read records and reports. Removing a member unassigns their tasks. Referenced records must be unlinked before deletion.

## Local data and access

The earlier unauthenticated generic API has been retired. Its `farm_record` table is left untouched. Generic records and older farms without memberships are not assigned to newly registered users. Back up any old database and establish ownership before migrating records.

The H2 console is disabled. For a new database, set `FARM_DB_PASSWORD` before first startup and supply the same value on subsequent runs. Stop the server before copying the database for backup. Do not commit database files or credentials.

This setup is for local development. Before public deployment, configure HTTPS, release signing, managed secrets, account verification and recovery, abuse protection, backups and database migrations. The current client requires an online connection. Dates and times use local farm wall time without time-zone conversion.

## API conventions

All paths below start with `/api/v2`. Preserve the session cookie across calls.

| Method and path | Purpose |
| --- | --- |
| `GET /auth/csrf` | Read the token and send it as `X-CSRF-TOKEN` on writes. Fetch again after login. |
| `POST /auth/register` | Send JSON containing `name`, `email` and `password`. |
| `POST /auth/login` | Send form-encoded `email` and `password`. Store the rotated session cookie. |
| `POST /auth/logout` | End the current session. |
| `GET, POST /farms` | List accessible farms or create a farm. |
| `GET, PUT, DELETE /farms/{farm}` | Read, update or delete a farm. |
| `GET, POST /farms/{farm}/members` | List members or add a registered account. |
| `PUT, DELETE /farms/{farm}/members/{userId}` | Change access with email and role, or remove a member. |
| `GET, POST /farms/{farm}/{module}` | List or create records. |
| `GET, PUT, DELETE /farms/{farm}/{module}/{id}` | Read, replace or delete a record. |
| `GET /farms/{farm}/dashboard` | Counts, open tasks, low stock and upcoming checks. |
| `GET /farms/{farm}/reports?from=YYYY-MM-DD&to=YYYY-MM-DD` | Cash flow, category and harvest totals. |

Modules are `fields`, `seasons`, `crops`, `harvests`, `livestock`, `health`, `inventory`, `movements`, `activities`, `tasks` and `finance`. Send only editable fields on writes. [Form definitions](mobile/lib/modules.dart) list keys and choices. [Integration tests](backend/src/test/java/com/farm/FarmApiTest.java) show complete requests. Use ISO dates and local timestamps such as `2026-09-01T14:30`. Financial and quantity values are returned as decimal strings to preserve precision.

## Verify

With Java 21 selected, run from the project root.

```sh
(cd backend && ./mvnw clean verify)
(cd mobile && flutter pub get && flutter analyze && flutter test && flutter build apk --debug)
```

Backend tests run a loopback HTTP server with an isolated in-memory H2 database. The mobile integration test uses a second temporary database on port 18081. Start this test server after building the JAR.

```sh
cd backend
"$JAVA_HOME/bin/java" -jar target/farm-management-0.1.0.jar --server.port=18081 --spring.datasource.url=jdbc:h2:mem:mobiletest
```

In another terminal run the emulator test. Stop the test server afterwards with Ctrl+C. Rebuild the normal APK after running the emulator test because both builds use the same output path.

```sh
cd mobile
flutter test integration_test/farm_flow_test.dart -d emulator-5554 --dart-define=API_URL=http://10.0.2.2:18081
flutter build apk --debug
```
