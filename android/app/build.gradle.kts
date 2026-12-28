plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "io.github.itlsz.vertiz"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    // El motor se ejecuta desde la carpeta de librerías: tienen que extraerse.
    packaging {
        jniLibs {
            useLegacyPackaging = true
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "io.github.itlsz.vertiz"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // La clave propia llega por variables de entorno, nunca por el repositorio.
    val keystore = System.getenv("VERTIZ_KEYSTORE")
    if (!keystore.isNullOrEmpty()) {
        signingConfigs.create("vertiz") {
            storeFile = file(keystore)
            storePassword = System.getenv("VERTIZ_KEYSTORE_PASSWORD")
            keyAlias = "vertiz"
            keyPassword = System.getenv("VERTIZ_KEYSTORE_PASSWORD")
        }
    }

    buildTypes {
        release {
            // Sin clave propia se firma con la de pruebas: cada versión habría
            // que instalarla desinstalando la anterior.
            signingConfig = signingConfigs.findByName("vertiz") ?: signingConfigs.getByName("debug")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

dependencies {
    // yt-dlp, Python y FFmpeg para Android. Licencia GPL-3.0.
    val youtubedlAndroid = "0.18.1"
    implementation("io.github.junkfood02.youtubedl-android:library:$youtubedlAndroid")
    implementation("io.github.junkfood02.youtubedl-android:ffmpeg:$youtubedlAndroid")
}
