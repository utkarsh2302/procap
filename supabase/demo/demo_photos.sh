#!/usr/bin/env bash
# Puts free stock photos (Unsplash / Pexels licence) on the demo project: profile photos for the made-up associates
# and property photos on some of their posts. Demo project only, after demo_data.sql. Needs curl, psql and sips (macOS).
#
#   DEMO_DB_URL=postgresql://... DEMO_API_URL=https://<ref>.supabase.co DEMO_KEY=sb_publishable_... \
#     supabase/demo/demo_photos.sh supabase/demo/demo_photos.txt
#
# Each line of the list file is "<person id> avatar <url>" or "<post id> post <url>".
# Uploads go through the normal Storage API as the demo person (test number 919999900001); a temporary policy lets
# that one person write into the demo people's folders, and it is dropped again whatever happens.
set -euo pipefail
list=$1
work=$(mktemp -d)
trap 'psql "$DEMO_DB_URL" -qc "drop policy if exists \"demo photo seeding\" on storage.objects" >/dev/null; rm -rf "$work"' EXIT

auth() { curl -sf -X POST "$DEMO_API_URL/auth/v1/$1" -H "apikey: $DEMO_KEY" -H 'Content-Type: application/json' -d "$2"; }
auth otp '{"phone":"919999900001"}' >/dev/null
token=$(auth verify '{"type":"sms","phone":"919999900001","token":"123456"}' | python3 -c 'import json,sys; print(json.load(sys.stdin)["access_token"])')

psql "$DEMO_DB_URL" -v ON_ERROR_STOP=1 -qc "
  create policy \"demo photo seeding\" on storage.objects for all to authenticated
  using (bucket_id in ('avatars', 'post-photos') and name like 'd0000000-%'
    and (select auth.uid()) = 'd0000000-0000-4000-8000-000000000001')
  with check (bucket_id in ('avatars', 'post-photos') and name like 'd0000000-%'
    and (select auth.uid()) = 'd0000000-0000-4000-8000-000000000001')"

upload() { # bucket path file replace-existing (post-photos has no read policy, so it cannot replace)
  # </dev/null: commands inside the loop must not read the list file the loop reads.
  curl -sf -X POST "$DEMO_API_URL/storage/v1/object/$1/$2" -H "apikey: $DEMO_KEY" -H "Authorization: Bearer $token" \
    -H 'Content-Type: image/jpeg' -H 'cache-control: max-age=31536000' -H "x-upsert: $4" --data-binary "@$3" >/dev/null </dev/null
}
size() { sips -g "$1" "$2" | awk '/pixel/ {print $2}'; }
# Like the app's compressPhoto: the shorter side becomes at most $2 px, never larger than it was.
shrink_shorter_side() { # in max out
  local width height
  width=$(size pixelWidth "$1"); height=$(size pixelHeight "$1")
  cp "$1" "$3"
  if (( width <= height && width > $2 )); then sips --resampleWidth "$2" "$3" >/dev/null
  elif (( height < width && height > $2 )); then sips --resampleHeight "$2" "$3" >/dev/null; fi
}

sql=""
while read -r id kind url; do
  [[ -z "$id" || "$id" == \#* ]] && continue
  curl -sfL "$url" -o "$work/source" </dev/null
  if [[ "$kind" == avatar ]]; then
    # A centred square, 512 px, like the app's own profile photo upload.
    side=$(( $(size pixelWidth "$work/source") < $(size pixelHeight "$work/source") ? $(size pixelWidth "$work/source") : $(size pixelHeight "$work/source") ))
    sips -s format jpeg -s formatOptions 82 -c "$side" "$side" "$work/source" --out "$work/square.jpg" >/dev/null
    sips -z 512 512 "$work/square.jpg" >/dev/null
    upload avatars "$id/avatar" "$work/square.jpg" true
    sql+="update public.profiles set avatar_path = '$id/avatar' where id = '$id';"
  else
    # The app's two sizes: the full photo and a preview, whose shorter sides are at most 1600 and 540.
    photo_id=$(openssl rand -hex 16)
    author=$(psql "$DEMO_DB_URL" -Atc "select author_id from public.posts where id = '$id'" </dev/null)
    sips -s format jpeg -s formatOptions 80 "$work/source" --out "$work/source.jpg" >/dev/null
    shrink_shorter_side "$work/source.jpg" 1600 "$work/full.jpg"
    shrink_shorter_side "$work/full.jpg" 540 "$work/preview.jpg"
    upload post-photos "$author/$photo_id" "$work/full.jpg" false
    upload post-photos "$author/$photo_id-preview" "$work/preview.jpg" false
    sql+="update public.posts set photos = jsonb_build_array(jsonb_build_object('id', '$photo_id', 'width', $(size pixelWidth "$work/preview.jpg"), 'height', $(size pixelHeight "$work/preview.jpg"))) where id = '$id';"
  fi
  echo "uploaded $kind for $id"
done < "$list"

psql "$DEMO_DB_URL" -v ON_ERROR_STOP=1 -qc "begin; $sql commit;"
