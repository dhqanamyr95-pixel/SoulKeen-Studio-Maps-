# SOULKEEN STUDIO V2 — Architecture

## Platform strategy
- Shared Godot 4.8 project and core scene data.
- Android-first touch interface, with a separate desktop interaction profile planned for Windows.
- Mobile renderer uses Compatibility / OpenGL for broader Android device support.
- Heavy optional AI models are downloaded as separate model packs, not bundled into the base APK.

## Module boundaries
- Core: project lifecycle, scene graph, resource registry.
- Viewport: camera navigation, selection, transform tools.
- Modeling: mesh creation, editing, sculpting.
- Lookdev: materials, textures, UV, lighting.
- Production: animation, physics, rendering, export.
- AI: offline model adapters and online inference gateway.
- Platform: Android touch controls and Windows mouse/keyboard controls.

## Compatibility
The initial target is a lightweight baseline suitable for testing on mid-range Android devices. GPU-heavy rendering, large AI models and high-resolution assets must be capability-gated. A successful APK export is not proof of runtime performance; device testing is required.

## Current implementation status
The initial workspace shell, embedded 3D viewport, cube/sphere creation, delete action, and basic tool-state feedback are implemented. The remaining modules are planned, not yet implemented.
