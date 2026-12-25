plugins {
    alias(libs.plugins.kotlinMultiplatform)
    alias(libs.plugins.composeMultiplatform)
    alias(libs.plugins.composeCompiler)
    alias(libs.plugins.androidApplication)
}

kotlin {
    androidTarget()
    jvm("desktop")

    sourceSets {
        commonMain.dependencies {
            implementation(project(":shared"))
            implementation(compose.runtime)
            implementation(compose.foundation)
            implementation(compose.material3)
            implementation(compose.ui)
        }
        androidMain.dependencies {
            implementation(libs.androidx.activity.compose)
        }
        val desktopMain by getting
        desktopMain.dependencies {
            implementation(compose.desktop.currentOs)
        }
        val desktopTest by getting
        desktopTest.dependencies {
            implementation(kotlin("test"))
        }
    }
}

// Each installer is built on its own system, so the font check runs there first.
tasks.matching { it.name == "packageDeb" || it.name == "packageMsi" }.configureEach { dependsOn("desktopTest") }

// Prints the size of the Android release and fails the build at 10 MB or more.
tasks.matching { it.name == "assembleRelease" }.configureEach {
    val apks = layout.buildDirectory.dir("outputs/apk/release")
    doLast {
        val found = apks.get().asFile.listFiles().orEmpty().filter { it.extension == "apk" }
        check(found.isNotEmpty()) { "No release APK to measure in ${apks.get().asFile}" }
        found.forEach { apk ->
            println("${apk.name}: ${apk.length()} bytes")
            check(apk.length() < 10_000_000) { "${apk.name} is ${apk.length()} bytes, the limit is 10 MB" }
        }
    }
}

android {
    namespace = "com.nulljosh.keyrate"
    compileSdk = 36

    defaultConfig {
        applicationId = "com.nulljosh.keyrate.android"
        minSdk = 26
        targetSdk = 36
        versionCode = 1
        versionName = "2.5.1"
    }

    buildTypes {
        // R8 drops the unused parts of Compose, to keep the release under 10 MB. The libraries bring their own keep rules.
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"))
        }
    }
}

compose.desktop {
    application {
        mainClass = "com.nulljosh.keyrate.MainKt"
        nativeDistributions {
            targetFormats(
                org.jetbrains.compose.desktop.application.dsl.TargetFormat.Msi,
                org.jetbrains.compose.desktop.application.dsl.TargetFormat.Deb,
                org.jetbrains.compose.desktop.application.dsl.TargetFormat.Dmg,
            )
            packageName = "Keyrate"
            packageVersion = "2.5.1"
            description = "A typing test that shows which keys you miss."
            // Made from brand/icon-1024.png: a rounded tile on Apple's 824 point grid for the Mac, a fuller one elsewhere.
            macOS { iconFile.set(project.file("icons/Keyrate.icns")) }
            // Both default to no launcher: without these the app installs but is missing from the Start menu and the Linux app list.
            windows {
                iconFile.set(project.file("icons/Keyrate.ico"))
                menu = true
                menuGroup = "Keyrate"
            }
            linux {
                iconFile.set(project.file("icons/Keyrate.png"))
                shortcut = true
            }
        }
    }
}
