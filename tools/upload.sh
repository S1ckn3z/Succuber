#!/bin/sh
# Upload dist/Succuber-<version>.zip to CurseForge. Needs curl and jq, plus CURSEFORGE_TOKEN and CURSEFORGE_PROJECT.
# With DRY_RUN=1 it only prints what it would send. Usually run by .github/workflows/release.yml.
cd "$(dirname "$0")/.." || exit 1
GAME="1.60.1 1.60.2" # game versions the file is listed for
FOREVER=88568        # CurseForge's version type for WoW Forever
URL=${CURSEFORGE_URL:-https://wow.curseforge.com}
fail() { echo "$1" >&2; exit 1; }

ver=$(sed -n 's/^## Version: //p' Succuber/Succuber.toc); zip="dist/Succuber-$ver.zip"
[ -f "$zip" ] || fail "$zip is missing, run tools/release.py first"
case $ver in *alpha*) type=alpha ;; *beta*) type=beta ;; *) type=release ;; esac
notes=$(awk -v h="## $ver" '$0 == h { on = 1; next } /^## / { on = 0 } on' CHANGELOG.md)
[ -n "$(echo "$notes" | tr -d '[:space:]')" ] || fail "CHANGELOG.md has no text for $ver"

if [ -z "$CURSEFORGE_TOKEN" ] || [ -z "$CURSEFORGE_PROJECT" ]; then
	[ -n "$DRY_RUN" ] || fail "Set the secret CURSEFORGE_TOKEN and the variable CURSEFORGE_PROJECT in the repository settings"
	echo "CURSEFORGE_TOKEN or CURSEFORGE_PROJECT is not set yet"
	ids="[]"
else
	list=$(curl -sS --fail-with-body --retry 3 -H "x-api-token: $CURSEFORGE_TOKEN" "$URL/api/game/wow/versions") || fail "CurseForge refused the version list: $list"
	ids=$(printf '%s' "$list" | jq -c --arg g "$GAME" --argjson t $FOREVER '[($g | split(" "))[] as $v | .[] | select(.gameVersionTypeID == $t and .name == $v) | .id]') || fail "Unexpected version list"
	[ "$(printf '%s' "$ids" | jq length)" = "$(echo "$GAME" | wc -w | tr -d ' ')" ] || fail "CurseForge does not know all of: $GAME (found $ids)"
fi

meta=$(jq -n --arg n "Succuber $ver" --arg c "$notes" --arg r $type --argjson g "$ids" '{displayName: $n, gameVersions: $g, releaseType: $r, changelog: $c, changelogType: "markdown"}')
echo "$zip, $type, game versions $GAME"
if [ -n "$DRY_RUN" ]; then echo "$meta"; echo "Dry run, nothing uploaded"; exit 0; fi
# No retry here: a second attempt could upload the file twice.
out=$(printf '%s' "$meta" | curl -sS -w '\n%{http_code}' -H "x-api-token: $CURSEFORGE_TOKEN" -F "metadata=<-" -F "file=@$zip" "$URL/api/projects/$CURSEFORGE_PROJECT/upload-file")
[ "$(echo "$out" | tail -n 1)" = 200 ] || fail "Upload failed: $out"
echo "Uploaded: $out"
