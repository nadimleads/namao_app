# Rules for R8, which removes unused code from the release APK.
#
# youtubedl-android ships no rules of its own. Without these the app crashes on start
# (ExceptionInInitializerError, seen in v1), because three things find classes by name while
# the app runs, which R8 can't see:
#  - the library itself,
#  - the zip reader it unpacks Python and ffmpeg with (commons-compress),
#  - the JSON reader it uses when it updates yt-dlp (Jackson).
# So these are kept whole. Everything else (AndroidX, Kotlin, Flutter's own code) is shrunk.
-keep class com.yausername.** { *; }
-keep class org.apache.commons.compress.archivers.zip.** { *; }
-keep class com.fasterxml.jackson.** { *; }
-keepattributes Signature,*Annotation*,EnclosingMethod,InnerClasses

# Optional parts of Jackson that use desktop-Java classes Android doesn't have. Jackson checks
# for them itself and carries on without them.
-dontwarn java.beans.ConstructorProperties
-dontwarn java.beans.Transient
-dontwarn org.w3c.dom.bootstrap.DOMImplementationRegistry
