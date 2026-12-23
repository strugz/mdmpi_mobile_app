# Logistics admin panel

Status, 2026-12-23: **L0 to L4 built**, not yet released to staff. L0 to L3 are deployed on the server; L4 is not.

The admin panel lives in the mobile app under Settings → Admin. It lets an admin look up any
Logistics request and, from L2 on, correct mistakes staff made when entering them. Collection
comes after Logistics.

## Who is an admin

- The Firestore user document `Users/{uid}` has a field `Admin`. Only a boolean `true` opens the
  panel. `false`, a missing field, or any other value (a string `"true"`, for example) means no.
- `Admin` is set **in the Firebase console only**. The app reads it (`UserModel.isAdmin`) but
  never writes it: `toJson` and `toMapper` leave it out, so a profile save can't set or clear it.
  The local cache (`toLocalJson`) keeps it so the tile shows on an offline start.
- The existing `"Admin"` value inside the `Role` field is a separate Logistics job role. It still
  lets that user see all unfinished requests and assign crew. It does **not** open the panel.
- The server checks again on every call (below), so hiding the tile is not the security boundary.

## Firestore rule (apply in the Firebase console)

The rules are not in this repo. Without a rule, a signed-in user who can edit their own
`Users/{uid}` document could set `Admin: true` on it. Add these conditions to the existing
`Users` match, and keep the read rule you have now:

```
match /Users/{uid} {
  // keep the existing read rule

  allow create: if request.auth != null && request.auth.uid == uid
    && !('Admin' in request.resource.data);

  allow update: if request.auth != null && request.auth.uid == uid
    && !request.resource.data.diff(resource.data).affectedKeys().hasAny(['Admin']);
}
```

`[VERIFY]` Merge this with whatever the console holds today. Test it in the Rules Playground
before publishing: one write without `Admin` should pass, and one with `Admin` should fail.

## How the server checks (MDMPI.App)

- The new routes `/api4/v1/admin/*` need `Authorization: Bearer <Firebase ID token>`. Every
  other `/api4` route stays open, exactly as before.
- The token is validated against the `mdmpi-app` Firebase project (issuer
  `securetoken.google.com/mdmpi-app`). The server then reads `Users/{uid}` from Firestore
  over REST, using the caller's own token, and requires `Admin == true`. No service account is
  needed. The result is cached for 5 minutes, so removing the flag takes up to 5 minutes to apply.
- Answers: 401 (no token or expired), 403 (not an admin), 404 (no such request).
- The server must be able to reach `securetoken.google.com`, `www.googleapis.com` and
  `firestore.googleapis.com` over HTTPS. `[VERIFY on LMSSERVER]`

## What L1 shows

| Screen | What it does |
|---|---|
| Admin home | Searches all four request types (Standard and Hotline Direct, Pick-up, Air/Sea, Pull-out) by request number, client name or code, driver, helper, trip ticket, waybill or IRRF number. Filters by type and by the last 7, 30 or 90 days. 30 rows at a time with "Load more". |
| Request detail | Every field, labelled and grouped as on paper, plus document references, item count, photo and signature types, and cancel remarks. GPS points show only "Recorded", never coordinates. |
| History | Newest first: created, staff steps, field changes (old → new) from the history tables, and admin corrections with their reason. Air/Sea history has no provincial fields, so those changes don't show there. |

Client names come from the CRM (ACCMST and DLRMST, read-only). If that database is down, the
panel still works and shows client codes.

## What L2 lets an admin correct

A pencil beside a field opens the edit sheet. It shows the current value and the right input
for the field: text, a staff code with suggestions, a date picker, a client search, or a vehicle
list. A reason is required (5 to 500 characters). The server checks everything again:

- Only the fields below can change. Status and action times have their own rules (L3); GPS points, Commute ID numbers
  and creation details stay as staff recorded them. Edits are allowed after Delivered.
- Lengths match the database columns; a client code must exist in the CRM; a vehicle must exist.
  Required fields (client) can't be cleared.
- If the field changed since the sheet opened, the server refuses (409) and says what it reads now.
- The field, `UpdatedBy = ADMN` and one `a_tbladminauditlog` row (admin, old, new, reason) are
  saved together, or none of them. **The audit script must have run before L2 is deployed**;
  without the table every edit is refused with "The change couldn't be saved".

