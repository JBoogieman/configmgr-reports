# ConfigMgr Reports 1.8.0

60 SQL Server Reporting Services reports for Configuration Manager. They read the site's own data through
the same role-based views the built-in reports use, so each person sees only the devices and collections their
ConfigMgr security scopes allow. Nothing is installed on the site database. Default hardware inventory is enough
for most of them; "Inventory to switch on" below lists the ones that need a class ticked or a file imported once.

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

## Battery wear (optional, for Battery health)

Windows keeps each battery's design capacity, today's full charge and cycle count in three classes that
ConfigMgr doesn't inventory by default. `Reports\Inventory\Battery-Health.mof` adds them: in the console, open
**Administration > Client Settings > Default Client Settings > Hardware Inventory > Set Classes > Import** (only
the default settings can import), pick the file and OK. To collect from laptops only, untick the three Battery
Health classes there and tick them in a custom client setting deployed to your laptops. Nothing runs on the devices; the
inventory agent reads the classes like any other. Figures arrive with each laptop's next hardware inventory (7
days by default). Until then Battery health lists your laptops and says why it has no figure. To stop, untick
the three Battery Health classes.

## Inventory to switch on (optional)

A report whose class is off says so instead of failing. Tick these once in **Administration > Client Settings >
Default Client Settings > Hardware Inventory > Set Classes**; the data arrives with each device's next hardware
inventory. Nothing runs on the devices.

| Report | Tick or import |
|---|---|
| Startup programs | AutoStart Software |
| Software usage | Recently Used Applications |
| Installed updates | Quick Fix Engineering |
| Stopped services | State, under Services |
| Shared folders | Shares |
| USB devices and printers | USB Device and Printer Device |
| Windows activation | SW Licensing Product, with only ID, Name, Description, ApplicationID, LicenseStatus, GracePeriodRemaining and EvaluationEndDate. Leave PartialProductKey, ProductKeyID and OfflineInstallationId unticked |
| Monitors | Import `Reports\Inventory\Monitors.mof` |
| Secure Boot certificates | Two steps. Without them it still shows who has Secure Boot off |

For Secure Boot certificates: on the site server, copy `<ConfigMgr>\inboxes\clifiles.src\hinv\configuration.mof`
somewhere safe, then paste the whole of `Reports\Inventory\Secure-Boot-Certificates.configuration.mof` into the
original between its "Added extensions start" and "Added extensions end" lines. Then import
`Reports\Inventory\Secure-Boot-Certificates.mof` in Set Classes. To stop, untick the class and take the lines out.

## If you used the Asset Intelligence reports

ConfigMgr 2609 removed its 67 Asset Intelligence reports. These do the same jobs:

| Removed | Use instead |
|---|---|
| Hardware 01A, computers in a collection | Fleet by model, Device one-pager |
| Hardware 03A, 03B, 05A, primary and console users | Users and devices; Device details > People who signed in |
| Hardware 04A, computers several people share | Users and devices, Devices: Shared by several people |
| Hardware 06A, no console user known | Users and devices, Devices: No console user known |
| Hardware 07A to 07D, USB devices | USB devices and printers (tick the class) |
| Hardware 08A, not ready for an upgrade | Windows releases, Memory and disk upgrades (for Windows) |
| Hardware 09A, search for computers | Users and devices: type a person, or part of a device name, model or serial number |
| Hardware 10A, 10B, what changed | Hardware changes (memory and disks only) |
| Licence 02A to 04B, activation and expiry | Windows activation (Windows, not Office) |
| Licence 15A, 15B, licences owned against installed | Software usage: type the program and how many licences you own |
| Lifecycle 01A to 05A, products and support dates | Out of support |
| Software 01A, 02D, 02E, 06A, 06B, installed software | Installed software, Device details |
| Software 04A to 04C, starts with Windows | Startup programs (tick the class) |
| Software 07A to 07C, 09A, 09B, recently and rarely used | Software usage, Device details (tick the class) |
| Software 08A to 08C, who used it | Software usage: type a program, or a person (tick the class) |

