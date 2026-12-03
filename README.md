# vast-queue

One rented GPU box, installed **once**, then many render jobs **one after another** (no reinstalling Blender/Node per server).

## Mac side
```
./go.sh <host> <port> L02 L03 c16     # install once (skipped if done) + run these jobs in this order
./status.sh <host> <port>             # setup log, queue log, live frames/min + ETA of the running job
./fetch.sh <host> <port>              # download every *_final.mp4 and re-check its sha256 here
```
Calling `go.sh` again on the same box with new jobs: setup is skipped and the new jobs wait for the running queue (flock), then run.
Nothing here rents, pays for or destroys a server.

## On the box
- `setup.sh`: Blender 5.2.4 (`/workspace/blender/blender`), mesa vulkan, Node 22 (`/workspace/node/bin`), Remotion renderer 4.0.543 + Chrome headless shell (`/workspace/rq`), ffmpeg, fonts (Courier New/Menlo/Arial mapped to free metric twins).
- `queue.sh <jobs.txt>`: each line is `<name> <release base url>`. It downloads `SHA256` + every file listed, verifies them, unpacks the tars into `/workspace/jobs/<name>`, and runs `job.sh`.
- `remotion/render.mjs`: a Remotion film split over several Chrome workers that steal frame chunks. They are joined without re-encoding. Live `out/status.json`.

## A job bundle
A GitHub release with `SHA256` + tars that unpack into one folder holding `job.sh`.
`job.sh` writes `out/<name>_final.mp4` + `out/<name>_final.sha256` and prints `JOB_OK`.
`jobs/<name>` here holds the release URL.
