# Fluento ProGuard / R8 keep & dontwarn rules
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# Keep Drift / SQLite native JNI bindings
-keep class org.sqlite.** { *; }
-keep class com.tekartik.sqflite.** { *; }

# Keep flutter_local_notifications scheduled receivers & GSON/enums
-keep class com.dexterous.flutterlocalnotifications.** { *; }
-keepclassmembers class com.dexterous.flutterlocalnotifications.** { *; }

# Keep flutter_secure_storage & Tink crypto classes
-keep class com.it_nomads.fluttersecurestorage.** { *; }
-keep class com.google.crypto.tink.** { *; }

# Keep Play Core / MLKit / CameraX / ErrorProne / Annotation references clean under R8
-dontwarn com.google.errorprone.annotations.**
-dontwarn javax.annotation.**
-dontwarn org.codehaus.mojo.animal_sniffer.**
-dontwarn com.google.android.play.core.**
-dontwarn com.google.mlkit.**
-dontwarn org.slf4j.**
-dontwarn java.lang.invoke.StringConcatFactory
