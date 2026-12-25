plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android Gradle plugin.
    id("dev.flutter.flutter-gradle-plugin")
}

import com.android.build.gradle.AppExtension
import com.android.build.gradle.internal.api.BaseVariantOutputImpl
import java.util.Properties

fun resolveSigningValue(envName: String, props: Properties, propName: String): String? {
    val fromEnv = System.getenv(envName)?.trim()
    if (!fromEnv.isNullOrEmpty()) {
        return fromEnv
    }
    val fromProps = props.getProperty(propName)?.trim()
    if (!fromProps.isNullOrEmpty()) {
        return fromProps
    }
    return null
}

fun isCiEnvironment(): Boolean {
    return System.getenv("CI") == "true"
        || System.getenv("GITHUB_ACTIONS") == "true"
        || System.getenv("GITEA_ACTIONS") == "true"
}

val keyProps = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystorePropertiesFile.inputStream().use { keyProps.load(it) }
}

val releaseStoreFilePath = resolveSigningValue("ANDROID_KEYSTORE_PATH", keyProps, "storeFile")
val releaseStorePassword = resolveSigningValue("ANDROID_KEYSTORE_PASSWORD", keyProps, "storePassword")
val releaseKeyAlias = resolveSigningValue("ANDROID_KEY_ALIAS", keyProps, "keyAlias")
val releaseKeyPassword = resolveSigningValue("ANDROID_KEY_PASSWORD", keyProps, "keyPassword")

val signingReady = !releaseStoreFilePath.isNullOrEmpty()
    && !releaseStorePassword.isNullOrEmpty()
    && !releaseKeyAlias.isNullOrEmpty()
    && !releaseKeyPassword.isNullOrEmpty()

if (!signingReady && isCiEnvironment()) {
    val missing = mutableListOf<String>()
    if (releaseStoreFilePath.isNullOrEmpty()) {
        missing.add("ANDROID_KEYSTORE_PATH or key.properties storeFile")
    }
    if (releaseStorePassword.isNullOrEmpty()) {
        missing.add("ANDROID_KEYSTORE_PASSWORD or key.properties storePassword")
    }
    if (releaseKeyAlias.isNullOrEmpty()) {
        missing.add("ANDROID_KEY_ALIAS or key.properties keyAlias")
    }
    if (releaseKeyPassword.isNullOrEmpty()) {
        missing.add("ANDROID_KEY_PASSWORD or key.properties keyPassword")
    }
    gradle.taskGraph.whenReady {
        val runningReleaseTask = allTasks.any { task ->
            task.name.contains("Release", ignoreCase = true)
        }
        if (runningReleaseTask) {
            throw GradleException(
                "Release signing is required in CI. Missing: ${missing.joinToString(", ")}",
            )
        }
    }
}

android {
    namespace = "io.github.aleclerc7.contact_quick_share"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "io.github.aleclerc7.contact_quick_share"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (signingReady) {
            create("release") {
                storeFile = rootProject.file(releaseStoreFilePath!!)
                storePassword = releaseStorePassword!!
                keyAlias = releaseKeyAlias!!
                keyPassword = releaseKeyPassword!!
            }
        }
    }

    buildTypes {
        release {
            signingConfig =
                if (signingReady) {
                    signingConfigs.getByName("release")
                } else {
                    signingConfigs.getByName("debug")
                }
        }
    }

    @Suppress("DEPRECATION")
    applicationVariants.configureEach {
        val variant = this
        outputs.configureEach {
            if (this is BaseVariantOutputImpl) {
                outputFileName = "contact-quick-share-v${variant.versionName}.apk"
            }
        }
    }
}

flutter {
    source = "../.."
}

// Copy app-release.aab → contact-quick-share-v[versionName].aab after bundleRelease
// (keeping app-release.aab in place so Flutter CLI validation finds it).
afterEvaluate {
    tasks.named("bundleRelease").configure {
        doLast {
            val appExt = project.extensions.getByType(AppExtension::class.java)
            val versionName = appExt.defaultConfig.versionName ?: return@doLast
            val releaseDir =
                project.layout.buildDirectory.get().asFile.resolve("outputs/bundle/release")
            val defaultAab = releaseDir.resolve("app-release.aab")
            val namedAab = releaseDir.resolve("contact-quick-share-v$versionName.aab")
            if (defaultAab.exists() && defaultAab.absolutePath != namedAab.absolutePath) {
                defaultAab.copyTo(namedAab, overwrite = true)
            }
        }
    }
}
