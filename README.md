<img src="docs/stills/cale-mark.webp" width="64" alt="Cale Media">

# C.A.L.E

The full AI workbench. Start with Chat and add features when you need them.

**[Download C.A.L.E for Windows x64](https://github.com/CaleMediaDev/cale-ai-workbench-downloads/releases/download/rust-v0.24.245/C.A.L.E_0.24.245_x64-setup.exe)** | [Release notes and checksums](https://github.com/CaleMediaDev/cale-ai-workbench-downloads/releases/tag/rust-v0.24.245)

**[Download the 0.24.255 Windows x64 portable preview](https://github.com/CaleMediaDev/cale-ai-workbench-downloads/releases/download/portable-v0.24.255/CALE-0.24.255-Windows-x64.zip)** | [Preview notes and checksums](https://github.com/CaleMediaDev/cale-ai-workbench-downloads/releases/tag/portable-v0.24.255)

Click **Voice chat** in Chat to speak, hear a reply and continue hands-free. Use **Voice options** to test Windows speech without opening the microphone, dictate a draft, or read a saved reply aloud. Say “Stop voice” while listening or click **Stop** at any time. Windows English speech recognition and a default microphone are required. Chat uses your existing AI settings.

Try “Open the lawn care subreddit and read the top posts,” then “Read the comments on the second post.” Reddit access depends on what loads in the Workbench browser. Say “Make me a lawn care website” to start a new local project.

Open **3D Studio** and choose **Quick** to test a shape, **Studio** for the original texture workflow or **Fine** for a denser mesh. Inspect the surface in **Clay** or **Wire**. For generated STL and 3MF exports, enter the longest side in millimeters. New standard reconstructions filter tiny detached fragments.

Open **Images** and choose **Balanced** for 14-step local SSD-1B renders. Choose **Quality** for the original workflow or **Fast preview** for quick drafts. Balanced and 1024 px output need the optional SSD-1B model and an NVIDIA GPU with at least 8 GB of VRAM. Click the image for a larger view, or use **Shuffle** to try a different seed.

Close C.A.L.E, extract the full ZIP and run `cale-workbench-next.exe`. It uses your existing profile. Keep your previous folder for rollback. The stable installer and automatic update channel remain unchanged.

C.A.L.E starts with Chat, saved conversations, local AI, project tools and browser
automation. Images, Video, Music, 3D, Android and Home/device tools are available
in the same app. Choose **Install** on a feature page to add its components.

Ask Chat to find local businesses on Google Maps and save the results as an Excel file. For a statewide search, try **Find plumbers across Michigan**. C.A.L.E saves progress and lets you resume from the same conversation. Ask Chat for only the listings without a website, combine conditions such as a listed phone number, or show all results again. Choose **Prepare message** to review a website inquiry and confirm sending it to the eligible recipients.

The Windows installer is **339.8 MB** and includes Chat and browser runtimes.
First launch downloads **four Core model files, about 4.56 GB**, with per-file
progress. No separate Ollama installation is needed.

The optional coding setup downloads **SC117 Qwen4-35B-A3B** with 35.2 GB of model weights plus the matching llama.cpp runtime. You can download the model on any supported Windows x64 PC with enough free disk space. C.A.L.E checks the hardware when you try to run the model.

## Install

1. Run **C.A.L.E_0.24.245_x64-setup.exe**.
2. Open **C.A.L.E** and let the local AI setup finish.
3. Start working in Chat. Add other features whenever you want them.

Each optional feature shows its download size and requirements before setup.
Chat stays available while additional components install. C.A.L.E checks your PC
and automatically prepares compatible graphics acceleration. NVIDIA setup adds
about **916.7 MB**; Vulkan setup for compatible AMD or Intel graphics adds about
**39.1 MB**. Basic Chat can use the CPU when acceleration is unavailable.
C.A.L.E checks the free GPU memory, RAM and Windows commit headroom on your PC. It can place the full 35B on a compatible GPU when it fits, divide the work between GPU and RAM, or use the CPU. There is no fixed upper VRAM limit. A new GPU configuration must pass a local model build and an offline browser check. The measured CPU configuration needs 26 GiB free physical RAM and 14 GiB commit headroom. See the release notes for the tested hardware. Chat shows saved project files as a build progresses. When the first web page arrives, its preview opens in the conversation and updates as files change.

Use **Check for updates** beside the version number. Automatic update checks can
be switched on or off in Settings. Download an available update when you are
ready, then let C.A.L.E save and close; open it again to finish installing.

C.A.L.E is free to use. Every feature is available without a donation.

Version **0.24.245** | Build source: `d126c2adcd98f416513a4a4d7ba0afe6ca091486` | [Release history](https://github.com/CaleMediaDev/cale-ai-workbench-downloads/releases)

## Made with C.A.L.E

*Last Light at the Rink* was made in an earlier prepared Workbench installation.
Its studio components are optional downloads in the current app.

[![Play Last Light at the Rink with sound](docs/stills/play-last-light.jpg)](https://calemediadev.github.io/cale-ai-workbench-downloads/films/last-light-at-the-rink.mp4)

**[Play the one-minute film](https://calemediadev.github.io/cale-ai-workbench-downloads/films/last-light-at-the-rink.mp4)** | [Open the player](https://calemediadev.github.io/cale-ai-workbench-downloads/#watch)

[Support development on Venmo](https://venmo.com/u/tahoecale) | [Cale Media](https://calemedia.com/cale-ai-workbench-white-paper/) | [Contact](https://calemedia.com/contact/)
