#!/usr/bin/env bash
# Installs what a Blood program with a window needs, in ~/.local/blood-ui, without root.
#   install_ui.sh            does nothing when the right version is there, else builds it anew
#   install_ui.sh check      only says whether the right version is there
#   install_ui.sh again      builds it anew, whatever is there
#   install_ui.sh extra      also Weston (a display without a screen), poppler (reads PDFs) and Asian fonts, for tests
# It holds Clang 19, wgpu-native, a graphics card in software, the UI libraries and the source of `ui`.
# Only for Linux: a Mac has all of it in the Command Line Tools of Xcode, and setup.sh looks at those.
# The old one stays until the new one works. BLOOD_UI_HOME puts it somewhere else.
# BLOOD_FOR=<version> makes it for the Blood before this one, while repos move.
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
. "$here/scripts/versions.sh"
blood_for "${BLOOD_FOR:-$BLOOD_VERSION}" || { echo "we do not know Blood $BLOOD_FOR" >&2; exit 2; }
home=$(ui_home)
cpu=$(uname -m)
[ "$(uname -s)" = Linux ] || exit 0
want="$UI_VERSION blood-$BLOOD_VERSION Linux-$cpu"
have=$(cat "$home/VERSION" 2>/dev/null) || { [ -e "$home" ] && have="no version" || have="not there"; }
extra=; if [ -x "$home/root/usr/bin/weston" ]; then extra=1; fi
case ${1:-} in
"") [ "$have" != "$want" ] || exit 0 ;;
check) [ "$have" = "$want" ] || { echo "Blood UI in $home: $have. Needed: $want" >&2; exit 1; }; echo "Blood UI $want"; exit 0 ;;
extra) extra=1 ;;
again) ;;
*) sed -n '2,9p' "$0" >&2; exit 2 ;;
esac
echo "Blood UI in $home: $have. Building $want${extra:+, with the extras}"

# One at a time: two repos may be built side by side.
mkdir -p "$(dirname "$home")"
mkdir "$home.lock" 2>/dev/null || { echo "somebody else is installing it. If not: rmdir $home.lock" >&2; exit 1; }
new=$home.new
trap 'rm -rf "$new"; rmdir "$home.lock" 2>/dev/null || true' EXIT
rm -rf "$new"; mkdir -p "$new/bin" "$new/root"
cache=${XDG_CACHE_HOME:-$HOME/.cache}/blood-ui; mkdir -p "$cache"

sum() { sha256sum "$1" | cut -d' ' -f1; }
# get SHA256 URL: downloads to the cache, unless it is there already, and says where
get() {
    local to=$cache/$1
    if [ ! -e "$to" ] || [ "$(sum "$to")" != "$1" ]; then
        curl -fsSL --retry 3 -o "$to.$$" "$2" || { rm -f "$to.$$"; echo "cannot get $2" >&2; return 1; }
        [ "$(sum "$to.$$")" = "$1" ] || { rm -f "$to.$$"; echo "$2 is not the file we know: its checksum differs" >&2; return 1; }
        mv "$to.$$" "$to"
    fi
    echo "$to"
}

