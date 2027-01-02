#!/usr/bin/env bash
# Native replays with one stereo audio block per simulation tick.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p view build
session=$(mktemp -d build/replay.XXXX)
trap 'rm -rf "$session"' EXIT
record_with_sound() {
    local name=$1 filter=vflip sound=anull rate=30 size=1600x900 quality=17
    shift
    if [[ $name == Distant || $name == Descent || $name == Assault || $name == Shield-Breaker || $name == Boarding || $name == Crossing || $name == Rain-Spire || $name == Slow-Blade ]]; then
        size=1920x1080
        rate=60
        # Soften the cut into and out of the rain. Keep the mixer's timing.
        sound=afade=t=in:d=0.025,afade=t=out:st=22.6:d=0.4
        if [[ $name == Rain-Spire ]]; then
            quality=20
            sound=afade=t=in:d=0.025,afade=t=out:st=42.65:d=0.4
        elif [[ $name == Slow-Blade ]]; then
            quality=23
            # bladeFrame joins the first 13 s to the last 39 s.
            filter+=,fade=t=out:st=50.6:d=1.4
            sound="afade=t=in:d=0.025,aeval='val(ch)*min(1,abs(t-13)*80)':c=same"
            sound+=,afade=t=out:st=50.6:d=1.4,volume=-2.5dB
        elif [[ $name == Crossing ]]; then
            quality=19
            sound=afade=t=in:d=0.1,afade=t=out:st=17.7:d=0.3,volume=-2.5dB
        elif [[ $name == Descent ]]; then
            sound=afade=t=in:d=0.025,afade=t=out:st=15.1:d=0.4
        elif [[ $name == Shield-Breaker ]]; then
            quality=19
            sound=afade=t=in:d=0.025,afade=t=out:st=7.65:d=0.35,volume=-2.5dB
        elif [[ $name == Boarding ]]; then
            sound=afade=t=in:d=0.025,afade=t=out:st=10.6:d=0.4
        elif [[ $name == Assault ]]; then
            sound=afade=t=in:d=0.025,afade=t=out:st=13.1:d=0.4
        fi
        # The first cabin hit has a sharp peak. Leave headroom for AAC
        # reconstruction in the two recordings that include the descent.
        if [[ $name == Rain-Spire || $name == Descent ]]; then
            sound+=,volume=-2.5dB
        fi
    fi
    if [[ $name == Strafe || $name == Breakup || $name == Detonation || $name == Mudfall ]]; then
        local first="01   HOLD POSITION" second="02   STEP RIGHT" cut=99
        if [[ $name == Breakup ]]; then
            first="RIFLE    /    0.5x"
            second="AUTOCANNON    /    0.5x"
            cut=120
            # Show every 60 Hz simulation tick. Slow the PCM by the same factor.
            sound=asetrate=12000,aresample=24000
        elif [[ $name == Detonation ]]; then
            first="01    /    67 PIECES"
            second="02    /    66 PIECES"
            cut=330
        elif [[ $name == Mudfall ]]; then
            first="01    /    CANNON"
            second="02    /    HULL PLATE"
            rate=60
            cut=228
        fi
        local badge="font='Noto Sans':fontsize=21:fontcolor=0xffdbb0:box=1:boxborderw=12:boxcolor=0x10161d@0.84:x=w-tw-65:y=44"
        filter+=",drawtext=$badge:text='$first':enable='lt(n,$cut)'"
        # Soften the audio at each edit without changing event timing.
        if [[ $name == Mudfall ]]; then
            local third="03    /    TRANSPORT"
            filter+=",drawtext=$badge:text='$second':enable='between(n,$cut,$((cut*2-1)))'"
            filter+=",drawtext=$badge:text='$third':enable='gte(n,$((cut*2)))'"
            sound+=",aeval='val(ch)*min(1,min(abs(t-$cut/$rate),abs(t-2*$cut/$rate))*100)':c=same"
        else
            filter+=",drawtext=$badge:text='$second':enable='gte(n,$cut)'"
            sound+=",aeval='val(ch)*min(1,abs(t-$cut/$rate)*100)':c=same"
        fi
    fi
    ./run.sh --record "$@" 3>"$session/sound.s16" | \
        ffmpeg -y -loglevel error -f rawvideo -pixel_format rgb24 -video_size "$size" -framerate "$rate" -i - \
            -vf "$filter" -c:v libx264 -preset fast -crf "$quality" -pix_fmt yuv420p -threads 6 "$session/picture.mp4"
    ffmpeg -y -loglevel error -i "$session/picture.mp4" -f s16le -ar 24000 -ac 2 -i "$session/sound.s16" \
        -c:v copy -af "$sound" -c:a aac -b:a 128k -movflags +faststart "$session/$name.mp4"
    mv "$session/$name.mp4" view/
    ffprobe -v error -show_entries stream=codec_type,codec_name,duration,width,height,sample_rate,channels \
        -of compact "view/$name.mp4"
}
if [[ "${1:-}" == demo ]]; then
    record_with_sound Rain-Spire
    exit 0
