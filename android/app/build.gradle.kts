import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "app.housecairn.mobile"
    // androidx.core 1.19 and flutter_local_notifications ask for API 37 or later
    // to compile against (the check of the AAR metadata fails below it).
    compileSdk = maxOf(flutter.compileSdkVersion, 37)
    ndkVersion = flutter.ndkVersion

    // The lint of the release build crashes while analysing image_picker_android
    // (a NoSuchMethodError on `List.removeLast()`, a Java 21 method): a crash of
    // the tool, not a finding. Lint is not one of the checks of this repository.
    lint {
        checkReleaseBuilds = false
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // flutter_local_notifications schedules with java.time on old Androids
        // (its README, "Gradle setup").
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "app.housecairn.mobile"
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

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }

    // Two builds of the app (docs/adr/0019-wake-up-push.md), one package name:
    // - `foss`, without any code of Google (no Firebase, no Play services,
    //   not even through another library): woken by UnifiedPush only, or by
    //   nothing and synced in the background; the CI proves it from the APK;
    // - `play`, for Google Play: UnifiedPush first, FCM when the phone has no
    //   distributor. Firebase is a dependency of this flavor only, and its
    //   code is under src/play.
    // Every build names one: `flutter build apk --flavor foss`.
    flavorDimensions += "store"
    productFlavors {
        create("foss") {
            dimension = "store"
        }
        create("play") {
            dimension = "store"
            // The Firebase project of the `play` build, read at build time
            // from android/firebase.properties (ignored by git) or from the
            // environment (a CI secret); never in the repository. Without
            // them the build has no FCM and is woken as `foss` is.
            val firebase = firebaseOptions()
            for ((field, value) in firebase) {
                buildConfigField("String", field, "\"$value\"")
            }
        }
    }

    buildFeatures {
        buildConfig = true
    }
}

// The options of the Firebase project, each from android/firebase.properties
// or from the environment variable of the same name; an empty string when
// neither has it. (`java` alone is the Java extension of the project here,
// hence the import of Properties at the top.)
fun firebaseOptions(): Map<String, String> {
    val file = rootProject.file("firebase.properties")
    val properties = Properties()
    if (file.exists()) {
        file.inputStream().use { stream -> properties.load(stream) }
    }
    return listOf(
        "HC_FIREBASE_PROJECT_ID",
        "HC_FIREBASE_APP_ID",
        "HC_FIREBASE_API_KEY",
        "HC_FIREBASE_SENDER_ID",
    ).associateWith { name ->
        val value = (properties.getProperty(name) ?: System.getenv(name) ?: "").trim()
        require(value.all { it.isLetterOrDigit() || it in ":-_." }) {
            "$name holds a character a Firebase option never has"
        }
        value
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
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    // The themes of the app inherit from Theme.AppCompat, which the prompt of
    // local_auth_android needs (docs/adr/0020-app-lock.md). No Google code.
    implementation("androidx.appcompat:appcompat:1.7.1")
    // FCM, in the `play` build only (docs/adr/0019): never on the classpath
    // of `foss`, which the CI checks.
    "playImplementation"("com.google.firebase:firebase-messaging:26.0.2")
    // A wake-up of FCM with the app closed runs the background sync task of
    // the `workmanager` plugin, at the plugin's version of WorkManager.
    "playImplementation"("androidx.work:work-runtime:2.11.2")
}

// Google Play Billing, in the `play` build only (docs/adr/0006-subscription.md).
// The `in_app_purchase_android` plugin brings it (and Play services with it) to
// every build the Flutter tool lists it for; the `foss` build leaves the plugin
// out of its classpath, and src/foss holds a class of the same name that does
// nothing, for the plugin registrant the tool generates. The CI proves it
// (.github/scripts/no-google.sh): no Google code in the foss APK.
configurations.matching { it.name.startsWith("foss") }.configureEach {
    exclude(group = "io.flutter.plugins.inapppurchase")
    exclude(group = "com.android.billingclient")
}

// The UnifiedPush connector (docs/adr/0019) depends on Tink for Java
// (`com.google.crypto.tink:tink`), the secure store on Tink for Android
// (`tink-android`): the same classes twice. One Tink, the Android one, at
// the version the connector asks for.
configurations.all {
    resolutionStrategy.dependencySubstitution {
        substitute(module("com.google.crypto.tink:tink"))
            .using(module("com.google.crypto.tink:tink-android:1.24.0"))
            .because("one Tink in the app: tink-android, for the connector and the secure store")
    }
}
