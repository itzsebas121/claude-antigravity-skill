# Demo GIF source

HyperFrames composition for `docs/demo.gif`. Regenerate:

```powershell
npx hyperframes render -o demo.mp4 -q delivery
ffmpeg -i demo.mp4 -vf "fps=12,scale=1100:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=128:stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle" -loop 0 ../demo.gif
```

The `ANTIGRAVITY OK` line is real output from a delegation to Gemini 4 Hydrogen.
