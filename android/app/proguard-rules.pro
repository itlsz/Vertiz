# El motor crea clases por nombre al descomprimirse y al leer datos: si se
# recortan o renombran, la app se cierra al preparar la primera descarga.
-keep class org.apache.commons.compress.** { *; }
-keep class com.yausername.** { *; }
-keep class com.fasterxml.jackson.** { *; }
-dontwarn org.apache.commons.compress.**
-dontwarn com.fasterxml.jackson.**
