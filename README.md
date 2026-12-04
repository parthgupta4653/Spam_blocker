# Spam Call Blocker

An Android application developed as part of a team project for the Indian Army to automatically identify and block incoming calls from centrally flagged phone numbers.

The application is built using Flutter, with native Kotlin integration for call screening and background blacklist synchronization.

## Features

- Automatic blocking of flagged incoming calls using Android's `CallScreeningService`.
- Locally cached blocklist for offline call screening.
- Incremental blacklist synchronization using backend APIs and Firebase Cloud Messaging.
- Device registration, authorization and session management.
- Reporting suspicious phone numbers and tracking report status.
- Call history and user profile management.

## Implementation

The application maintains a local copy of the centrally managed blocklist. Incoming calls are screened against this list using Android's native call-screening service, eliminating the need for a network request during each call.

Firebase Cloud Messaging notifies the application when the blocklist is updated, triggering synchronization with the backend.

Flutter handles the application interface and user workflows, while Kotlin handles native Android functionality, including call screening, call log access and background synchronization.

## Project Structure

```text
Spam_blocker/
├── lib/
│   ├── main.dart
│   ├── api/
│   │   ├── backend_service.dart
│   │   ├── local_storage_service.dart
│   │   └── permissions.dart
│   ├── screens/
│   │   ├── auth/
│   │   └── main/
│   ├── notifiers/
│   └── utils/
├── android/
│   └── app/src/main/kotlin/
│       └── com/example/spam_blocker/
│           ├── MainActivity.kt
│           ├── BlockerService.kt
│           ├── CallLogReader.kt
│           ├── GetBlockList.kt
│           ├── MyFirebaseMessagingService.kt
│           ├── OutgoingService.kt
│           └── Utils.kt
├── test/
├── pubspec.yaml
└── README.md
```

## Technologies Used

- Flutter and Dart
- Kotlin and Android SDK
- Firebase Cloud Messaging
- REST APIs
- Shared Preferences and Flutter Secure Storage

## Companion Web Application

The project also includes a [companion web application](https://github.com/Kartik-Bhutra/SCB), developed using Next.js, for managing authorized devices, blocked numbers and user reports.

## Contributions

As part of the development team, I worked on the mobile interface, native Android integration, backend communication, blacklist synchronization and device authorization workflows.
