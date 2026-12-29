// scrCalendar > conRequestDialog > btnSubmitRequest > OnSelect
If(
    !locSubmittingRequest,
    With(
        {
            targetStatus: ddRequestedStatus.Selected.Value,
            reasonText: TrimEnds(txtRequestReason.Text)
        },
        If(
            gIsAdmin || IsBlank(gMe.ID) || locRange || IsBlank(locBookDate),
            Notify("Select one employee booking.", NotificationType.Warning),
            Now() < BookingCutoff(locBookDate),
            Notify("This date is still editable. Use Set status.", NotificationType.Information),
            IsBlank(locCurrentStatus) ||
                !(targetStatus in ["Office", "Remote", "Leave"]) ||
                targetStatus = locCurrentStatus,
            Notify("Choose a different status.", NotificationType.Warning),
            IsBlank(reasonText),
            Notify("Enter a reason for your request.", NotificationType.Warning),
            UpdateContext({locSubmittingRequest: true});
            IfError(
                With(
                    {
                        result: WFO_SubmitRequest.Run(
                            JSON(
                                {
                                    date: Text(locBookDate, "[$-en-US]yyyy-mm-dd"),
                                    current: locCurrentStatus,
                                    target: targetStatus,
                                    reason: reasonText
                                },
                                JSONFormat.Compact
                            )
                        )
                    },
                    If(
                        result.success,
                        UpdateContext({locShowRequest: false, locShowBooking: false});
                        Reset(ddRequestedStatus);
                        Reset(txtRequestReason);
                        Notify(result.message, NotificationType.Success),
                        Notify(result.message, NotificationType.Warning)
                    )
                ),
                Notify("Submission unconfirmed. Check Requests before retrying. " & FirstError.Message, NotificationType.Error)
            );
            UpdateContext({locSubmittingRequest: false});
            Refresh(WFO_Requests)
        )
    )
)
