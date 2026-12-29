# What a user does, on a real machine: see .github/workflows/trial.yml.
set -u
tap="$PWD"
[ "$(uname)" = Linux ] && eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv)"
failed=0
check() { if eval "$2"; then echo "PASS: $1"; else echo "FAIL: $1"; failed=1; fi; }
until_true() { for _ in $(seq "$1"); do eval "$2" && return 0; sleep 1; done; return 1; }
sum() { shasum -a 256 "$1" | cut -d' ' -f1; }

brew tap-new --no-git kyroco/tap >/dev/null
formula="$(brew --repository kyroco/tap)/Formula/landfall.rb"
release() {
  sed -e "s/@VERSION@/$1/g" -e "s|https://github.com/kyroco/landfall/releases/download/v|file://$RUNNER_TEMP/rel/|" "$tap/templates/landfall.rb" > "$formula"
  for f in landfall landfall-server; do
    perl -pi -e "s/\\@$f-$MACHINE\\@/$(sum "$RUNNER_TEMP/rel/$1/$f-$MACHINE")/" "$formula"
  done
  perl -pi -e 's/\@landfall[a-z0-9_-]*\@/"0" x 64/e' "$formula"
}

echo "=== copies the curl line left are in Homebrew's folder"
bin="$(brew --prefix)/bin"
printf '#!/bin/sh\necho old\n' > "$bin/landfall-server"; chmod +x "$bin/landfall-server"; cp "$bin/landfall-server" "$bin/landfall"

mkdir -p "$HOME/old bin"; cp "$bin/landfall-server" "$HOME/old bin/"; export PATH="$HOME/old bin:$PATH"

echo "=== brew install"
release 1.2.1
time brew install kyroco/tap/landfall | tee said
check "S4 Homebrew names the older copy" 'grep -F "rm " said | grep -qF "$HOME/old bin/landfall-server"'
eval "$(grep -E "^ *rm " said)"; hash -r
check "S4 its line removes it" '[ ! -e "$HOME/old bin/landfall-server" ]'
check "S4 typing landfall-server runs Homebrew's copy" '[ "$(landfall-server --version)" = "landfall-server 1.2.1" ]'
check "both programs installed" '[ "$(landfall --version)" = "landfall 1.2.1" ]'

echo "=== start --stay-up in two clones, one with an odd name"
if [ "$(uname)" = Linux ]; then
  systemctl --version | head -1
  sudo loginctl enable-linger "$USER"; sleep 2
  export XDG_RUNTIME_DIR="/run/user/$(id -u)" DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$(id -u)/bus"
fi
git config --global user.name Trial; git config --global user.email trial@example.com
git config --global init.defaultBranch main
mkdir -p "$HOME/w"; cd "$HOME/w"
i=0
for name in 'plain' 'my 50% $HOME app'; do
  i=$((i + 1))
  git init -q --bare "remote$i.git"
  git clone -q "remote$i.git" "$name" 2>/dev/null
  (cd "$name" && git commit -q --allow-empty -m first && git push -q origin main \
    && landfall-server start --stay-up --branch main --agent-limit "$((i + 2))"; echo "exit $?")
done
pids() { pgrep -f 'landfall-server start --repo' | sort | tr '\n' ' '; }
show() { ps -axo pid,args | grep '[l]andfall-server start --repo'; }
show
check "two servers run in the background" '[ "$(pids | wc -w)" -eq 2 ]'
check "each keeps its own options" 'show | grep -q -- "--agent-limit 3" && show | grep -q -- "--agent-limit 4"'

echo "=== a killed server comes back"
before="$(pids)"; one="$(echo "$before" | cut -d' ' -f1)"
kill -9 "$one"
check "it comes back" 'until_true 40 "[ \$(pids | wc -w) -eq 2 ] && [ \"\$(pids)\" != \"$before\" ]"'
show

if [ "$(uname)" = Linux ]; then
  echo "=== everything of the user's ends and starts again, as at a restart"
  sudo systemctl stop "user@$(id -u)"; sleep 1
  check "none runs while stopped" '[ -z "$(pids)" ]'
  sudo systemctl start "user@$(id -u)"
  check "both come back by themselves" 'until_true 20 "[ \$(pids | wc -w) -eq 2 ]"'
