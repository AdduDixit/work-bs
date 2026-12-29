// scrAdminRequests > galRequests > btnApproveRequest > OnSelect
If(
    !gIsAdmin,
    Notify("Only an admin can review requests.", NotificationType.Error),
    !locProcessingRequest,
    With(
        {
            requestId: ThisItem.ID,
            bookingKey: ThisItem.Title,
            oldStatus: ThisItem.CurrentStatus.Value,
            targetStatus: ThisItem.RequestedStatus.Value
        },
        UpdateContext({locProcessingRequest: true, locNoSeatRequestId: Blank()});
        IfError(
            With(
                {
                    result: WFO_ReviewRequest.Run(
                        JSON(
                            {
                                id: requestId,
                                decision: "Approve",
                                key: bookingKey,
                                current: oldStatus,
                                target: targetStatus
                            },
                            JSONFormat.Compact
                        )
                    )
                },
                If(
                    result.success,
                    Notify(result.message, NotificationType.Success),
                    result.retry,
                    UpdateContext({locNoSeatRequestId: requestId});
                    Notify(result.message, NotificationType.Warning),
                    Notify(result.message, NotificationType.Warning, 0)
                )
            ),
            Notify(
                "Review of request #" & requestId & " unconfirmed. Check Requests and attendance. " & FirstError.Message,
                NotificationType.Error,
                0
            )
        );
        UpdateContext({locProcessingRequest: false});
        Select(btnRefreshRequests)
    )
)
