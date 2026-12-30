# What the UI parts of a machine must be. Raise UI_VERSION when install_ui.sh puts something else there:
# every repo then builds them again at its next `make`, once.
UI_VERSION=3
# The Blood of our repos. BLOOD_BEFORE is the one they come from: a repo that still names it in its workspace.blood
# builds too, so repos can move one by one. Make it empty when the last one has moved.
BLOOD_VERSION=0.0.28
BLOOD_COMMIT=c3b7430d145ebedb7248e0b92a86780d14c8c211
BLOOD_INSTALLER=29e42b571c5a519500dd65a94a285d20ade25f9a953f78c935f139309b526251
BLOOD_BEFORE="0.0.26 5e39bf1df33b6f948a10ad29dc8060682bf0233d 274a4dcb8b763c0f565110f77aa764f26b1d46dd071cbed569ecf195ede8adb3"
WGPU_VERSION=29.0.1.1
WGPU_x86_64=95a4d90c071005a98d03eab348beaa6b07e16eb00d1dcdb9f8348f75eb97ec5a
WGPU_aarch64=015fcdf1dbae82e614a783cc38017e5399ae0927a889fe9b69c9b664bc61b47a

# blood_for VERSION: from here on it is about that version. Fails for one we do not know.
blood_for() {
    [ "$1" != "$BLOOD_VERSION" ] || return 0
    local v c i
    read -r v c i <<< "$BLOOD_BEFORE"
    [ -n "$1" ] && [ "$1" = "$v" ] || return 1
    BLOOD_VERSION=$v BLOOD_COMMIT=$c BLOOD_INSTALLER=$i
}
# Where the UI parts for BLOOD_VERSION are, or go: they hold the source of `ui`, so each Blood has its own. In
# ~/.local/blood-ui, or beside it when that one is for another version. build_window.py has the same rule.
ui_home() {
    local plain=$HOME/.local/blood-ui
    if [ -n "${BLOOD_UI_HOME:-}" ]; then echo "$BLOOD_UI_HOME"
    elif [ ! -e "$plain" ] || grep -q " blood-$BLOOD_VERSION " "$plain/VERSION" 2>/dev/null; then echo "$plain"
    else echo "$plain-$BLOOD_VERSION"; fi
}
