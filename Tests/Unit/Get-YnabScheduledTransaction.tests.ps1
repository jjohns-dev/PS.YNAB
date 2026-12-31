BeforeDiscovery {
    if (-not $env:BHProjectName) {
        $env:BHProjectName = 'PS.YNAB'
        $env:BHPSModuleManifest = Join-Path -Path $PSScriptRoot -ChildPath '..', '..', 'PS.YNAB.psd1'
    }
    if (-not (Get-Module -Name $env:BHProjectName)) {
        Import-Module -Name $env:BHPSModuleManifest -ErrorAction Stop -Force
    }
}

Describe -Name 'Get-YnabScheduledTransaction' -Fixture {
    BeforeAll {
        $script:planOne = '11111111-1111-4111-8111-111111111111'
        $script:planTwo = '22222222-2222-4222-8222-222222222222'
        $script:cachePlan = '44444444-4444-4444-8444-444444444444'
        $script:scheduledId = 'dddddddd-0000-4000-8000-000000000001'

        $script:listJson = '{
            "scheduled_transactions": [
                { "id": "st-1", "date_first": "2026-01-01", "date_next": "2027-01-01", "frequency": "monthly", "amount": -1500000,
                  "amount_formatted": "-$1,500.00", "amount_currency": -1500.0, "account_name": "Checking", "payee_name": "Landlord",
                  "category_name": "Rent", "deleted": false, "subtransactions": [] },
                { "id": "st-2", "date_first": "2026-02-15", "date_next": "2027-01-15", "frequency": "every4Weeks", "amount": -60000,
                  "category_name": "Split", "deleted": false,
                  "subtransactions": [
                    { "id": "ss-1", "scheduled_transaction_id": "st-2", "amount": -40000, "amount_formatted": "-$40.00", "amount_currency": -40.0, "deleted": false },
                    { "id": "ss-2", "scheduled_transaction_id": "st-2", "amount": -20000, "deleted": true }
                  ] },
                { "id": "st-3", "date_next": "2027-02-01", "frequency": "never", "amount": -1000, "deleted": true, "subtransactions": [] }
            ],
            "server_knowledge": 500
        }'
        $script:singleJson = '{ "scheduled_transaction": { "id": "dddddddd-0000-4000-8000-000000000001", "date_next": "2027-01-01", "amount": -45000, "amount_currency": -45.0, "deleted": false, "subtransactions": [] } }'
    }
    BeforeEach {
        Clear-YnabCache
        $listResponse = $script:listJson
        $singleResponse = $script:singleJson
        Mock -CommandName Invoke-YnabRequest -ModuleName $env:BHProjectName -MockWith {
            $listResponse | ConvertFrom-Json
        }.GetNewClosure()
        Mock -CommandName Invoke-YnabRequest -ModuleName $env:BHProjectName -ParameterFilter { $Path -like '*/scheduled_transactions/*' } -MockWith {
            $singleResponse | ConvertFrom-Json
        }.GetNewClosure()
    }
    AfterAll {
        Clear-YnabCache
    }
    Context -Name 'listing scheduled transactions' -Fixture {
        It -Name 'sends one request to the last-used plan by default' -Test {
            Get-YnabScheduledTransaction | Out-Null
            Should -Invoke -CommandName Invoke-YnabRequest -ModuleName $env:BHProjectName -ParameterFilter { $Path -eq '/plans/last-used/scheduled_transactions' } -Times 1 -Exactly -Scope It
            Should -Invoke -CommandName Invoke-YnabRequest -ModuleName $env:BHProjectName -Times 1 -Exactly -Scope It
        }
        It -Name 'returns one object each, leaving out deleted ones' -Test {
            $result = @(Get-YnabScheduledTransaction)
            $result.id | Should -Be @('st-1', 'st-2')
        }
        It -Name 'converts the amount and drops its *_currency copy' -Test {
            $rent = @(Get-YnabScheduledTransaction)[0]
            $rent.amount | Should -BeOfType ([System.Decimal])
            $rent.amount | Should -Be (-1500d)
            $rent.amount_formatted | Should -Be '-$1,500.00'
            $rent.PSObject.Properties.Name | Should -Not -Contain 'amount_currency'
        }
        It -Name 'converts subtransaction amounts and leaves out deleted ones, keeping an array' -Test {
            $split = @(Get-YnabScheduledTransaction)[1]
            $split.subtransactions -is [System.Array] | Should -BeTrue
            $split.subtransactions | Should -HaveCount 1
            $split.subtransactions[0].amount | Should -Be (-40d)
            $split.subtransactions[0].PSObject.Properties.Name | Should -Not -Contain 'amount_currency'
        }
        It -Name 'keeps the dates and frequency as YNAB''s strings' -Test {
            $split = @(Get-YnabScheduledTransaction)[1]
            $split.date_first | Should -BeOfType ([System.String])
            $split.date_first | Should -Be '2026-02-15'
            $split.date_next | Should -Be '2027-01-15'
            $split.frequency | Should -Be 'every4Weeks'
        }
    }
    Context -Name 'getting one scheduled transaction' -Fixture {
        It -Name 'sends one request to the single-item endpoint' -Test {
            Get-YnabScheduledTransaction -ScheduledTransactionId $script:scheduledId | Out-Null
            $expectedPath = '/plans/last-used/scheduled_transactions/{0}' -f $script:scheduledId
            Should -Invoke -CommandName Invoke-YnabRequest -ModuleName $env:BHProjectName -ParameterFilter { $Path -eq $expectedPath } -Times 1 -Exactly -Scope It
        }
        It -Name 'returns it with its amount converted' -Test {
            $result = @(Get-YnabScheduledTransaction -ScheduledTransactionId $script:scheduledId)
            $result | Should -HaveCount 1
            $result[0].amount | Should -Be (-45d)
        }
        It -Name 'escapes the ID in the path' -Test {
            Get-YnabScheduledTransaction -ScheduledTransactionId 'x/y' | Out-Null
            Should -Invoke -CommandName Invoke-YnabRequest -ModuleName $env:BHProjectName -ParameterFilter { $Path -eq '/plans/last-used/scheduled_transactions/x%2Fy' } -Times 1 -Exactly -Scope It
        }
    }
    Context -Name 'session cache' -Fixture {
        It -Name 'asks only for changes on a second call with a plan ID' -Test {
            1..2 | ForEach-Object -Process { Get-YnabScheduledTransaction -PlanId $script:cachePlan | Out-Null }
            Should -Invoke -CommandName Invoke-YnabRequest -ModuleName $env:BHProjectName -ParameterFilter { $Query -and $Query.Contains('last_knowledge_of_server') } -Times 1 -Exactly -Scope It
            Should -Invoke -CommandName Invoke-YnabRequest -ModuleName $env:BHProjectName -Times 2 -Exactly -Scope It
        }
        It -Name 'does not cache a call with last-used' -Test {
            1..2 | ForEach-Object -Process { Get-YnabScheduledTransaction | Out-Null }
            Should -Invoke -CommandName Invoke-YnabRequest -ModuleName $env:BHProjectName -ParameterFilter { $Query -and $Query.Contains('last_knowledge_of_server') } -Times 0 -Exactly -Scope It
        }
        It -Name 'never caches a single-item call' -Test {
            1..2 | ForEach-Object -Process { Get-YnabScheduledTransaction -ScheduledTransactionId $script:scheduledId -PlanId $script:cachePlan | Out-Null }
            Should -Invoke -CommandName Invoke-YnabRequest -ModuleName $env:BHProjectName -ParameterFilter { $Query -and $Query.Contains('last_knowledge_of_server') } -Times 0 -Exactly -Scope It
            @(InModuleScope -ModuleName $env:BHProjectName -ScriptBlock { $script:YnabCache.Keys }) | Should -HaveCount 0
        }
    }
    Context -Name 'parameter validation' -Fixture {
        It -Name 'rejects an empty ID before sending a request' -Test {
            { Get-YnabScheduledTransaction -ScheduledTransactionId '' } | Should -Throw
            Should -Invoke -CommandName Invoke-YnabRequest -ModuleName $env:BHProjectName -Times 0 -Exactly -Scope It
        }
        It -Name 'rejects a malformed plan ID before sending a request' -Test {
            $err = $null
            try {
                Get-YnabScheduledTransaction -PlanId 'Household'
            }
            catch {
                $err = $PSItem
            }
            $err.FullyQualifiedErrorId | Should -BeLike 'ParameterArgumentValidationError*'
            Should -Invoke -CommandName Invoke-YnabRequest -ModuleName $env:BHProjectName -Times 0 -Exactly -Scope It
        }
    }
    Context -Name 'pipeline input' -Fixture {
        It -Name 'lists each piped plan, one request each' -Test {
            @(
                [PSCustomObject] @{ id = $script:planOne; plan_id = $script:planOne }
                [PSCustomObject] @{ id = $script:planTwo; plan_id = $script:planTwo }
            ) | Get-YnabScheduledTransaction | Out-Null
            $firstPath = '/plans/{0}/scheduled_transactions' -f $script:planOne
            $secondPath = '/plans/{0}/scheduled_transactions' -f $script:planTwo
            Should -Invoke -CommandName Invoke-YnabRequest -ModuleName $env:BHProjectName -ParameterFilter { $Path -eq $firstPath } -Times 1 -Exactly -Scope It
            Should -Invoke -CommandName Invoke-YnabRequest -ModuleName $env:BHProjectName -ParameterFilter { $Path -eq $secondPath } -Times 1 -Exactly -Scope It
        }
    }
    Context -Name 'error handling' -Fixture {
        It -Name 'lets the request error surface unchanged' -Test {
            Mock -CommandName Invoke-YnabRequest -ModuleName $env:BHProjectName -ParameterFilter { $Path -like '*/scheduled_transactions/*' } -MockWith {
                Write-Error -Message 'YNAB API error 404 resource_not_found (404.2): Resource not found' -ErrorId 'YnabApi.resource_not_found' -ErrorAction Stop
            }
            $err = $null
            try {
                Get-YnabScheduledTransaction -ScheduledTransactionId $script:scheduledId
            }
            catch {
                $err = $PSItem
            }
            $err.FullyQualifiedErrorId | Should -BeLike 'YnabApi.resource_not_found*'
        }
    }
}
