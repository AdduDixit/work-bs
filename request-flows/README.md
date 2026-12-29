# WFO Tracker | Employee requests and admin decisions

Use this guide to install **two Power Automate flows** and connect **three existing buttons** in the Management copy of the canvas app. Everything you need to transfer is in this folder. You do not need PowerShell, the Power Platform CLI, a new SharePoint list or a new Power Apps environment.

**Already have the original `WFO_Attendance_Template.zip`?** Reuse it. Check [the skeleton](#3-check-or-build-the-skeleton) first. Make a fresh extraction for each flow. Keep the working Clear and Save flows intact.

**First time here?** Start with the checks below. The walkthrough assumes that the WFO lists, calendar, request dialog and Requests screen exist. It supplies their write operations. It does not build the screens, move data or send Teams or Outlook notifications.

## Contents

1. [Files and transfer](#1-files-and-transfer)
2. [SharePoint and permissions](#2-sharepoint-and-permissions)
3. [Check or build the skeleton](#3-check-or-build-the-skeleton)
4. [Prepare each package](#4-prepare-each-package)
5. [Import and configure connections](#5-import-and-configure-connections)
6. [Test Submit](#6-test-submit)
7. [Test Review](#7-test-review)
8. [Connect the three buttons](#8-connect-the-three-buttons)
9. [Understand each decision](#9-understand-each-decision)
10. [Troubleshoot the first failing action](#10-troubleshoot-the-first-failing-action)
11. [Recover an unfinished approval](#11-recover-an-unfinished-approval)
12. [Publish and hand over](#12-publish-and-hand-over)

## 1. Files and transfer

| File | Exact destination |
|---|---|
| [WFO_SubmitRequest.insert.txt](WFO_SubmitRequest.insert.txt) | First fresh export copy → definition.json → actions |
| [WFO_ReviewRequest.insert.txt](WFO_ReviewRequest.insert.txt) | Second fresh export copy → definition.json → actions |
| [btnSubmitRequest.OnSelect.fx](btnSubmitRequest.OnSelect.fx) | scrCalendar → conRequestDialog → btnSubmitRequest → OnSelect |
| [btnApproveRequest.OnSelect.fx](btnApproveRequest.OnSelect.fx) | scrAdminRequests → galRequests → btnApproveRequest → OnSelect |
| [btnRejectRequest.OnSelect.fx](btnRejectRequest.OnSelect.fx) | scrAdminRequests → galRequests → btnRejectRequest → OnSelect |
| [README.md](README.md) | Keep this guide alongside the five files. |

### Which flow does what?

```text
Employee selects a locked booking
    └─ Submit Request → WFO_SubmitRequest → WFO_Requests (Pending)

Admin opens Requests
    ├─ Reject  → WFO_ReviewRequest → WFO_Requests (Rejected)
    └─ Approve → WFO_ReviewRequest → check booking and optional seat
                                    ├─ Full office → Pending, offer Retry
                                    └─ Eligible → hold request → update attendance
                                                 → finish approval
```

The calendar, history and dashboards still read from SharePoint through Power Apps. The two flows perform their own reads to verify the caller and current records. Normal unlocked Confirm and Clear operations continue to use the existing attendance flows.

### How do I get these files onto my work laptop?

1. Transfer these six generic files through a route approved by your organisation. This standalone folder sits beside the separate `attendance-flows` Git repository. A push from inside that repository does **not** automatically include this folder.
2. If using an approved GitHub repository, open **Add file → Upload files** in the target repository. Drag the generic `request-flows` folder into the upload area. Check the six paths, then commit. On the work laptop, open the file, choose **Raw** and copy its plain text. Avoid copying line numbers or the rendered Markdown page.
3. Keep the actual exported ZIP, definition.json, manifests, connection names specific to your tenant, authentication expressions, employee records and run history on the work laptop. Edit only work-side copies. Do not paste company data into a public JSON formatter.
4. Use a local text editor such as Notepad. Save plain UTF-8 text. In File Explorer enable **View → Show → File name extensions** so that `definition.json` cannot accidentally become `definition.json.txt`.

### Can I paste these files into Code view or upload them as JSON?

The two inserts are **fragments** of an existing actions object. Each ends in a comma by design. They are unsuitable for standalone JSON validation. Paste them into the exported file as described in section 4. The designer's [Code view](https://learn.microsoft.com/en-us/power-automate/guidance/coding-guidelines/use-peekcode-addnotes) is for inspection. The standard [legacy package importer](https://learn.microsoft.com/en-us/power-automate/export-import-flow-non-solution) expects a ZIP. The manual edit below is a workaround tested with the earlier attendance packages. Microsoft does not guarantee acceptance of arbitrary package edits. These two request packages still need verification in your environment.

## 2. SharePoint and permissions

### Check the site and column names

Open **Teams → Management → Shared → … → Open in SharePoint**. Copy the site root, for example `https://<tenant>.sharepoint.com/sites/<team>-Management`. Exclude the document library, `/Lists/...`, `/SitePages/...` and query string. Confirm **Site contents** shows the four lists below. A list can be absent from the sidebar and still work.

The REST actions use column **entity property names**. A display name in Power Apps can differ. To check without changing data, append each of these paths to the site root in a signed-in work browser. Read the field definitions locally.

```text
/_api/web/lists/getbytitle('WFO_Employees')/fields?$filter=Hidden eq false&$select=Title,InternalName,EntityPropertyName,TypeAsString
/_api/web/lists/getbytitle('WFO_Requests')/fields?$filter=Hidden eq false&$select=Title,InternalName,EntityPropertyName,TypeAsString
/_api/web/lists/getbytitle('WFO_Attendance')/fields?$filter=Hidden eq false&$select=Title,InternalName,EntityPropertyName,TypeAsString
/_api/web/lists/getbytitle('WFO_Seats')/fields?$filter=Hidden eq false&$select=Title,InternalName,EntityPropertyName,TypeAsString
```

Search for the display name and check the matching field's **EntityPropertyName** and **TypeAsString**. A space in a former name can survive as `_x0020_`. Renaming a display label does not change the internal name. If a field differs, adjust its REST query **and every expression or request body that consumes that field** in the work copy. Do not globally replace similar names. Neither flow reads WFO_Holidays or WFO_Settings, so earlier HolidayDate and SettingValue issues are unrelated here.

### Required fields

| WFO_Requests column | SharePoint type and settings | What the flows store |
|---|---|---|
| Title | Single line of text, duplicates allowed, index recommended | Same booking key as attendance, e.g. EMP001_20270115. Multiple historical requests can share it. |
| Employee | Single lookup to Management's WFO_Employees | Numeric roster item ID. REST uses EmployeeId. |
| EmployeeEmail | Single line of text | Lowercase authenticated caller UPN. |
| WorkDate | Date only | Day being changed. The cutoff time is calculated separately. |
| CurrentStatus | Single choice | Existing attendance status, checked again on approval. |
| RequestedStatus | Single choice | Desired status. Both choice fields need Office, Remote and Leave. |
| Reason | Multiple lines of text, plain text preferred | Trimmed reason. Required by the flow. Keep the gallery's PlainText conversion for old rich text. |
| RequestStatus | Single choice, default Pending | Pending, Approved or Rejected. |
| ReviewedBy | Single line of text, optional, initially empty | Admin login. Also holds an approval in progress. A Person column would require different REST code. |
| ReviewedOn | Date and time, optional, initially empty | UTC decision time. Do not default it to today. |
| ID | SharePoint system number | Unique request identifier used to review exactly one request. |

| Other list | Check these names and settings |
|---|---|
| WFO_Employees | `EmployeeID` is unique business text. `EmployeeEmail` is the work sign-in name. `IsActive` is Yes/No. `AppRole` is a single choice, Employee or Admin. Exactly one roster record must match a login, including inactive records. |
| WFO_Attendance | Unique Title, single Employee lookup to Management's roster, EmployeeEmail, date-only WorkDate, numeric DayKey, single choice Status, optional single Seat lookup to Management's seats, unique SeatDateKey. Index DayKey. |
| WFO_Seats | Unique Title using codes such as S-01, S-02, S-10. IsActive is Yes/No. |

In **List settings → Columns**, verify **Enforce unique values → Yes** on attendance Title and SeatDateKey before Live. A unique seat/date key is the final protection against double booking. Do **not** enable uniqueness on the request Title.

### Which ID is which?

For an employee with business code EMP001 and a booking on 15 January 2027, these are illustrative values.

| Value | Meaning |
|---|---|
| `EmployeeID = "EMP001"` | Business identifier in the employee list. |
| `EmployeeId = 17` | SharePoint roster lookup ID stored on a request or attendance row. |
| `Title = "EMP001_20270115"` | Booking key. Links the request to the employee's day. |
| `DayKey = 20270115` | Numeric attendance date used to find occupied seats. |
| `ID = 42` on WFO_Requests | Request row to review. Send the number 42 without quotes. |
| `ID = 93` on WFO_Attendance | Existing attendance row that approval may update. Never use 93 as the request ID. |
| `SeatId = 23`, seat Title `S-03` | The lookup stores 23. The booking key uses S-03. The employee supplies neither for a request. |

To reveal ID in a list, open a column menu → **Column settings → Show/hide columns → ID → Apply**.

### Who needs permission?

| Identity | Minimum intended access |
|---|---|
| Employee | Run the app and Submit flow. Read the app's required data. No direct writes to requests, attendance, roles or seat configuration. |
| Reviewer | Active Admin roster row, app access, permission to run Review, and the reads needed for the admin screens. The Review flow performs both writes. |
| SharePoint writer | Read all four lists, create and update requests, update other employees' attendance. Verify item-level settings also permit this. |
| Maintainer | Authorised flow owner or co-owner. Do not make ordinary app users flow editors. |

- **Do I need a service account?** The writer can be your authorised work account. Long-term, arrange an IT-managed connection and backup maintainer. A co-owner does not automatically take over another person's credentials.
- **Is there a channel login?** The site address selects the destination. The SharePoint connection chooses the account doing the work.
- **Can employees still see rows outside the app?** Yes, where they have Read permission. Gallery filters do not secure request reasons. Check your organisation's privacy requirements before rollout. A setting that only shows items created by the user may hide new requests because the writer creates them.
- **How do I prevent direct edits?** Where permitted, use **List settings → Permissions for this list → Stop Inheriting Permissions** if still inherited. Keep owner and writer rights. Select the Members group → **Edit User Permissions** → clear Edit and select Read. Review other grants, sharing links and uniquely shared items. Check effective permissions with an ordinary account. Site membership on private and shared channels is managed through Teams. Consult the site owner if list controls are unavailable. See [Microsoft's list permissions instructions](https://support.microsoft.com/en-us/sharepoint/lists/sharepoint-sharing-and-permissions/customize-permissions-for-a-sharepoint-list-or-library).
- **When do I revoke old permissions?** Test with a restricted pilot user first. Coordinate the change with the new app release. Old direct Patch calls will fail once members lose write access. Before enabling live review, remove untrusted write paths and audit any pending requests created under the earlier permission model. The flow cannot prove the authorship of legacy rows.

## 3. Check or build the skeleton

**One skeleton is enough.** If your original exported WFO_Attendance_Template ZIP contains exactly the trigger and actions below, skip creation and use it twice. The finished ClearAttendance or SaveAttendance packages already contain other actions and cannot be reused as empty templates.

```text
Power Apps (V2)                 one required Text input named Payload
       │                        internal input key text
       ▼
Caller                          Office 365 Users → Get my profile (V2)
       │                        select id,userPrincipalName
       ▼
Site                            SharePoint → Send an HTTP request to SharePoint
                                GET _api/web?$select=Url
                                Accept = application/json;odata=nometadata
```

### Build a replacement only if the original is missing or incompatible

1. Sign in at [Power Automate](https://make.powerautomate.com) on the work laptop. Select the same environment as **WFO Tracker - Management**. Use a non-solution cloud flow for this legacy package route.
2. Select **Create → Instant cloud flow**. Name it `WFO_Requests_Template`. Choose **Power Apps (V2)** and select **Create**. A manually triggered flow has a different trigger.
3. Open the trigger. Select **Add an input → Text**. Change the input name on the left from Text to `Payload`. Leave it required. Do not add separate fields for date, ID, role or email.
4. Open the trigger's **Code view**. Under `inputs.schema.properties`, look for an entry like the example below. Property order and extra metadata can vary. The two inserts read `triggerBody()?['text']`. If your property is `text_1`, use a fresh trigger with a single input or change only this reference in the work-side insert for each flow.

```json
{
  "text": {
    "title": "Payload",
    "type": "string"
  }
}
```

5. Under the trigger select **+ → Add an action**. Search **Office 365 Users**. Select **Get my profile (V2)**. Rename its card exactly `Caller`. In **Advanced parameters → Select fields**, enter `id,userPrincipalName`. No employee address is supplied to this action.
6. Under Caller select **+ → Add an action → SharePoint → Send an HTTP request to SharePoint**. Rename this card exactly `Site`. Choose the SharePoint connector's action. Enter the values below.

| Site parameter | Value |
|---|---|
| Site Address | Management's SharePoint site root from section 2. Use Enter custom value if needed. |
| Method | GET |
| Uri | `_api/web?$select=Url` |
| Headers, first key | `Accept` |
| Headers, first value | `application/json;odata=nometadata` |
| Body | Empty |

7. Save. Open the flow details, then **Export → Package (.zip)**. Give the package an identifying name, leave the resources intact and export. If the Package option is missing, check flow ownership, whether the flow is in a solution, and tenant restrictions with your Power Platform admin. Seeing Import Package does not establish that you can export this flow.
8. Keep one untouched backup. The exported definition must have action keys `Caller` and `Site` directly under `properties.definition.actions`. A renamed card may have a different internal key. Check the exported keys. For a mismatch, correct the skeleton and re-export before proceeding.
9. Optional read-only test of the skeleton, if manual testing is offered: enter `{}` as Payload. Check **Caller → Outputs → Body** for id and userPrincipalName and **Site → Outputs → Body** for a direct Url field pointing to Management. If you see `d.Url`, check the Site Accept header. The inserted SharePoint actions deliberately use **verbose** for their own separate queries and expect `d` or `d.results`.

## 4. Prepare each package

Complete sections 4 and 5 once for Submit, then repeat from the **original ZIP** for Review. The two flows never share a definition.json. Use distinct working directories so you can roll back one independently.

| Pass | Local working directory | Source of the inserted actions | Number of SharePoint authentication matches | Name for the new ZIP and flow |
|---|---|---|---:|---|
| 1 | Submit | [WFO_SubmitRequest.insert.txt](WFO_SubmitRequest.insert.txt) | 5 | WFO_SubmitRequest |
| 2 | Review | [WFO_ReviewRequest.insert.txt](WFO_ReviewRequest.insert.txt) | 12 | WFO_ReviewRequest |

### 4.1 Locate the correct file

1. Right-click the untouched skeleton ZIP → **Extract All** into the chosen working directory. Use the extracted files.
2. Locate the flow's `definition.json`. A typical layout follows. Retain the exact directories and filenames in your export, including any extra files.

```text
Submit/                         ← work directory, outside the package
├── manifest.json               ← package manifest
└── Microsoft.Flow/
    └── flows/
        ├── manifest.json       ← keep this too, if present
        └── <flow-guid>/
            ├── definition.json ← only file to edit
            ├── connectionsMap.json
            └── apisMap.json
```

3. Open definition.json and a work-side copy of the chosen insert in **separate editor windows**. A file with one very long line is normal. Toggle word wrap as needed. Keep backups and the copied insert outside the directory you will compress.

### 4.2 Match the SharePoint connection and authentication

In definition.json search for `HttpRequest`. Confirm you are inside **Site → inputs**. Caller uses a different connector. Check the Site host.

| Property | Expected |
|---|---|
| operationId | `HttpRequest` |
| apiId | Ends with `/shared_sharepointonline` |
| connectionName | Usually `shared_sharepointonline`. Use the actual Site value if it has a suffix. |
| authentication | Copy the form used by the Site action as described below. |

If Site has a different connection name, replace the exact JSON pair `"connectionName":"shared_sharepointonline"` in the **insert only** with the Site pair. Leave the apiId unchanged. A completely different host layout, such as only connectionReferenceName, requires a compatible export or adaptation before import.

**Why do I see several authentication occurrences?** The top-level `$authentication` parameter declaration describes a parameter. It is separate from the authentication properties inside Caller and Site. Do not change the declaration or either original action.

1. In the insert only, press **Ctrl + H**. Use literal text mode, with regular expressions off. Find this exact string, including the quotes.

```text
"authentication":"@parameters('$authentication')"
```

2. If Site uses this exact same expression, leave the insert unchanged. If it uses a **Raw object**, copy the whole property from the real Site action. Start at the opening quote of `"authentication"` and stop after the matching closing brace of its object. Exclude any surrounding comma. The following is a diagram of its shape, **never a replacement value**.

```text
"authentication":{"value":"<complete original runtime expression>","type":"Raw"}
```

3. Preserve the full `@json(decodeBase64(...))` expression if present, with the original escaping. Do not decode it, add quotes around the entire object, substitute an empty string or copy anything from Caller. Use the exact original JSON if it contains additional properties. If the editor reformats multi-line replacement text incorrectly, use an approved local editor that supports multiline replacement. Never send that property outside your work device.
4. Replace all in the **insert window only**. For Raw format expect **5 changes in Submit** or **12 in Review**. Under Raw format, searching again for the original placeholder should yield zero. A different count means you should check the selected file and spacing before proceeding.
5. Confirm the first action is Mode with the literal input `Preview`. The last action is Respond. Its trailing comma is intentional.

### 4.3 Paste into the top-level actions object

1. In the exported definition search for `"actions"`. Locate the particular object whose **direct children** are Caller and Site. Check you are outside the trigger schema and outside the inputs of either connector.
2. Place the caret immediately after that object's opening `{`, before the first action name. Paste the entire modified insert exactly once. Do not select or delete Caller or Site. Do not type an extra comma or add another actions wrapper.
3. The abbreviated shapes below show the location only. Never paste the ellipses, vertical bar or labels.

```text
Before    "actions":{|"Caller":{...},"Site":{...}}
After     "actions":{"Mode":{...}, ... ,"Respond":{...},"Caller":{...},"Site":{...}}
```

4. Caller and Site can remain at the end of the text. The `runAfter` properties define the actual execution order. Check for one Mode, one Respond, one original Caller and one original Site action definition. References to those names appear more than once.
5. Save as UTF-8 with the unchanged name `definition.json`. If your editor offers JSON validation, validate **the combined definition only**. Make sure both manifests remain untouched.

### 4.4 Compress the contents

Go **inside** the extracted root. Select the root manifest, Microsoft.Flow and any other original top-level entries. Compress the selection to a new ZIP. Open that ZIP before importing. You must see the root manifest immediately. If you see a single Submit or Review directory, compress its contents again. Name the file `WFO_SubmitRequest.zip` or `WFO_ReviewRequest.zip`.

## 5. Import and configure connections

1. In **My flows → Import → Import Package (Legacy)** upload the new ZIP. Wait for **Review Package Content**. A successful upload means Power Automate read the package. Actual validation continues during import and execution.
2. **Why does it still say WFO_Attendance_Template?** The old package name comes from the unchanged manifest. Under **Import setup** in the flow row, select **Update** or its wrench. Choose **Create as new**, enter the exact name from the table in section 4, and save. Do this for both imports. Choosing Update can overwrite the original skeleton.
3. Under **Related Resources** open each **Select during import** link. Select an available work connection for SharePoint and one for Office 365 Users. Confirm the check mark and save each row. Your authorised work account can supply both at import. The channel's site address is configured in Site.
4. **Import disabled?** Reopen every resource with a warning. Confirm the new name, Create as new and all connection mappings. If still unavailable, verify your Environment Maker permissions and the tenant's legacy package policy. See [Microsoft's import instructions](https://learn.microsoft.com/en-us/power-automate/export-import-flow-non-solution).
5. Select **Import**. Open the newly created flow by its final name. If a second import is blocked as a duplicate, create and export another clean skeleton with the same three cards. Do not update your working flow to get around a collision.
6. In the imported flow details open **Run-only users → Edit → Connections used**. Apply these settings to **each flow separately** and save them.

| Connector | Run-only setting | What it establishes |
|---|---|---|
| Office 365 Users | **Provided by run-only user** | Caller returns the invoking employee or reviewer. |
| SharePoint | **Use this connection** with the authorised writer | The fixed connection performs list reads and controlled writes. |

**Critical check.** If Caller uses the writer's identity for everyone, an employee could be treated as an admin. If SharePoint uses the employee's connection, writes can fail after members get Read access. Test with two different accounts before enabling writes. Restrict flow editing to maintainers. Grant run-only access as needed for the app and keep Review restricted to reviewers where possible. The flow still checks the actual AppRole. See [Microsoft's connection guidance](https://learn.microsoft.com/en-us/power-automate/create-team-flows).

7. For **Submit only**, check **Power Apps (V2) → Settings → Concurrency control**. If supported and compatible with the trigger, set parallelism to **1** to serialise the duplicate check and creation in that flow. Enabling this can require recreating the trigger to undo it. It also queues simultaneous submissions. Check [Power Automate limits](https://learn.microsoft.com/en-us/power-automate/limits-and-config) before enabling it. Use only one live Submit flow. If unavailable, two simultaneous submissions can pass the same pending check. Strict prevention then needs an additional server-enforced design, such as a unique pending key with proper release on closure. This package does not add a column.
8. Open **Edit → Mode → Inputs** and verify `Preview` in both flows. Save and check **Flow checker**. If the only warning is that the flow is off, go back to **My flows → … → Turn on**. Turning the flow on enables triggering. Changing Mode to `Live` separately enables its writes.
9. Check the first cards. Submit should show Caller → Site → Mode → Start result → Login → Employees → Me → Active employee → Respond. Review adds **Init desk** between Start result and Login. Missing Mode or Respond usually means the original skeleton was imported instead of the edited package.

## 6. Test Submit

### Choose a day that will actually pass the checks

Use an active **Employee** account and an existing WFO_Attendance row for that same account. Choose today or tomorrow **in India**, with a different target status and no pending request for that date. Use authorised test records. If tomorrow is a weekend or holiday without a booking, use a different eligible date. If you cannot create a locked employee booking now, arrange a test booking in advance and let it reach the cutoff. An Admin running Submit will fail its role check.

For a Friday, 15 January 2027 booking, the lock starts Wednesday, 13 January at **06:00 IST**, equivalent to **00:30 UTC**. Before that moment use the normal Confirm button. From the cutoff through the end of Friday in India, Submit can request a change. On Saturday the day is in the past and submission is blocked. The rule uses calendar days. A different device timezone does not move the server cutoff. If the app uses local Today() in its visibility formula, compare that with India's date near midnight.

The flow checks the existing booking instead of rebuilding working days or checking holidays. It cannot create missing attendance. Approval later uses the stored request and current booking. The review flow does not reapply the employee submission window or automatically expire a pending request after the work date.

### Run a Preview test

1. Open **WFO_SubmitRequest → Edit → Test → Manually → Test**. If manual testing is unavailable for the Power Apps trigger, use the draft app in section 8 with the correct test identity. Testing as the flow owner exercises the owner's account.
2. Paste this **single JSON object** into Payload after substituting an eligible date and actual current status. Do not type outer quotes, a second Payload wrapper or escaped backslashes.

```json
{"date":"2027-01-15","current":"Remote","target":"Office","reason":"On-site workshop"}
```

| Field | Type | Source in Power Apps |
|---|---|---|
| date | String, yyyy-MM-dd | locBookDate formatted as a date only |
| current | String | locCurrentStatus, the current booking's choice value |
| target | String | ddRequestedStatus.Selected.Value |
| reason | Nonempty string | TrimEnds(txtRequestReason.Text) |

All four fields are required. Current and target must differ. No additional fields are allowed. Do not send an employee email, role, seat code, seat ID, request status or reviewer. The flow gets the actual employee from Caller and rechecks the booking.

3. Run the test. Open **My flows → WFO_SubmitRequest → Run history → latest run → Respond → Inputs → Body**. If needed choose **Show raw inputs**. Look for this result.

```json
{
  "success": false,
  "message": "Preview only. One pending request would be created. Attendance stays unchanged."
}
```

4. A green run and `success: false` can coexist. The run completed and deliberately skipped the write. Verify **Login** is the employee's UPN, **Employees → Outputs → Body → d → results** has exactly one row, **Me → Outputs** has the right ID and AppRole, and **New request → Outputs** has the intended employee, date and statuses. **Create request** must be skipped. Neither list should change.
5. Repeat with an unlocked date or a blank reason. Expect a validation message. A permission or identity mismatch must be resolved before Live.

### Create a test request for Review

If you already have a trusted Pending request, test Review in Preview first. Otherwise, after Submit passes under the proper identities, enable **only Submit** for the controlled test. Open **Edit → Mode → Inputs**, replace the literal `Preview` with `Live` without quotation marks, and save. Keep the flow turned on. Use the same eligible Payload once.

Expect `success: true` and `Request submitted. Awaiting admin review.` In Management's WFO_Requests confirm one new Pending row, blank ReviewedBy and ReviewedOn, and the matching booking Title. Note its **request ID** locally. Attendance must remain unchanged. Submitting the same booking again should return `A pending request already exists for this day.` No seat is reserved by Submit.

## 7. Test Review

Use an **active Admin** account for these tests. Keep WFO_ReviewRequest in Preview. Open the request row created above. For the same example, assume an ID of 42 and Title of EMP001_20270115. Replace the examples with **your actual values**. A previous request for that employee and date could have the same Title and a different ID.

| Payload property | Required value |
|---|---|
| id | Number from WFO_Requests.ID. Use 42, never "42", the seat number or the attendance ID. |
| decision | Exact command `Approve` or `Reject`. The stored results are Approved and Rejected. |
| key | Full request Title, including employee code and eight-digit date |
| current | CurrentStatus choice from that request |
| target | RequestedStatus choice from that request |

The last three fields describe what the admin saw when pressing the button. The flow retrieves the request by ID and compares them before proceeding. It reads the actual employee, work date and target from SharePoint. There is no seat, notes or reason field in the review payload.

### Approve in Preview

```json
{"id":42,"decision":"Approve","key":"EMP001_20270115","current":"Remote","target":"Office"}
```

Open **Respond → Inputs → Body**. If S-03 is the first available seat, expect the following.

```json
{"success":false,"message":"Preview only. Would assign S-03.","retry":false}
```

For Remote or Leave the expected message is `Preview only. Would approve and clear any seat.` When no eligible seat can be confirmed, expect `No confirmed free seat. Still pending. Retry later or reject.` with retry true. Check **Choose seat** and **Available** in the Office path. Preview skips Claim review, Save booking and Finish approval.

### Reject in Preview

You can reuse the same Pending row while both tests are in Preview.

```json
{"id":42,"decision":"Reject","key":"EMP001_20270115","current":"Remote","target":"Office"}
```

Expected message: `Preview only. The request would be rejected without changing attendance.` Both lists should remain unchanged. The **Approve → False** branch contains Live reject. The flow permits rejection of a stale but still pending request. It does not require a valid seat or a matching attendance row to reject.

### Test Live with two different pending records

1. Test a non-admin reviewer where possible. The flow must refuse the attempt or the user must be denied access to run the flow.
2. Change **WFO_ReviewRequest → Edit → Mode → Inputs** to `Live`, then save. This switch is independent of Submit. The app's Preview button can now make real changes.
3. Approve the first authorised request. Check the **same attendance ID** has the target status, correct seat and correct SeatDateKey. The request must be Approved with the caller's UPN and ReviewedOn populated. Check that original Notes and date keys remain unchanged.
4. Repeat the same decision. Expect the changed/already-reviewed message and no second write.
5. Create or select a second pending test request. Use the second row's ID, key, current and target to reject it. Check Rejected, ReviewedBy and ReviewedOn. Verify the attendance row and any prior seat remain exactly as before.

## 8. Connect the three buttons

### Add the flows

1. In [Power Apps](https://make.powerapps.com), open **WFO Tracker - Management → Edit**. Check the name so you avoid editing the original personal-list app. Use the same environment as the imported flows.
2. Save a copy of the current button formulas on the work laptop. Confirm the Data pane uses Management's WFO lists. These snippets assume the new WFO names.
3. Select **Power Automate** in the left navigation, under **…** if hidden. Choose **Add a flow** and add both flows from this environment. Confirm both appear under **In your app**. See [Microsoft's Power Automate pane guide](https://learn.microsoft.com/en-us/power-apps/maker/canvas-apps/working-with-flows).
4. In Tree view expand the screen and control. Select **OnSelect** in the property dropdown above the canvas. Click the formula bar, select its entire formula and replace it with the linked file's contents. Paste Power Fx directly, without Markdown fences, YAML or a leading equals sign. Keep one copy of each formula only.

| Exact control | Replacement | Result |
|---|---|---|
| scrCalendar → conRequestDialog → btnSubmitRequest | [Entire OnSelect](btnSubmitRequest.OnSelect.fx) | Calls WFO_SubmitRequest once. On success closes both dialogs and resets the controls. Keeps the form open on validation failure. |
| scrAdminRequests → galRequests → btnApproveRequest | [Entire OnSelect](btnApproveRequest.OnSelect.fx) | Calls WFO_ReviewRequest with Approve. Sets locNoSeatRequestId for a retryable response. |
| scrAdminRequests → galRequests → btnRejectRequest | [Entire OnSelect](btnRejectRequest.OnSelect.fx) | Calls WFO_ReviewRequest with Reject. Leaves attendance untouched. |

5. Check **App checker**. Both flows take **one** text argument via JSONFormat.Compact. Submit returns Boolean success and text message. Review also returns Boolean retry. If Studio suggests a different flow name, use its autocomplete identifier in the corresponding .Run call. If the schema changed after you added a flow, refresh it from the Power Automate pane. If needed, back up the formula, remove the flow from the draft app and add it again.
6. Leave Set Status, Confirm, Clear, the seat gallery, dashboards and existing navigation alone. The request dialog and history screen were created in Studio. Verify their control names and the properties below in the actual app.

### Check the existing request dialog

The button opening the dialog must set `locBookDate` to the selected date, `locRange` to false for a single day, and `locCurrentStatus` to the existing choice's **text** value. A lookup in the calendar's collection typically looks like this.

```powerfx
LookUp(colMyAtt, DayKey = Value(Text(locBookDate, "yyyymmdd"))).Status.Value
```

The Submit snippet expects `gMe.ID`, `gIsAdmin`, `BookingCutoff(locBookDate)`, `locShowRequest`, `locShowBooking`, classic `txtRequestReason.Text` and `ddRequestedStatus.Selected.Value`. It sets locSubmittingRequest while waiting. Keep your existing loading and validation rules. If the input is a modern control, verify its text output property in Studio before adjusting it.

**ddRequestedStatus → Items**

```powerfx
Filter(
    Choices(WFO_Requests.RequestedStatus),
    Value in ["Office", "Remote", "Leave"] && Value <> locCurrentStatus
)
```

### Check the Requests page

Keep working properties if already configured. For the shared admin/employee screen, the following are reference formulas. Both review buttons call `Select(btnRefreshRequests)` on this screen, so the refresh control must exist and be enabled.

**scrAdminRequests → OnVisible** — initialise the local flag before loading. Preserve any other existing setup.

```powerfx
UpdateContext({locProcessingRequest: false, locNoSeatRequestId: Blank()});
Select(btnRefreshRequests)
```

**btnRefreshRequests → OnSelect** — re-read results after a decision. Do not clear the retry ID here or Retry will disappear immediately.

```powerfx
Refresh(WFO_Requests);
If(
    gIsAdmin,
    Refresh(WFO_Attendance);
    ClearCollect(colPendingRequests, Filter(WFO_Requests, RequestStatus.Value = "Pending")),
    ClearCollect(colPendingRequests, Filter(WFO_Requests, EmployeeEmail = Lower(User().Email)))
)
```

**galRequests → Items**

```powerfx
Sort(colPendingRequests, Created, If(gIsAdmin, SortOrder.Ascending, SortOrder.Descending))
```

Despite its name, colPendingRequests includes the employee's **entire retrieved history** in employee mode. Check delegation warnings and the canvas row limit if the list becomes large. Filtering only Pending for employees would hide Approved and Rejected rows. An admin's queue intentionally removes reviewed rows.

| Control and property | Formula |
|---|---|
| Employee status label inside galRequests → Text | `ThisItem.RequestStatus.Value` |
| Employee status label → Visible | `!gIsAdmin` |
| Reason label → Text | `"Reason: " & PlainText(ThisItem.Reason)` |
| Approve and Reject → Visible | `gIsAdmin` |
| Approve and Reject → DisplayMode | `If(gIsAdmin && !locProcessingRequest, DisplayMode.Edit, DisplayMode.Disabled)` |
| btnApproveRequest → Text | `If(locNoSeatRequestId = ThisItem.ID, "Retry", "Approve")` |

The retry label belongs to the last retryable request on that screen. It can reset on navigation. The Pending status stays in SharePoint. Clicking Approve or Retry performs fresh checks.

**Why does the calendar still show the old status?** An admin's decision does not push changes into another employee's open app. Reopen the Requests page or click its refresh button. Return to the calendar to rerun its OnVisible. If it still shows old data, verify that the existing calendar reloads colMyAtt after refreshing WFO_Attendance. These reads can be used to diagnose the six-month collection if needed.

```powerfx
Refresh(WFO_Attendance);
ClearCollect(
    colMyAtt,
    Filter(
        WFO_Attendance,
        EmployeeEmail = gMyEmail &&
        DayKey >= Value(Text(DateAdd(Today(), -6, TimeUnit.Months), "yyyymmdd"))
    )
)
```

Keep the remaining calendar setup and the existing colTodayAtt refresh. Do not replace the whole calendar OnVisible with this excerpt. Verify EmployeeEmail matches gMyEmail, DayKey matches the selected day, and Status.Value holds the approved status.

## 9. Understand each decision

### Submit path

```text
Caller → Site → Mode → Start result → Login → Employees → Me
└─ Active employee → Admin → Request data → WorkDate → Reason → TodayIST
   └─ Eligible → Key → Attendance → Booking
      └─ Has booking → Matches booking → Pending → No pending
         └─ Request type → New request → Live submit → Create request
Respond
```

The flow finds exactly one active roster record keyed by the caller's lowercased login. It builds the booking Title from that roster row's EmployeeID and the date. It checks EmployeeId, EmployeeEmail, Title, DayKey, WorkDate and Status on the same attendance row. A single Pending request for this Title blocks a new one. A previously Approved or Rejected request does not. Submit creates a request with the **current** status from SharePoint. It never edits the booking.

### Review path

```text
Caller → Site → Mode → Start result → Init desk → Login → Employees → Me
└─ Active employee → Admin → Request data → Reviewer → Read request
   └─ Still pending → Approve
      ├─ False → Live reject → Rejection → Reject request → Rejected
      └─ True  → Roster → Employee → Key → Attendance → Booking → Unchanged
         ├─ Needs seat → Seats → Occupied → Taken ids / Taken keys → Free seats
         └─ Available → Can approve
            ├─ False → Warn
            └─ True  → Claim review → Read claim → Hold claim → Save booking
               ├─ Success → Reconcile → Approval → Finish approval → Approved
               └─ Failure → Known conflict → Release claim if safe
Respond
```

The review flow reads the current SharePoint record and checks the displayed request snapshot. Approval verifies the original booking against the roster. Rejection skips the booking and seat checks. The six transitions are shown below. In every approval, only Status, SeatId and SeatDateKey change on the existing attendance item.

| From | To | Result |
|---|---|---|
| Remote | Office | Assign first free active seat. |
| Leave | Office | Assign first free active seat. |
| Office | Remote | Release the seat and clear the lookup. |
| Office | Leave | Release the seat and clear the lookup. |
| Remote | Leave | Keep seat blank. |
| Leave | Remote | Keep seat blank. |

For Office, active seats are ordered by Title, then excluded if either the seat ID or seat/date key is already used on the requested DayKey. If S-01 is taken and S-02 is inactive, S-03 is next if free. For a seat with SharePoint ID 23 and Title S-03, the lookup stores 23 and the key is `S-03_20270115`. A booking on another day does not block that seat. For Remote or Leave, SeatId becomes null and the key is `NONE_EMP001_20270115`.

**What if the office is full?** Neither list changes. Retry after a seat becomes available, or reject normally. The flow also refuses to allocate when the seat or occupancy response contains a next-page link. Check the returned rows and indexes before treating this as actual capacity exhaustion.

**What if two admins decide the same request?** Each write uses the row's current [SharePoint ETag](https://learn.microsoft.com/en-us/sharepoint/dev/sp-add-ins/working-with-lists-and-list-items-with-rest), a version marker. Approval first sets ReviewedBy to the reviewer's login while the row is Pending and ReviewedOn is blank. This claims that version of the request. A competing reject or approval using the old version should fail. The flow reads the claim back and verifies it before changing attendance. Reject updates the pending request directly with its original ETag.

**What if different employees compete for one seat?** The availability check can return the same seat to both runs. The unique constraint on SeatDateKey protects the final write. For a 409, 412 or recognised duplicate-value code `-2130575169` on Save booking, the flow attempts to release its own claim. A successful release returns retry true. For an uncertain write or failed release, use section 11.

## 10. Troubleshoot the first failing action

1. Open **My flows → flow name → Run history → the run matching the test time**. Expand **Respond → Inputs → Body**. Use **Show raw inputs** when the summary only says Succeeded.
2. If Respond says `Could not confirm the operation. Refresh Requests and check run history.`, the default Start result survived. If Respond is skipped, inspect Caller and Site first. A red Active employee, Reviewer or Approve container may only indicate a failure inside its selected branch.
3. Expand the branch until you reach the **first failed individual action**. Read its error, input URI and response status locally. Grey skipped steps are normal on branches that did not execute.
4. If all actions are green, inspect the selected condition's False branch. A declined request is a valid execution. Check the response message rather than interpreting every false Boolean as a connection failure.

| Symptom | What to check or correct |
|---|---|
| I only see Status Succeeded on Me | Select that card in the completed run and expand Outputs or Show raw outputs. Compare Login with Me.EmployeeEmail. Check Employees → body → d → results first. `{}` in Me usually means no roster match. |
| Everyone appears as the owner | Turn off live use. Set Office 365 Users to Provided by run-only user. Check Caller under a second account. Never fix this by trusting an email from the app. |
| Could not verify one active employee | Check Caller.id, Login, Site.Url, exactly one roster result, Boolean IsActive true, a nonempty EmployeeID and a matching EmployeeEmail. An SMTP alias may differ from the UPN. Check for an inactive duplicate. |
| Employees → property Email does not exist | Both supplied inserts use EmployeeEmail in the select, filter and Active employee expression. An older package may still use Email. Verify all three references and exact casing. |
| Other 400 field/property error | Use the REST field URLs in section 2. For lookup fields verify EmployeeId and SeatId. Confirm ReviewedBy is text, that both review columns are optional and that source and destination lookup IDs were remapped. |
| Request data → expected integer but got string | Review requires the numeric request ID without quotes. Neither request flow accepts a seat parameter. The separate SaveAttendance flow takes the numeric seat item ID. |
| Request data → expected string but got null | Inspect trigger → Outputs → body → text. All request fields are mandatory. A missing choice, blank CurrentStatus or missing reason must be corrected in the form. Do not add a nullable notes property here. |
| Trigger input contains backslashes | The trigger history displays an escaped string inside its outer JSON. Power Fx serialises once. In the manual Payload field paste the plain object. Double encoding produces a string where Parse JSON expects an object. |
| Eligible is false | Check AppRole is Employee, the work date is today or later in India and the 06:00 cutoff has arrived. Choose two different allowed status values and supply a nonempty reason. |
| Has booking or Matches booking fails | Verify Title, EmployeeId, EmployeeEmail, DayKey, WorkDate and actual Status. A manually inserted row with the correct displayed date can still have a wrong key. Reopen the dialog after refreshing. |
| Request changed, already reviewed or under review | Confirm request ID, exact key, current and target. Inspect both review fields. If Pending with ReviewedBy populated, follow section 11. |
| Reviewer fails even after changing AppRole | Check the authenticated user's actual roster row and correct account. In Studio rerun App.OnStart for the UI role and reopen Requests. The flow loads the role independently on every execution. |
| Preview succeeded but a live write fails | Check writer permissions and connector binding. Confirm the REST data type, unique constraints, lookup targets and system-required fields. Preview did not execute the POST or MERGE. |
| HTTP 401, 403 or 404 | Verify connection sign-in, run-only settings, rights to items created by others, Site.Url, exact WFO list titles and requested item ID. Do not grant Edit to all employees to resolve a writer problem. |
| App shows success but old calendar or request history | Reload the relevant local collection. Check that the app still points to the same Management lists as Site. A direct flow test does not refresh a running app. |
| A timeout or generic connection error occurs | Inspect the actual rows and matching flow run before clicking again. A timed-out client does not prove the write failed. Avoid submitting a second copy. |

## 11. Recover an unfinished approval

**Two lists are saved separately.** A Pending row with ReviewedBy populated and ReviewedOn blank can mean a review is still running. Wait for the run to finish. Do not reject, clear the hold or repeat the decision until the outcome is known.

Use the request **ID** to find the exact review and **Title** to find the corresponding attendance row. Confirm the employee, date, target, actual Status, Seat and SeatDateKey. Check Claim review, Read claim, Save booking, Finish approval and, if executed, Release claim. Inspect version history if enabled.

| Evidence | Authorised admin response |
|---|---|
| Finish approval succeeded and the correct row is Approved | Refresh the app. No manual write is needed. |
| Save booking succeeded but Finish approval failed, and the row is still Pending | Confirm the change came from this run. Complete RequestStatus = Approved, ReviewedBy = actual reviewer login and ReviewedOn = actual decision time on that same request. Do not apply the booking again. |
| Save booking definitively failed, the original booking is unchanged and Release claim succeeded | Verify both review fields are blank. Refresh and retry if appropriate. |
| No booking write occurred, but a failed run left its hold behind | Confirm there is no active run or later decision. An authorised administrator can clear ReviewedBy and ReviewedOn on the still-Pending request, then refresh and retry. |
| Conflicting versions, a timeout, unexpected seat or uncertain authorship | Preserve the hold. Ask the list owner to reconcile run and version history before deciding. Never blindly roll back a later employee update. |

## 12. Publish and hand over

Use two test identities. Validate each result in SharePoint before relying on the screen alone.

- [ ] Submit as a read-only employee. Confirm the writer creates one Pending row with the employee's lookup and email.
- [ ] Repeat for the same day. Confirm the duplicate guard. Test an unlocked date, yesterday, missing reason and unchanged status.
- [ ] Verify the employee cannot approve by invoking Review. Verify Caller differs from the writer when appropriate.
- [ ] Approve a Remote or Leave request for Office. Verify first available seat, keys, existing attendance ID, final review fields and employee history.
- [ ] Check a full-office case and retry after freeing a seat. Check Office to Leave or Remote actually releases the seat.
- [ ] Reject a separate request. Verify no attendance modifications. Verify a second decision on a closed request is refused.
- [ ] Check the employee's calendar after reopening, the admin queue and app checker. Confirm the three replacement buttons have no direct SharePoint writes.
- [ ] Keep role and request data protected from direct employee edits. Confirm the writer can still operate after applying permissions. Review who can read reasons.
- [ ] Save and publish the Management copy. Verify the Teams tab points to that app. Share the app, its required reads and run-only permissions with intended users.
- [ ] Record the two flow owners, writer connection, support contact and last tested version in the approved work location. Review connection ownership before the writer's account is disabled.

**Rollback.** If a live test exposes an incorrect write, stop new runs, inspect active runs and reconcile the affected rows. Return Mode to Preview before retesting. Restore earlier button formulas only if their permissions and operating model remain appropriate. Reverting a formula or reimporting a package cannot undo completed list writes.
