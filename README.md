# sadutil

**Steinberg Automated Deployment Utility**

`sadutil` automates the deployment of Steinberg software in enterprise macOS environments. The script downloads Steinberg installation artifacts, validates the signing Team ID, mounts and verifies DMGs when required, and installs software using either the native macOS installer or Steinberg Install Assistant (SIA).

Designed for unattended deployment workflows with Jamf Pro and other MDM platforms.

---

## Features

- Downloads Steinberg installers directly from Steinberg
- Supports both PKG and DMG-based installers
- Verifies Steinberg signing Team ID before installation
- Automates DMG mounting and unmounting
- Uses Steinberg Install Assistant for supported artifacts
- Provides centralized timestamped logging
- Designed for root/MDM execution
- Minimal dependencies using native macOS tools

---

## Supported Artifacts

| Artifact | Description | Installer Type |
|---|---|---|
| `sia-mac` | Steinberg Install Assistant | PKG |
| `sam-mac` | Steinberg Activation Manager | DMG |
| `slm-mac` | Steinberg Library Manager | DMG |
| `smb-mac` | Steinberg MediaBay | DMG |

---

## Requirements

- macOS
- Root privileges
- Internet connectivity

---

## Security

`sadutil` validates all installers against Steinberg's Team ID prior to installation
If the the Team ID does not match, the script exits immediately.

---

## Logging

Logs are written to:
`/private/var/log/sadutil.log`

Example log output:
```
2026-05-20 14:10:02: processing artifact: sia-mac
2026-05-20 14:10:08: Valid team id - 5PMY476BJ6
2026-05-20 14:10:15: Installation success - sia-mac
```
---

## Workflow

### PKG Workflow
1. Download PKG
2. Validate Team ID
3. Install with installer

### DMG Workflow
1. Download DMG
2. Mount DMG
3. Locate embedded PKG
4. Validate Team ID
5. Unmount DMG
6. Install using Steinberg Install Assistant

## Known Limitations

- No retry logic for failed downloads
- Assumes Steinberg's URL structure remains predicatble
- Limited install status handling from SIA

## Future Improvements

- Additional artifact support
- Licensing

---

## Licensing

MIT License

---

## Disclaimer

This project is in no way affiliated with or endorsed by Steinberg Media Technologies GmbH. Use at your own risk in accordance with your organizations software deployment and security policies.
