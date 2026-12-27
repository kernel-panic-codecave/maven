# maven.kernelpanicsoft.net

KernelPanic's Maven repository: plain files, served by GitHub Pages.

```kotlin
repositories {
	maven("https://maven.kernelpanicsoft.net/releases")
	maven("https://maven.kernelpanicsoft.net/snapshots")
}
```

To add packages: `./gradlew publishToMavenLocal` in their project, then `./publish.sh net/kernelpanicsoft/<name>` here, commit and push.
