# Fluento ProGuard / R8 keep rules
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# Keep Drift / SQLite native JNI bindings
-keep class org.sqlite.** { *; }
-keep class com.tekartik.sqflite.** { *; }

# Keep flutter_local_notifications scheduled receivers
-keep class com.dexterous.flutterlocalnotifications.** { *; }

# Keep flutter_secure_storage & Tink crypto classes
-keep class com.it_nomads.fluttersecurestorage.** { *; }
-keep class com.google.crypto.tink.** { *; }
