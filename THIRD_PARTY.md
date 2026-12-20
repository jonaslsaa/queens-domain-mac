# Third-party software

This repository contains only scripts and small tools (MIT, see LICENSE). It does not ship any of the
software below: `install.sh` and `runtime/build-runtime.sh` download each piece from its official
release and verify its SHA-256 checksum on your Mac.

| Component | Version | Source | License |
|---|---|---|---|
| Wine (Sikarugir macOS build) | 10.0, engine `WS12WineSikarugir10.0_6` | https://github.com/Sikarugir-App/Engines/releases/tag/v1.0 (Wine source: https://github.com/Sikarugir-App/wine) | LGPL-2.1-or-later |
| Runtime libraries (GnuTLS, FreeType, SDL2, GStreamer, ICU, …) | Sikarugir Template 1.0.31, `Contents/Frameworks` | https://github.com/Sikarugir-App/Template/releases/tag/v1.0 | Each library's own license (mostly LGPL, MIT, BSD, zlib) |
| DXMT | v0.81 | https://github.com/3Shain/dxmt/releases/tag/v0.81 | LGPL-2.1-or-later, © Feifan He for CodeWeavers |

Microsoft Visual C++ runtime: installed from the game's own `UE4PrereqSetup_x64.exe`, under Microsoft's license.

Queen's Domain is the property of its developers and publishers. No game files are included or downloaded.
