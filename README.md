# J-Sweep

A lightweight (~60 KB) Windows cache and temporary file cleaner built using native PowerShell and WPF. No installers, no background services, and no third-party dependencies.

<img width="1920" height="1080" alt="image" src="https://github.com/user-attachments/assets/8ca48621-68ff-43df-9642-46c2f78d2195" />

## What It Cleans

J-Sweep scans your drive first and lets you choose exactly what to remove:

- Recycle Bin
- Browser Cache (Chrome, Edge, and other common browsers)
- User and Windows Temporary Files
- Application Caches
- GPU Driver Installer Leftovers
- DirectX Shader Cache and System Crash Dumps
- Windows Update and Delivery Optimization Cache

It also includes a built-in **Optimize Drive** option to run SSD TRIM on your system drive.

## Safety

- **Personal data is never touched:** Documents, Downloads, Desktop files, browser passwords, logins, cookies, history, and bookmarks are completely excluded.
- **No automatic deletion:** Everything starts unchecked so you review what gets cleaned.
- **In-use files are skipped:** Files currently locked by running apps are safely ignored without crashing.
- **Open source:** The entire tool is plain-text PowerShell and VBScript so anyone can inspect the code before running it.

## How to Use

1. Click the green **Code** button above and select **Download ZIP**.
2. Extract the ZIP folder anywhere on your PC (or even a USB drive).
3. Double-click `Start J-Sweep.vbs`.
4. Click **Yes** on the Windows Administrator prompt.
5. Click **Analyze & Scan Space**, select the items you want to clean, and hit **Clean Selected Items**.

*Tip: Press `F11` inside the app to toggle borderless fullscreen.*

## Requirements

- Windows 10 or Windows 11
- PowerShell 5.1 (built into Windows)

## License

This project is licensed under the GNU General Public License v3.0. See the [LICENSE](LICENSE) file for details.
