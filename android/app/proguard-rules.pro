-keepattributes Signature,InnerClasses,EnclosingMethod,*Annotation*
-keep class com.dexterous.** { *; }
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken

# AndroidX WorkManager — Room-generated WorkDatabase is stripped by R8 without this
-keep class androidx.work.** { *; }
-keep class * extends androidx.room.RoomDatabase
-keep class * extends androidx.room.DatabaseConfiguration
-keep @androidx.room.* class * { *; }
-keepclassmembers class * extends androidx.room.RoomDatabase {
    abstract *;
}
