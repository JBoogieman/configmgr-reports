/*
Shared part: AppErrorWords
*/
AppErrorWords AS (
    SELECT w.Code, w.Words FROM (VALUES
        (CAST(2278556452 AS bigint), N'Installed, but the detection method did not find the app afterwards.'),
        (CAST(2278556453 AS bigint), N'Uninstalled, but the detection method still finds the app.'),
        (CAST(2278557191 AS bigint), N'Content not found: the app''s content is not on a distribution point the device can use.'),
        (CAST(2278560006 AS bigint), N'The install command line or program file is wrong or missing.'),
        (CAST(2147944003 AS bigint), N'The installer failed (MSI error 1603).'),
        (CAST(1603 AS bigint), N'The installer failed (MSI error 1603).'),
        (CAST(2147944018 AS bigint), N'Another installation was already running (MSI error 1618).'),
        (CAST(1618 AS bigint), N'Another installation was already running (MSI error 1618).'),
        (CAST(1619 AS bigint), N'The installer package could not be opened (MSI error 1619).'),
        (CAST(1612 AS bigint), N'The original install source is not available (MSI error 1612).'),
        (CAST(1605 AS bigint), N'The product to change is not installed (MSI error 1605).'),
        (CAST(2147942402 AS bigint), N'A file the installer needs was not found.'),
        (CAST(2 AS bigint), N'A file the installer needs was not found.'),
        (CAST(2147942405 AS bigint), N'Access denied.'),
        (CAST(5 AS bigint), N'Access denied.'),
        (CAST(2147943623 AS bigint), N'The installation was cancelled.'),
        (CAST(1602 AS bigint), N'The installation was cancelled (MSI error 1602).')
    ) AS w (Code, Words)
)
