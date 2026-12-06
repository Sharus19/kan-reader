"""Kan claymation film, rough cut. 1280x720, 24 fps."""
import subprocess, pathlib

R = pathlib.Path("/home/claude/film/raw")
O = pathlib.Path("/home/claude/film/out"); O.mkdir(exist_ok=True)
OFF = 0.6  # narration starts here
W, H, FPS = 1280, 720, 24

def run(cmd):
    subprocess.run(cmd, check=True, stderr=subprocess.DEVNULL)

# Shot list: (source, kind, start_in_film, duration)
b = lambda t: round(t + OFF - 0.35, 2)  # cut just before each line
cuts = [0, b(10.15), b(17.70), b(29.20), b(36.35), b(41.83), 52.9]
shots = [("clip1.mp4", "clip"), ("clip2.mp4", "clip"), ("clip3.mp4", "clip"),
         ("clip4.mp4", "clip"), ("scene5.img", "still"), ("scene6.img", "still")]
parts = []
for i, (src, kind) in enumerate(shots):
    d = cuts[i + 1] - cuts[i]
    out = O / f"s{i+1}.mp4"
    if kind == "clip":
        speed = min(1.0, 7.9 / d)  # slow a clip down only if the line needs longer
        vf = f"setpts=PTS/{speed},fps={FPS},scale={W}:{H},trim=0:{d},setpts=PTS-STARTPTS"
        af = f"atempo={max(0.5, speed)},volume=0.15,atrim=0:{d},asetpts=PTS-STARTPTS"
        run(["ffmpeg", "-y", "-i", str(R / src), "-vf", vf, "-af", af, "-ar", "48000", "-ac", "2",
             "-c:v", "libx264", "-preset", "veryfast", "-crf", "18", "-pix_fmt", "yuv420p", "-c:a", "aac", str(out)])
    else:
        n = int(d * FPS)
        vf = (f"scale=2560:-2,zoompan=z='1+0.06*on/{n}':x='iw/2-(iw/zoom/2)':y='ih/2-(ih/zoom/2)':"
              f"d={n}:s={W}x{H}:fps={FPS}")
        run(["ffmpeg", "-y", "-loop", "1", "-i", str(R / src), "-f", "lavfi", "-i", "anullsrc=r=48000:cl=stereo",
             "-vf", vf, "-t", str(d), "-c:v", "libx264", "-preset", "veryfast", "-crf", "18",
             "-pix_fmt", "yuv420p", "-c:a", "aac", "-shortest", str(out)])
    parts.append(out)

# End card: clay logo on cream, URL underneath
end = O / "end.mp4"
run(["ffmpeg", "-y", "-f", "lavfi", "-i", f"color=c=0xF7F1E8:s={W}x{H}:r={FPS}:d=4",
     "-i", "/home/claude/kanassets/kan-logo-clay.png", "-f", "lavfi", "-i", "anullsrc=r=48000:cl=stereo",
     "-filter_complex",
     "[1]scale=640:-1[l];[0][l]overlay=(W-w)/2:180[v];"
     "[v]drawtext=fontfile=/usr/share/fonts/opentype/inter/Inter-SemiBold.otf:text='Free  ·  Offline  ·  Sinhala, Tamil, English':"
     "fontsize=30:fontcolor=0x8A520F:x=(w-text_w)/2:y=470,"
     "drawtext=fontfile=/usr/share/fonts/opentype/inter/Inter-Bold.otf:text='kan.afflu.ca':fontsize=44:fontcolor=0x1d1b19:"
     "x=(w-text_w)/2:y=530,fade=t=in:st=0:d=0.6[o]",
     "-map", "[o]", "-map", "2", "-t", "4", "-c:v", "libx264", "-preset", "veryfast", "-crf", "18",
     "-pix_fmt", "yuv420p", "-c:a", "aac", str(end)])
parts.append(end)

lst = O / "list.txt"
lst.write_text("".join(f"file '{p}'\n" for p in parts))
run(["ffmpeg", "-y", "-f", "concat", "-safe", "0", "-i", str(lst), "-c:v", "libx264", "-preset", "veryfast",
     "-crf", "18", "-c:a", "aac", "-ar", "48000", str(O / "picture.mp4")])

# Captions (times are narration times; OFF added)
cap = [(0.0, 5.07, "Malini has read the world with her hands for thirty years."),
       (5.94, 9.21, "But every medicine box feels the same."),
       (10.15, 13.54, "Her grandson's old phone was sitting in a drawer."),
       (14.40, 16.70, "Today it gets a new job."),
       (17.70, 18.9, "One button."),
       (19.20, 22.08, "Kan beeps until the picture is sharp,"),
       (22.46, 24.62, "then reads the words out loud,"),
       (25.02, 28.16, "in Sinhala, Tamil or English."),
       (29.20, 30.42, "The bus to town."),
       (30.77, 32.06, "A letter from the bank."),
       (32.48, 35.31, "Her own post, read by her."),
       (36.35, 39.24, "And when Kan is not sure, it says so."),
       (39.87, 40.91, "It never guesses."),
       (41.83, 48.19, "Kan is free, works without internet, and runs on phones people no longer need."),
       (49.06, 51.81, "Give an old phone a second life.")]
def ts(t):
    t += OFF; h = int(t // 3600); m = int(t % 3600 // 60); s = t % 60
    return f"{h}:{m:02d}:{s:05.2f}"
ass = ["[Script Info]", "ScriptType: v4.00+", f"PlayResX: {W}", f"PlayResY: {H}", "",
       "[V4+ Styles]",
       "Format: Name, Fontname, Fontsize, PrimaryColour, OutlineColour, BackColour, Bold, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV",
       "Style: Cap,Inter SemiBold,34,&H00E8F1F7,&H00000000,&H8C101418,0,3,10,0,2,120,120,46",
       "Style: Tag,Inter SemiBold,18,&H00E8F1F7,&H00000000,&H8C101418,0,3,6,0,7,30,30,24", "",
       "[Events]", "Format: Layer, Start, End, Style, Text"]
for a, z, t in cap:
    ass.append(f"Dialogue: 0,{ts(a)},{ts(z + 0.25)},Cap,{t}")
ass.append(f"Dialogue: 0,{ts(-OFF)},{ts(52.2)},Tag,ROUGH CUT · TEMPORARY VOICE")
(O / "caps.ass").write_text("\n".join(ass) + "\n")

# Three soft beeps under "Kan beeps", rising in pitch like the app
beeps = ";".join(f"sine=f={f}:d=0.09,afade=t=out:st=0.05:d=0.04,adelay={int((19.6 + OFF + k * 0.32) * 1000)}|{int((19.6 + OFF + k * 0.32) * 1000)},volume=0.25[b{k}]"
                 for k, f in enumerate((880, 990, 1110)))
run(["ffmpeg", "-y", "-i", str(O / "picture.mp4"), "-i", str(R / "narration.wav"),
     "-filter_complex",
     f"[0:v]subtitles={O / 'caps.ass'}[v];"
     f"[1:a]adelay={int(OFF*1000)}|{int(OFF*1000)},aresample=48000,aformat=channel_layouts=stereo[n];{beeps};"
     "[0:a][n][b0][b1][b2]amix=inputs=5:normalize=0[a]",
     "-map", "[v]", "-map", "[a]", "-c:v", "libx264", "-preset", "veryfast", "-crf", "20", "-pix_fmt", "yuv420p",
     "-c:a", "aac", "-b:a", "160k", "-movflags", "+faststart", str(O / "Kan film rough cut.mp4")])
print("done", cuts)
