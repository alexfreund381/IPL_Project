#!/usr/bin/env bash
# Regression check for the compound assignment feature.
# Builds the compiler from before the feature (week 9 submission, b47f78f), then
# runs every distinct existing Mini program in the repository through the old and the new
# compiler in every mode and reports any difference in output or exit status.
# The feature's own cases (MiniLang/report/cases) are skipped, since they are
# meant to differ.
#
# Run from the repository root in Git Bash, with MSYS2 UCRT64 g++ and CMake on
# PATH, after building MiniLang/week09-start/build.
set -u

before=$(mktemp -d)
git archive b47f78f MiniLang/week09-start | tar -x -C "$before"
cmake -S "$before/MiniLang/week09-start" -B "$before/build" -G "MinGW Makefiles" > /dev/null
cmake --build "$before/build" > /dev/null || { echo "could not build the old compiler"; exit 1; }

old="$before/build/minic.exe"
new=MiniLang/week09-start/build/minic.exe
programs=0
differences=0

while IFS= read -r file; do
  programs=$((programs + 1))
  for mode in tokens ast lower check cpp run; do
    old_output=$("$old" "$mode" "$file" 2>&1; echo "exit $?")
    new_output=$("$new" "$mode" "$file" 2>&1; echo "exit $?")
    if [ "$old_output" != "$new_output" ]; then
      differences=$((differences + 1))
      echo "DIFFERENT: $mode $file"
    fi
  done
done < <(
  # each week's inputs appear in both its start and solution folder, so keep
  # only the first file with each content
  find MiniLang -name "*.mini" -not -path "*/build/*" -not -path "MiniLang/report/cases/*" \
    | sort | xargs sha256sum | awk '!seen[$1]++ { print $2 }'
)

echo "programs: $programs, comparisons: $((programs * 6)), differences: $differences"
rm -rf "$before"
