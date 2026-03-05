# HelloID-Conn-Prov-Target-Topicus-Somtoday-UmService-Student-Update-Email

> [!IMPORTANT]
> This connector has been upgraded to a HelloID PowerShell v2 connector and refactored to meet the latest standards.
Please note that it was updated without a working test environment, so we recommend validating it during implementation.

> [!IMPORTANT]
> This repository contains the connector and configuration code only. The implementer is responsible to acquire the connection details such as username, password, certificate, etc. You might even need to sign a contract or agreement with the supplier before implementing this connector. Please contact the client's application manager to coordinate the connector requirements.

<p align="center">
<img src="https://raw.githubusercontent.com/Tools4everBV/HelloID-Conn-Prov-Target-Topicus-Somtoday-UmService-Student-Update-Email/refs/heads/main/Logo.png">
</p>

## Table of contents

- [HelloID-Conn-Prov-Target-Topicus-Somtoday-UmService-Student-Update-Email](#helloid-conn-prov-target-topicus-somtoday-umservice-student-update-email)
  - [Table of contents](#table-of-contents)
  - [Introduction](#introduction)
  - [Supported features](#supported-features)
  - [Getting started](#getting-started)
    - [HelloID Icon URL](#helloid-icon-url)
    - [Requirements](#requirements)
    - [Connection settings](#connection-settings)
    - [Correlation configuration](#correlation-configuration)
    - [Field mapping](#field-mapping)
    - [Account Reference](#account-reference)
  - [Remarks](#remarks)
    - [Brin Number](#brin-number)
  - [Development resources](#development-resources)
    - [API endpoints](#api-endpoints)
    - [API documentation](#api-documentation)
  - [Getting help](#getting-help)
  - [HelloID docs](#helloid-docs)

## Introduction

_HelloID-Conn-Prov-Target-Somtoday_ is a _target_ connector. _Somtoday_ provides a set of REST APIs that allow you to programmatically interact with its data.

This connector only updates the email address of existing student accounts. It does not create new accounts or update any other attributes.

## Supported features

The following features are available:

| Feature                                   | Supported | Actions           | Remarks |
| ----------------------------------------- | --------- | ----------------- | ------- |
| **Account Lifecycle**                     | ✅         | Correlate, Update | The create script will correlate only existing Students        |
| **Permissions**                           | ❌         |                   |         |
| **Resources**                             | ❌         | -                 |         |
| **Entitlement Import: Accounts**          | ❌         | -                 |         |
| **Entitlement Import: Permissions**       | ❌         | -                 |         |
| **Governance Reconciliation Resolutions** | ❌         | -                 |         |


## Getting started

### HelloID Icon URL
URL of the icon used for the HelloID Provisioning target system.
```
https://raw.githubusercontent.com/Tools4everBV/HelloID-Conn-Prov-Target-Topicus-Somtoday-UmService-Student-Update-Email/refs/heads/main/Logo.png
```

### Requirements
- The API credentials to connect to the _Somtoday UmService API_.

### Connection settings

The following settings are required to connect to the API.

| Setting    | Description                                                                                     | Mandatory |
| ---------- | ----------------------------------------------------------------------------------------------- | --------- |
| UserName   | The UserName to connect to the API                                                              | Yes       |
| Password   | The Password to connect to the API                                                              | Yes       |
| BaseUrl    | The URL to the API. *Example: "https://_your-environment_.somtoday.nl/services/umService?wsdl"* | Yes       |
| BrinNumber | The BrinNumber of the school                                                                    |           |

### Correlation configuration

The correlation configuration is used to specify which properties will be used to match an existing account within _Somtoday_ to a person in _HelloID_.

| Setting                   | Value                             |
| ------------------------- | --------------------------------- |
| Enable correlation        | `True`                            |
| Person correlation field  | `PersonContext.Person.ExternalId` |
| Account correlation field | `leerlingNummer`                  |

> [!TIP]
> _For more information on correlation, please refer to our correlation [documentation](https://docs.helloid.com/en/provisioning/target-systems/powershell-v2-target-systems/correlation.html) pages_.

### Field mapping

The field mapping can be imported by using the _fieldMapping.json_ file.

### Account Reference

The account reference is populated with the property `leerlingNummer` property from _Somtoday_

## Remarks

### Brin Number
- **Configuration or Dynamic**: The Brin number can be configured as a static value within the connector configuration or it can be dynamically retrieved from the person context. When retrieving the Brin number from the person context, the connector uses a Script mapping to get the Brin number from the `PersonContext.Person.xxxx` field. The script mapping is included in the Create.ps1 and the Update.ps1 files.
```Powershell
# Script Mapping
$personContextBrinNumber = $personContext.Person.Custom.BrinNr

```
In the example a Custom Field is used, to learn more about custom field please refer to our *[HelloID Docs](https://docs.helloid.com/en/provisioning/persons/person-schema/add-a-custom-person-or-contract-field.html)*


## Development resources

### API endpoints

The following SOAP actions are used by the connector

| Endpoint            | HTTP Method | Description                     |
| ------------------- | ----------- | ------------------------------- |
| getDataLeerlingen   | POST        | Retrieve Student(s) information |
| writeDataLeerlingen | POST        | Update Student(s) information   |

### API documentation
No public documentation is available for the API. The WSDL can be retrieved from the BaseUrl provided by your environment. Example: `https://_your-environment_.somtoday.nl/services/umService?wsdl`

## Getting help

> [!TIP]
> _For more information on how to configure a HelloID PowerShell connector, please refer to our [documentation](https://docs.helloid.com/en/provisioning/target-systems/powershell-v2-target-systems.html) pages_.

## HelloID docs

The official HelloID documentation can be found at: https://docs.helloid.com/
