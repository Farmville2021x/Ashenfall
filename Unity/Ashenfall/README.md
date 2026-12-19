# Ashenfall Unity project

This folder contains the Unity source foundation. It is not yet a fully wired playable scene; the prototype scripts need scene objects and Inspector references configured.

## Open
Open this folder in Unity Hub using Unity 6.0. The editor version is recorded in `ProjectSettings/ProjectVersion.txt`.

## Prototype setup
Follow the steps in `Assets/Ashenfall/ART_DIRECTION.md` and the root README. Create a 3D scene with a ground plane, a Player capsule with CharacterController, and enemy capsules. Add the supplied scripts and wire their target/prefab references in the Inspector.

## Build
Add your configured gameplay scene to Build Profiles (Windows x86_64). The automated workflow expects the Unity project at this path and builds it to a Windows player.
