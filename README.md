# ConfigMgr Reports 1.6.2

59 SQL Server Reporting Services reports for Configuration Manager. They read the site's own data through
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

## The reports

- **Application deployments**: Pick an application deployment to this collection: how many devices installed it, and each device that did not, with the error in plain words where it is a common one. Click a device for its one-pager.
- **Battery health**: How much of their design capacity the laptops in a collection still hold, how fast they're losing it and when each will be worn at that rate, by model. Worn: under the line you pick (60% matches the Health Dashboard). Watch: under 80%. Real figures need Reports\Inventory\Battery-Health.mof imported once in Client Settings; without it the report lists the laptops and says why. Click a family to open it.
- **BIOS versions**: The BIOS versions in a collection by model: how many versions each model runs, how old the installed firmware is, and the devices behind the newest seen on their model. Newest means the newest seen in this site on that exact model, by release date (vendors' version strings don't compare, and no vendor catalog is used). Click a family to open it.
- **BitLocker and TPM**: BitLocker on each device's Windows drive, and its TPM, Secure Boot and firmware. BitLocker comes from ConfigMgr BitLocker management, or the Encryptable Volume inventory class; with neither it says no data. Never shows recovery keys.
- **Browsers**: The browsers on the devices in the collection: versions, how many devices are behind, which one opens links and which one people use most. Click a number for its devices.
- **Client health**: Every client device in the collection with its status and last contact, worst first. Click a device name for its one-pager.
- **Client health trend**: Whether clients in the collection are getting healthier or worse: active clients, and clients passing their checks, day by day for as long as the site keeps client status (31 days unless changed in Client Status Settings).
- **Console cleanup**: Empty collections, deployments aimed at nobody, and applications, packages and task sequences that are deployed nowhere. Covers the whole site. These are leads, not a list to delete: check that no collection includes an empty one, that no client settings are deployed to it, and that nobody keeps the item for something else. Run it as a full administrator, because it only knows what your role can see.
- **Dashboard**: The devices in a collection at a glance: what needs attention today, how Windows 11 is moving, and every other report one click away. Green meets the target, amber is close, red needs work. Click a tile, a bar or a device name for the detail.
- **Defender health**: Devices whose Microsoft Defender protection is off, whose definitions are over 7 days old, that haven't scanned in 30 days, or that still need something done about a threat. Needs Endpoint Protection turned on in client settings: Defender run by Intune or alone doesn't report to ConfigMgr. Click a device name for its one-pager.
- **Device details**: One device's lists: its programs, the ones it ran, updates missing and installed, app deployments, services, startup programs, collections and the people who signed in. Pick a list at the top. Click a row for every other device with the same thing.
- **Device hygiene**: Device records in the collection that need a look: no client, obsolete or decommissioned, a name or serial number on more than one record, an inactive client, or no contact or Active Directory sign-in for the chosen days. Duplicates are counted across the whole site. A finding is a lead, not a verdict: a rebuilt PC keeps its old record until the site's cleanup tasks remove it.
- **Device one-pager**: Everything ConfigMgr knows about one device on one page. Type its name.
- **Disk health**: Which internal disks Windows says are failing or in trouble, and which devices still run on spinning disks, with the disk's model and serial number for the warranty claim. It is Windows' own answer from hardware inventory: it says a disk has trouble now, it doesn't predict. Click a device name for its one-pager.
- **Disk space**: Free space on C: for each device in a collection, which way it's heading from inventory history, and when it'll be low at that rate, by model family and generation. Low: below the limit now. Running out: will be below it within the look-ahead at its recent rate (the trend needs 3 or more inventory figures over a week). Click a family to open it.
- **Driver problems**: Hardware that Device Manager shows with a warning: missing drivers, parts that can't start or that stopped, on which models, and what to try. By hardware shows which driver to add for which model, so one fix covers them all. Click a device name for its one-pager.
- **Executive summary**: The state of the devices in a collection on one page. Green meets the target, amber is close, red needs work. Click a tile for the detail.
- **Extra computers**: People who are the primary user of more than one computer in the collection, and which ones they haven't signed in to lately. Main is the computer they signed in to last. Only computers in the collection count, so pick a wide one. Last sign-in is the device's own time. Ask before taking one back: a shared or test machine can look unused. Click a device name for its one-pager.
- **Failed client checks**: Why clients are unhealthy: each check the ConfigMgr client runs on itself every day, how many devices fail it, the error, and which devices they are. Client health says who is failing, this says why. Click a device name for its one-pager.
- **Failing apps**: Every application deployment that fails on devices in the collection, whichever collection it was sent to, with the most common error in plain words. Click an app for its failed devices.
- **Fleet at a glance**: Valid client devices in a collection, how many are active, and their Windows builds.
- **Fleet by model**: Devices in a collection by model family and generation: how many are in use, unused or not seen, with their Windows release, RAM, C: free space and BIOS. Click a family to open it. In use: someone signed in at it recently. Unused: checks in with the site, but nobody signed in (the ones to reclaim). Not seen: no recent contact. Unknown: no sign-in data from it.
- **Graphics drivers**: Which graphics driver each card runs, and which devices are behind the newest version seen on the same card in this collection. Old graphics drivers are behind many screen, docking and video call problems. No internet lookup: if every device is behind, they all look current. Click a device name for its one-pager.
- **Hardware changes**: Memory that went missing or was added, and disks that were removed, added or replaced, found by comparing hardware inventory with its own history. The site keeps that history for 90 days by default. The date is when inventory noticed, not when it happened. Click a device name for its one-pager.
- **Hardware lifecycle**: Devices in a collection by model family and generation: how old they are, how many went quiet over the last few months and how fast that is per year, and what likely replaced them. ConfigMgr deletes devices that stop checking in, so this counts what went quiet in the window, out of what was there when it began. Set the window to the site's Delete Aged Discovery Data setting. Click a family to open it.
- **Installed software**: Type part of a program name to see its versions, the devices that have it, or the devices that do not. Click a program for every device that has it, or a number for the devices on that version. Leave it blank for the 200 programs on the most devices. From Add/Remove Programs, 32 and 64-bit.
- **Installed updates**: The Windows updates each device in the collection says it has installed, and how long since the last one. Type a KB number to see who lists it. Works when updates come from WSUS or Intune too. Windows drops an old monthly update from its list when a newer one replaces it. Needs the Quick Fix Engineering class, which is off by default: tick it in Default Client Settings, Hardware Inventory, Set Classes.
- **Key services off**: Devices where a service that Windows, security or ConfigMgr needs is disabled, or set to Manual when it has to start by itself, and what stops working without it. Click a number for its devices. Shows how services are set to start, not whether they are running now.
- **Memory and disk upgrades**: Devices a cheap part would speed up instead of a replacement: too little memory, or running on a spinning disk only, by model, with the sticks fitted now. Inventory doesn't say whether a slot is free or the memory is soldered on, so check the model before buying. Virtual machines are left out. Click a device name for its one-pager.
- **Microsoft 365 Apps**: Which Microsoft 365 Apps (Office) version and update channel each device in the collection runs, and which devices are behind the newest build seen on their channel in this collection. No internet lookup: if every device is behind, they all look current. Click a device name for its one-pager.
- **Monitors**: The monitors plugged into the devices in the collection when hardware inventory last ran: maker, model, serial number and the year each was made, for counting and replacing them. A laptop away from its desk lists only its own screen. Needs Reports\Inventory\Monitors.mof imported once in Default Client Settings, Hardware Inventory, Set Classes. Nothing runs on the devices.
- **Office add-ins**: Add-ins in Office on the devices in the collection: how many devices have each one, which crash, fail to load or slow Office down, and where people still open files with macros. Type a name for its devices.
- **Old user profiles**: User profiles on each device whose owner hasn't signed in there lately, most first, beside the free space on C:. It goes by console sign-ins, so someone who only uses Remote Desktop can look old. Can't tell means the device's sign-in record is too short, or a local account may own it. Profile sizes aren't collected, and nothing here deletes anything. Click a device name for its one-pager.
- **Out of support**: Microsoft products on the devices in the collection that no longer get security updates, or will stop getting them soon: Windows, Office, SQL Server and the ConfigMgr client. Dates come from the lifecycle list ConfigMgr keeps. Click a number for its devices.
- **Pending restarts**: Devices in the collection waiting for a restart, why (ConfigMgr, Windows Update, a file rename, a Windows feature) and how long Windows has been up, longest first. Up since is the device's own time from its last hardware inventory. Click a device name for its one-pager.
- **Power and usage hours**: Hours a day each device in the collection was on, in use and had its monitor on, and how many nights it stayed on, from ConfigMgr power management (on by default). Finds devices left on overnight and devices nobody uses. Click a device name for its one-pager.
- **Restarts and uptime**: How long each device in the collection has been up since Windows last started, and how many restarts hardware inventory saw in the last 90 days, longest up first, by model. Restarts seen undercounts: two restarts between inventory runs count as one. ConfigMgr does not collect how long a boot takes by default. Click a device name for its one-pager.
- **Risky services**: Windows services set up in a way an attacker can use: a program path with a space and no quotes, a program in a folder people can write to, or a real account instead of a built-in one. Click a number for its devices.
- **Risky Windows features**: Old or unsafe Windows features still turned on in the collection: SMB 1.0, PowerShell 2.0, Telnet and others, why each one matters and which devices have it. Click a number for its devices.
- **Secure Boot certificates**: Microsoft's 2011 Secure Boot certificates run out in 2026. Shows which devices in the collection have moved to the 2023 ones, which are waiting, which hit an error and which have Secure Boot off, by model. Read from Windows' own record in the registry. The certificate status needs Reports\Inventory\Secure-Boot-Certificates.mof added once; without it the report still shows who has Secure Boot off.
- **Shared folders**: Folders shared from the devices in the collection: which device, which folder, and any whole drive that is shared. Windows' own shares (ADMIN$, C$) are left out unless you ask for them. Who may open a share is not in hardware inventory. Needs the Shares class, which is off by default: tick it in Default Client Settings, Hardware Inventory, Set Classes.
- **Site health**: What needs a look on the site's own servers: components with errors or warnings since midnight, site system roles and their disk space, the site backup, and the errors written most in the last 7 days. Covers the whole site. Only people whose ConfigMgr role can read the site see anything here. Component and site system times are the site server's own.
- **Slow collections**: How long the site takes to work out each collection's members, and what would make it cheaper. Covers the whole site. Times are from each collection's last run and move with how busy the site is. Incremental ones are checked every few minutes, so Microsoft advises about 200 at most. Lists the collections your role can see.
- **Software sprawl**: Where installed software is spreading: programs with many versions side by side, programs on only a few devices, and programs that first appeared in the last 30 days. Click a program for its versions and devices.
- **Software updates**: How patched the devices in a collection are: the updates missing on the most devices, and each device worst first. Patched means no deployed update is still required. Where updates come from WSUS alone or Intune there is no ConfigMgr scan data, and the report says so.
- **Software usage**: Which programs people run on the devices in the collection, and on how many devices a program has not been run in the chosen days: the list for taking back licences. Type part of a name to see each device, when it was last run there and by whom. Needs the Recently Used Applications class, which is off by default: tick it in Default Client Settings, Hardware Inventory, Set Classes.
- **Startup programs**: Programs that start with Windows on the devices in the collection, the usual reason sign-in is slow: how many devices run each one and where it starts from. Type part of a name to find the devices that have it. Needs the AutoStart Software class, which is off by default: tick it in Default Client Settings, Hardware Inventory, Set Classes.
- **Stopped services**: Services set to start with Windows that were not running at the last hardware inventory. By default only the unusual ones: stopped here, but running on at least 80% of the devices that have the service. Type part of a service name to find it. Needs State ticked under the Services class, which is off by default: Default Client Settings, Hardware Inventory, Set Classes.
- **Update scan errors**: Devices whose scan for ConfigMgr updates fails, grouped by error with what it means and what to try, and devices that haven't scanned in 14 days. A device that can't scan can't patch. Empty where updates don't come from ConfigMgr (plain WSUS, Windows Update or Intune). Click a device name for its one-pager.
- **Update source**: Which devices have a Windows Update policy that points them at an update server (WSUS or ConfigMgr), and which don't and may be getting updates straight from Microsoft. Inventory holds the policy's switch, not the server's name, so a device pointed at the wrong server still counts as using one. Click a device name for its one-pager.
- **Update windows**: Which maintenance windows decide when each device in the collection installs updates, from every collection the device is in. All over: its only windows have passed, so updates wait for good. Too short: no window is as long as you picked. No window: a required update installs, and may restart the device, at its deadline. You only see windows on collections your role can see. Click a device name for its one-pager.
- **USB devices and printers**: USB devices and printers on the devices in the collection, and how many devices have each. USB storage is listed by device; type part of a name to find anything else. It is what was there when hardware inventory ran, so a stick plugged in for an hour can be missed. Needs the USB Device and Printer Device classes, which are off by default: tick them in Default Client Settings, Hardware Inventory, Set Classes.
- **Users and devices**: Each device with its primary users, last signed-in user and top console user. Type part of a user name to find their computers; use All Systems to search everywhere you can see.
- **Virtual machines**: Virtual machines in the collection by platform and host, with Windows, processors, memory and whether they still check in. Virtual means the site says so or the hardware name belongs to a hypervisor. Only Hyper-V tells its machines which host they run on, so others show no host. Quiet ones may be off or forgotten. Click a device name for its one-pager.
- **Where devices are**: Which boundary group, Active Directory site, IP subnet or OU each device in the collection is in, and how many are online now. Boundary group and online come from the client's last connection to its management point. A device on several subnets shows under each but counts once in the tiles. OUs need Active Directory System Discovery. Click a device name for its one-pager.
- **Who changed what**: What people created, changed, deployed or deleted in ConfigMgr, newest first, from the site's own audit messages. Covers the whole site. Changes made by scripts count too, and the site makes a few itself (NT AUTHORITY\SYSTEM). One click in the console can write several messages. A type this report doesn't know shows its message number. Shows the newest 5,000.
- **Windows activation**: Whether Windows is activated on each device in the collection, how it is licensed (KMS, MAK, OEM, retail or subscription) and when a time-limited activation runs out. Never shows any part of a product key. Needs the SW Licensing Product class, which is off by default: tick it in Default Client Settings, Hardware Inventory, Set Classes, and untick its product key properties.
- **Windows apps**: Windows (Store) apps on the devices in the collection: games, news and other consumer apps, apps from other companies, and which devices and people have one. Type part of a name, or click a number, for the devices.
- **Windows releases**: The Windows release each device in a collection runs, against a target release (by default the one Windows offers most of them): which devices are behind, and why, from Windows' own upgrade check on each device. By release, and by model family and generation. Click a family to open it. Servers and LTSC devices are never counted as behind. Patch levels: how many devices of each release are on each monthly update.

Times: inventory times are the site server's local time; status and health times are converted from UTC to the
report server's time zone. Each report says which.

## Run a query in SSMS

`.\Reports\Show-Query.ps1 .\Reports\Queries\<Report>\<Dataset>.sql -Copy` puts a query on the clipboard with a
test line at the top (`@UserSIDs = 'disabled'` means no role-based filter, which only works in SSMS).

Free and open source (MIT, see LICENSE). Source, updates and issues: https://github.com/JBoogieman/configmgr-reports
