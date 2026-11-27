#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

if [[ $(uname -s) != Linux || $(uname -m) != x86_64 ]]; then
  echo "The pinned development toolchain requires x86-64 Linux (including WSL)." >&2
  exit 1
fi

revision=$(sha256sum scripts/bootstrap.sh | cut -d ' ' -f1)
root="$PWD/.tools"
target="$root/toolchain-$revision"
mkdir -p "$root"
if [[ -x "$target/bin/lua" && -x "$target/bin/stylua" && -x "$target/bin/luacheck" ]]; then
  printf '%s\n' "$target"
  exit 0
fi

stage=$(mktemp -d "$root/build.XXXXXX")
trap 'rm -rf -- "$stage"' EXIT
mkdir -p "$stage"/{lua,bitop,lfs,argparse,luacheck,out/bin,out/lib,out/share}
download() {
  local name=$1 url=$2 digest=$3
  curl --fail --silent --show-error --location --retry 2 --max-time 65 --proto '=https' "$url" -o "$stage/$name"
  printf '%s  %s\n' "$digest" "$stage/$name" | sha256sum --check --status
}

download lua.tar.gz https://www.lua.org/ftp/lua-5.1.5.tar.gz 2640fc56a795f29d28ef15e13c34a47e223960b0240e8cb0a82d9b0738695333
download bitop.tar.gz https://bitop.luajit.org/download/LuaBitOp-1.0.3.tar.gz d514a3d2cefa76c8d11c1b9ec740d5fae316a9c9764e1e12ddea21e4982fab4b
download lfs.tar.gz https://codeload.github.com/lunarmodules/luafilesystem/tar.gz/v1_8_0 16d17c788b8093f2047325343f5e9b74cccb1ea96001e45914a58bbae8932495
download argparse.tar.gz https://codeload.github.com/luarocks/argparse/tar.gz/refs/tags/0.7.1 d344e49404c3e7b3e7fa4fe6741c106f25909d9b24923cb08dcceda1f9754809
download luacheck.tar.gz https://codeload.github.com/lunarmodules/luacheck/tar.gz/cc089e3f65acdd1ef8716cc73a3eca24a6b845e4 919e748df5438e9370609a81d4addd28dafed317a5b076aae9a324ee9f410fb9
download stylua.zip https://github.com/JohnnyMorganz/StyLua/releases/download/v2.3.1/stylua-linux-x86_64-musl.zip 1b3ca3f577e584e19a0ad2264a0ab87f4133818e35700a094416ca98251ffb4a

for name in lua bitop lfs argparse luacheck; do
  tar -xzf "$stage/$name.tar.gz" -C "$stage/$name" --strip-components=1
done

# POSIX includes dynamic C modules without the readline dependency of the linux target.
make -C "$stage/lua/src" -j2 all MYLIBS='-Wl,-E -ldl' MYCFLAGS='-DLUA_USE_POSIX -DLUA_USE_DLOPEN' >&2
cp "$stage/lua/src/"{lua,luac} "$stage/out/bin/"
cc -O2 -shared -fPIC -I "$stage/lua/src" "$stage/bitop/bit.c" -o "$stage/out/lib/bit.so"
cc -O2 -shared -fPIC -I "$stage/lua/src" "$stage/lfs/src/lfs.c" -o "$stage/out/lib/lfs.so"
cp "$stage/argparse/src/argparse.lua" "$stage/out/share/"
cp -R "$stage/luacheck/src/luacheck" "$stage/out/share/"
cp "$stage/luacheck/bin/luacheck.lua" "$stage/out/share/luacheck-command.lua"
unzip -q "$stage/stylua.zip" stylua -d "$stage/out/bin"
cat > "$stage/out/bin/luacheck" <<'WRAPPER'
#!/usr/bin/env bash
set -euo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
export LUA_PATH="$root/share/?.lua;$root/share/?/init.lua"
export LUA_CPATH="$root/lib/?.so"
exec "$root/bin/lua" "$root/share/luacheck-command.lua" "$@"
WRAPPER
chmod +x "$stage/out/bin/"{luacheck,stylua}
LUA_CPATH="$stage/out/lib/?.so" "$stage/out/bin/lua" -e 'assert(require("bit"))'
"$stage/out/bin/luacheck" --version >&2
# Rename atomically. A concurrent bootstrap can win with the same verified files.
if ! mv -T "$stage/out" "$target"; then
  [[ -x "$target/bin/lua" && -x "$target/bin/stylua" && -x "$target/bin/luacheck" ]]
fi
printf '%s\n' "$target"
