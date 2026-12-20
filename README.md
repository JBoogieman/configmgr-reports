# ConfigMgr Reports 1.6.1

14 SQL Server Reporting Services reports for Configuration Manager. They read the site's own data through
the same role-based views the built-in reports use, so each person sees only the devices and collections their
ConfigMgr security scopes allow. Nothing is installed on the site database and nothing extra is inventoried:
default hardware inventory is enough.

## Install

From any machine that can reach the site, in **Windows PowerShell 5.1** (not PowerShell 7), as an admin who can
manage reports on the reporting services point (Full Administrator can):

```powershell
cd <where you unzipped this>
.\Reports\Deploy-Reports.ps1 -SiteServer <site server> -WhatIf   # shows the plan, changes nothing
.\Reports\Deploy-Reports.ps1 -SiteServer <site server>           # asks y/n, then uploads
```

The script finds the site code, the reporting services point and the site's shared data source by itself,
creates `ConfigMgr_<site>/Custom Reports`, uploads the reports and points each at the site's data source. Run it
again after an update; it replaces the reports in place. `-FolderName <name>` puts them in another folder.
Log: `%TEMP%\ConfigMgr-Reports-Deploy.log`.

It never touches the site database, the built-in reports, other folders or permissions. The folder inherits
ConfigMgr's report roles.

Open them in the console under **Monitoring > Reporting > Reports > Custom Reports**, or in the report portal.

## Remove

```powershell
.\Reports\Deploy-Reports.ps1 -SiteServer <site server> -Uninstall
```

Removes only these reports, and the folder if nothing else is in it.

## Check the timings first (optional)

Runs every report query against the site database with your own Windows sign-in and writes only query names,
row counts and timings (no device names or other data) to `Reports\Tools\Results`:

```powershell
.\Reports\Tools\Test-QueryTimings.ps1 -SqlServer <site SQL server> -Database CM_<site>
```

Read-only: every query is a single SELECT.

## The reports

- **Application deployments**: Pick an application deployment to this collection: how many devices installed it, and each device that did not, with the error in plain words where it is a common one. Click a device for its one-pager.
- **BIOS versions**: The BIOS versions in a collection by model: how many versions each model runs, how old the installed firmware is, and the devices behind the newest seen on their model. Newest means the newest seen in this site on that exact model, by release date (vendors' version strings don't compare, and no vendor catalog is used). Click a family to open it.
- **BitLocker and TPM**: BitLocker on each device's Windows drive, and its TPM, Secure Boot and firmware. BitLocker comes from ConfigMgr BitLocker management, or the Encryptable Volume inventory class; with neither it says no data. Never shows recovery keys.
- **Client health**: Every client device in the collection with its status and last contact, worst first. Click a device name for its one-pager.
- **Device one-pager**: Everything ConfigMgr knows about one device on one page. Type its name.
- **Disk space**: Free space on C: for each device in a collection, which way it's heading from inventory history, and when it'll be low at that rate, by model family and generation. Low: below the limit now. Running out: will be below it within the look-ahead at its recent rate (the trend needs 3 or more inventory figures over a week). Click a family to open it.
- **Executive summary**: The state of the devices in a collection on one page. Green meets the target, amber is close, red needs work. Click a tile for the detail.
- **Fleet at a glance**: Valid client devices in a collection, how many are active, and their Windows builds.
- **Fleet by model**: Devices in a collection by model family and generation: how many are in use, unused or not seen, with their Windows release, RAM, C: free space and BIOS. Click a family to open it. In use: someone signed in at it recently. Unused: checks in with the site, but nobody signed in (the ones to reclaim). Not seen: no recent contact. Unknown: no sign-in data from it.
- **Hardware lifecycle**: Devices in a collection by model family and generation: how old they are, how many went quiet over the last few months and how fast that is per year, and what likely replaced them. ConfigMgr deletes devices that stop checking in, so this counts what went quiet in the window, out of what was there when it began. Set the window to the site's Delete Aged Discovery Data setting. Click a family to open it.
- **Installed software**: Type part of a program name to see its versions, the devices that have it, or the devices that do not. Leave it blank for the 200 programs on the most devices. From Add/Remove Programs, 32 and 64-bit.
- **Software updates**: How patched the devices in a collection are: the updates missing on the most devices, and each device worst first. Patched means no deployed update is still required. Where updates come from WSUS alone or Intune there is no ConfigMgr scan data, and the report says so.
- **Users and devices**: Each device with its primary users, last signed-in user and top console user. Type part of a user name to find their computers; use All Systems to search everywhere you can see.
- **Windows releases**: The Windows release each device in a collection runs, against a target release (by default the one Windows offers most of them): which devices are behind, and why, from Windows' own upgrade check on each device. By release, and by model family and generation. Click a family to open it. Servers and LTSC devices are never counted as behind.

Times: inventory times are the site server's local time; status and health times are converted from UTC to the
report server's time zone. Each report says which.

## Run a query in SSMS

`.\Reports\Show-Query.ps1 .\Reports\Queries\<Report>\<Dataset>.sql -Copy` puts a query on the clipboard with a
test line at the top (`@UserSIDs = 'disabled'` means no role-based filter, which only works in SSMS).

Free and open source (MIT, see LICENSE). Source, updates and issues: https://github.com/JBoogieman/configmgr-reports
