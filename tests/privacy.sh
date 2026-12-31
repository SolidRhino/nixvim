#!/usr/bin/env bash
# Exercise the real editor entry point without the user's HOME or XDG state.
set -euo pipefail
nvim=${1:?Usage: bash tests/privacy.sh /path/to/nvim}
nvim=$(command -v "$nvim")
nvim=$(cd "$(dirname "$nvim")" && pwd -P)/$(basename "$nvim")
root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT
unset NIXVIM_PRIVATE NVIM NVIM_APPNAME VIM VIMRUNTIME MYVIMRC
marker=SYNTHETIC_OLD_SECRET_b712e5b3

setup() {
  export HOME="$root/$1/home" XDG_CONFIG_HOME="$root/$1/config"
  export XDG_DATA_HOME="$root/$1/data" XDG_STATE_HOME="$root/$1/state" XDG_CACHE_HOME="$root/$1/cache"
  export XDG_RUNTIME_DIR="$root/$1/run"
  mkdir -p -m 700 "$XDG_RUNTIME_DIR"
  export NVIM_LOG_FILE="$root/$1/nvim.log"
  mkdir -p "$HOME/Documents" "$root/$1/work"
  cd "$root/$1/work"
}

# Replace an old value and retain ordinary in-memory undo. Exercise yanks,
# command/search history and disk writes, rather than only testing settings.
edit='local old=vim.api.nvim_get_current_line(); assert(old=="SYNTHETIC_OLD_SECRET_b712e5b3"); vim.cmd([[normal! "ayy]]); vim.fn.histadd("search", old); vim.fn.histadd("cmd", old); vim.api.nvim_set_current_line("replacement"); vim.cmd("write"); vim.cmd("undo"); assert(vim.api.nvim_get_current_line()==old, "In-memory undo unavailable"); vim.cmd("redo")'
verify='assert(not vim.o.loadplugins and vim.o.shadafile=="NONE" and vim.o.history==0, "Private process still loads history/plugins"); assert(not vim.bo.undofile and not vim.bo.swapfile and not vim.o.backup and not vim.o.writebackup, "Private file persistence enabled"); assert(vim.o.clipboard=="", "System clipboard enabled"); assert(vim.fn.exists(":AutoSession")==0 and package.loaded["auto-session"]==nil, "Session plugin loaded"); assert(#vim.opt.packpath:get()==0 and #vim.opt.runtimepath:get()==1, "Additional plugin paths enabled")'
run_lua() {
  local code=$1
  shift
  "$nvim" --headless "$@" -c "lua local ok,err=xpcall(function() $code end,debug.traceback); if not ok then io.stderr:write(err..'\\n'); vim.cmd('cquit 1') end" -c 'qa!'
}

private_case() {
  local label=$1 file=$2
  setup "$label"
  mkdir -p "$(dirname "$file")"
  printf '%s\n' "$marker" > "$file"
  run_lua "$edit" "$file"
  if grep -a -r -F -q "$marker" "$root/$label"; then
    echo "FAIL: $label retained synthetic secret on disk" >&2
    exit 1
  fi
  # Do not accept an editor which skipped opening/writing the requested file.
  test "$(cat "$file")" = replacement
  run_lua "$verify" "$file"
  echo "PASS: $label"
}

private_case dotenv .env
private_case dotenv-local .env.production.local
private_case ssh-key id_ed25519
private_case pem certificate.pem
private_case age-key sops/age/keys.txt

setup symlink
printf '%s\n' "$marker" > .env
ln -s .env alias.txt
run_lua "$edit; $verify" alias.txt
if grep -a -r -F -q "$marker" "$root/symlink"; then
  echo 'FAIL: symlink retained synthetic secret' >&2
  exit 1
fi
echo 'PASS: symlink to recognized path'

setup chained-symlink
printf '%s\n' "$marker" > secret.txt
ln -s secret.txt .env
ln -s .env alias.txt
run_lua "$edit; $verify" alias.txt
if grep -a -r -F -q "$marker" "$root/chained-symlink"; then
  echo 'FAIL: chained symlink retained synthetic secret' >&2
  exit 1
fi
echo 'PASS: intermediate sensitive symlink'

setup dangling-symlink
ln -s .env.new future.txt
run_lua "$verify; vim.api.nvim_set_current_line('$marker'); vim.cmd('write'); vim.cmd([[normal! \"ayy]]); vim.api.nvim_set_current_line('replacement'); vim.cmd('write')" future.txt
if grep -a -r -F -q "$marker" "$root/dangling-symlink"; then
  echo 'FAIL: dangling symlink retained synthetic secret' >&2
  exit 1
fi
echo 'PASS: dangling sensitive symlink'

setup directory-symlink
mkdir -p actual
printf '%s\n' "$marker" > actual/secret.txt
ln -s actual private.env
ln -s private.env via-directory
run_lua "$edit; $verify" via-directory/secret.txt
if grep -a -r -F -q "$marker" "$root/directory-symlink"; then
  echo 'FAIL: intermediate directory symlink retained synthetic secret' >&2
  exit 1
fi
echo 'PASS: sensitive directory symlink'