libraries() {
    command -v apt-get > /dev/null || { echo "this installer knows Ubuntu and Debian, and needs apt-get. See the manual of blood_lib for the list of libraries" >&2; return 1; }
    local wanted="clang-19 lld-19 mesa-vulkan-drivers libvulkan1 libwayland-dev libharfbuzz-dev libxkbcommon-dev libxcb1-dev libxcb-render0-dev libxcb-randr0-dev libfontconfig-dev libfreetype-dev"
    [ -z "$extra" ] || wanted="$wanted weston poppler-utils fonts-noto-cjk"
    local plan missing
    # The libraries named here, so that their headers lie together, and what they need that this system does
    # not have. Nothing is installed in the system.
    plan=$(LC_ALL=C apt-get install -s --no-install-recommends $wanted 2>&1) || { echo "$plan" | grep '^E:' >&2; echo "Ubuntu 24.04 has all of them; perhaps first: sudo apt-get update" >&2; return 1; }
    missing=$( (echo $wanted | tr ' ' '\n'; echo "$plan" | awk '/^Inst/ {print $2}') | sort -u)
    mkdir "$new/debs"
    (cd "$new/debs" && apt-get download $missing > log 2>&1) || { tail -5 "$new/debs/log" >&2; echo "perhaps first: sudo apt-get update" >&2; return 1; }
    for d in "$new"/debs/*.deb; do dpkg-deb -x "$d" "$new/root"; done
    rm -rf "$new/debs"
    # The libraries for the linker are links; what they point to may be in the system.
    local lib=$new/root/usr/lib/$cpu-linux-gnu link real
    find "$lib" -maxdepth 1 -xtype l | while read -r link; do
        real=/usr/lib/$cpu-linux-gnu/$(basename "$(readlink "$link")")
        [ ! -e "$real" ] || ln -sfn "$real" "$link"
    done
}

wgpu() {
    local hash=WGPU_$cpu file
    [ -n "${!hash:-}" ] || { echo "no wgpu-native for $cpu" >&2; return 1; }
    file=$(get "${!hash}" "https://github.com/gfx-rs/wgpu-native/releases/download/v$WGPU_VERSION/wgpu-linux-$cpu-release.zip") || return 1
    python3 -m zipfile -e "$file" "$new/wgpu"
    # wgpu goes into the program itself: no system has a package of it, so a program that is downloaded would not find
    # it. The linker takes the first libwgpu_native.so, and this one says: the archive, and what that needs. The real
    # one stays in lib, for programs that were built before.
    mkdir "$new/wgpu/inside"
    echo 'INPUT(-l:libwgpu_native.a -lm -ldl -lpthread -lgcc_s)' > "$new/wgpu/inside/libwgpu_native.so"
}

# The packages that `ui` is made of: hlab (window.blood) builds them together with the program.
ui_source() {
    local from
    for from in "$HOME/hero/code/blood" ""; do
        if [ -z "$from" ]; then
            from=$new/git; git init -q "$from"
            git -C "$from" fetch -q --depth 1 https://github.com/anomalyco/blood "$BLOOD_COMMIT" || return 1
        fi
        git -C "$from" cat-file -e "$BLOOD_COMMIT^{commit}" 2>/dev/null || continue
        mkdir -p "$new/blood"
        git -C "$from" archive "$BLOOD_COMMIT" pkg | tar -x -C "$new/blood"
        break
    done
    rm -rf "$new/git"
}

tools() {
    local lib=$home/root/usr/lib/$cpu-linux-gnu
    cat > "$new/bin/ui-clang" <<S
#!/bin/sh
# Clang 19 with the UI libraries in $home. Nothing of it is installed in the system.
P="$home"; L="$lib"
export LD_LIBRARY_PATH="\$P/root/usr/lib/llvm-19/lib:\$L\${LD_LIBRARY_PATH:+:\$LD_LIBRARY_PATH}"
export PATH="\$P/root/usr/lib/llvm-19/bin:/usr/lib/llvm-19/bin:\$PATH"
# When Blood probes this with -v or --version, skip linker flags so ld is not invoked and caches stay enabled.
case " \$* " in *" -v "*|*" --version "*) exec clang "\$@" ;; esac
# The last two places are for a program that was built elsewhere: from ~/hero/bin to the UI libraries of that machine,
# of this version or in the folder without one.
# Old style tags, so that the libraries of these libraries are found too, and a program runs by itself.
exec clang -DUI_LINUX_HAS_WGPU=1 -isystem "\$P/wgpu/include" -isystem "\$P/root/usr/include" -isystem "\$P/root/usr/include/harfbuzz" -isystem "\$P/root/usr/include/freetype2" -isystem /usr/include/harfbuzz -isystem /usr/include/freetype2 -L"\$P/wgpu/inside" -L"\$P/wgpu/lib" -L"\$L" -Wl,-rpath,"\$L" -Wl,-rpath,"\\\$ORIGIN/../../.local/$(basename "$home")/root/usr/lib/$cpu-linux-gnu" -Wl,-rpath,"\\\$ORIGIN/../../.local/blood-ui/root/usr/lib/$cpu-linux-gnu" -Wl,--disable-new-dtags "\$@"
S
    cat > "$new/bin/ui-run" <<S
#!/bin/sh
# Runs a program with a window with the graphics card in software: ui-run PROGRAM ARGS...
export VK_DRIVER_FILES="$home/lvp_icd.json" LD_LIBRARY_PATH="$lib"
[ -d /usr/share/X11/xkb ] || export XKB_CONFIG_ROOT="$home/root/usr/share/X11/xkb"
exec "\$@"
S
    local icd=$new/root/usr/share/vulkan/icd.d/lvp_icd.json
    [ -e "$icd" ] || icd=/usr/share/vulkan/icd.d/lvp_icd.json
    sed 's|"library_path": *".*/|"library_path": "|' "$icd" > "$new/lvp_icd.json"
    [ -n "$extra" ] || return 0
    cat > "$new/bin/ui-display" <<S
#!/bin/sh
# A display without a screen (Weston, in memory). Programs reach it with WAYLAND_DISPLAY=blood-ui.
R="$home/root/usr"; L="$lib"
export XDG_RUNTIME_DIR="\${XDG_RUNTIME_DIR:-/run/user/\$(id -u)}" LD_LIBRARY_PATH="\$L:\$L/weston" XKB_CONFIG_ROOT=/usr/share/X11/xkb WESTON_DATA_DIR="\$R/share/weston"
export WESTON_MODULE_MAP="headless-backend.so=\$L/libweston-13/headless-backend.so;kiosk-shell.so=\$L/weston/kiosk-shell.so;weston-desktop-shell=\$R/lib/weston-desktop-shell"
exec "\$R/bin/weston" --backend=headless --renderer=pixman --shell=kiosk --socket=blood-ui --width=1100 --height=980 --idle-time=0 --debug --no-config
S
}

