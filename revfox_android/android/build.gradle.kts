group = "com.revfox.flutter"
version = "0.1.0"

// The native SDK this plugin wraps. Published on JitPack as
// com.github.RevenueFox:revfox-android.
val revfoxAndroidVersion = "0.1.0"

// Set `revfox.useMavenLocal=true` in the app's android/gradle.properties to
// build against a local checkout instead, after running
// `./gradlew :revfox:publishReleasePublicationToMavenLocal` in revfox-android.
val useMavenLocal = (findProperty("revfox.useMavenLocal") as String?).toBoolean()

buildscript {
    val kotlinVersion = "2.2.20"
    repositories {
        google()
        mavenCentral()
    }

    dependencies {
        classpath("com.android.tools.build:gradle:8.11.1")
        classpath("org.jetbrains.kotlin:kotlin-gradle-plugin:$kotlinVersion")
    }
}

// The app resolves this plugin's dependencies with its own repositories, so
// RevFox's has to be added there as well, not just here.
rootProject.allprojects {
    repositories {
        if (useMavenLocal) {
            mavenLocal {
                content { includeGroup("com.revfox") }
            }
        }
        maven("https://jitpack.io") {
            content { includeGroup("com.github.RevenueFox") }
        }
    }
}

plugins {
    id("com.android.library")
    id("kotlin-android")
}

android {
    namespace = "com.revfox.flutter"

    compileSdk = 36

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    sourceSets {
        getByName("main") {
            java.srcDirs("src/main/kotlin")
        }
    }

    defaultConfig {
        minSdk = 24
    }
}

dependencies {
    if (useMavenLocal) {
        implementation("com.revfox:revfox-android:$revfoxAndroidVersion")
    } else {
        implementation("com.github.RevenueFox:revfox-android:$revfoxAndroidVersion")
    }
}
