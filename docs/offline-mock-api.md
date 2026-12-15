# Offline Full-Length Mocks: server API

> **Built on 2026-12-10.** The server side now exists and its reference is
> `neetora-web/docs/app-api.md`, which is the one to follow where the two differ. The addresses
> are `POST /api/app/v1/mocks/{testId}/paper` and `POST /api/app/v1/attempts/{attemptId}/submission`,
> and `images` values are `{ mimeType, base64 }`. This file is kept for the design reasoning.

The Android app sits Full-Length Mocks offline: it fetches the paper while online, the
student sits the exam in airplane mode (Wi-Fi and all internet off, Do Not Disturb on), and
the answers are sent whenever the phone is next online. This is what the website's API has to
provide. The app side is `lib/exam/` and `Repository.downloadPaper` / `uploadSubmission`.

All times on the wire are absolute instants in UTC (ISO 8601 with `Z`). The server may run in
GMT/UTC; everything shown to students (website and app) is formatted in IST (Asia/Kolkata).

## 1. Download the paper

`POST /api/mocks/{testId}/paper` (signed-in student)

Allowed while the mock is open for a ranked attempt, or as a practice re-attempt once results
are out. Creates the attempt with status `issued` and records `issuedAt` (server time).

Response:

```json
{
  "attemptId": "ck…",
  "serverTime": "2026-11-26T08:30:00.000Z",
  "practice": false,
  "liveEndsAt": null,
  "test": {
    "id": "…", "title": "Neetora Mock Test 01", "durationMinutes": 180,
    "marksCorrect": 4, "marksWrong": -1, "partialMarking": false,
    "proctored": true, "closesAt": "2026-12-01T18:30:00.000Z"
  },
  "questions": [
    { "id": "…", "subject": "physics", "chapterId": "…", "text": "…",
      "options": ["…", "…", "…", "…"], "multi": false, "imageUrl": null }
  ],
  "images": { "<uploadId>": "<base64>" }
}
```

- **Never include `correctOption` or `explanation`.** Marking happens on upload.
- `images` carries every `[image:id]` figure in the paper, so the exam works offline.
- `serverTime` is the anchor for the app's exam clock (it never trusts the phone's date).
- Calling it again for an attempt that is still `issued` returns the same attempt.

## 2. Upload the submission

`POST /api/attempts/{attemptId}/submission` (signed-in student, idempotent)

```json
{
  "answers": { "<questionId>": "A,C" },
  "marked": ["<questionId>"],
  "startedAt": "2026-11-26T08:31:10.000Z",
  "submittedAt": "2026-11-26T11:31:10.000Z",
  "elapsedSeconds": 10800,
  "reason": "student | timeUp | connection",
  "warnings": 1,
  "rebooted": false,
  "violations": [ { "type": "airplane_off | wifi_on | online | guided_access_off | screen_captured | left_app | restart", "at": "…Z" } ]
}
```

- `startedAt`, `submittedAt` and violation times are server time as worked out by the app
  (download `serverTime` + time-since-boot on the phone).
- Grade with the existing rules (`src/lib/marking.ts`), store the attempt as `submitted`.
- **Late rule:** if the upload arrives more than **24 hours** after the mock closes
  (`closesAt`, or for mocks with no close the attempt's `submittedAt`), keep it but set
  `lateUpload = true` and leave it out of ranks.
- Sanity checks worth flagging for admins (not rejecting): `elapsedSeconds` greater than the
  duration plus a small margin, `submittedAt` before `startedAt`, `rebooted = true`.
- `violations` are only sent for proctored mocks; show them to admins with the attempt, like
  the website's tab-switch log.
- Sending the same `attemptId` again returns the stored result; nothing is graded twice.

Response: the same result the website shows (score, rank, percentile, sections), or
`{ "status": "pending_results", "releaseAt": "…" }` when results are released manually.

## 3. Admin settings (website, Admin → Mock tests)

- `proctored` (per mock): when on, the app blocks screenshots and screen recording during the
  exam and records violations. Airplane mode, Do Not Disturb and the 3-warning rule apply to
  every Full-Length Mock either way.
- `closesAt`: used by the 24-hour late rule (live mocks: the slot end).

## Notes

- Discussion for a mock's questions opens for a student once their submission reaches the
  server (the server can't know about it before that).
- iPhone: not supported yet (iOS doesn't let apps check airplane mode); design later.
