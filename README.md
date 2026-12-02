# School Schedule

Flutter application for viewing weekly school timetables.

## Current milestone
- Liquid-glass inspired student interface
- Class selection (initially 8А, 8Б, 8В)
- Weekday navigation and lesson cards
- Admin UI prototype for adding classes and editing lessons
- GitHub Actions workflow for Android APK builds

## Build
The Android APK is built by the GitHub Actions workflow in `.github/workflows/android.yml`.
Open the **Actions** tab and download the `school-schedule-apk` artifact after a successful run.

## Important
The current prototype keeps edits in app memory only. Shared storage, administrator authentication, and synchronization between devices require a Supabase project and secure server-side configuration. Do not use the prototype admin screen for real school data until authentication and database policies are configured.

## Schedule data
The real schedules for 8А, 8Б and 8В have not been supplied yet. The app shows an empty timetable until they are added.
