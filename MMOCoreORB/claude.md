# CLAUDE.md — SWGEmu (Core3 / MMOCoreORB) Project Guide

## Project Overview
This is a custom Star Wars Galaxies Emulator (SWGEmu Core3) server built on Engine3 (C++17/20, IDL object compiler, BerkeleyDB, LuaJIT).
- **C++ Source:** `MMOCoreORB/src/`
- **Lua Scripts & Templates:** `MMOCoreORB/bin/scripts/`
- **Server Configs:** `MMOCoreORB/bin/conf/`
- **Server Logs:** `MMOCoreORB/bin/logs/`
- **Build Output:** `MMOCoreORB/build/`

## Token & Context Conservation Rules (CRITICAL)
1. **Never scan the entire repository blindly.** Use targeted `grep` / `rg` on specific subdirectories (`src/server/zone/objects/`, `bin/scripts/screenplays/`, `bin/scripts/mobile/`).
2. **Follow existing Core3 patterns first:** Before writing new C++ or Lua systems, find 1–2 existing implementations in the same directory and match their exact conventions.
3. **Never read compiled binaries or raw database files:** Do not inspect `*.o`, `*.a`, `*.so`, or `bin/databases/*.db`.

## Safe Inspection Rules (Logs, TREs & Builds)

### 1. Server Logs (`bin/logs/`)
- **NEVER read an entire log file** with the Read tool (Core3 logs grow to hundreds of megabytes).
- Always inspect logs via targeted terminal commands:
  - Tail recent output: `tail -n 100 bin/logs/core3.log`
  - Search for crashes/errors: `grep -iE "error|fatal|exception|segfault|assert" bin/logs/core3.log | tail -n 50`

### 2. Client Assets & TRE / IFF Files
- You have full permission to inspect client assets and `.tre` / `.iff` files to verify what templates, datatables, strings, and objects the client has access to.
- **Never dump raw binary `.tre` or `.iff` files directly into context as plain text** (raw binary burns massive tokens).
- Instead, inspect them via Bash using targeted tools:
  - Read extracted text/Lua/JSON client exports if present in the repo.
  - Extract readable paths/strings from binary `.iff` or `.tre` files using `strings` or a quick Python parser script (e.g., `strings path/to/file.iff | grep -i "object/"`).

### 3. Building & Compiling (`MMOCoreORB/build/`)
- You have full access to `build/` to compile targets and verify CMake/compiler output.
- **Do not run broad code searches inside `build/`** (except `CMakeCache.txt` or `CMakeLists.txt` when debugging build flags)—always search `src/` instead so you don't hit auto-generated C++ stubs twice.
- Run targeted builds to save time and output tokens (e.g., `cmake --build build --target core3 -j$(nproc)` or checking `Makefile` first).

## Core3 C++ Architecture & Conventions
- **IDL System (`.idl` files):**
  - Managed network/persistent objects use `.idl` definitions to auto-generate `.h` and `.cpp` boilerplate via `idlc`.
  - **NEVER manually edit auto-generated headers/sources** (`*Implementation.h`, generated stubs) if an `.idl` file governs that class—edit the `.idl` and `*Implementation.cpp` instead.
- **Memory & Threading:**
  - Core3 uses Engine3 smart pointers (`ManagedReference<T>`, `ManagedWeakReference<T>`, `Reference<T>`). Never use raw `new`/`delete` for `ManagedObject` subclasses.
  - Always acquire proper locks (`Locker locker(object)` or `Locker crossLocker(obj1, obj2)`) before mutating `SceneObject` or `CreatureObject` state across threads.
  - Use `Core::getTaskManager()->executeTask(...)` or `Task` subclasses for delayed/async execution.
- **Lua Bindings (`Luna`):**
  - Exposing C++ methods to Lua requires registering them in the class's `Luna` binding (`LuaSceneObject`, `LuaCreatureObject`, etc.) and rebuilding the C++ binary.

## Lua Scripting Conventions (`bin/scripts/`)
- **Screenplays (`bin/scripts/screenplays/`):**
  - Register screenplays in `bin/scripts/screenplays/screenplays.lua` (or custom server include file).
  - Use `registerScreenplay("Name", true)` for active screenplays.
  - Store persistent screenplay state via `readScreenPlayData` / `writeScreenPlayData` or `SceneObject` screenPlay state flags rather than global Lua variables (which reset on server restart).
- **Mobiles & Loot (`bin/scripts/mobile/`):**
  - Every new mobile template must be added to `serverobjects.lua` in its folder.
  - Loot groups must be registered in `bin/scripts/loot/serverobjects.lua` and referenced accurately by group name.
- **Conversations & Sui Menus:**
  - Use `LuaSuiManager` (`SuiListBox`, `SuiMessageBox`, `SuiInputBox`) with explicit callback screenplay/function strings.

## Task Wrap-Up Checklist
When finishing a task, always summarize:
1. Files created/modified
2. Whether a C++ rebuild was run/required or if changes are Lua-only
3. Any manual registration or client-side steps needed (e.g., `serverobjects.lua`, `screenplays.lua`, `.tre` packaging, or database updates).

