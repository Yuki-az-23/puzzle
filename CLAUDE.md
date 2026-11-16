# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

**Puzzle** — a Godot 4.6 game project using GDScript, GL Compatibility renderer, and Jolt Physics engine.

## Tech Stack

- **Engine**: Godot 4.6 (GL Compatibility renderer; D3D12 on Windows)
- **Physics**: Jolt Physics (Godot's built-in Jolt integration)
- **Language**: GDScript
- **AI Integration**: `godot_mcp` addon (v0.5.0) — WebSocket-based MCP server for AI-assisted development

## Development

- Open `project.godot` in the Godot 4.6 editor
- The Godot editor path is configured in `.vscode/settings.json` (`/Applications/Godot.app`)
- Scenes and scripts should be created inside the Godot editor or via the MCP tools
- The `addons/godot_mcp/` directory is managed by the addon — do not modify its files

## Project Structure

- `addons/godot_mcp/` — MCP server integration plugin (auto-loaded). Contains `MCPClient`, `ToolExecutor`, runtime autoload, and tool modules (scene, script, project, file, asset, visualizer tools). Do not edit.
- `icon.svg` — Project icon
- `project.godot` — Engine config (rendering, physics, application settings)

## Architecture: godot_mcp Addon

The addon bridges AI assistants to the Godot editor via WebSocket:
- **`plugin.gd`** — EditorPlugin entry point; connects to MCP server, sets up status indicator
- **`mcp_client.gd`** — WebSocket client managing connections to the MCP server
- **`tool_executor.gd`** — Dispatches tool requests to the appropriate tool module
- **`runtime/mcp_runtime.gd`** — Autoload singleton for in-game runtime queries
- **`tools/`** — Tool modules: `scene_tools`, `script_tools`, `project_tools`, `file_tools`, `asset_tools`, `visualizer_tools`
- **`utils/`** — `variant_codec.gd` (serialization), `paths.gd` (path utilities)

Status indicator in the editor toolbar shows: "Connecting..." → "No Agent" (orange) → "Agent Active" (green)

## Conventions

- Line endings: LF (enforced via `.gitattributes`)
- Charset: UTF-8 (enforced via `.editorconfig`)
- `.godot/` and `android/` are git-ignored