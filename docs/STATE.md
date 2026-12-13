# State of the build — what waits for Ahmad

> Written by the build sessions. A phase that needs a new server route or a migration does not stop the build: the part that needs it is written here, the rest is built.
> (AGENTS.md: «a phase that needs a new server route or a migration stops for the owner's word».)

## التطبيق الجاهز للتجربة (Flutter)

- **The final build (all of F1–F6m, from `main` at `7a03e9c9`, all green):** https://github.com/iahmed30004000-wq/zaki-workspace/actions/runs/49122467419 — at the bottom, under «Artifacts», download `zaki-next-debug` (about 99 MB; it stays until 2027-01-12). You must be signed in to GitHub with the owner's account.
- **A newer one later:** GitHub → repository → Actions → workflow «Flutter» → the newest green run on `main` → Artifacts → `zaki-next-debug` (kept 30 days; «Run workflow» on `main` builds a new one).
- **How:** unzip, send `app-next-debug.apk` to the phone, allow install from that source once, open it. It installs as «زاكي — تجريبي» beside the old app. Full steps: `flutter_app/README.md`, «How to install it on a phone».
- ⚠️ **مش مفحوص على جوال حقيقي**: fingerprint, camera, notifications and the keyboard feel were never run on a real phone. 🔧 One day of use beside the old app before the switch (F7), which is Ahmad's decision.
- ⚠️ Debug-signed (no release key in the repository): it updates only by installing a newer file over it. 🔧 The signed release comes with F7.

## بيستنى أحمد

### F1b — a chat upload that resumes in the middle of a file

- **What is built:** the phone uploads each file once and remembers every finished upload (in the outbox), so a lost connection or a closed app repeats only the file that was on its way. A 100 MB video cut at 90 % is sent again whole.
- **What is missing:** a resumable (chunked) protocol for `POST /api/chat/uploads` — the site only has the one-shot multipart. ⚠️ On a weak line a big video may never get through. 🔧 A new route pair (open an upload → send ranges → finish) in `src/server/chat/` that stores the parts under `UPLOAD_DIR` and ends in the same `createChatUpload`; no migration if the partial state lives in a temp file next to the upload, one additive table if it must survive a restart.
- **Decision for Ahmad:** build the chunked route (a server PR, then the phone uses it) or keep the one-shot for chat and only chunk the library's files (F4 has the same need).

### F4 — the library's upload resumes in the middle of a file (same need as the chat's)

- **What is built:** the library sends each picked file once, one after the other; a lost connection fails that file with its reason on its own line and the person sends it again (the whole file). The notification centre and the library need no server change.
- **What is missing:** the chunked protocol above for `POST /api/files` as well. ⚠️ On a weak line a big file may never get through. 🔧 The same route pair (open → send ranges → finish) ending in `ingest`, shared by the chat and the library.

### F1b — recording a round video message

- Needs a camera preview plugin and a real camera; it cannot be proven in CI. Playing a round video is built. 🔧 Built in F0b/F5 together with the other camera work, once a phone is at hand.
