# analyzeSubmissions

A terminal analytics tool for the Thryvo forms database. It shows which forms (or pages, sources, referrers, etc.) generate the most submissions, with colored bar charts, a daily trend sparkline, and an hour-of-day activity strip.

Companion to `checkUserSubmission`, which lists individual submissions. This script summarizes them.

## Features

- **Ranked chart:** top N groups with medals for the top 3 and bars scaled to the #1 item
- **Group by anything:** the `form` column by default, or any key inside the JSON `data` field
- **Time filter:** all time or the last N days
- **Daily trend:** sparkline with total, average per day, and peak day
- **Hour-of-day strip:** shows when submissions arrive (server local time)
- **Key discovery:** list every JSON key present in your submissions
- **Pipe-safe:** colors are disabled automatically when output is piped or redirected

## Requirements

- Linux with `bash` 4+ (uses associative arrays and `mapfile`)
- `sqlite3` with JSON1 support (built in to modern versions)
- `sudo` access to read the database
- A UTF-8 terminal and font (for block characters and emoji)

## Installation

```bash
mkdir -p ~/.local/bin
nano ~/.local/bin/analyzeSubmissions    # paste the script
chmod +x ~/.local/bin/analyzeSubmissions
```

Make sure `~/.local/bin` is in your `PATH`.

If you keep the script as `analyzeSubmissions.sh`, copy it into place without the extension:

```bash
cp analyzeSubmissions.sh ~/.local/bin/analyzeSubmissions
chmod +x ~/.local/bin/analyzeSubmissions
```

## Configuration

Edit the variables at the top of the script:

| Variable  | Default                          | Description                          |
|-----------|----------------------------------|--------------------------------------|
| `DB_PATH` | `/opt/thryvo-forms/forms.db`     | Path to the SQLite database          |
| `LIMIT`   | `10`                             | Default number of top results        |
| `BAR_W`   | `28`                             | Width of the bar chart in characters |
| `NAME_W`  | `26`                             | Max label width before truncation    |

## Usage

```bash
analyzeSubmissions [-k json_key] [-d days] [-n top] [-l]
```

| Option | Description                                                        |
|--------|--------------------------------------------------------------------|
| `-k`   | Group by a key inside the JSON `data` (e.g. `page`, `source`)      |
| `-d`   | Only include the last N days (default: all time)                   |
| `-n`   | Show the top N results (default: 10)                               |
| `-l`   | List the JSON keys found in submissions, then exit                 |

### Examples

```bash
analyzeSubmissions -l                  # see which JSON keys exist
analyzeSubmissions                     # top forms, all time
analyzeSubmissions -k page             # top pages, all time
analyzeSubmissions -k page -d 30       # top pages, last 30 days
analyzeSubmissions -k source -d 7 -n 5 # top 5 sources, last 7 days
analyzeSubmissions | less -R           # page through output, keeping colors
```

## Output

The report has three sections:

1. **Top N:** ranked groups with count and percentage of total. The top 3 get medals and green, cyan, and yellow bars. The rest are blue.
2. **Daily trend:** a sparkline of submissions per day. Uses the `-d` value (default 14 days, capped at 60). Days with no submissions show as `·`.
3. **Activity by hour:** a 24-character strip (hours 0 to 23) showing when submissions arrive.

## Database assumptions

The script expects a `submissions` table with these columns:

| Column | Type                | Notes                                |
|--------|---------------------|--------------------------------------|
| `id`   | integer             | Primary key                          |
| `ts`   | integer             | Unix epoch seconds                   |
| `form` | text                | Form name                            |
| `data` | text (JSON object)  | Submitted fields as JSON             |

## Tracking submissions per page

If your forms don't record which page they were submitted from, there is nothing to group by. Add a hidden field to each form so it lands in `data`:

```html
<input type="hidden" name="page" value="/pricing">
```

Or set it from JavaScript:

```js
document.querySelector('input[name="page"]').value = location.pathname;
```

Then run `analyzeSubmissions -k page`.

## Input validation

`-n`, `-d`, and `-k` are validated before being used in SQL. `-n` and `-d` must be non-negative integers, and `-k` may contain only letters, digits, and underscores.

## Troubleshooting

| Problem                          | Fix                                                                 |
|----------------------------------|---------------------------------------------------------------------|
| `command not found`              | Add `~/.local/bin` to `PATH` and confirm `chmod +x` was run         |
| Everything shows as `(none)`     | The key doesn't exist in `data`. Run `analyzeSubmissions -l`        |
| Broken boxes or `?` characters   | Use a UTF-8 terminal and a font that supports block characters      |
| Escape codes like `^[[32m` shown | Use `less -R`, or pipe to a file to strip colors                    |
| `sqlite3: unknown function json_` | Upgrade SQLite to a version with JSON1 support (3.9+)              |
| Wrong hours                      | Hours use the server's local timezone                               |

## License

Internal tool. Use and modify freely within your project.
