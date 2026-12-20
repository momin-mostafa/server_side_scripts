# checkUserSubmission

A lightweight Bash CLI tool to inspect SQLite form submissions from anywhere in the terminal with formatted dates and unpacked JSON fields.

## Installation

1. Save the script to `~/.local/bin` and make it executable:
   ```bash
   mkdir -p ~/.local/bin
   nano ~/.local/bin/checkUserSubmission   # Paste script contents
   chmod +x ~/.local/bin/checkUserSubmission
   ```

2. Ensure `~/.local/bin` is in your `PATH`:
   ```bash
   echo 'export PATH="HOME/.local/bin:PATH"' >> ~/.bashrc
   source ~/.bashrc
   ```

## Usage

| Command | Description |
| :--- | :--- |
| `checkUserSubmission` | Show the 10 most recent submissions with all JSON fields |
| `checkUserSubmission 25` | Show the 25 most recent submissions |
| `checkUserSubmission -n 25` | Show the 25 most recent submissions (flag syntax) |
| `checkUserSubmission -e` | Show only the extracted `email` field for the latest 10 |
| `checkUserSubmission -e 25` | Show only the extracted `email` field for the latest 25 |

