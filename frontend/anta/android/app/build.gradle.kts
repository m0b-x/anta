import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    // END: FlutterFire Configuration
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
val hasReleaseKeystore = keystorePropertiesFile.exists()
if (hasReleaseKeystore) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}
val allowDebugSigning =
    findProperty("antaAllowDebugSigning")?.toString()?.toBoolean() ?: false
// The lowest versionCode the release tool stamps (the UTC hour 2026-01-01 00h
// as yyMMddHH). A release below it carries the pubspec's `+1`, which the
// phone, once it holds a stamped build, refuses as a downgrade. It equals
// minBuildNumber in tool/release/src/build_identity.dart; test/release holds
// the two together.
val firstStampedVersionCode = 26010100

android {
    namespace = "com.alexzamfir.anta"
    // flutter_local_notifications 23 builds against androidx.core 1.19, which
    // refuses an app compiled below 37 (Flutter's default is still 36);
    // targetSdk stays Flutter's, so no runtime behaviour opts in with it.
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // flutter_local_notifications requires Java 8 library desugaring even
        // when nothing is scheduled; the build fails to link without it.
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        applicationId = "com.alexzamfir.anta"
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    if (hasReleaseKeystore) {
        signingConfigs {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (hasReleaseKeystore)
                signingConfigs.getByName("release")
            else
                signingConfigs.getByName("debug")
        }
    }
}

tasks.configureEach {
    // Registered before the keystore refusal below: doFirst runs its actions
    // newest first, so a build missing both is told about the keystore first.
    // No -PantaAllowDebugSigning exemption: a throwaway build installed with
    // `flutter run` meets the same downgrade and the same uninstall.
    if (name == "preReleaseBuild" && flutter.versionCode < firstStampedVersionCode) {
        val versionCode = flutter.versionCode
        doFirst {
            throw GradleException(
                "Release build refused: version code $versionCode is not a build " +
                    "number. `release build` and `release install` stamp one, the " +
                    "UTC hour as yyMMddHH. The phone refuses a version code lower " +
                    "than the installed app's, and `flutter run` / `flutter install` " +
                    "answer a refused install by uninstalling the app, which wipes " +
                    "its data. Build with the release tool (tool/release), or pass " +
                    "--build-number=<yyMMddHH in UTC>."
            )
        }
    }
    if (name == "preReleaseBuild" && !hasReleaseKeystore && !allowDebugSigning) {
        doFirst {
            throw GradleException(
                "Release build refused: android/key.properties is missing, so this APK " +
                    "would be signed with the debug key and could not install over the " +
                    "release-signed app (uninstalling it would wipe its data). Copy " +
                    "android/key.properties and android/app/release-keystore.jks from the " +
                    "machine that has them, or pass -PantaAllowDebugSigning=true " +
                    "(`flutter build apk -PantaAllowDebugSigning=true`, or " +
                    "`release build --allow-debug-signing`) for a throwaway " +
                    "debug-signed build."
            )
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    // The session chip (OS-5) is built natively with NotificationCompat:
    // 1.17 is the first release carrying setRequestPromotedOngoing and
    // ProgressStyle, the Android 16 promoted-notification surface.
    implementation("androidx.core:core:1.17.0")
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}
