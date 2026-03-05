#################################################
# HelloID-Conn-Prov-Target-Topicus-Somtoday-UmService-Student-Update-Email-Update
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
    # Verify if [accountReference] has a value
    if ([string]::IsNullOrEmpty($($actionContext.References.Account))) {
        throw 'The account reference could not be found'
    }

    Write-Information "Verifying if a Somtoday account exists [$($actionContext.References.Account)]"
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
    $getStudentXmlBody.Envelope.Body.getDataLeerlingen.leerlingnummer.InnerText = "$($actionContext.References.Account)"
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

    $outputContext.PreviousData = $correlatedAccount | Select-Object -Property $outputContext.Data.PSObject.Properties.Name

    if (($correlatedAccount | Measure-Object).count -eq 1) {
        # Compare the account against the current account in target system
        if ($correlatedAccount.leerlingEmail -ne $actionContext.Data.LeerlingEmail) {
            $lifecycleProcess = 'UpdateEmail'
        }
        else {
            $lifecycleProcess = 'NoChanges'
        }
    }
    elseif (($correlatedAccount | Measure-Object).count -gt 1) {
        throw "Multiple accounts found for person [$($actionContext.References.Account)]"
    }
    else {
        $lifecycleProcess = 'NotFound'
    }


    # Process
    switch ($lifecycleProcess) {
        'UpdateEmail' {
            Write-Information "Account property(s) required to update: LeeringEmail"
            [xml]$updateStudentXmlBody = '<?xml version="1.0" encoding="utf-8"?>
            <soap:Envelope xmlns:soap="http://schemas.xmlsoap.org/soap/envelope/"
                xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
                xmlns:xsd="http://www.w3.org/2001/XMLSchema">
                <soap:Body>
                    <writeDataLeerlingen xmlns="http://services.mijnsom.nl">
                        <brinNr xmlns=""></brinNr>
                        <username xmlns=""></username>
                        <password xmlns=""></password>
                        <leerlingen xmlns="">
                            <leerlingEmail></leerlingEmail>
                            <leerlingNummer></leerlingNummer>
                        </leerlingen>
                    </writeDataLeerlingen>
                </soap:Body>
            </soap:Envelope>
            '
            $updateStudentXmlBodyLeerlingen = $updateStudentXmlBody.Envelope.Body.writeDataLeerlingen
            $updateStudentXmlBodyLeerlingen.username.InnerText = "$($actionContext.Configuration.UserName)"
            $updateStudentXmlBodyLeerlingen.password.InnerText = "$($actionContext.Configuration.Password)"
            if ( [string]::IsNullOrWhiteSpace($actionContext.Configuration.BrinNr)) {
                $updateStudentXmlBodyLeerlingen.brinNr.InnerText = "$($personContextBrinNumber)"
            }
            else {
                $updateStudentXmlBodyLeerlingen.brinNr.InnerText = "$($actionContext.Configuration.BrinNr)"
            }

            $updateStudentXmlBodyLeerlingen.leerlingen.leerlingNummer = "$($actionContext.References.Account)"
            $updateStudentXmlBodyLeerlingen.leerlingen.leerlingEmail = "$($actionContext.Data.leerlingEmail)"

            if (-not($actionContext.DryRun -eq $true)) {
                Write-Information "Updating Somtoday account with accountReference: [$($actionContext.References.Account)]"
                $splatRestMethodParams = @{
                    Uri         = $($actionContext.Configuration.BaseUrl)
                    Method      = 'POST'
                    ContentType = 'text/xml; charset=utf-8'
                    Body        = $updateStudentXmlBody.InnerXml
                }
                $responseWriteDataLeerling = Invoke-RestMethod @splatRestMethodParams
                if ($responseWriteDataLeerling.Envelope.Body.writeDataLeerlingenResponse.return -like 'Fout tijdens*') {
                    throw $responseWriteDataLeerling.Envelope.Body.writeDataLeerlingenResponse.return
                }
            }
            else {
                Write-Information "[DryRun] Update Somtoday account with accountReference: [$($actionContext.References.Account)], will be executed during enforcement"
            }

            $outputContext.Success = $true
            $outputContext.AuditLogs.Add([PSCustomObject]@{
                    Message = "Update account was successful, Updated emailAddress to [$($actionContext.Data.leerlingEmail)]"
                    IsError = $false
                })

            break
        }

        'NoChanges' {
            Write-Information "No changes to Somtoday account with accountReference: [$($actionContext.References.Account)]"
            $outputContext.Success = $true
            $outputContext.AuditLogs.Add([PSCustomObject]@{
                    Message = "Skipped updating Somtoday account with AccountReference: [$($actionContext.References.Account)]. Reason: No changes."
                    IsError = $false
                })
            break
        }

        'NotFound' {
            Write-Information "Somtoday account: [$($actionContext.References.Account)] could not be found, indicating that it may have been deleted"
            $outputContext.Success = $false
            $outputContext.AuditLogs.Add([PSCustomObject]@{
                    Message = "Somtoday account: [$($actionContext.References.Account)] could not be found, indicating that it may have been deleted"
                    IsError = $true
                })
            break
        }
    }
}
catch {
    $outputContext.Success = $false
    $ex = $PSItem
    if ($($ex.Exception.GetType().FullName -eq 'Microsoft.PowerShell.Commands.HttpResponseException') -or
        $($ex.Exception.GetType().FullName -eq 'System.Net.WebException')) {
        $errorObj = Resolve-SomtodayError -ErrorObject $ex
        $auditLogMessage = "Could not update Somtoday account: [$($actionContext.References.Account)]. Error: $($errorObj.FriendlyMessage)"
        Write-Warning "Error at Line '$($errorObj.ScriptLineNumber)': $($errorObj.Line). Error: $($errorObj.ErrorDetails)"
    }
    else {
        $auditLogMessage = "Could not update Somtoday account: [$($actionContext.References.Account)]. Error: $($ex.Exception.Message)"
        Write-Warning "Error at Line '$($ex.InvocationInfo.ScriptLineNumber)': $($ex.InvocationInfo.Line). Error: $($ex.Exception.Message)"
    }
    $outputContext.AuditLogs.Add([PSCustomObject]@{
            Message = $auditLogMessage
            IsError = $true
        })
}