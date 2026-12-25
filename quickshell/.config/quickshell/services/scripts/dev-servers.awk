# The programs that listen on a port and were started from a folder of your own: a dev
# server, a notebook, a program you are writing. Other listeners are apps and services.
#
# One row each: pid, its ports, 1 when other machines can reach it, folder and name.

function base(path) {
  sub(/.*\//, "", path)
  return path
}

# What it runs: the package under node_modules, else the script, else the program.
function tool(pid, exe,   file, arg, args, n, i) {
  file = "/proc/" pid "/cmdline"
  RS = sprintf("%c", 0)
  while ((getline arg < file) > 0)
    args[++n] = arg
  close(file)
  RS = "\n"

  # A server that renames its process leaves one line: "next-server (v16.0.1)".
  if (n == 1) {
    split(args[1], args, " ")
    return base(args[1])
  }
  for (i = 2; i <= n; i++) {
    arg = args[i]
    if (arg ~ /^-/ || arg == "")
      continue
    if (sub(/^(.*\/)?node_modules\/(\.bin\/)?/, "", arg)) {
      split(arg, args, "/")
      return arg ~ /^@/ ? args[1] "/" args[2] : args[1]
    }
    return base(arg)
  }
  return exe
}

BEGIN {
  OFS = "\t"
  while (("ss -H -ltnp" | getline line) > 0) {
    if (!match(line, /pid=[0-9]+/))
      continue
    pid = substr(line, RSTART + 4, RLENGTH - 4)
    split(line, f, " ")
    address = port = f[4]
    sub(/.*:/, "", port)
    if (address !~ /^(127\.|\[::1\]|\[::ffff:127\.)/)
      open[pid] = 1
    if (index(" " ports[pid] " ", " " port " "))
      continue
    # The lowest first: it is the page, and what comes with it is higher.
    if (ports[pid] == "" || port + 0 > ports[pid] + 0)
      ports[pid] = ports[pid] (ports[pid] == "" ? "" : " ") port
    else
      ports[pid] = port " " ports[pid]
    links = links " /proc/" pid "/cwd /proc/" pid "/exe"
  }
  if (links == "")
    exit

  # Without the variable, stat quotes only the names that need it.
  links = "QUOTING_STYLE=literal stat -c %N" links " 2>/dev/null"
  while ((links | getline line) > 0) {
    match(line, /[0-9]+/)
    pid = substr(line, RSTART, RLENGTH)
    match(line, /-> .*/)
    target = substr(line, RSTART + 3)
    if (line ~ /\/cwd ->/)
      folder[pid] = target
    else
      exe[pid] = target
  }

  for (pid in folder) {
    if (index(folder[pid], ENVIRON["HOME"] "/") != 1 || folder[pid] ~ /\/\./)
      continue
    name = base(exe[pid])
    if (name ~ /^(node|bun|deno|python[0-9.]*|ruby|php[0-9.]*|java|dotnet|beam\.smp)$/)
      name = tool(pid, name)
    else if (index(exe[pid], folder[pid] "/") != 1 && exe[pid] !~ /\/go-build/)
      continue
    gsub(/[\t\n]/, " ", name)
    print pid, ports[pid], open[pid] + 0, folder[pid], name
  }
}
