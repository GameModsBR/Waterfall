#!/usr/bin/env bash

(
PS1="$"
basedir="$(pwd -P)"
workdir="$basedir/work"
echo "Rebuilding patch files from current fork state..."
git config core.safecrlf false

function cleanupPatches {
    cd "$1"
    for patch in *.patch; do
        echo "$patch"
        gitver=$(tail -n 2 "$patch" | grep -ve "^$" | tail -n 1)
        diffs=$(git diff --staged "$patch" | grep -E "^(\+|\-)" | grep -Ev "(From [a-z0-9]{32,}|\-\-\- a|\+\+\+ b|.index)")

        testver=$(echo "$diffs" | tail -n 2 | grep -ve "^$" | tail -n 1 | grep "$gitver")
        if [ "x$testver" != "x" ]; then
            diffs=$(echo "$diffs" | sed 'N;$!P;$!D;$d')
        fi

        if [ "x$diffs" == "x" ] ; then
            git reset HEAD "$patch" >/dev/null
            git checkout -- "$patch" >/dev/null
        fi
    done
}

# Fork-specific patches are numbered from 9000 up so they always apply after upstream's patches.
# git format-patch numbers patches sequentially, so give them back the numbers they had before.
function restoreForkPatchNumbers {
    echo "$1" | while read -r forkPatch; do
        if [ -z "$forkPatch" ]; then
            continue
        fi
        name="${forkPatch:5}"
        for patch in [0-9][0-9][0-9][0-9]-"$name"; do
            if [ -e "$patch" ] && [ "$patch" != "$forkPatch" ]; then
                mv -f "$patch" "$forkPatch"
            fi
        done
    done
}

function savePatches {
    what=$1
    what_name=$(basename "$what")
    target=$2
    echo "Formatting patches for $what..."

    cd "$basedir/${what_name}-Patches/"
    forkPatches=""
    for patch in 9[0-9][0-9][0-9]-*.patch; do
        if [ -e "$patch" ]; then
            forkPatches="$forkPatches$patch"$'\n'
        fi
    done

    if [ -d "$basedir/$target/.git/rebase-apply" ]; then
        # in middle of a rebase, be smarter
        echo "REBASE DETECTED - PARTIAL SAVE"
        last=$(cat "$basedir/$target/.git/rebase-apply/last")
        next=$(cat "$basedir/$target/.git/rebase-apply/next")
        for i in $(seq -f "%04g" 1 1 $last)
        do
            if [ $i -lt $next ]; then
                rm ${i}-*.patch
            fi
        done
    else
        rm -rf *.patch
    fi

    cd "$basedir/$target"

    git format-patch --no-stat -N -o "$basedir/${what_name}-Patches/" upstream/upstream >/dev/null
    cd "$basedir/${what_name}-Patches/"
    restoreForkPatchNumbers "$forkPatches"
    cd "$basedir"
    git add -A "$basedir/${what_name}-Patches"
    cleanupPatches "$basedir/${what_name}-Patches"
    echo "  Patches saved for $what to $what_name-Patches/"
}

savePatches "BungeeCord" "Waterfall-Proxy"
)
