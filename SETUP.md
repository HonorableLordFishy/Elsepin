# Get started with Elsepin

## Install

1. Download the published IPA from [Elsepin Releases](https://github.com/N3moStudio/Elsepin-Releases/releases/latest). The current public release is **2.6.0**; **2.6.1 through build 86 is still in final testing**. Draft notes and build records are not public downloads.
2. Sign the IPA using your preferred compatible signing method, such as SideStore or FlareStore. Keep the bundled extension for widgets and Live Activities; capabilities depend on the signing setup.
3. **For 2.4.x → 2.5.x, export your library first:** the new app identity creates a separate installation. Follow [the migration checklist](docs/TESTING-2.5.md). For later updates with the same identity, use the same signing setup and install over the current app.

Export a backup before replacing an existing installation. Import a
library through **Settings → Import & export** using a file or pasted JSON.
Review individual changes before saving. See [backup import help](docs/BACKUPS.md)
and [location widgets and named areas](docs/WIDGETS-AND-AREAS.md).

## Before your first session

Choose Simple or Advanced when you finish the welcome questions. You can switch
later under **Settings → Appearance → Map view**. Read the safety notice and
Terms of Service, then check the acknowledgment to continue to pairing.
**Set up later** lets you explore the map without connecting a device.

The optional tour starts on the map. Each Settings step shows the row to open
before taking you to the actual page. To return later, open **Settings → Safety
& guidance** and select **Replay tutorial** or **Safety notice**. End an active
session before replaying the tutorial.

In an emergency, call your local emergency number immediately (911 in the
U.S.). Give your actual location or a nearby landmark if you can. Do not wait
to turn off the simulation. [What emergency services may receive](docs/PRIVACY.md#emergency-location).

## Connect

Open Elsepin’s setup checklist: **Wi-Fi → LocalDevVPN → Pairing → Check connection**.
Install and connect [LocalDevVPN](https://apps.apple.com/us/app/localdevvpn/id6755608044).
The default tunnel address is `10.7.0.1`.

**On-device pairing, where supported (iOS 27):**

1. Open **Settings → Connection → Pair on this iPhone**, then start pairing.
2. Allow the requested Local Network access. Follow Elsepin’s prompts into iPhone **Settings → Privacy & Security → Developer Mode → Pair with Host**.
3. Choose **Elsepin**. Enter your iPhone passcode when iOS requests it, then the separate six-digit pairing code shown by Elsepin.
4. Return to Elsepin and complete the connection check.

**Import an existing pairing:** generate an **RPPairing** file using
[idevice_pair](https://github.com/jkcoxson/idevice_pair/releases) on your computer,
then import, share, or paste it into Elsepin. A SideStore `.mobiledevicepairing`
file is a different format. Keep pairing files private.

## Move

Search or select a location, review the pin, then tap **Teleport**. For a journey,
choose **Show route**, review it, then **Start route**. The joystick becomes
available after a session is established.

- **Pause route** holds the current point.
- Set stop waits with Hours / Minutes / Seconds, from **0** (pass through) to **24 hours**. For example, choose **15 seconds** for a short stop.
- Choose **Settings → Usual speeds → Speed units** for mph or km/h. Changing units does not change a trip’s actual speed.
- **End route** stops travel while retaining the held point.
- **Stop spoofing** requests clearing the simulated location. A failed clear is not a successful reset; reconnect and retry.

Wi-Fi is required to establish a fresh developer connection. Connecting to another
device's Wi-Fi hotspot can also work. An already working
session can continue after leaving Wi-Fi, subject to iOS execution and the
connection staying usable. Force-closing Elsepin does not prove the simulated
location was cleared. If clearing fails, reconnect Wi-Fi and LocalDevVPN, retry
Stop, and check the location in another app.

## Session safety

Open **Settings → Session safety**. The current session shows when you
started and whether a stop is scheduled.

- **Auto-stop** starts off. Choose a limit of 1, 2, 3, 4 or 5 hours. Time
  includes pauses and held locations. Choosing a limit shorter than the elapsed
  session requests a stop immediately.
- **Check in** defaults to every hour. You can choose 30 minutes or 1, 2, 3,
  4 or 5 hours. Choose **Stop now** or **Keep going** in the check-in sheet.
  Continuing or dismissing it leaves the stop deadline unchanged. If both
  events fall at the same time, Auto-stop takes priority.
- Allow notifications to see reminders when Elsepin is in the background.
  iOS can delay delivery or suspend the app. A notification alone cannot
  clear your location. Reopen Elsepin to check the result.
- **Time limit reached** means a clear request may still be in progress.
  **Simulation cleared** means the iPhone confirmed the request. Other apps
  may take time to refresh. If the clear is unconfirmed, check your connection
  and choose **Retry clear**.

## Optional Find My checks

Existing builds offer **Find My & Life360** under advanced settings, with a [cloud helper](CloudFindMy/RENDER-SETUP.txt)
or [Windows helper](Companion/README.txt). Use your own service and account;
one helper is active at a time. The Windows computer must remain awake and
reachable on the same Wi-Fi. A cloud helper can work while that computer is off.

**Connection checks (3–15 seconds)** control Elsepin’s own connection evidence.
Find My reports are fetched separately, around once per minute; faster Elsepin
checks cannot make Apple produce a newer report. Devices is not Find My People.

Helper guides retain their minimum compatible version, 2.3.2; they also apply
to 2.6.0 and test build 86; Life360 cloud support requires the updated helper.
These experiments are optional, unofficial and may stop working. A proposed fresh
Life360 map integration is not included. See [privacy and limits](docs/PRIVACY.md).
