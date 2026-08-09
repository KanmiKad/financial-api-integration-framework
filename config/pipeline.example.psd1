@{
    Api = @{
        BaseUri            = 'http://127.0.0.1:8765'
        TimeoutSeconds     = 30
        CredentialEnvName  = 'BROKER_DEPOSIT_API_TOKEN'
        AllowHosts         = @('127.0.0.1', 'localhost')
    }
    Inbound = @{
        Mode               = 'Local'
        FilePattern        = '*.xml'
        SftpHostEnvName    = 'BROKER_DEPOSIT_SFTP_HOST'
        SftpUserEnvName    = 'BROKER_DEPOSIT_SFTP_USER'
        SftpSecretEnvName  = 'BROKER_DEPOSIT_SFTP_SECRET'
        HostKeyEnvName     = 'BROKER_DEPOSIT_SFTP_HOST_KEY'
    }
    Processing = @{
        DefaultCurrency    = 'CAD'
        MinimumAge         = 18
        AllowedIdTypes     = @('Passport', 'DriversLicence', 'ProvincialId')
        RequiredOwnerRoles = @('Primary')
    }
    Output = @{
        LogPath            = './output/logs'
        ArchivePath        = './output/archive'
        QuarantinePath     = './output/quarantine'
        AuditPath          = './output/audit'
    }
}