setup ordinary-directory-link
mkdir actual
ln -s "$PWD/actual" alias-dir
run_lua 'assert(vim.o.undofile, "Ordinary new file through directory alias selected private mode"); vim.api.nvim_set_current_line("ordinary"); vim.cmd("write")' alias-dir/new.txt
test "$(cat actual/new.txt)" = ordinary
echo 'PASS: ordinary directory alias preserves normal new-file editing'

setup cycle
ln -s cycle-b cycle-a
ln -s cycle-a cycle-b
run_lua "$verify" cycle-a
echo 'PASS: unresolved symlink cycle selects private mode'

setup mixed
printf '%s\n' "$marker" > ordinary.txt
printf 'other\n' > .env
run_lua "$edit; $verify" ordinary.txt .env
if grep -a -r -F -q "$marker" "$root/mixed"; then
  echo 'FAIL: mixed invocation retained synthetic secret' >&2
  exit 1
fi
echo 'PASS: mixed invocation is private'
export NIXVIM_PRIVATE=1
private_case arbitrary ordinary-looking.yaml
unset NIXVIM_PRIVATE

setup ordinary
printf '%s\n' "$marker" > readme.txt
run_lua "$edit" readme.txt
if ! grep -a -r -F -q "$marker" "$XDG_STATE_HOME/nvim/undo"; then
  echo "FAIL: ordinary persistent undo was lost" >&2
  exit 1
fi
echo 'PASS: ordinary persistent undo'

# A known sensitive path opened later is refused in a normal process; the file
# is intentionally left untouched, so check the buffer rather than scanning it.
setup later
printf 'ordinary\n' > ordinary.txt
printf '%s\n' "$marker" > .env
run_lua 'local ok=pcall(vim.cmd.edit,".env"); assert(not ok and vim.api.nvim_get_current_line()~="SYNTHETIC_OLD_SECRET_b712e5b3", "Normal editor read sensitive file"); assert(vim.o.undofile==false, "Sensitive buffer retains persistent undo")' ordinary.txt
run_lua 'local ok=pcall(vim.cmd.read,".env"); assert(not ok and #vim.api.nvim_buf_get_lines(0,0,-1,false)==1, "Normal editor inserted sensitive file")' ordinary.txt
printf 'PASS: sensitive direct reads refused in normal editor\n'

# Private mode must not overwrite previously existing normal editor state.
setup ordinary
cp -R "$XDG_STATE_HOME" "$root/ordinary-state-before"
printf '%s\n' "$marker" > .env
run_lua "$edit; $verify" .env
diff -r "$root/ordinary-state-before" "$XDG_STATE_HOME"
echo 'PASS: existing normal state unchanged'

# Sensitive write/rename destinations must be refused in a normal process.
# Once data has been entered in normal mode, the editor cannot promise to
# erase every copy; deny writes to the sensitive destination before creation.
setup sensitive-write
run_lua 'vim.api.nvim_set_current_line("dummy"); local ok=pcall(vim.cmd.saveas,".env"); assert(not ok and vim.fn.filereadable(".env")==0, "Normal editor saved sensitive file")'
run_lua 'vim.api.nvim_set_current_line("dummy"); local ok=pcall(vim.cmd.write,".env"); assert(not ok and vim.fn.filereadable(".env")==0, "Normal editor wrote sensitive file")'
run_lua 'vim.api.nvim_buf_set_lines(0,0,-1,false,{"dummy","other"}); local ok=pcall(vim.cmd,"1write .env"); assert(not ok and vim.fn.filereadable(".env")==0, "Normal editor wrote sensitive range")'
run_lua 'vim.api.nvim_set_current_line("ordinary"); vim.cmd("saveas regular.txt"); assert(vim.fn.readfile("regular.txt")[1]=="ordinary", "Ordinary saveas stopped working"); vim.cmd("write other.txt"); assert(vim.fn.readfile("other.txt")[1]=="ordinary", "Ordinary write stopped working")'
echo 'PASS: sensitive write destinations refused; ordinary writes work'

# Appending has a separate Neovim event; test existing and new destinations.
setup sensitive-append
printf 'original\n' > .env
run_lua 'vim.api.nvim_set_current_line("dummy"); local ok=pcall(vim.cmd,"write >> .env"); assert(not ok and table.concat(vim.fn.readfile(".env"),"\n")=="original", "Normal editor appended to sensitive file")'
run_lua 'vim.api.nvim_set_current_line("dummy"); local ok=pcall(vim.cmd,"write! >> .env.new"); assert(not ok and vim.fn.filereadable(".env.new")==0, "Normal editor created sensitive file by appending")'
run_lua 'vim.api.nvim_set_current_line("ordinary"); vim.cmd("write! >> regular.txt"); vim.cmd("write >> regular.txt"); assert(table.concat(vim.fn.readfile("regular.txt"),"\n")=="ordinary\nordinary", "Ordinary append stopped working")'
echo 'PASS: sensitive appending refused; ordinary append works'

# A buffer-only rename may occur; the disk-write guard must still protect it.
setup sensitive-buffer-name
printf 'original\n' > .env
run_lua 'vim.api.nvim_set_current_line("dummy"); vim.cmd("file .env"); local ok=pcall(vim.cmd,"write!"); assert(not ok and table.concat(vim.fn.readfile(".env"),"\n")=="original", "Buffer rename bypassed sensitive write guard")'
echo 'PASS: buffer-only rename cannot bypass sensitive write guard'