| Type | Editable fields |
|---|---|
| Standard / Hotline direct | Client, recipient and contact, delivery date, terms, preference, shipping method, requested by, prepared by, driver, helper, vehicle, trip ticket, receiver |
| Pick-up | Client, pick-up date, prepared by, released by, received by, remarks |
| Air/Sea | Client, shipping method, pick-up date, prepared by, driver, helper, vehicle, trip ticket, waybill, received by, remarks, provincial picked up by, provincial receiver |
| Pull-out | Client, contact person, IRRF number and date, reason for return, pull-out date, slip no., requested by, released by, driver, helper, vehicle, trip ticket, received by |

Why `ADMN`: the staff update for Standard deliveries refuses a step made before the request's
last change (so an old offline copy can't undo a Backload). History rows stamped `ADMN` are now
ignored by that check, so an admin fix doesn't bounce a courier's offline step. The history
screen also hides the trigger's copy of an admin edit, because the audit row with the reason
already shows it. Pull-out history records the database login instead, so there the copy is
matched by field and time (within two minutes).

Also fixed in L2: Pick-up "Released by" sent by the phone is now saved on update (it was
silently dropped).

Pick lists come from what this phone already holds (clients, staff directory, vehicles). On a
phone that has never loaded them, type the code; the server still checks it.

## What L3 adds

**Move back one step.** The button under the status names the step it returns to. That step comes
from the request's own history, because Air/Sea branches (guard, dispatch, or straight to
Received). Whatever the undone step had filled in goes back to what the record held before it,
and the sheet lists those fields first. Photos and signature stay. New Request can't go back.

| Type | Steps, and what undoing each one resets |
|---|---|
| Standard / Hotline | Getting supplies ready (prepared by, start) → Item Prepared (end, driver, helper, vehicle, trip ticket) → For Delivery (left at, start GPS) → In Transit → Delivered (delivered at, end GPS, receiver) |
| Pick-up | Getting supplies ready (prepared by, start) → Item Packed (end, released by) → Received (received by) |
| Air/Sea | Getting supplies ready (prepared by, start) → Item Packed (end) → Endorsed to Guard (received by) or For Dispatch (trip ticket, driver, helper, vehicle) → Dispatch (time) → Drop Off (time, departure, waybill) or Received (received by, waybill) → provincial steps (their own fields) |
| Pull-out | For Pull Out (trip ticket, driver, helper, vehicle) → In Transit (start) → Taken Out (end, released by) |

**Undo cancel.** Returns to the last status before the cancel. The cancel remarks move from
`a_tblrequestremarks` into the audit log.

**Fix times.** Action times get a pencil once staff have recorded them. A time can't be in the
future or out of order with the request's other times, and can't be cleared (step back does
that). Standard deliveries must be Delivered first: until then the phone re-sends its own stamps
and would be refused. Air/Sea "Departure" is a schedule, so it has no order check.

**Old phone copies can't undo an admin's move.** For Standard and Hotline deliveries (the only
types Upload Data re-sends), the server now refuses a copy whose time it once held and has since
cleared, and a "Cancelled" copy after an undone cancel. Upload Data then replaces the phone's
copy with the server's. A new delivery, or a new cancel through the Cancel button, still works.

Known limits:
- A phone that is offline or in Local storage mode keeps showing the later status, because its
  cache never moves a status back. Online lists show the server's status.
- When staff redo a step, its text message goes out again.

## What L4 adds

**Item category** gets a pencil on the detail screen (Pick-up can hold several). The form type
stays locked: it decides which steps a request follows.

**Items, documents and photos** (button under Attachments) lists the request's rows:

| Rows | Correct | Add | Remove |
|---|---|---|---|
| Items | Code, description, quantity, unit, part no., serial no., PTN, remarks | Yes | Yes, with their batches |
| Batches | Batch or serial, quantity, expiry | Yes | Yes |
| Items not received (Standard, Hotline) / not pulled out (Pull-out) | Remarks | Yes, from the request's items | Yes |
| Backloads (Standard, Hotline) | New delivery date, reason | No: adding one resets the request | No |
| Document references | Yes | Yes | Yes |
| Photos | Replace | No | No |
| Signatures | View only | No | No |

