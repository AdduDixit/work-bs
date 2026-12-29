// scrCalendar > btnClearStatus > OnSelect (entire property)
If(
    IsBlank(locBookDate) || locRange,
    Notify("Select one day to clear.", NotificationType.Warning),
    !gIsAdmin && Now() >= BookingCutoff(locBookDate),
    Notify(BookingLockMessage(locBookDate), NotificationType.Warning),
    IfError(
        With(
            {
                result: WFO_ClearAttendance.Run(
                    JSON(
                        {date: Text(locBookDate, "[$-en-US]yyyy-mm-dd")},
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
        Notify("Clear unconfirmed. Refresh before retrying. " & FirstError.Message, NotificationType.Error)
    );
    Refresh(WFO_Attendance);
    ClearCollect(
        colMyAtt,
        Filter(
            WFO_Attendance,
            EmployeeEmail = gMyEmail &&
            DayKey >= Value(Text(DateAdd(Today(), -6, TimeUnit.Months), "yyyymmdd"))
        )
    );
    ClearCollect(colTodayAtt, Filter(WFO_Attendance, DayKey = gTodayKey));
    ClearCollect(colRangeAtt, Filter(WFO_Attendance, DayKey = Value(Text(locBookDate, "yyyymmdd"))))
)
