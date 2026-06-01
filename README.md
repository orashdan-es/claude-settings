# Claude Code Settings

Global Claude Code configuration for portable setup across laptops.

## Contents

- **settings.json** — Main Claude Code settings (model, theme, permissions, plugins, effort level, etc.)
- **settings.local.json** — Local overrides (environment, output style)
- **statusline.sh** — Custom status line script
- **CLAUDE.md** — Global instructions for all projects

## Setup on New Laptop

```bash
# Clone this repo
git clone <repo-url> ~/Documents/claude-settings

# Copy settings to ~/.claude/
mkdir -p ~/.claude
cp ~/Documents/claude-settings/settings.json ~/.claude/
cp ~/Documents/claude-settings/settings.local.json ~/.claude/
cp ~/Documents/claude-settings/statusline.sh ~/.claude/
cp ~/Documents/claude-settings/CLAUDE.md ~/.claude/

# Make statusline script executable
chmod +x ~/.claude/statusline.sh
```

Then restart Claude Code.

## Update Settings

If you change settings in Claude Code:
1. Copy the updated files from `~/.claude/` back here
2. Commit and push