- The same rules as L2: a reason, a check that the row still reads what the admin saw, and the
  change saved together with its audit row.
- Changing an item's code also changes it on the "not received" / "not pulled out" list, which
  names items by code. Removing the item takes it off that list. Neither happens while another
  item on the request has the same code.
- Correcting a backload's date does not change the request's own delivery date; that has its own pencil.
- A replaced photo is saved under a new file name. The earlier file stays on the server.
- These changes don't touch the request record itself, so they can't bounce a courier's offline step.

**History of rows.** `migration_20261223_add_request_row_history.sql` adds one table and seven
triggers, so history also shows what staff changed on these rows later. The tables hold no staff
code, so those entries show no name. A failing trigger only logs a warning; staff can still save.

Known limits:
- A phone that already opened the old photo keeps showing its saved copy.
- A phone still holding the old document references can send them again when it updates a Pick-up,
  and one re-uploading its own photo puts that photo back.

## Endpoints (MDMPI.App)

| Method and route | Returns |
|---|---|
| `GET /api4/v1/admin/me` | The server's view of the caller (uid, name, initial) |
| `GET /api4/v1/admin/logistics/requests?type=&q=&status=&from=&to=&page=&pageSize=` | Paged summaries. `from`/`to` are Manila dates; both empty means the last 30 days. `pageSize` is capped at 100. |
| `GET /api4/v1/admin/logistics/requests/{type}/{id}` | Labelled detail |
| `GET /api4/v1/admin/logistics/requests/{type}/{id}/history` | History entries |
| `PUT /api4/v1/admin/logistics/requests/{type}/{id}/fields/{field}` | Body `{ value, expectedValue, reason }`. Returns the refreshed detail; 400 invalid, 409 changed meanwhile, 503 not saved |
| `POST /api4/v1/admin/logistics/requests/{type}/{id}/status-action` | Body `{ action, fromStatus, toStatus, reason }`, copied from the detail's `statusAction` (`STEP_BACK` or `UNDO_CANCEL`). Same answers as above; 409 when it is no longer the action on offer |
| `GET .../requests/{type}/{id}/rows` | Row groups: items, batches, references, backloads, photos |
| `PUT .../rows/{kind}/{rowId}/fields/{field}` | Body as for a field. The row changes return the refreshed groups |
| `POST .../rows/{kind}` | Body `{ values, reason }` |
| `POST .../rows/{kind}/{rowId}/remove` | Body `{ expectedSummary, reason }` |
| `GET .../photos/{rowId}` | The image |
| `PUT .../photos/{rowId}` | Body `{ imageBase64, reason }`; JPEG or PNG, 8 MB at most |

`type` is one of `standard`, `pickup`, `airsea` or `pullout`.

## Deploying L0 to L4

1. Firestore: publish the rule above. Then set `Admin: true` (boolean) on each admin's
   `Users/{uid}` document in the console.
2. Database: run `MDMPI.App/migration_20261221_add_admin_audit_log.sql` (re-runnable) **before**
   deploying the server. L2 edits write to it and are refused without it. For L4 also run
   `MDMPI.App/migration_20261223_add_request_row_history.sql` (re-runnable; optional, only the
   history of rows needs it).
3. MDMPI.App: publish and replace the files of the `MDMPI.App.Api` Windows Service as usual.
   Don't overwrite its `appsettings.json`; no new setting is required (`Firebase:ProjectId`
   defaults to `mdmpi-app`).
4. Mobile: release as usual. Older app versions ignore the new field and routes.

## Next phases

Collection comes next.

Kept locked in every phase: Commute ID numbers, GPS points, signatures, the form type, and how and when the request was created.

## Bottleneck and single point of failure

Each edit is one small PUT and one row update. A photo is the only large call: the app shrinks it
to 1600 px first, and it opens only when tapped.

Search runs date-bounded, paged queries over the four request tables (indexes on the created-at
columns help as they grow). Client-name search scans the CRM client tables with `LIKE`; it only
runs for typed text of 3 or more letters and is capped at 50 matches. No new single point of
failure, but the panel depends on MDMPI.App on LMSSERVER like the rest of `/api4`.
