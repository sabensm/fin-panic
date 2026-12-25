# Round three: Right Behind You (the final icon and logo)
1. `blender -b --factory-startup -P tools/brand/r3/hero.py` makes the film Tiger in `tools/out/hero` (5 minutes; `FINE=.03` for a quick one).
2. Icon: `tools/brand/r3/go.sh icon RES=1024 SPP=96 SCOWL=0 LICK=0 GX=0 GY=1 ARM=60 IN=2 YELL=.6 FIN=.5 OPEN=.06 HZ=-1.0 PITCH=-7 SZ=1.78 CZ=1.8 LOOK=1.48 EYE=-35 LENS=84 SY=1.7 ROLL=-6 HEAD=8 BACK=120 OUT=f_icon`
3. Logo: `tools/brand/r3/go.sh logo RES=2000 SPP=48 SZ=6.35 IN=2 PITCH=-10 OPEN=.05 EYE=-35 SK=2.6 LENS=45 OUT=f_logo`, and again with `PIC=clear OUT=f_logo_clear` for the see-through one.
4. Title letters: `tools/brand/r3/go.sh logo RES=1600 SPP=64 PIC=plain LENS=48 OUT=f_plain`. Loading screen: the logo line with `RES=2000 SPP=40 PIC=tall LENS=38 OUT=f_splash`.

Pictures land in `tools/out/r2/`; the finals are in `art/source/brand/round3/`.
