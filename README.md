[![C.A.L.E • Download the stable Windows x64 installer](media/cale-windows.svg)](https://github.com/CaleMediaDev/cale-ai-workbench-downloads/releases/download/rust-v0.24.245/C.A.L.E_0.24.245_x64-setup.exe)

# C.A.L.E AI Workbench

Chat with a local AI, build websites, or turn a prompt into a short film on your Windows PC. C.A.L.E is free. Start with Chat and install the creative tools you want later.

## Install on Windows

**[Download the Windows x64 installer](https://github.com/CaleMediaDev/cale-ai-workbench-downloads/releases/download/rust-v0.24.245/C.A.L.E_0.24.245_x64-setup.exe)** · Stable 0.24.245 · 339.8 MB · [Release notes and checksums](https://github.com/CaleMediaDev/cale-ai-workbench-downloads/releases/tag/rust-v0.24.245)

1. **Run** `C.A.L.E_0.24.245_x64-setup.exe` from your Downloads folder and follow the installer.
2. **Open C.A.L.E** and stay online while it downloads four local AI files **(4.56 GB total)**. You can follow each download on screen. No separate Ollama setup is needed.
3. **Open Chat** and try *“Write a short welcome message for my new website.”*

Basic Chat works on CPU. C.A.L.E may also download graphics support for compatible hardware. You can skip the 35B coding model and all studio downloads to get started.

## What will you make?

| Try this | Where to start |
| --- | --- |
| Find local businesses | Ask Chat to *“Find plumbers across Michigan.”* Then ask *“Show only businesses without websites.”* Export the results to Excel. |
| Build a website | Open a project in Chat and describe the site. With the coding model set up, you can preview the first page as files are saved. |
| Make a short film | Open Video to install the studio tools. Describe the scene and soundtrack, then export an MP4. |
| Explore other tools | Open Images, Music, 3D, Android or Home to see the requirements and download size before choosing **Install**. |

## Setup and updates

<details>
<summary><strong>How much more will C.A.L.E download?</strong></summary>

Chat stays available while optional components install.

| Component | Additional download |
| --- | --- |
| NVIDIA acceleration | About 916.7 MB |
| Vulkan acceleration for compatible AMD or Intel graphics | About 39.1 MB |
| SC117 Qwen4-35B-A3B coding model | 35.2 GB of weights plus the matching llama.cpp runtime |

C.A.L.E checks available GPU memory, RAM and Windows commit headroom before running the coding model. It can use a compatible GPU, split the work between GPU and RAM, or use the CPU. The tested CPU configuration needed 26 GiB of free physical RAM and 14 GiB of commit headroom. See the [stable release notes](https://github.com/CaleMediaDev/cale-ai-workbench-downloads/releases/tag/rust-v0.24.245) for tested hardware.

</details>

<details>
<summary><strong>How do I update an existing installation?</strong></summary>

Choose **Check for updates** beside the version number. Download the update, let C.A.L.E save and close, then reopen it to finish. You can change automatic update checks in Settings.

[Release history](https://github.com/CaleMediaDev/cale-ai-workbench-downloads/releases) · Stable build source `d126c2adcd98f416513a4a4d7ba0afe6ca091486`

</details>

<details>
<summary><strong>Try the portable preview · 0.24.255 · Voice chat, Images and 3D</strong></summary>

The preview is optional and uses your existing profile. Keep your previous folder for rollback. The stable update channel is unchanged.

1. Close C.A.L.E and [download the Windows x64 preview ZIP](https://github.com/CaleMediaDev/cale-ai-workbench-downloads/releases/download/portable-v0.24.255/CALE-0.24.255-Windows-x64.zip).
2. Right-click the ZIP, choose **Extract All**, and open the extracted folder.
3. Run `cale-workbench-next.exe` from that folder.

[Preview notes and checksums](https://github.com/CaleMediaDev/cale-ai-workbench-downloads/releases/tag/portable-v0.24.255)

Click **Voice chat** in Chat to speak, hear a reply and continue hands-free. Use **Voice options** to test Windows speech without opening the microphone, dictate a draft, or read a saved reply aloud. Say “Stop voice” while listening or click **Stop** at any time. Windows English speech recognition and a default microphone are required. Chat uses your existing AI settings.

Try “Open the lawn care subreddit and read the top posts,” then “Read the comments on the second post.” Reddit access depends on what loads in the Workbench browser. Say “Make me a lawn care website” to start a new local project.

Open **3D Studio** and choose **Quick** to test a shape, **Studio** for the original texture workflow or **Fine** for a denser mesh. Inspect the surface in **Clay** or **Wire**. For generated STL and 3MF exports, enter the longest side in millimeters. New standard reconstructions filter tiny detached fragments.

Open **Images** and choose **Balanced** for 14-step local SSD-1B renders. Choose **Quality** for the original workflow or **Fast preview** for quick drafts. Balanced and 1024 px output need the optional SSD-1B model and an NVIDIA GPU with at least 8 GB of VRAM. Click the image for a larger view, or use **Shuffle** to try a different seed.

</details>

## Made with C.A.L.E

*Last Light at the Rink* was made in an earlier prepared Workbench installation.
Its studio components are optional downloads in the current app.

[![Play Last Light at the Rink with sound](docs/stills/play-last-light.jpg)](https://calemediadev.github.io/cale-ai-workbench-downloads/films/last-light-at-the-rink.mp4)

**[Play the one-minute film](https://calemediadev.github.io/cale-ai-workbench-downloads/films/last-light-at-the-rink.mp4)** | [Open the player](https://calemediadev.github.io/cale-ai-workbench-downloads/#watch)

[Support development on Venmo](https://venmo.com/u/tahoecale) | [Cale Media](https://calemedia.com/cale-ai-workbench-white-paper/) | [Contact](https://calemedia.com/contact/)
