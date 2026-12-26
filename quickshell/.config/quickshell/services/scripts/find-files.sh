#!/usr/bin/env bash
# find-files.sh <folder> <projects folder> [word...]
#
# The files and folders under a folder whose name holds the last word, or its letters in
# order, with the other words there or in their path. Without a word, the files that changed
# in the last 30 days outside the projects folder. One line each, the last changed first:
# kind, size in bytes, time in seconds since 1970, path.
#
# Hidden files and what a repository ignores are left out, as fd does.
root=$1 projects=$2
shift 2

find=(fd --threads 4 --type file --exclude /Android --exclude node_modules)
export word=${*: -1} others=''
# fzf reads some signs as commands; a name has them for nothing.
letters=${word//[\!^\$\'|]/}
match=(cat)
if (($# == 0)); then
  find+=(--changed-within 30d --exclude "/${projects#"$root"/}" -- .)
else
  others="${*:1:$#-1}"
  find+=(--type directory)
  if ((${#letters} > 2)); then
    find+=(-- .)
    match=(fzf --filter "$letters" --delimiter / --nth -1)
  else
    find+=(--ignore-case --fixed-strings -- "$word")
  fi
fi

# A short word matches thousands: keep the names that start with it, then those that hold it,
# the least deep first, then fzf's best.
"${find[@]}" "$root" | sed 's#/$##' | "${match[@]}" | awk 'BEGIN {
  word = tolower(ENVIRON["word"])
  count = split(tolower(ENVIRON["others"]), others, " ")
}
{
  path = tolower($0)
  for (i = 1; i <= count; i++)
    if (!index(path, others[i]))
      next
  name = path
  sub(/.*\//, "", name)
  at = index(name, word)
  print (at ? (at == 1 ? 0 : 100) + gsub(/\//, "/") : 1000 + NR) "\t" $0
}' | sort -n | head -n 200 | cut -f 2- |
  xargs -rd '\n' stat --printf='%F\t%s\t%Y\t%n\n' -- 2>/dev/null | sort -t $'\t' -k 3,3nr
