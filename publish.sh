#!/usr/bin/env bash
# Puts packages from this machine's Maven local (~/.m2, filled by `./gradlew publishToMavenLocal`) into this repository:
#   ./publish.sh net/kernelpanicsoft/archie [more groups or artifacts...]
# Versions ending in -SNAPSHOT go to snapshots/, the rest to releases/. Then look over `git status`, commit and push.
# A release that's here already is never replaced.
set -euo pipefail
cd "$(dirname "$0")"
local="${MAVEN_LOCAL:-$HOME/.m2/repository}"
[ $# -gt 0 ] || { echo "which packages? e.g. net/kernelpanicsoft/archie"; exit 1; }

for asked in "$@"; do
	[ -d "$local/$asked" ] || { echo "not in $local: $asked"; exit 1; }
	find "$local/$asked" -name '*.pom' -printf '%h\n' | sort -u | while read -r from; do
		version=$(basename "$from")
		path=${from#"$local"/}
		case $version in *-SNAPSHOT) to=snapshots/$path;; *) to=releases/$path;; esac
		if [[ $to == releases/* && -d $to ]]; then echo "kept as it is: $to"; continue; fi
		mkdir -p "$to"
		find "$from" -maxdepth 1 -type f ! -name 'maven-metadata*' ! -name '_remote.repositories' ! -name '*.lastUpdated' ! -name '*.sha*' ! -name '*.md5' -exec cp {} "$to/" \;
		echo "$to"
	done
done

# Each file's checksums, and each artifact's list of versions.
find releases snapshots -type f \( -name '*.sha1' -o -name '*.sha256' -o -name 'maven-metadata.xml' \) -delete
find releases snapshots -name '*.pom' -printf '%h\n' | xargs -r -d '\n' -n1 dirname | sort -u | while read -r artifact; do
	group=$(dirname "${artifact#*/}" | tr / .)
	mapfile -t versions < <(find "$artifact" -mindepth 2 -maxdepth 2 -name '*.pom' -printf '%h\n' | xargs -d '\n' -n1 basename | sort -uV)
	{
		echo '<?xml version="1.0" encoding="UTF-8"?>'
		echo "<metadata><groupId>$group</groupId><artifactId>$(basename "$artifact")</artifactId><versioning>"
		echo "<latest>${versions[-1]}</latest>"
		[[ $artifact == releases/* ]] && echo "<release>${versions[-1]}</release>"
		echo "<versions>"; printf '<version>%s</version>\n' "${versions[@]}"; echo "</versions>"
		echo "<lastUpdated>$(date -u +%Y%m%d%H%M%S)</lastUpdated></versioning></metadata>"
	} > "$artifact/maven-metadata.xml"
done
find releases snapshots -type f ! -name '.gitkeep' ! -name '*.sha*' | while read -r f; do
	sha1sum "$f" | cut -d' ' -f1 | tr -d '\n' > "$f.sha1"
	sha256sum "$f" | cut -d' ' -f1 | tr -d '\n' > "$f.sha256"
done
