# Aturan ProGuard / R8 untuk SIMPRO Android Release

# Google Tink / EncryptedSharedPreferences (flutter_secure_storage)
-keep class com.google.crypto.tink.** { *; }
-dontwarn com.google.crypto.tink.**

# Android WorkManager
-keep class androidx.work.** { *; }
-keep class * extends androidx.work.Worker
-keep class * extends androidx.work.ListenableWorker

# SQLite / Drift
-keep class org.sqlite.** { *; }
-keep class eu.simonbinder.sqlite3.** { *; }

# PDF Viewer (pdfrx / pdfium)
-keep class jp.espresso3389.pdfrx.** { *; }
-dontwarn jp.espresso3389.pdfrx.**
