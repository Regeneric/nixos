umask 077
src=$1
start=$2
length=$3

failed() {
  notify-send -a "Instant Replay" -i dialog-error "Clip export failed" || true
}

trap failed ERR
dir=$(dirname -- "$src")
tmp=$(mktemp "$dir/.clip.XXXXXXXX")
trap 'rm -f -- "$tmp"' EXIT

nice -n 19 ionice -c 3 ffmpeg -hide_banner -loglevel error -nostdin -y \
  -ss "$start" -threads 2 -i "$src" -t "$length" \
  -map 0:v:0 -map '0:a?' -map_chapters -1 \
  -c:v libx264 -preset veryfast -crf 18 -pix_fmt yuv420p -threads:v 2 \
  -c:a aac -b:a 192k -movflags +faststart -f mp4 "$tmp"

name="clip_$(date +%Y-%m-%d_%H-%M-%S-%6N).mp4"
ln -T -- "$tmp" "$dir/$name"
notify-send -a "Instant Replay" -i video-x-generic "Clip saved" "$name" || true