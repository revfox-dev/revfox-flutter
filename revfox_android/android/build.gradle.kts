group = "com.revfox.flutter"
version = "0.1.0"

// The native SDK this plugin wraps. Published on Maven Central as
// dev.revfox:revfox-android, and on JitPack as
// com.github.revfox-dev:revfox-android.
val revfoxAndroidVersion = "0.1.0"

// Set `revfox.useMavenLocal=true` in the app's android/gradle.properties to
// build against a local checkout instead, after running
// `./gradlew :revfox:publishToMavenLocal` in revfox-android.
val useMavenLocal = (findProperty("revfox.useMavenLocal") as String?).toBoolean()

// Set `revfox.useJitPack=true` to take the SDK from JitPack instead of Maven
// Central. An app must not pull it from both: the two group IDs collide.
val useJitPack = (findProperty("revfox.useJitPack") as String?).toBoolean()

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
                content { includeGroup("dev.revfox") }
            }
        }
        if (useJitPack) {
            maven("https://jitpack.io") {
                content { includeGroup("com.github.revfox-dev") }
            }
        }
    }
}

plugins {
    id("com.android.library")
}

// AGP 9 compiles Kotlin itself unless the app opts out with
// android.builtInKotlin=false; AGP 8 never does. Apply the Kotlin Gradle Plugin
// only when the app's AGP needs it. It is applied with apply() rather than in
// the plugins block, so Flutter's check for plugins that apply the Kotlin
// Gradle Plugin, which reads this file's text, does not warn about it.
val agpMajor = com.android.Version.ANDROID_GRADLE_PLUGIN_VERSION.substringBefore('.').toInt()
val builtInKotlinEnabled =
    agpMajor >= 9 &&
        (providers.gradleProperty("android.builtInKotlin").orNull?.toBoolean() ?: true)

if (!builtInKotlinEnabled) {
    apply(plugin = "org.jetbrains.kotlin.android")
}

project.extensions.configure(org.jetbrains.kotlin.gradle.dsl.KotlinAndroidProjectExtension::class.java) {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

android {
    namespace = "com.revfox.flutter"

    compileSdk = 36

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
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
    val group = if (useJitPack && !useMavenLocal) "com.github.revfox-dev" else "dev.revfox"
    implementation("$group:revfox-android:$revfoxAndroidVersion")
}
