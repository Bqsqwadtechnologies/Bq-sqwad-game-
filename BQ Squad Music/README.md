# BQ Squad Music — upload the home-page song here

Drop your song into **this folder** on GitHub and the game picks it up by itself.

## How to upload (phone or computer)
1. Open https://github.com/Bqsqwadtechnologies/Bq-sqwad-game-/tree/main/BQ%20Squad%20Music
2. Tap **Add file → Upload files** (on a phone, switch the browser to *Desktop site* if you don't see it).
3. Pick your song and tap **Commit changes**.

That's all. You do **not** need to rename it.

## What files work
MP3, M4A, AAC, WAV, FLAC, OGG, OPUS, or even a **video** (MP4, MOV, WEBM, MKV, 3GP).
For a video, only the **sound** is used; the picture is thrown away.
GitHub's upload page takes files up to **25 MB**, so your 24 MB file fits.

## What happens after you upload
- A GitHub robot ("Prepare BQ Squad Music") turns each file into a small game-ready OGG (about 3–4 MB for a 4-minute song),
  evens out the loudness, and saves it in `assets/audio/home_music/` with a `playlist.json` list.
- Phones that already have the game **download the new song on their next open** — no new build needed.
  New builds also include it from the start.
- Several songs = a playlist that plays one after another.

## Where it plays
Only on the **splash screen and home page** (and the menus there). It fades out the moment you press
DEPLOY / PRACTICE and the game starts loading. It never plays inside a mission.
Players can turn it off or lower it: speaker button at the top of the home page, or
Settings → **HOME SONG VOLUME** / **HOME SONG ON/OFF**.

## Remove or replace a song
Delete the file from this folder (open it → ⋯ → Delete file). The robot removes it from the game list too.
