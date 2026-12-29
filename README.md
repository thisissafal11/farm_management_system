# Farm Management System

Flutter mobile application and Java 21 Spring Boot REST backend with persistent H2 storage.

Development MVP. Do not expose the unauthenticated development API publicly.

## Run
- Backend: `cd backend && mvn spring-boot:run`
- Mobile: `cd mobile && flutter create --project-name farm_management_system . && flutter pub get && flutter run`
- Android emulator uses `http://10.0.2.2:8080`; override with `--dart-define=API_URL=http://YOUR_HOST:8080`.
- For local Android HTTP development, enable cleartext traffic in the debug manifest; for iOS use HTTPS or a local development ATS exception.

Authentication, farm isolation, detailed relational schema, reporting and production hardening remain future work.
