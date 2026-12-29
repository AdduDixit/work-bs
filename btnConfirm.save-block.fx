// scrCalendar > btnConfirm > OnSelect (replace only the save block)
// Keep the surrounding With and If, including the existing checks and endDate.
// Keep the three ClearCollect calls immediately after this block.
IfError(
    With(
        {
            result: WFO_SaveAttendance.Run(
                JSON(
                    {
                        start: Text(locBookDate, "[$-en-US]yyyy-mm-dd"),
                        'end': Text(endDate, "[$-en-US]yyyy-mm-dd"),
                        status: locBookStatus,
                        seat: If(locBookStatus = "Office", Coalesce(locBookSeat.ID, 0), 0),
                        notes: Coalesce(txtNote.Text, "")
                    },
                    JSONFormat.Compact
                )
            )
        },
        If(
            result.success,
            UpdateContext({locShowBooking: false});
            Notify(result.message, NotificationType.Success),
            Notify(result.message, NotificationType.Warning)
        )
    ),
    Notify("Save unconfirmed. Refresh before retrying. " & FirstError.Message, NotificationType.Error)
);
Refresh(WFO_Attendance);
