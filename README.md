<div align="center">
  <img src="screenshots/banner.png" alt="Lighter" width="100%">
  <p><strong>One place to understand, customize, and manage Windows 11.</strong></p>
  <p>
    Lighter brings together system information, configurable Windows settings, maintenance tools, and hardware testing guides in a simple interface.
  </p>
  <p>
    <a href="#the-lighter-approach">Approach</a> ·
    <a href="#features">Features</a> ·
    <a href="#screenshots">Screenshots</a> ·
    <a href="#installation">Installation</a> ·
    <a href="#version-and-validation">Version and validation</a>
  </p>
  <p>
    <img src="https://img.shields.io/badge/Version-1.1.0--dev.1-64748b?style=flat-square" alt="Version 1.1.0-dev.1">
    <img src="https://img.shields.io/badge/Windows-11-0078D4?style=flat-square&logo=windows11&logoColor=white" alt="Windows 11">
    <img src="https://img.shields.io/badge/PowerShell-5.1-5391FE?style=flat-square&logo=powershell&logoColor=white" alt="PowerShell 5.1">
    <img src="https://img.shields.io/badge/Languages-TR%20%7C%20EN%20%7C%20RU-64748b?style=flat-square" alt="Turkish, English and Russian">
    <img src="https://img.shields.io/badge/Status-In%20Development-f59e0b?style=flat-square" alt="In development">
  </p>
</div>

---

## Installation

**Try Lighter.** Open Windows PowerShell and run:

```powershell
$installerUrl = 'https://raw.githubusercontent.com/alpsddd/Lighter/main/install.ps1'
$installerPath = Join-Path $env:TEMP 'Lighter-install.ps1'

try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    Invoke-WebRequest -Uri $installerUrl -OutFile $installerPath -UseBasicParsing

    if (-not (Test-Path -LiteralPath $installerPath) -or (Get-Item -LiteralPath $installerPath).Length -lt 1KB) {
        throw 'The Lighter installer could not be downloaded correctly.'
    }

    powershell.exe -NoProfile -ExecutionPolicy Bypass -File $installerPath
    if ($LASTEXITCODE -ne 0) {
        throw 'The Lighter installer returned an error.'
    }
}
finally {
    Remove-Item -LiteralPath $installerPath -Force -ErrorAction SilentlyContinue
}
```

<sub>Windows 11 · PowerShell 5.1 · Microsoft Edge recommended</sub>

This downloads the installer script from GitHub as a local file, then runs it in a separate Windows PowerShell process. The installer downloads the application archive, starts Lighter with administrator privileges, and removes the staged application files after Lighter exits.

> **Security note:** This process downloads a PowerShell script from GitHub and runs it. The script is saved locally first, so you can inspect it before running it.

<details>
  <summary>Inspect the installation script first</summary>

  ```powershell
  $url = 'https://raw.githubusercontent.com/alpsddd/Lighter/main/install.ps1'
  $file = Join-Path $env:TEMP 'Lighter-install.ps1'

  [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
  Invoke-WebRequest -Uri $url -OutFile $file -UseBasicParsing
  notepad $file

  # Run it after reviewing:
  powershell.exe -NoProfile -ExecutionPolicy Bypass -File $file
  Remove-Item -LiteralPath $file -Force
  ```
</details>

<details>
  <summary>Run manually from the ZIP archive</summary>

  Download the repository as a ZIP file and extract the entire archive. Keep the `Core`, `UI`, and `Data` folders together with `Lighter.ps1` and `Lighter.cmd`, then run `Lighter.cmd`. Do not move the launcher script out of the extracted project folder.
</details>

## The Lighter approach

Optimizing a PC is not about presenting dozens of switches and changing all of them at once. Every system has different hardware, usage patterns, and requirements. The idea behind Lighter is simple: **give users a tool that explains what it does and keeps them in control.**

Lighter does not aim to apply the same "magic FPS" tweaks to every computer. Instead, it presents Windows settings with explanations so you can choose what you actually need. You can start with a conservative or more comprehensive preset, and previous values are saved for supported reversible changes. You can also choose to create a Windows restore point before applying changes.

The goal is not to change your PC at any cost. It is to help you understand your system and make informed decisions about what to change.

## Features

<table>
  <tr>
    <td width="50%" valign="top">
      <h3>01 · System analysis</h3>
      <p>View CPU, GPU, memory, motherboard, BIOS, and network information. Review disk health counters when exposed by Windows storage drivers, </p>
    </td>
    <td width="50%" valign="top">
      <h3>02 · Windows settings</h3>
      <p>Review privacy, appearance, gaming, power, and network options individually. Each tweak can show its effect area, restart requirement, verification method, and explanation. Review recent changes alongside the existing undo controls.</p>
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>03 · Maintenance tools</h3>
      <p>Manage temporary files, the Windows Update download cache, and the DNS cache. Access disk and system-file checks, and review the space recovered after cleanup.</p>
    </td>
    <td width="50%" valign="top">
      <h3>04 · Benchmark guides</h3>
      <p>Find tools, steps, and result fields for CPU, GPU, RAM, and SSD testing. Compare entered results with approximate references, while keeping in mind that different test conditions can affect scores.</p>
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>05 · Application catalog</h3>
      <p>Browse the existing application catalogue and its categories. Separate views show applications to install, applications currently installed, and available updates. Supported packages use WinGet for install, update, and uninstall operations.</p>
    </td>
    <td width="50%" valign="top">
      <h3>06 · Startup and guides</h3>
      <p>Review applications that launch with Windows and their startup impact. Enable or disable supported startup entries, manage running processes, and use EcoQoS options. Learn about settings through written and video guides.</p>
    </td>
  </tr>
