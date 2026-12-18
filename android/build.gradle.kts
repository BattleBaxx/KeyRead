allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    // permission_handler_android requires compileSdk >= 37, and some bundled
    // plugins (e.g. flutter_pcm_sound) hardcode an older compileSdk (33).
    // Force every Android subproject (app + plugins) to the highest SDK;
    // compileSdk is backward-compatible and separate from targetSdk/minSdk.
    // This must be registered BEFORE evaluationDependsOn(":app") below,
    // otherwise ":app" is already evaluated and afterEvaluate is too late;
    // AGP 9 also locks compileSdk after evaluation, so projectsEvaluated
    // is too late as well.
    afterEvaluate {
        if (plugins.hasPlugin("com.android.application") ||
            plugins.hasPlugin("com.android.library")) {
            extensions.configure<com.android.build.gradle.BaseExtension> {
                compileSdkVersion(37)
            }
        }
        // Deterministically ship Sherpa's libonnxruntime.so (ORT 1.28.2,
        // required by libsherpa-onnx-jni) instead of the onnxruntime
        // plugin's older copy (ORT 1.15.1, bundled for Piper TTS, whose
        // JNI layer only needs the C API supplied by the newer lib).
        // pickFirsts in app/build.gradle.kts alone would keep whichever
        // copy is encountered first (the older plugin copy).
        if (project.name == "onnxruntime") {
            extensions.configure<com.android.build.api.dsl.LibraryExtension> {
                packaging {
                    jniLibs {
                        excludes.add("**/libonnxruntime.so")
                    }
                }
            }
        }
    }
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
