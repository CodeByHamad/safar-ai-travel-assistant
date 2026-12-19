# ML Kit loads these barcode implementation classes reflectively. Preserve them
# in the university release APK when using the compatible scanner version.
-keep class com.google.android.gms.internal.mlkit_vision_barcode.** { *; }
