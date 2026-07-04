# Sequence Finder grandMA3 Plugin

This is a simple grandMA3 Lua plugin that opens a search prompt, then shows matching sequences in a UI popup.

## Files

- `SequenceFinder_Simple.xml` is the importable grandMA3 plugin file.
- `SequenceFinder_Simple.lua` is the same source kept separately for editing/pasting.
- `SequenceFinder_Clickable.lua` shows results as a vertical clickable button list.

## Use

1. Put `SequenceFinder_Simple.xml` in the grandMA3 plugin import folder.
2. In grandMA3, open the Plugin Pool.
3. Import `SequenceFinder_Simple.xml`.
4. Run the plugin from the command line with `Plugin "Sequence Finder Simple"` or press the plugin's Run/Execute button.
5. Type part of a sequence name and confirm.
6. Matching sequences appear as buttons in a popup.

Single-clicking a plugin pool tile usually only selects it. It does not always execute the plugin.

The clickable version does not use `List Sequence` to print results into command history. It reads the sequence pool and displays matches as vertical buttons. Pressing a result selects that sequence.
