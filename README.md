# maven.kernelpanicsoft.net

KernelPanic's Maven repository: plain files, served by GitHub Pages.

```kotlin
repositories {
	maven("https://maven.kernelpanicsoft.net/releases")
	maven("https://maven.kernelpanicsoft.net/snapshots")
}
```

To add packages, run `./gradlew publishToMavenLocal` in their project, then here:

```bash
./publish.sh --push net/kernelpanicsoft/<name>
```

A snapshot replaces the one before it; a release is never replaced. GitHub Pages holds up to about 1 GB, and the script warns well before that and stops short of it.
