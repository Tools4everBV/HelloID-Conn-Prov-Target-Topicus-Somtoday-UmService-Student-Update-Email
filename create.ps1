#################################################
# HelloID-Conn-Prov-Target-Topicus-Somtoday-UmService-Student-Update-Email-Create
# PowerShell V2
#################################################

# Enable TLS1.2
[System.Net.ServicePointManager]::SecurityProtocol = [System.Net.ServicePointManager]::SecurityProtocol -bor [System.Net.SecurityProtocolType]::Tls12

# Script Mapping
$personContextBrinNumber = $personContext.Person.Custom.BrinNr

#region functions
function Resolve-SomtodayError {
    [CmdletBinding()]
    param (
        [Parameter(Mandatory)]
        [object]
        $ErrorObject
    )
    process {
        $httpErrorObj = [PSCustomObject]@{
            ScriptLineNumber = $ErrorObject.InvocationInfo.ScriptLineNumber
            Line             = $ErrorObject.InvocationInfo.Line
            ErrorDetails     = $ErrorObject.Exception.Message
            FriendlyMessage  = $ErrorObject.Exception.Message
        }
        if (-not [string]::IsNullOrEmpty($ErrorObject.ErrorDetails.Message)) {
            $httpErrorObj.ErrorDetails = $ErrorObject.ErrorDetails.Message
        }
        elseif ($ErrorObject.Exception.GetType().FullName -eq 'System.Net.WebException') {
            if ($null -ne $ErrorObject.Exception.Response) {
                $streamReaderResponse = [System.IO.StreamReader]::new($ErrorObject.Exception.Response.GetResponseStream()).ReadToEnd()
                if (-not [string]::IsNullOrEmpty($streamReaderResponse)) {
                    $httpErrorObj.ErrorDetails = $streamReaderResponse
                }
            }
        }
        try {
            $errorDetailsObject = ($httpErrorObj.ErrorDetails | ConvertFrom-Json)
            # Not implemented, but here you can parse the error details from Somtoday to a more user-friendly message
            $httpErrorObj.FriendlyMessage = $httpErrorObj.ErrorDetails
        }
        catch {
            $httpErrorObj.FriendlyMessage = $httpErrorObj.ErrorDetails
            Write-Warning $_.Exception.Message
        }
        Write-Output $httpErrorObj
    }
}
#endregion

