# Flutter & engine
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# Google Play Billing & Wear OS
-keep class com.android.billingclient.** { *; }
-keep class com.google.android.gms.wearable.** { *; }
-dontwarn com.google.android.play.core.**
-dontwarn com.google.errorprone.annotations.**

# Android Home Screen Widgets de Shifto
-keepclassmembers class * extends android.appwidget.AppWidgetProvider { *; }
