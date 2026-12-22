"""WAV -> Ogg Vorbis with Blender's encoder (the Mac's ffmpeg has only a poor one):
blender -b --factory-startup -P encode.py -- KBPS in.wav out.ogg [in out ...]"""
import sys, aud
a = sys.argv[sys.argv.index("--") + 1:]; k = int(a[0])
for i, o in zip(a[1::2], a[2::2]):
    aud.Sound(i).write(o, 44100, aud.CHANNELS_STEREO, aud.FORMAT_FLOAT32, aud.CONTAINER_OGG, aud.CODEC_VORBIS, k * 1000, 4096)