try {
    # Initial Assignments
    $outputContext.AccountReference = 'Currently not available'

    # Validate correlation configuration
    if ($actionContext.CorrelationConfiguration.Enabled) {
        $correlationField = $actionContext.CorrelationConfiguration.AccountField
        $correlationValue = $actionContext.CorrelationConfiguration.PersonFieldValue

        if ([string]::IsNullOrEmpty($($correlationField))) {
            throw 'Correlation is enabled but not configured correctly'
        }
        if ([string]::IsNullOrEmpty($($correlationValue))) {
            throw 'Correlation is enabled but [accountFieldValue] is empty. Please make sure it is correctly mapped'
        }

        # Determine if a user needs to be [created] or [correlated]
        Write-Information "Verifying if a Somtoday account exists where $correlationField is: [$correlationValue]"
        [xml]$getStudentXmlBody = '<?xml version="1.0" encoding="utf-8"?>
        <soap:Envelope xmlns:soap="http://schemas.xmlsoap.org/soap/envelope/"
                xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
                xmlns:xsd="http://www.w3.org/2001/XMLSchema"
                xmlns="http://services.mijnsom.nl">
                <soap:Body>
                        <getDataLeerlingen>
                                <brinNr xmlns=""></brinNr>
                                <username xmlns=""></username>
                                <password xmlns=""></password>
                                <leerlingnummer xmlns=""></leerlingnummer>
                        </getDataLeerlingen>
                </soap:Body>
        </soap:Envelope>'

        # Update the XML body with the correct details
        # Using BrinNr depending on Connector configuration
        $getStudentXmlBody.Envelope.Body.getDataLeerlingen.username.InnerText = "$($actionContext.Configuration.UserName)"
        $getStudentXmlBody.Envelope.Body.getDataLeerlingen.password.InnerText = "$($actionContext.Configuration.Password)"
        $getStudentXmlBody.Envelope.Body.getDataLeerlingen.leerlingnummer.InnerText = "$($correlationValue)"
        if ( [string]::IsNullOrWhiteSpace($actionContext.Configuration.BrinNr)) {
            if ([string]::IsNullOrEmpty($personContextBrinNumber)) {
                throw 'There is no Brin configured in the Connector configuration, but the Brin number from the person context is empty. Please make sure to fill in at least one of these Brin numbers.'
            }
            $getStudentXmlBody.Envelope.Body.getDataLeerlingen.brinNr.InnerText = "$($personContextBrinNumber)"
        }
        else {
            $getStudentXmlBody.Envelope.Body.getDataLeerlingen.brinNr.InnerText = "$($actionContext.Configuration.BrinNr)"
        }

        $splatRestMethodParams = @{
            Uri         = $($actionContext.Configuration.BaseUrl)
            Method      = 'POST'
            ContentType = 'text/xml; charset=utf-8'
            Body        = $getStudentXmlBody.InnerXml
        }
        $responseGetStudent = Invoke-RestMethod @splatRestMethodParams

        $correlatedAccount = $null
        if ($responseGetStudent.Envelope.Body.getDataLeerlingenResponse.return.leerlingNummer) {
            $correlatedAccount = $responseGetStudent.Envelope.Body.getDataLeerlingenResponse.return
        }
    }
    else {
        throw 'Correlation is not enabled but it is required to correlate the account. Please enable and configure correlation correctly.'
    }

    if (($correlatedAccount | Measure-Object).count -eq 1) {
        $lifecycleProcess = 'CorrelateAccount'
    }
    elseif (($correlatedAccount | Measure-Object).count -gt 1) {
        throw "Multiple accounts found for person where $correlationField is: [$correlationValue]"
    }
    else {
        $lifecycleProcess = 'NotFound'
    }

    # Process
    switch ($lifecycleProcess) {
        'CorrelateAccount' {
            Write-Information 'Correlating Somtoday account'
            $outputContext.Data = $correlatedAccount | Select-Object -Property $outputContext.Data.PSObject.Properties.Name
            $outputContext.AccountReference = $correlatedAccount.leerlingNummer
            $outputContext.AccountCorrelated = $true
            $outputContext.Success = $true
            $outputContext.AuditLogs.Add([PSCustomObject]@{
                    Action  = 'CorrelateAccount'
                    Message = "Correlated Somtoday account: [$($outputContext.AccountReference)] on field: [$($correlationField)] with value: [$($correlationValue)]"
                    IsError = $false
                })
            break
        }
        'NotFound' {
            Write-Information "Somtoday account: [$($correlationValue)] could not be found, could not Correlate account."
            $outputContext.Success = $false
            $outputContext.AuditLogs.Add([PSCustomObject]@{
                    Message = "Somtoday account: [$($correlationValue)] could not be found, could not Correlate account."
                    IsError = $true
                })
            break
        }
    }
}
catch {
    $outputContext.success = $false
    $ex = $PSItem
    if ($($ex.Exception.GetType().FullName -eq 'Microsoft.PowerShell.Commands.HttpResponseException') -or
        $($ex.Exception.GetType().FullName -eq 'System.Net.WebException')) {
        $errorObj = Resolve-SomtodayError -ErrorObject $ex
        $auditLogMessage = "Could not correlate Somtoday account. Error: $($errorObj.FriendlyMessage)"
        Write-Warning "Error at Line '$($errorObj.ScriptLineNumber)': $($errorObj.Line). Error: $($errorObj.ErrorDetails)"
    }
    else {
        $auditLogMessage = "Could not correlate Somtoday account. Error: $($ex.Exception.Message)"
        Write-Warning "Error at Line '$($ex.InvocationInfo.ScriptLineNumber)': $($ex.InvocationInfo.Line). Error: $($ex.Exception.Message)"
    }
    $outputContext.AuditLogs.Add([PSCustomObject]@{
            Message = $auditLogMessage
            IsError = $true
        })
}