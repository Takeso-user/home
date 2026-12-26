# Garmin Connect IQ Android Companion SDK
-keep class com.garmin.android.connectiq.** { *; }
-dontwarn com.garmin.android.connectiq.**

# Strength HUD JSON protocol & data classes
-keep class pl.sergiuszmalcew.strengthhud.core.** { *; }
-keep class pl.sergiuszmalcew.strengthhud.service.** { *; }

# Keep AndroidX & Compose metadata
-keepattributes *Annotation*, Signature, InnerClasses, EnclosingMethod
