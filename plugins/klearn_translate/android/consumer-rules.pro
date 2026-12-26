# ML Kit finds its components through ComponentRegistrar classes named in
# the merged manifest and instantiates them by reflection. R8 in release
# builds must keep those constructors, otherwise ML Kit internals stay
# uninitialized and model download fails with a NullPointerException
# ("Attempt to read from field ... on a null object reference").
-keep class * implements com.google.firebase.components.ComponentRegistrar { <init>(); }
-keep class com.google.mlkit.** { *; }
-dontwarn com.google.mlkit.**
