/*
Shared part: ReleaseNames
*/
ReleaseNames AS (
    SELECT rn.Build, rn.Branch, rn.Release FROM (VALUES
        (28000, 0, N'Windows 11 26H1'),
        (26300, 0, N'Windows 11 26H2'),
        (26200, 0, N'Windows 11 25H2'),
        (26100, 0, N'Windows 11 24H2'),
        (26100, 2, N'Windows 11 LTSC 2024'),
        (22631, 0, N'Windows 11 23H2'),
        (22621, 0, N'Windows 11 22H2'),
        (22000, 0, N'Windows 11 21H2'),
        (19045, 0, N'Windows 10 22H2'),
        (19044, 0, N'Windows 10 21H2'),
        (19044, 2, N'Windows 10 LTSC 2021'),
        (19043, 0, N'Windows 10 21H1'),
        (19042, 0, N'Windows 10 20H2'),
        (17763, 2, N'Windows 10 LTSC 2019')
    ) AS rn (Build, Branch, Release)
)
