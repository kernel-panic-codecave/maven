#!/usr/bin/env bash
# Puts packages from this machine's Maven local (~/.m2, filled by `./gradlew publishToMavenLocal`) into this repository:
#   ./publish.sh [--push] net/kernelpanicsoft/archie [more groups, artifacts or single versions...]
# Versions ending in -SNAPSHOT go to snapshots/, replacing the same one from before; the rest go to releases/, where a
# version that's here already is never replaced. With --push the change is also committed and pushed; without it, look
# over `git status` and do that yourself.
set -euo pipefail
cd "$(dirname "$0")"
local="${MAVEN_LOCAL:-$HOME/.m2/repository}"

# GitHub Pages serves a site of up to about 1 GB.
warn_mb=700
limit_mb=950

push=
if [ "${1:-}" = --push ]; then push=1; shift; fi
[ $# -gt 0 ] || { echo "which packages? e.g. net/kernelpanicsoft/archie"; exit 1; }
for asked in "$@"; do
	[ -d "$local/$asked" ] || { echo "not in $local: $asked"; exit 1; }
done

if [ -n "$push" ]; then
	[ -z "$(git status --porcelain)" ] || { echo "$PWD has changes that aren't committed: commit or undo them first"; exit 1; }
	git pull --quiet --rebase
fi

touched=()
while read -r from; do
	path=${from#"$local"/}
	case $path in *-SNAPSHOT) to=snapshots/$path;; *) to=releases/$path;; esac
	if [[ $to == releases/* && -d $to ]]; then echo "kept as it is: $to"; continue; fi
	rm -rf "$to"
	mkdir -p "$to"
	find "$from" -maxdepth 1 -type f ! -name 'maven-metadata*' ! -name '_remote.repositories' ! -name '*.lastUpdated' \
		! -name '*.sha*' ! -name '*.md5' -exec cp {} "$to/" \;
	touched+=("$to")
	echo "$to"
done < <(for asked in "$@"; do find "$local/$asked" -name '*.pom' -printf '%h\n'; done | sort -u)

checksums() {
	local file
	for file in "$@"; do
		sha1sum "$file" | cut -d' ' -f1 | tr -d '\n' > "$file.sha1"
		sha256sum "$file" | cut -d' ' -f1 | tr -d '\n' > "$file.sha256"
	done
}

# Each new file's checksums, and the list of versions of each artifact that has a new one.
for to in "${touched[@]}"; do
	checksums "$to"/*
	artifact=$(dirname "$to")
	group=$(dirname "${artifact#*/}" | tr / .)
	mapfile -t versions < <(find "$artifact" -mindepth 2 -maxdepth 2 -name '*.pom' -printf '%h\n' | xargs -d '\n' -n1 basename | sort -uV)
	{
		echo '<?xml version="1.0" encoding="UTF-8"?>'
		echo "<metadata><groupId>$group</groupId><artifactId>$(basename "$artifact")</artifactId><versioning>"
		echo "<latest>${versions[-1]}</latest>"
		if [[ $artifact == releases/* ]]; then echo "<release>${versions[-1]}</release>"; fi
		echo "<versions>"; printf '<version>%s</version>\n' "${versions[@]}"; echo "</versions>"
		echo "<lastUpdated>$(date -u +%Y%m%d%H%M%S)</lastUpdated></versioning></metadata>"
	} > "$artifact/maven-metadata.xml"
	checksums "$artifact/maven-metadata.xml"
done

size_mb=$(du -sm --exclude=.git . | cut -f1)
echo "the whole repository: $size_mb MB of the $limit_mb it may be"
if [ "$size_mb" -gt "$limit_mb" ]; then
	echo "too big for GitHub Pages: take old versions out of snapshots/ first. Nothing was committed."
	exit 1
elif [ "$size_mb" -gt "$warn_mb" ]; then
	echo "warning: getting full. Take old versions out of snapshots/ soon."
fi

if [ -n "$push" ]; then
	git add -A
	if git diff --cached --quiet; then echo "nothing new to publish"; exit 0; fi
	git commit --quiet -m "Publish $(printf '%s\n' "${touched[@]#*/}" | awk -F/ '{print $(NF-1)" "$NF}' | paste -sd, | sed 's/,/, /g')"
	git push --quiet
	echo "pushed: it's served in a minute or two"
fi
