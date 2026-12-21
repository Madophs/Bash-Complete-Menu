# Bash-Complete-Menu

Interactive, visual tab-completion menu written in pure Bash.

I always wanted Zsh-style completion in Bash without complex configurations, shell hijacking, external binaries, or rewriting Readline—just something lightweight and fast that works out of the box. Since I couldn't find anything that suited my taste, I built my own.

<div align="center">

https://github.com/user-attachments/assets/e514a63c-f8fa-45db-875f-ed2b68907b9a

</div>

## Features

- **Pure Bash & Zero Dependencies:** Uses custom Bash completion (`compgen` / `compopt`) and ANSI escape sequences.
- **Visual Grid Selection:** Navigate matches interactively using the arrow keys.
- **Very Fast:** By Bash standards, every function was benchmarked and tuned to bring the best performance.
- **File coloring:** File and directory coloring based on file's extension.
- **Live filtering:** Keep typing while the menu is open to narrow down results in real time, or press `Backspace` to widen them.
- **Context-Aware Line Parsing:**
  - Completes commands, subcommands/flags (`git st` → `git status`), files, directories, and shell variables (`$VAR` / `${VAR}`).
  - Handles pipes (`|`), logical operators (`&&`, `||`), redirections (`>`, `>>`, `<<<`), command substitutions (`$(...)`), and process substitutions (`<(...)`).
  - Supports mid-line cursor completion (`READLINE_POINT`) inside existing expressions.
  - Quote- and space-aware: escapes spaces automatically (`dir\ name`) or preserves them inside open quotes (`"dir name`), while ignoring literal strings inside single/double quotes.

## Requirements

- **Bash 5.0+** *(Most features work on Bash 4.4, though full compatibility is only guaranteed on 5.0+)*
- `bash-completion` *(optional, recommended for subcommand and flag completions)*

## Installation
\#**Note:** I rather recommend you to try it out first as I'm constantly fixing bugs and adding new features.
1. Clone the repository:
   ```bash
   git clone https://github.com/Madophs/Bash-Complete-Menu ~/.local/share/bash-complete-menu
   ```

2. Source the script and bind `Tab` (`\C-i`) in your `~/.bashrc`:
   ```bash
   if [[ -f "${HOME}/.local/share/bash-complete-menu/bash_complete_menu.sh" ]]; then
       source "${HOME}/.local/share/bash-complete-menu/bash_complete_menu.sh"
       bind -x '"\C-i":bash_complete_menu'
   fi
   ```

3. Reload your shell:
   ```bash
   source ~/.bashrc
   ```

## Usage & Controls

Press **`Tab`** at any point on the command line to open the visual completion menu:

| Key | Action |
| :--- | :--- |
| **`Up`** / **`Down`** / **`Left`** / **`Right`** | Move freely among completion items |
| **`Tab`** / **`Shift+Tab`** | Move to next and previous completion item |
| **`Home`** / **`End`** | Jump to the first or last completion item |
| **`Enter`** / **`Space`** | Accept selection and close menu |
| **`Esc`** | Close the menu (and optionally restore the original line) |
| **`Backspace`** | Delete the character before the cursor and update matches |

## Configuration

All options use integer flags (`0` or `1`), except for `BCM_INPUT_TIMEOUT`. You can set them in your `~/.bashrc` before or after sourcing the script, or toggle them on the fly in your current session:
| Key | Action | Default |
| :--- | :--- | :--- |
| **`BCM_INPUT_TIMEOUT`** | Timeout in seconds when reading multi-byte escape sequences (increase over slow SSH connections) | 0.05 |
| **`BCM_OUTPUT_BUFFERING`** | Buffers terminal output into a single write to prevent flickering and tearing | 1
| **`BCM_AUTOSELECT_SINGLE_COMPLETION`** | Automatically inserts the match and closes the menu when only one candidate exists | 1 |
| **`BCM_RESTORE_READLINE_ON_ESC`** | Restores the original command line if you cancel with `Esc` | 0 |

## Notes
- **Bash-complete Legacy:** I dislike many of its features and quirks like `COMP_WORDBREAKS`, `compgen -f`, `compgen -d` among others. I intentionally ignored them and came up with my own ideas, therefore do not expect `bash-complete-menu` to be fully compatible or behave in the same way `bash-complete` does.
- **POSIX:** I'm not a big fan of it, I do a lot of unconventional stuff, for example separate commands based on spaces and command's delimiters instead of an arbitrary set of chars.
## Running Tests

Tests are written using [`fwktest_bash`](https://github.com/Madophs/fwktest_bash) (included as a git submodule).


```bash
git submodule update --init --recursive
cd tests
bash -i ./run_tests.sh
```

*(Running with `bash -i` enables interactive-mode completion tests for environment variables.)*

## License

This project is licensed under the [GPL-3.0 License](LICENSE).
