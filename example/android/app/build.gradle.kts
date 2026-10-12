plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.revfox.revfox_flutter_example"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        // Google Play only returns products to the app that owns them, so to
        // buy from the example set `revfox.applicationId` to your Play Console
        // app's package name.
        applicationId = providers.gradleProperty("revfox.applicationId").getOrElse("com.revfox.sample")
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = providers.gradleProperty("revfox.versionCode").map(String::toInt).getOrElse(flutter.versionCode)
        versionName = flutter.versionName
    }

    // Play refuses purchases from a build it cannot match to the app
    // (`responseCode 5: Please ensure the app is signed correctly`), so when a
    // keystore is configured both builds are signed with it — your upload key.
    // Kept in ~/.gradle/gradle.properties, never in the repo.
    val keystore = providers.gradleProperty("revfox.signing.storeFile").orNull
    if (keystore != null) {
        signingConfigs {
            create("play") {
                storeFile = file(keystore)
                storePassword = providers.gradleProperty("revfox.signing.storePassword").get()
                keyAlias = providers.gradleProperty("revfox.signing.keyAlias").get()
                keyPassword = providers.gradleProperty("revfox.signing.keyPassword").get()
            }
        }
    }

    buildTypes {
        val signing = signingConfigs.findByName("play") ?: signingConfigs.getByName("debug")
        debug {
            signingConfig = signing
        }
        release {
            signingConfig = signing
        }
    }
}

flutter {
    source = "../.."
}
