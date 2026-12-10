allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val sharedBuild = rootProject.layout.projectDirectory.dir("../build")
rootProject.layout.buildDirectory.set(sharedBuild)

subprojects {
    layout.buildDirectory.set(sharedBuild.dir(name))
    evaluationDependsOn(":app")

    if (path == ":file_picker") {
        tasks.withType<org.jetbrains.kotlin.gradle.tasks.KotlinJvmCompile>()
            .configureEach {
                compilerOptions.jvmTarget.set(
                    org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_11
                )
            }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}