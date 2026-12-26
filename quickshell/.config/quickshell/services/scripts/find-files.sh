#!/usr/bin/env bash
# find-files.sh <folder> <projects folder> [word...]
#
# The files and folders under a folder with the last word in their name and the others there
# or in their path, or without a word the files that changed in the last 30 days outside the
# projects folder. One line each, the last changed first: kind, size in bytes, time in
# seconds since 1970, path.
#
# Hidden files and what a repository ignores are left out, as fd does.
root=$1 projects=$2
shift 2

find=(fd --threads 4 --type file --exclude /Android --exclude node_modules)
if (($#)); then
  export word=${*: -1} others="${*:1:$#-1}"
  find+=(--type directory --fixed-strings --ignore-case -- "$word" "$root")
else
  find+=(--changed-within 30d --exclude "/${projects#"$root"/}" -- . "$root")
fi

# A short word matches thousands: keep the names that start with it, then the least deep.
"${find[@]}" | awk 'BEGIN {
  word = tolower(ENVIRON["word"])
  count = split(tolower(ENVIRON["others"]), others, " ")
}
{
  sub(/\/$/, "")
  path = tolower($0)
  for (i = 1; i <= count; i++)
    if (!index(path, others[i]))
      next
  name = path
  sub(/.*\//, "", name)
  print (index(name, word) == 1 ? 0 : 100) + gsub(/\//, "/") "\t" $0
}' | sort -n | head -n 200 | cut -f 2- |
  xargs -rd '\n' stat --printf='%F\t%s\t%Y\t%n\n' -- 2>/dev/null | sort -t $'\t' -k 3,3nr