</table>

### A few details that make Lighter different

- **Understand first, change second:** System analysis is read-only and does not modify your PC.
- **Windows data instead of guesses:** Startup impact is taken from Windows startup measurements when available. Lighter does not invent an impact rating when data is unavailable.
- **Designed with rollback in mind:** Previous states are saved for supported registry and service changes. Irreversible operations are marked separately and require confirmation.
- **Honest about benchmarks:** Lighter does not run benchmark workloads itself. It organizes test tools and measurement steps to help you compare results under consistent conditions.
- **Local logs:** Change and error logs are stored in Lighter's local application folder.

### Network diagnostics

The **Network** section checks active adapters, local gateway reachability, a public ICMP target, packet loss, latency variation (jitter), and DNS resolution time. ICMP replies can be blocked by firewalls or remote hosts, so a failed ping alone does not prove that internet access is unavailable.

### Modular source layout

The application keeps its existing PowerShell 5.1 runtime and web-based interface, but the source is separated into smaller parts:

- `Core/` contains system analysis, disk health, diagnostics, networking, WinGet inventory, and change-history modules.
- `UI/` contains the HTML, CSS, and JavaScript interface.
- `Data/tweak-metadata.json` contains the explanation metadata shown for Windows tweaks.
- `tests/` contains static validation and deterministic checks for selected module behavior.

Repair and network checks are on-demand and read-only. Lighter does not run its own benchmark workload or keep a background hardware-monitoring process running.

## Screenshots

Take a look at the main sections of Lighter:

<div align="center">
  <img src="screenshots/msedge_Om3THHpJyU.png" alt="Lighter system analysis screen" width="92%">
  <p><sub><strong>System analysis</strong> · A detailed overview of your hardware and Windows configuration.</sub></p>
</div>

<table>
  <tr>
    <td width="50%" align="center" valign="top">
      <img src="screenshots/msedge_k0l2BWiFvl.png" alt="Windows settings and optimization" width="100%">
      <p><sub><strong>Windows settings and tweaks</strong></sub></p>
    </td>
    <td width="50%" align="center" valign="top">
      <img src="screenshots/msedge_UvDvjtxHRC.png" alt="Benchmark section" width="100%">
      <p><sub><strong>Benchmark</strong> · Testing tools and result analysis.</sub></p>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center" valign="top">
      <img src="screenshots/msedge_L8EKDHpzpt.png" alt="Maintenance tools" width="100%">
      <p><sub><strong>Maintenance</strong></sub></p>
    </td>
    <td width="50%" align="center" valign="top">
      <img src="screenshots/msedge_UL12iKmCVH.png" alt="Application catalog" width="100%">
      <p><sub><strong>Applications</strong> · Browse and install useful software.</sub></p>
    </td>
  </tr>
</table>

<div align="center">
  <img src="screenshots/msedge_ZYH29RdSlK.jpg" alt="Lighter guides section" width="86%">
  <p><sub><strong>Guides</strong> · Learn about settings and make more informed choices.</sub></p>
</div>

## Version and validation

The development version is tracked in the `VERSION` file. Changes are documented in [CHANGELOG.md](CHANGELOG.md). When a version tag (for example, `v1.1.0`) is pushed, GitHub Actions automatically creates a Release. See [RELEASE.md](RELEASE.md) for the release process.

Every push and pull request runs a validation workflow on Windows. It checks PowerShell syntax, the embedded JavaScript interface code, and critical safety regressions. The workflow downloads the source archive for the exact commit being tested. These checks do not replace end-to-end testing on a real Windows 11 installation.

## Important notes

Lighter is still in development and needs testing across different Windows versions and hardware configurations. Some settings may disable Windows features or change expected behaviour. Read each description before applying a setting. Application-removal options can affect existing user profiles and packages provisioned for new users, so review the confirmation prompt carefully.

Some maintenance operations are permanent, such as emptying the Recycle Bin. Benchmark and stress-testing tools can place a heavy load on hardware; monitor temperatures and stop a test if you notice a problem. Creating a restore point or an appropriate backup before making changes is recommended.

## Contributing and feedback

Lighter is an ongoing project, and feedback is welcome. When reporting a problem, include your Windows version, the exact error message, and the steps needed to reproduce it.

Before sharing logs or screenshots, remove private information such as your username, device serial number, and personal file paths. For third-party brand assets, see [ASSET-LICENSING.md](ASSET-LICENSING.md).

## License

Lighter's source code is released under the [MIT License](LICENSE). You may use, modify, and distribute it as long as you retain the copyright and license notices. The software is provided without warranty.

Third-party brand and application images in the `logolar/` folder are not automatically covered by this license. See [ASSET-LICENSING.md](ASSET-LICENSING.md) for details.

---

<div align="center">
  <p><strong>Lighter</strong></p>
  <sub>An independent utility for Windows 11.</sub>
</div>