Nothing replaces these: the volume licence ledger (Licence 01A to 01D, 14A, 14B: Microsoft ended its import), KMS servers
(05A), processor counts (06A, 06B), software families and categories (Software 02A to 02C, 03A: the catalog behind them no
longer updates), browser helper objects (05A to 05C: Internet Explorer), custom labels (10A to 12A) and software ID tags
(14A to 14C).

## The reports

- **Application deployments**: How many devices installed an application deployment, and each one that did not, with the error in plain words.
- **Battery health**: How much of their design capacity laptop batteries still hold, how fast they lose it, and when each will be worn. Real figures need Reports\Inventory\Battery-Health.mof imported once in Client Settings.
- **BIOS versions**: How old the BIOS on each model is, and which devices are behind the newest one seen on their model.
- **BitLocker and TPM**: BitLocker on each device's Windows drive, with its TPM, Secure Boot and firmware.
- **Browsers**: Which browsers the devices have, which are behind, which one opens links and which one people use most.
- **Client health**: Every client in the collection with its status and last contact, worst first.
- **Client health trend**: Whether clients are getting healthier or worse, day by day.
- **Console cleanup**: Empty collections, deployments aimed at nobody, and content that is deployed nowhere, across the whole site.
- **Dashboard**: What needs attention today, how Windows 11 is moving, and every other report one click away.
- **Defender health**: Devices where Microsoft Defender is off, out of date, not scanning, or still has a threat to deal with. Needs Endpoint Protection turned on in client settings: Defender run by Intune or alone doesn't report to ConfigMgr.
- **Device details**: One device's lists: programs, updates, app deployments, services, startup programs, collections and people.
- **Device hygiene**: Device records that need a look: no client, obsolete, duplicate, inactive, or silent for too long.
- **Device one-pager**: Everything ConfigMgr knows about one device, on one page.
- **Disk health**: Internal disks that Windows says are failing or in trouble, and devices still on spinning disks.
- **Disk space**: Free space on C:, which way it's heading, and when each device will be low at that rate.
- **Driver problems**: Hardware that Device Manager shows with a warning, on which models, and what to try.
- **Executive summary**: The state of the devices in a collection on one page.
- **Extra computers**: People who are the primary user of more than one computer, and the ones they haven't signed in to lately.
- **Failed client checks**: Why clients are unhealthy: which of the client's own daily checks fail, with the error, and on which devices.
- **Failing apps**: Application deployments that fail on these devices, with the most common error in plain words.
- **Fleet at a glance**: How many devices there are, how many are active, and their Windows builds.
- **Fleet by model**: How many devices of each model are in use, unused or not seen, with their Windows release, memory, disk and BIOS.
- **Graphics drivers**: Which graphics driver each card runs, and which devices are behind the newest one seen on the same card.
- **Hardware changes**: Memory that went missing or was added, and disks that were removed, added or replaced.
- **Hardware lifecycle**: How old each model is, how many devices went quiet lately, and what likely replaced them.
- **Installed software**: Which programs and versions are installed, and the devices that have one, or do not.
- **Installed updates**: The Windows updates each device says it has installed, and how long since the last one. Needs the Quick Fix Engineering class, which is off by default: tick it in Default Client Settings, Hardware Inventory, Set Classes.
- **Key services off**: Devices where a service that Windows, security or ConfigMgr needs is off, and what stops working without it.
- **Memory and disk upgrades**: Devices a cheap part would speed up instead of a replacement: too little memory, or only a spinning disk.
- **Microsoft 365 Apps**: Which Microsoft 365 Apps version and channel each device runs, and which are behind the newest on their channel.
- **Monitors**: The monitors plugged into these devices: maker, model, serial number and the year each was made. Needs Reports\Inventory\Monitors.mof imported once in Default Client Settings, Hardware Inventory, Set Classes. Nothing runs on the devices.
- **Office add-ins**: Office add-ins: how many devices have each one, and which crash, fail to load or slow Office down.
- **Old user profiles**: User profiles whose owner hasn't signed in to the device lately, beside the free space on C:.
- **Out of support**: Microsoft products that no longer get security updates, or will stop getting them soon.
- **Pending restarts**: Devices waiting for a restart, why, and how long Windows has been up, longest first.
- **Power and usage hours**: Hours a day each device was on and in use, the ones left on overnight, and the ones nobody uses.
- **Remote control sessions**: Who used ConfigMgr remote control, on which device, when, for how long, and which attempts failed.
- **Restarts and uptime**: How long each device has been up since Windows last started, and how often it restarted.
- **Risky services**: Windows services set up in a way an attacker can use, and the devices that have them.
- **Risky Windows features**: Old or unsafe Windows features still turned on, why each one matters and which devices have it.
- **Secure Boot certificates**: Which devices have moved to the 2023 Secure Boot certificates, before Microsoft's 2011 ones run out in 2026. The certificate status needs Reports\Inventory\Secure-Boot-Certificates.mof added once. Without it the report still shows who has Secure Boot off.
- **Shared folders**: Folders shared from these devices, whole drives first. Needs the Shares class, which is off by default: tick it in Default Client Settings, Hardware Inventory, Set Classes.
- **Site health**: What needs a look on the site's own servers: components, site systems, disk space, backup and errors.
- **Slow collections**: How long the site takes to work out each collection's members, and what would make it cheaper.
- **Software sprawl**: Programs with many versions side by side, on only a few devices, or new in the last 30 days.
- **Software updates**: How patched these devices are: the updates missing on the most devices, and each device, worst first.
- **Software usage**: Which programs people run, and on how many devices nobody has run them lately: the list for taking back licences. Needs the Recently Used Applications class, which is off by default: tick it in Default Client Settings, Hardware Inventory, Set Classes.
- **Startup programs**: Programs that start with Windows, how many devices run each one and where it starts from. Needs the AutoStart Software class, which is off by default: tick it in Default Client Settings, Hardware Inventory, Set Classes.
- **Stopped services**: Services set to start with Windows that were not running at the last hardware inventory. Needs State ticked under the Services class, which is off by default: Default Client Settings, Hardware Inventory, Set Classes.
- **Update scan errors**: Devices whose scan for updates fails, with what the error means and what to try.
- **Update source**: Which devices are pointed at an update server, and which may be getting updates straight from Microsoft.
- **Update windows**: Which maintenance windows decide when each device installs updates, and the devices whose window never comes.
- **USB devices and printers**: USB devices and printers, and how many devices have each. USB storage is listed by device. Needs the USB Device and Printer Device classes, which are off by default: tick them in Default Client Settings, Hardware Inventory, Set Classes.
- **Users and devices**: Each device with its primary users, last signed-in user and top console user.
- **Virtual machines**: Virtual machines by platform and host, with Windows, processors, memory and whether they still check in.
- **Where devices are**: Which boundary group, Active Directory site, subnet or OU each device is in, and how many are online now.
- **Who changed what**: What people created, changed, deployed or deleted in ConfigMgr, newest first.
- **Windows activation**: Whether Windows is activated on each device, how it is licensed and when a time-limited activation runs out. Needs the SW Licensing Product class, which is off by default: tick it in Default Client Settings, Hardware Inventory, Set Classes, and untick its product key properties.
- **Windows apps**: Windows (Store) apps: games, news and other consumer apps, apps from other companies, and who has each one.
- **Windows releases**: Which Windows release each device runs, which are behind the target release, and why.

Times: inventory times are the site server's local time; status and health times are converted from UTC to the
report server's time zone. Each report says which.

## Run a query in SSMS

`.\Reports\Show-Query.ps1 .\Reports\Queries\<Report>\<Dataset>.sql -Copy` puts a query on the clipboard with a
test line at the top (`@UserSIDs = 'disabled'` means no role-based filter, which only works in SSMS).

Free and open source (MIT, see LICENSE). Source, updates and issues: https://github.com/JBoogieman/configmgr-reports