# The keyboard files: of the system, or those that came with the libraries, on a machine without a desktop.
keyboards() { if [ -d /usr/share/X11/xkb ]; then echo /usr/share/X11/xkb; else echo "$home/root/usr/share/X11/xkb"; fi; }

# The new one really compiles, links and finds a graphics card.
works() {
    printf '%s\n' '#include <webgpu/webgpu.h>' '#include <hb-ft.h>' '#include <wayland-client.h>' '#include <xkbcommon/xkbcommon.h>' '#include <xcb/randr.h>' '#include <fontconfig/fontconfig.h>' \
        'int main(void) { WGPUInstance i = wgpuCreateInstance(0); FT_Library f; return !(i && !FT_Init_FreeType(&f) && hb_buffer_create() && FcInit() && xkb_context_new(0) && wl_display_connect != 0 && xcb_randr_query_version != 0); }' |
        "$home/bin/ui-clang" -w -x c - -o "$home/works" -lwgpu_native -lharfbuzz -lfreetype -lwayland-client -lxkbcommon -lxcb -lxcb-randr -lfontconfig &&
        ! ldd "$home/works" | grep -q wgpu && XKB_CONFIG_ROOT=$(keyboards) "$home/works" && rm -f "$home/works"
}

chosen=(libraries wgpu ui_source)
# They do not need each other, so all at the same time.
pids=(); for part in "${chosen[@]}"; do "$part" & pids+=($!); done
bad=; for i in "${!pids[@]}"; do if wait "${pids[$i]}"; then echo "  ok: ${chosen[$i]}"; else echo "  FAILED: ${chosen[$i]}" >&2; bad=1; fi; done
[ -z "$bad" ] || { echo "nothing is changed: what was there is still there" >&2; exit 1; }
tools
chmod +x "$new"/bin/*

rm -rf "$home.old"
[ ! -e "$home" ] || mv "$home" "$home.old"
mv "$new" "$home"
if works; then
    echo "$want" > "$home/VERSION"
    rm -rf "$home.old"
    echo "Blood UI $want is ready, $(du -sh "$home" | cut -f1)"
else
    rm -rf "$home"; [ ! -e "$home.old" ] || mv "$home.old" "$home"
    echo "the new one does not work: what was there is back" >&2; exit 1
fi
