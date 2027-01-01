function Get-YnabScheduledTransaction {
    <#
    .SYNOPSIS
        Gets the scheduled transactions in a YNAB plan.
    .DESCRIPTION
        Without -ScheduledTransactionId, returns every scheduled transaction in the plan from
        GET /plans/{plan_id}/scheduled_transactions. With -ScheduledTransactionId, returns that one from
        GET /plans/{plan_id}/scheduled_transactions/{scheduled_transaction_id}. Objects keep YNAB's property names, and
        amounts, including those of split scheduled transactions in subtransactions, are converted from milliunits to
        decimal currency units. date_first and date_next are yyyy-MM-dd strings, and frequency is YNAB's string, such as
        monthly or never. Deleted scheduled transactions are left out.

        Results are cached for the PowerShell session, in memory only, when -PlanId is a plan ID rather than last-used
        or default. Every call still sends one request, asking YNAB only for changes. A single scheduled transaction is
        never cached. Clear-YnabCache forces a full download.

        Requires a session started with Connect-Ynab. Sends one request per plan.
    .PARAMETER PlanId
        Plan ID (a UUID), or last-used (the default), or default when default plan selection is enabled. Any other
        value is rejected before a request is sent. Binds from the plan_id property of piped plan objects.
    .PARAMETER ScheduledTransactionId
        ID of the one scheduled transaction to return.
    .INPUTS
        System.Management.Automation.PSCustomObject. Plan objects from Get-YnabPlanList, bound by plan_id.
    .OUTPUTS
        System.Management.Automation.PSCustomObject.
    .EXAMPLE
        PS C:\> Get-YnabScheduledTransaction | Where-Object -FilterScript { [System.DateTime] $_.date_next -le (Get-Date).AddDays(14) }
        Lists the scheduled transactions in the last-used plan that are next due within two weeks.
    .EXAMPLE
        PS C:\> Get-YnabScheduledTransaction -ScheduledTransactionId '5c4b3a29-1807-4f6e-9d8c-7b6a5f4e3d2c'
        Gets one scheduled transaction from the last-used plan.
    .EXAMPLE
        PS C:\> Get-YnabPlanList | Where-Object -Property name -EQ 'Household' | Get-YnabScheduledTransaction
        Lists the scheduled transactions in the plan named Household. The plan binds to -PlanId from its plan_id property.
    .NOTES
        Status: Beta
        https://api.ynab.com/v1#/Scheduled%20Transactions/getScheduledTransactions
    #>
    [CmdletBinding(DefaultParameterSetName = '_list')]
    [OutputType([System.Management.Automation.PSCustomObject])]
    Param(
        [Parameter(ValueFromPipelineByPropertyName, HelpMessage = 'Plan ID (UUID), last-used or default')]
        [Alias('plan_id')]
        [ValidatePattern('^(last-used|default|[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})$', ErrorMessage = 'Plan ID [{0}] must be a UUID such as 0b5e3c1a-7d2f-4e6b-9a8c-1f2e3d4c5b6a, last-used or default.')]
        [System.String] $PlanId = 'last-used',

        [Parameter(Mandatory, ParameterSetName = '_id', HelpMessage = 'ID of the scheduled transaction to return')]
        [ValidateNotNullOrEmpty()]
        [System.String] $ScheduledTransactionId
    )
    Begin {
        Write-Verbose -Message ('Starting {0}' -f $MyInvocation.MyCommand)
    }
    Process {
        $scheduledPath = '/plans/{0}/scheduled_transactions' -f [System.Uri]::EscapeDataString($PlanId)
        if ($PSCmdlet.ParameterSetName -eq '_id') {
            $response = Invoke-YnabRequest -Path ('{0}/{1}' -f $scheduledPath, [System.Uri]::EscapeDataString($ScheduledTransactionId))
            ConvertFrom-YnabData -InputObject $response.scheduled_transaction
        }
        else {
            $response = Invoke-YnabCachedRequest -PlanId $PlanId -Path $scheduledPath
            foreach ($scheduledTransaction in $response.scheduled_transactions) {
                ConvertFrom-YnabData -InputObject $scheduledTransaction
            }
        }
    }
}
