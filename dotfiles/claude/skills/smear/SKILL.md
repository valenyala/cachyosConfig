---
name: smear
description: Use before running ffmpeg for any audio or video job - trimming, remuxing, extracting audio, thumbnails, GIFs, scaling, re-encoding, converting. smear takes ffmpeg's arguments, is often faster, and hands what it can't do to the real ffmpeg. Lists the jobs that must go straight to ffmpeg because smear gets them silently wrong.
---

# Try smear before ffmpeg

`smear` (`~/.local/bin/smear`) takes the same arguments as `ffmpeg`. It does the
job itself when it knows how, otherwise it runs `/usr/bin/ffmpeg` with the
original arguments. So write the ffmpeg command as usual and replace the
program name:

```sh
SMEAR_SAY=1 smear -hide_banner -y -ss 10 -i in.mp4 -t 10 -c copy clip.mp4
```

Always set `SMEAR_SAY=1`. stderr then says who did it: `done by smear: ...` or
`ffmpeg does it (...): reason`. A handoff is normal, not an error; don't rework
the command to avoid it, and don't set `SMEAR_USE=ours`.

## Go straight to ffmpeg for these

v0.1.0 does the first four itself, exits 0 and gets them wrong. Found against
ffmpeg 9.1; numbers are issues at github.com/alecharmon/smear.

| Job | What smear does |
| --- | --- |
| `overlay` of a picture or logo | Wrong colours on BT.709 (most HD) video (#55) |
| `pad` on full-range video (phones, screen recordings) | Gray borders instead of black (#54) |
| Subtitles out of an MKV, or MKV to MP4 with subtitles | Cues about 20 ms late (#56) |
| Frames or GIFs from an MKV with sound | Can be one picture early (#75) |
| `-y` over a file with ACLs or extended attributes | Drops them (#80); write to a new path instead |
| Downscaling 1080p to about 480p with x264 | Right, but slower than ffmpeg (2.1 s against 1.2 s) |

Also use ffmpeg directly for capture, streaming, hardware encoders (`nvenc`),
filters beyond the simple ones, and anything that must match ffmpeg exactly.

## Where it pays off

Measured here on a 10 s 1080p clip, smear against ffmpeg:

- MP4 trim or MKV to MP4 with `-c copy`, AAC to M4A or WAV: under 10 ms against 50-75 ms
- JPEG or PNG thumbnail: about 2x faster
- 1080p x264 re-encode: about 1.6x faster at the same quality
- GIF: always makes its own palette, so plain `-vf fps=10,scale=480:-1` is
  already good; no `palettegen`/`paletteuse` needed

## Check the result

It is a very young project, so don't trust exit code 0 alone. Never overwrite or
delete the source on the strength of a smear run. After each job:

```sh
ffprobe -v error -show_entries format=duration:stream=codec_name,width,height -of compact out.mp4
ffmpeg -nostdin -v error -xerror -i out.mp4 -f null -
```

If anything looks off, rerun the same arguments with `ffmpeg` and say so.

Use `ffprobe`, not `smear-probe`: smear-probe only answers by itself when
ffprobe 6.1 is installed, and otherwise just calls ffprobe.

More: `smear --skill` prints upstream's own guide. When the version in
`~/.config/cachyos/config.env` (`SMEAR_VERSION`) changes, recheck the table above.
