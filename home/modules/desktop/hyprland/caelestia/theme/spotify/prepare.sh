umask 077
mkdir -p "$cache"
exec 9>"$cache/lock"
flock 9

key="$0:$(sha256sum < "$palette")"
if [[ -s "$cache/Apps/xpui/colors.css" &&
      -s "$cache/Apps/xpui/xpui-modules.js" &&
      -f "$cache/key" && $(<"$cache/key") == "$key" ]]; then
  exit 0
fi

work=$(mktemp -d "$cache/.build.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT

export SPICETIFY_CONFIG="$work/config"
export SPICETIFY_STATE="$work/state"
theme="$SPICETIFY_CONFIG/Themes/caelestia"

mkdir -p "$theme" "$SPICETIFY_STATE"
cp -R "$apps" "$work/Apps"
cp "$apps/../v8_context_snapshot.bin" "$work/"
chmod -R u+w "$work/Apps"
cp "$palette" "$theme/color.ini"
cp "$css" "$theme/user.css"
printf 'app.last-launched-version="%s"\n' "$version" > "$work/prefs"

cat > "$SPICETIFY_CONFIG/config-xpui.ini" <<EOF
[Setting]
spotify_path = $work
prefs_path = $work/prefs
current_theme = caelestia
color_scheme = caelestia
inject_css = 1
replace_colors = 1
inject_theme_js = 0
check_spicetify_update = 0
EOF

spicetify --quiet --no-restart backup apply
test -s "$work/Apps/xpui/colors.css"
test -s "$work/Apps/xpui/xpui-modules.js"

if [[ -d "$cache/Apps" ]]; then
  mv -T --exchange --no-copy "$work/Apps" "$cache/Apps"
else
  mv -T "$work/Apps" "$cache/Apps"
fi

printf '%s\n' "$key" > "$cache/key"