fi

echo "=== brew upgrade"
sleep 5
before="$(pids)"
release 1.2.2
time brew upgrade landfall
for name in 'plain' 'my 50% $HOME app'; do
  log="$HOME/w/$name/.git/landfall/server.log"
  check "S1 '$name' goes on as 1.2.2" 'until_true 30 "grep -q \"updating itself from 1.2.1 to 1.2.2\" \"\$log\""'
done
sleep 5
check "same processes, so launchd or systemd saw no end" '[ "$(pids)" = "$before" ]'
check "same options" 'show | grep -q -- "--agent-limit 3" && show | grep -q -- "--agent-limit 4"'
show
[ "$(uname)" = Linux ] && systemctl --user list-units 'landfall-server*' --no-pager

echo "=== a landing after the upgrade"
cd "$HOME/w/plain"
git switch -q -c work; echo hi > hi; git add hi; git commit -q -m "say hi"
git commit -q --allow-empty -m "landfall: hand in" -m "{\"results\":[]}"; git push -q origin work
check "S1 the new server lands work" 'until_true 30 "git fetch -q origin && git cat-file -e origin/main:hi 2>/dev/null"'

echo "=== a server started by name from a copy the shell remembers follows that copy"
mkdir -p "$HOME/first" "$HOME/second"; cp "$RUNNER_TEMP/rel/1.2.1/landfall-server-$MACHINE" "$HOME/second/landfall-server"
git init -q --bare "$HOME/w/remote3.git"; git clone -q "$HOME/w/remote3.git" "$HOME/w/third" 2>/dev/null
(cd "$HOME/w/third" && git commit -q --allow-empty -m first && git push -q origin main)
(cd "$HOME/w/third"; export PATH="$HOME/first:$HOME/second:$PATH"; landfall-server --version
 cp "$RUNNER_TEMP/rel/1.2.2/landfall-server-$MACHINE" "$HOME/first/landfall-server"
 landfall-server start --branch main > "$HOME/third.log" 2>&1 & echo $! > "$HOME/third.pid"; sleep 8
 cat "$HOME/third.log")
pkill -f 'landfall-server start --branch main'; sleep 1
check "it ran, and stays the version it is" 'grep -q "taking work in" "$HOME/third.log" && ! grep -q "updating itself" "$HOME/third.log"'

if [ "$(uname)" = Linux ]; then
  echo "=== a third service, whose clone is moved, and then this user's services restart"
  (cd "$HOME/w/third" && landfall-server start --stay-up --branch main); mv "$HOME/w/third" "$HOME/w/moved"
  sudo systemctl stop "user@$(id -u)"; sleep 1; sudo systemctl start "user@$(id -u)"; sleep 14
  systemctl --user list-units --all 'landfall-server*' --no-pager
  check "the other two run, and the moved one is not tried again and again" '[ "$(pids | wc -w)" -eq 2 ] && ! systemctl --user list-units --all "landfall-server.third*" --no-pager | grep -qE "failed|activating"'
  check "no folder is left that looks like the clone" '[ ! -e "$HOME/w/third" ]'
  rm -f "$HOME"/.config/systemd/user/landfall-server.third* "$HOME"/.config/systemd/user/default.target.wants/landfall-server.third*
  unset XDG_RUNTIME_DIR DBUS_SESSION_BUS_ADDRESS # as in a shell from sudo -iu
fi

echo "=== stop"
for name in 'plain' 'my 50% $HOME app'; do (cd "$HOME/w/$name" && landfall-server stop); done
sleep 12
check "S3 stopped, and they stay stopped" '[ -z "$(pids)" ]'
check "no setup file is left" '! ls "$HOME"/Library/LaunchAgents/landfall-server.* "$HOME"/.config/systemd/user/landfall-server.* 2>/dev/null'
for name in 'plain' 'my 50% $HOME app'; do echo "--- log of $name"; cat "$HOME/w/$name/.git/landfall/server.log"; done
exit $failed
