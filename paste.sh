brew install kyroco/tap/landfall && (
  bin="$(brew --prefix)/bin"
  which -a landfall landfall-server | sort -u | grep -v "^$bin/" | while read -r old; do rm "$old" && echo "removed the old $old"; done
  for f in ~/Library/LaunchAgents/landfall-server.*.plist; do
    name=$(basename "$f" .plist)
    /usr/libexec/PlistBuddy -c "Set :ProgramArguments:0 $bin/landfall-server" "$f"
    launchctl bootout "gui/$(id -u)/$name" 2>/dev/null
    for try in 1 2 3 4 5; do
      sleep 2
      launchctl bootstrap "gui/$(id -u)" "$f" 2>/dev/null && echo "restarted $name" && break
    done
  done
)
