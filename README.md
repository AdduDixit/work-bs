# WFO attendance flows for Power Apps

Use **one** work-side skeleton and two copies of its exported legacy package. These files are insertions into `definition.json`. They are not import packages on their own. No PowerShell, CLI or code execution on the work laptop is required. Microsoft documents [package import](https://learn.microsoft.com/en-us/power-automate/export-import-flow-non-solution), but manually editing the package is an experimental shortcut. Test Clear first. Keep your original export and published app untouched.

Transfer only the generic insert and Power Fx text files using a method approved by your employer. Keep the actual ZIP, connection references, employee information and flow history on the work computer. Use a local text editor for the ZIP contents.

## 1. Create the skeleton once on your work laptop

1. In the app's Power Automate environment choose **Create → Instant cloud flow → Power Apps (V2)**. Name it `WFO_Attendance_Template`. Use a normal non-solution flow if available.
2. On the trigger, add exactly **one required Text input**, named `Payload`. In Code view, check that the property under `inputs.schema.properties` is named `text` with title `Payload`. The two supplied Power Fx formulas each pass one JSON string. They replace the earlier five-argument Save example.
3. Add **Office 365 Users → Get my profile (V2)** and rename the action exactly `Caller`. For Select fields use `id,userPrincipalName`.
4. Add **SharePoint → Send an HTTP request to SharePoint**, rename it exactly `Site`, and set the site to the Management **site root**. Use GET, Uri `_api/web?$select=Url`, header `Accept` = `application/json;odata=nometadata`, no body. This retrieves only the configured site address. Keep this action directly after Caller.
5. Save. In the flow details open **Run-only users → Edit**. Set Office 365 Users to **Provided by run-only user**. Set SharePoint to **Use this connection** with your authorised writer account. Check these again after each import. Do not share a flow configured to identify all callers as the owner.
6. On the flow details page choose **Export → Package (.zip)**. If you can import but cannot export a non-solution package, this method needs an export-capable environment. Keep an unchanged backup of the ZIP.

## 2. Insert Clear first

1. Extract a **copy** of the ZIP into a fresh folder using Windows **Extract All**. Open the file `Microsoft.Flow/flows/<flow-id>/definition.json` in a plain-text editor. The ID is unique to your export. Leave the manifest and all mapping files as they are.
2. Check that `properties.definition.actions` contains the two action keys `Caller` and `Site`. In the Site action verify `operationId` is `HttpRequest`, the host uses `connectionName` and its value is `shared_sharepointonline`, and authentication uses `@parameters('$authentication')`. If the connection name has a suffix, replace **only** the exact pair `"connectionName":"shared_sharepointonline"` in a local copy of the insert with the matching pair from Site. Leave the API ID unchanged. If the export uses a different host or authentication structure, stop here. The insertion assumes this legacy format.
3. Find the opening brace of the **actions object** containing Caller and Site. Put the cursor immediately **after** that brace and **before** the first existing action name. Paste the whole contents of [WFO_ClearAttendance.insert.txt](WFO_ClearAttendance.insert.txt) as plain text. The final comma is intentional. Do not paste into the trigger, Code view or an individual action. Do not replace the original actions. The order of execution is defined by `runAfter`.

Before, shown schematically with the action bodies omitted

```text
"actions":{"Caller":{...},"Site":{...}}
```

After, shown schematically

```text
"actions":{"Mode":{...},"Start_result":{...}, ... ,"Respond":{...},"Caller":{...},"Site":{...}}
```

4. Save as UTF-8, keeping the exact filename `definition.json`. From **inside** the extracted root folder select all original contents, including `manifest.json` and `Microsoft.Flow`, and compress those into a new ZIP. Open the ZIP and verify that the manifest is at the root, with no extra parent directory.
5. In **My flows → Import → Import Package (Legacy)** upload the new ZIP. Configure the flow as **Create as new**, named `WFO_ClearAttendance`. Map both connectors to your approved work connections. Avoid **Update**. Check the import review before confirming.
6. Open the imported flow. Check **Caller → Site → Mode → Start_result** and the final **Respond** action. Confirm that Mode is the literal `Preview`. Check flow validation and run-only settings again. If import fails, keep your original package. A generic error code, the stage and the affected action name are enough for troubleshooting. Never send the original package, authentication values or company URLs.

## 3. Test in Preview

Use the flow test pane if available, or connect the flow to a draft copy of the app as described below. In a flow test, paste a JSON object as plain text into Payload. Substitute actual test dates. The examples are illustrative.

Clear expects an existing, editable booking for the caller.

```json
{"date":"2027-01-15"}
```

Expect `Preview only. One matching record would be deleted.` for an eligible row. The delete is skipped. An absent row returns success with a no-entry message. A locked employee booking must be refused. Admins retain the existing personal lock override.

Check run history with a second employee account before enabling Live. Caller must show that employee's ID and UPN, Site must return the Management URL directly under its body, and the Employees response must contain exactly one matching active row. Check that the app user's account has read-only access to employee roles and settings. The writer needs read permission on the reference lists and permission to create, edit and delete other employees' attendance entries. The writer must be able to read all relevant bookings. Restrict flow edit access and access to its run history.

## 4. Repeat for Save

Use a **fresh copy of the original skeleton export**, repeat section 2 with [WFO_SaveAttendance.insert.txt](WFO_SaveAttendance.insert.txt), and choose **Create as new** under `WFO_SaveAttendance`. Never combine both inserts in one file. If your tenant blocks a second import from the same source, make another copy of the skeleton in Power Automate and export that copy instead.

Save example

```json
{"start":"2027-01-11","end":"2027-01-15","status":"Remote","seat":0,"notes":""}
```

For Office, supply the actual integer ID from WFO_Seats. For a single day use identical start and end dates. Preview should return the number of eligible days without writing. A preview response normally reports success as false so the app leaves the dialog open. Verify the returned working days against holidays, the 48-hour cutoff and the booking window. Check an occupied seat and an inactive seat. Check a two-day range containing one locked working day. No date in that range should be saved.

## 5. Wire up the draft app

1. In Power Apps Studio add both imported flows from **Power Automate → Add flow**. Use the names suggested by Studio if they differ from the names above. The outputs must appear as `success` (Boolean) and `message` (Text).
2. Replace **scrCalendar → btnClearStatus → OnSelect** with [btnClearStatus.OnSelect.fx](btnClearStatus.OnSelect.fx).
3. In **scrCalendar → btnConfirm → OnSelect**, find `Clear(colSaveErrors);` just before the attendance-writing ForAll. Replace from there through the old success/error notification block, stopping **immediately before** the following `ClearCollect(colMyAtt, ...)`. Use [btnConfirm.save-block.fx](btnConfirm.save-block.fx). Keep the existing endDate, checks and all three collection refreshes. Check that this control no longer contains a direct attendance Patch.
4. Keep Mode at Preview for the first tests. No other flow or screen is changed by these snippets. After verifying identity, permissions, schema and the tested dates, change **only** the Compose action named Mode from `Preview` to `Live` separately in each imported flow, save and test with authorised test records. Mode is a flow configuration setting, never an input from the app. Do not publish until the checks pass.
5. Confirm create, update, seat release and deletion on test data. Test as an employee with SharePoint read-only access and compare the results in Management's WFO_Attendance. Validate the calendar after reopening it. Keep the old app until the new one is verified. These two flows do not change request submission or admin approvals. Account for any other published app that still uses direct writes before reducing its users' permissions.

## Assumptions and safeguards

- **Only WFO_Attendance receives writes.** Reads for screens stay in Power Apps. The flows read reference data for validation. Direct SharePoint read access still allows employees to view the permitted records outside the app. The trigger accepts no employee ID, role, list name or write URL from the client.
- REST uses actual **internal** field names, not SharePoint display labels. The expected names are WFO_Employees (EmployeeID, Email, IsActive, AppRole), WFO_Settings (Title, SettingValue), WFO_Holidays (HolidayDate), WFO_Seats (Title, IsActive), WFO_Attendance (Title, Employee, EmployeeEmail, WorkDate, DayKey, MonthKey, WeekKey, Status, Seat, SeatDateKey, Notes). Employee and Seat are single lookups, so the REST writes use EmployeeId and SeatId. Check internal names in the list settings column URL, especially SettingValue. Role and Status are single choices. The employee Email must match the authenticated UPN. Keep employee IDs stable and unique. Validate that no employee can edit their own AppRole or another employee's login.
- Verify **Enforce unique values** on attendance Title and SeatDateKey before enabling writes. The flow uses the existing identifier format, validates other bookings and requires an item ETag to update or delete. A concurrent change can still cause a conflict. SharePoint remains the final guard against double booking. The flow assumes the existing keys and lookups are consistent.
- The reference setting BookingWindowDays must exist with a nonnegative numeric value. The flow rejects selections spanning more days than the configured window and dates beyond that window. It treats today and holidays as India dates. Verify date-only columns with the actual site regional settings. Standard employees lock at 00:30 UTC two days before a work date. Admin bypass comes from WFO_Employees. Run-only access and both connection settings are essential. Test using a caller who is not the connection owner.
- A range is checked before saving and each day is checked again for the cutoff. Saves are sequential, not atomic. Partial failures list the unconfirmed dates. If the flow times out, verify actual rows before trying again. [Power Automate limits](https://learn.microsoft.com/en-us/power-automate/limits-and-config) apply. The flow refuses paginated holiday or attendance results instead of assuming the first page is complete. Very large lists may need indexed filters. A success response from the flow and the result of an individual write are distinct.
- The inserts assume the legacy SharePoint HttpRequest action, an OData verbose response for generated reads, and the standard Power Apps (V2) text input key `text`. The preparatory Site action uses **nometadata**. A missing response, a red action or a connection prompt needs investigation before Live. There is no separate service account requirement. A personal writer connection remains dependent on its owner.
