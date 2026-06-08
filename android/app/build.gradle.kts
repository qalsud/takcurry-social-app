import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    id("com.google.gms.google-services")
    id("com.google.firebase.crashlytics")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.example.takcurry"
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    signingConfigs {
        create("release") {
            val keyPropsFile = rootProject.file("key.properties")
            if (keyPropsFile.exists()) {
                val keyProps = Properties().apply {
                    load(FileInputStream(keyPropsFile))
                }
                storeFile = keyProps["storeFile"]?.let { file(it) }
                storePassword = keyProps["storePassword"] as String?
                keyAlias = keyProps["keyAlias"] as String?
                keyPassword = keyProps["keyPassword"] as String?
            }
        }
    }

    defaultConfig {
        applicationId = "com.example.takcurry"
        minSdk = 24
        targetSdk = 34
        versionCode = 1
        versionName = "1.0.0"
        multiDexEnabled = true
        manifestPlaceholders["MAPS_API_KEY"] = (project.findProperty("MAPS_API_KEY") ?: "AIzaSyBsDcPI1A40EqfmyBtfhFnqocftahmSL1s")
    }

    buildTypes {
        release {
            // TODO: Provide a signing config via android/key.properties before publishing.
            signingConfig = signingConfigs.getByName("release").takeIf {
                rootProject.file("key.properties").exists()
            } ?: signingConfigs.getByName("debug")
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
