allprojects {
    repositories {
        // Flutter's engine artifacts (io.flutter:*) live only in Flutter's
        // own repository, which the Flutter Gradle plugin adds. Without these
        // filters Gradle asks Google and Maven Central for them first, and a
        // 429 Too Many Requests from Maven Central fails the whole build even
        // though the artifact was never going to be there.
        google {
            content { excludeGroup("io.flutter") }
        }
        mavenCentral {
            content { excludeGroup("io.flutter") }
        }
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
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
