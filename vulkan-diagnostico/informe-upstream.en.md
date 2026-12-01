Same freeze on NVIDIA (Windows), with what Windows logs underneath it, and a workaround that held for over an hour of play.

**System:** Windows 11, Ryzen 7 7800X3D, RTX 3070 8 GB, driver 621.14, game 1.8.0 (.nup, linked). Seen on the v0.1.10 release and on `main` at e490348 (with 86e4204).

**Signature in `mkw.log`:** the log ends in fence give-ups with everything already queued and nothing building, and the GPU stops at one value:

```
vk: fence wait 8 for 34886 gave up after 500.1 ms: reserved 34887 issued 34885 queued 34886 gpu 34885 done 34885, parts waiting 0; submit idle; completion thread idle; pipelines 0 queued or building, 0 workers busy
vk: fence wait 10 for 34889 gave up after 500.5 ms: reserved 34889 issued 34889 queued 34889 gpu 34885 done 34885, ...
```

There is no `device fault` or `-4`, because the driver resets the channel and Vulkan never reports the device as lost.

**Windows' System log at the same second:** `nvlddmkm` Xid 13 on most SMs at once, then event 153 (channel reset):

```
Graphics SM Warp Exception on (GPC 5, TPC 3, SM 0): Illegal Instruction Encoding
Graphics SM Warp Exception on (GPC 4, TPC 2, SM 0): Illegal Instruction Encoding
... (8-10 SMs within the same millisecond)
Error occurred on GPUID: 100   (event 153)
```

Some hangs show only event 153. When ten SMs hit an illegal instruction at the same moment, the shader code they run is bad, not one program's logic. The draw was different every time (`gpu_crumbs_draw = 1`: `vs 29f0410f…`/`fs f09f54e0…` in one run, near `vs 385989c0…`/`fs b7706791…` in another). This matches #13's `SM Warp Exception: Ill…` and probably the "instruction pointer invalid" family of #22.

**What I tried (free roam, the same input script, audio off):**

| Build | Result |
|---|---|
| v0.1.10 release, normal play | froze after ~19 min |
| `main` e490348 | froze after 7.5 min |
| `main` + breadcrumbs at the stall, `gpu_crumbs_draw = 1` | froze after 12 min, then 5 min (Xid 13 Illegal Instruction Encoding) |
| `main` + #281's `sfence` | froze after 14 min |
| `main` + `gpl = 0` | **32 min, 60 fps (1% low ~50), no fence give-up, no nvlddmkm event** |
| `main` + GPL off by default on NVIDIA (patch below), no ini key | **32 min clean as well**: 60 fps, 1% low 55-57 once warm, no fence give-up, no nvlddmkm event |

So on NVIDIA's proprietary driver the fast-linked graphics-pipeline-library pipelines look like the trigger. I could not find a lifetime bug on our side: libraries and fast-linked pipelines are never destroyed while in use. It may be a driver bug, but turning GPL off removes it. With the pipeline cache and the prewarm, frame pacing without GPL was as good or better on this card (no load-time fence give-ups at all).

**Patch (attached, not a PR yet):**
1. `fix(vk): graphics pipeline library off by default on NVIDIA's proprietary driver`: `vk_caps_gpl` gets the `driverID`; on `VK_DRIVER_ID_NVIDIA_PROPRIETARY`, GPL stays off unless `MKW_GPL=1`. `MKW_GPL=0` still forces it off everywhere.
2. `feat(vk): breadcrumbs at a fence stall`: when a fence wait gives up with the GPU behind what was queued and nothing building, the marks are logged as they stand, plus once the list of marks between the last finished and the last started one. On Windows/NVIDIA that is the only way to get the breadcrumbs, since the device-loss report never comes.

For #206 itself (AMD), `gpl = 0` may be worth one run to see whether it is the same mechanism on another driver.

AI-assisted: Claude went through the logs and the source and ran the tests with me.