fi
if [[ -z "${1:-}" || "${1:-}" == drop ]]; then
    record_with_sound Descent drop
    if [[ "${1:-}" == drop ]]; then exit 0; fi
fi
if [[ -z "${1:-}" || "${1:-}" == assault ]]; then
    record_with_sound Assault assault
    if [[ "${1:-}" == assault ]]; then exit 0; fi
fi
if [[ -z "${1:-}" || "${1:-}" == breaker ]]; then
    record_with_sound Shield-Breaker breaker
    if [[ "${1:-}" == breaker ]]; then exit 0; fi
fi
if [[ -z "${1:-}" || "${1:-}" == boarding ]]; then
    record_with_sound Boarding boarding
    if [[ "${1:-}" == boarding ]]; then exit 0; fi
fi
if [[ -z "${1:-}" || "${1:-}" == crossing ]]; then
    record_with_sound Crossing crossing
    if [[ "${1:-}" == crossing ]]; then exit 0; fi
fi
if [[ -z "${1:-}" || "${1:-}" == blades ]]; then
    record_with_sound Slow-Blade blades
    if [[ "${1:-}" == blades ]]; then exit 0; fi
fi
if [[ -z "${1:-}" || "${1:-}" == distant ]]; then
    record_with_sound Distant distant
    if [[ "${1:-}" == distant ]]; then exit 0; fi
fi
if [[ -z "${1:-}" || "${1:-}" == mud ]]; then
    record_with_sound Mudfall mud
    if [[ "${1:-}" == mud ]]; then exit 0; fi
fi
if [[ -z "${1:-}" || "${1:-}" == wreck ]]; then
    record_with_sound Detonation wreck
    if [[ "${1:-}" == wreck ]]; then exit 0; fi
fi
if [[ -z "${1:-}" || "${1:-}" == breakup ]]; then
    record_with_sound Breakup breakup
    if [[ "${1:-}" == breakup ]]; then exit 0; fi
fi
if [[ -z "${1:-}" || "${1:-}" == compare ]]; then
    record_with_sound Strafe compare
    if [[ "${1:-}" == compare ]]; then exit 0; fi
fi
if [[ -z "${1:-}" || "${1:-}" == dodge ]]; then
    record_with_sound Dodge dodge
    if [[ "${1:-}" == dodge ]]; then exit 0; fi
fi
if [[ -z "${1:-}" || "${1:-}" == flyby ]]; then
    record_with_sound Flyby flyby
    ffmpeg -n -loglevel error -f s16le -ar 24000 -ac 2 -i "$session/sound.s16" "$session/Flyby.wav"
    # Use MPEG-1 so decoders trim the full encoder delay at the start.
    ffmpeg -n -loglevel error -i "$session/Flyby.wav" -ar 48000 -codec:a libmp3lame -q:a 2 "$session/Flyby.mp3"
    mv "$session/Flyby.wav" "$session/Flyby.mp3" view/
    if [[ "${1:-}" == flyby ]]; then exit 0; fi
fi
record_with_sound Cannon-burst burst
ffmpeg -y -loglevel error -f s16le -ar 24000 -ac 2 -i "$session/sound.s16" "$session/Cannon-burst.wav"
mv "$session/Cannon-burst.wav" view/
if [[ "${1:-}" == burst ]]; then exit 0; fi
record_with_sound Rain-Spire
# Every tick of the single-tracer close-up, played at one quarter speed.
./run.sh --record tracer | \
    ffmpeg -y -loglevel error -f rawvideo -pixel_format rgb24 -video_size 1600x900 -framerate 15 -i - \
        -vf vflip -c:v libx264 -preset fast -crf 15 -pix_fmt yuv420p -threads 6 -movflags +faststart "$session/Tracer.mp4"
mv "$session/Tracer.mp4" view/
ffprobe -v error -show_entries stream=codec_type,codec_name,duration,width,height,nb_frames -of compact view/Tracer.mp4
