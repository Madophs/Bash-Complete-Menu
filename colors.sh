#!/usr/bin/env bash

# Based on Code Material/Dracula palettes
# I don't like all the colors but I'm too lazy to look for better colors

declare -gA __BCM__COLORS_MAP=(
    # --- Directories ---
    ['/']=$'\e[1;38;5;39m'          # Bright Sky Blue (Bold)

    # --- Symbolic Links
    ['@']=$'\e[1;38;5;51m'          # Bright Cyan (Bold) - Valid Symlink
    ['!']=$'\e[1;38;5;196m'         # Bright Red (Bold) - Broken / Orphan Symlink

    # --- Executables & Binaries ---
    ['*']=$'\e[1;38;5;82m'          # Neon Green (Bold) - Generic Executable
    ['out']=$'\e[1;38;5;82m'        # Neon Green (Bold) - a.out
    ['bin']=$'\e[1;38;5;82m'        # Neon Green (Bold)
    ['run']=$'\e[1;38;5;82m'        # Neon Green (Bold)
    ['exe']=$'\e[1;38;5;82m'        # Neon Green (Bold)
    ['AppImage']=$'\e[1;38;5;82m'   # Neon Green (Bold)
    ['elf']=$'\e[1;38;5;82m'        # Neon Green (Bold)
    ['so']=$'\e[38;5;82m'           # Green (Shared libraries)
    ['dll']=$'\e[38;5;82m'          # Green

    # --- Shell & Scripting ---
    ['sh']=$'\e[38;5;114m'          # Terminal Green
    ['bash']=$'\e[38;5;114m'        # Terminal Green
    ['zsh']=$'\e[38;5;114m'         # Terminal Green
    ['fish']=$'\e[38;5;114m'        # Terminal Green
    ['awk']=$'\e[38;5;114m'         # Terminal Green
    ['sed']=$'\e[38;5;114m'         # Terminal Green
    ['lua']=$'\e[38;5;33m'          # Deep Blue
    ['pl']=$'\e[38;5;38m'           # Cyan-Blue (Perl)
    ['rb']=$'\e[38;5;196m'          # Ruby Red
    ['vim']=$'\e[38;5;196m'         # Ruby Red
    ['vim']=$'\e[38;5;77m'          # Vim Classic Emerald Green
    ['vimrc']=$'\e[38;5;77m'        # .vimrc / vimrc
    ['gvimrc']=$'\e[38;5;77m'       # .gvimrc / gvimrc
    ['vifm']=$'\e[38;5;71m'         # Vifm Forest/Sage Green
    ['vifmrc']=$'\e[38;5;71m'       # .vifmrc / vifmrc

    # --- Systems & Compiled Languages ---
    ['c']=$'\e[38;5;75m'            # C Light Blue
    ['h']=$'\e[38;5;141m'           # Header Purple
    ['cpp']=$'\e[38;5;68m'          # C++ Steel Blue
    ['cxx']=$'\e[38;5;68m'          # C++ Steel Blue
    ['cc']=$'\e[38;5;68m'           # C++ Steel Blue
    ['hpp']=$'\e[38;5;141m'         # C++ Header Purple
    ['hxx']=$'\e[38;5;141m'         # C++ Header Purple
    ['rs']=$'\e[38;5;208m'          # Rust Orange
    ['go']=$'\e[38;5;81m'           # Go Cyan
    ['zig']=$'\e[38;5;214m'         # Zig Amber

    # --- JVM & Enterprise ---
    ['java']=$'\e[38;5;167m'        # Java Red-Orange
    ['jar']=$'\e[38;5;167m'         # Java Archive
    ['class']=$'\e[38;5;167m'       # Java Bytecode
    ['kt']=$'\e[38;5;135m'          # Kotlin Purple
    ['kts']=$'\e[38;5;135m'         # Kotlin Script
    ['scala']=$'\e[38;5;196m'       # Scala Red
    ['cs']=$'\e[38;5;129m'          # C# Violet

    # --- Web & Backend ---
    ['js']=$'\e[38;5;221m'          # JavaScript Yellow
    ['mjs']=$'\e[38;5;221m'         # ES Module Yellow
    ['cjs']=$'\e[38;5;221m'         # CommonJS Yellow
    ['jsx']=$'\e[38;5;81m'          # React Cyan
    ['ts']=$'\e[38;5;74m'           # TypeScript Blue
    ['tsx']=$'\e[38;5;74m'          # TypeScript React Blue
    ['php']=$'\e[38;5;99m'          # PHP Indigo/Blurple
    ['html']=$'\e[38;5;202m'        # HTML Orange
    ['htm']=$'\e[38;5;202m'         # HTML Orange
    ['css']=$'\e[38;5;39m'          # CSS Blue
    ['scss']=$'\e[38;5;205m'        # Sass Pink
    ['sass']=$'\e[38;5;205m'        # Sass Pink
    ['vue']=$'\e[38;5;78m'          # Vue Emerald
    ['svelte']=$'\e[38;5;202m'      # Svelte Orange

    # --- Python & Data Science ---
    ['py']=$'\e[38;5;220m'          # Python Gold/Yellow
    ['pyw']=$'\e[38;5;220m'         # Python
    ['ipynb']=$'\e[38;5;208m'       # Jupyter Orange
    ['r']=$'\e[38;5;68m'            # R Blue
    ['jl']=$'\e[38;5;135m'          # Julia Purple
    ['sql']=$'\e[38;5;180m'         # SQL Tan/Sand

    # --- Config, Data & Build Files (Exact names + Extensions) ---
    ['json']=$'\e[38;5;185m'        # JSON Khaki/Yellow
    ['jsonc']=$'\e[38;5;185m'       # JSON w/ Comments
    ['yaml']=$'\e[38;5;168m'        # YAML Soft Rose
    ['yml']=$'\e[38;5;168m'         # YAML Soft Rose
    ['toml']=$'\e[38;5;173m'        # TOML Terracotta
    ['xml']=$'\e[38;5;173m'         # XML Terracotta
    ['ini']=$'\e[38;5;246m'         # INI Neutral Gray
    ['conf']=$'\e[38;5;246m'        # Config Gray
    ['cfg']=$'\e[38;5;246m'         # Config Gray
    ['env']=$'\e[38;5;227m'         # .env Bright Yellow
    ['Makefile']=$'\e[38;5;208m'    # Makefile Orange
    ['Dockerfile']=$'\e[38;5;39m'   # Docker Blue
    ['CMakeLists.txt']=$'\e[38;5;68m'

    # --- Documentation & Text ---
    ['md']=$'\e[38;5;117m'          # Markdown Ice Blue
    ['markdown']=$'\e[38;5;117m'    # Markdown Ice Blue
    ['txt']=$'\e[38;5;252m'         # Plain Text Light Gray
    ['log']=$'\e[38;5;244m'         # Log Muted Gray
    ['csv']=$'\e[38;5;114m'         # CSV Spreadsheet Green
    ['tsv']=$'\e[38;5;114m'         # TSV Spreadsheet Green
    ['pdf']=$'\e[38;5;160m'         # PDF Crimson

    # --- Archives & Packages ---
    ['tar']=$'\e[38;5;203m'         # Coral Red
    ['gz']=$'\e[38;5;203m'          # Coral Red
    ['tgz']=$'\e[38;5;203m'         # Coral Red
    ['xz']=$'\e[38;5;203m'          # Coral Red
    ['bz2']=$'\e[38;5;203m'         # Coral Red
    ['zst']=$'\e[38;5;203m'         # Coral Red
    ['zip']=$'\e[38;5;203m'         # Coral Red
    ['7z']=$'\e[38;5;203m'          # Coral Red
    ['rar']=$'\e[38;5;203m'         # Coral Red
    ['deb']=$'\e[38;5;161m'         # Debian Magenta-Red
    ['rpm']=$'\e[38;5;196m'         # RedHat Red
    ['iso']=$'\e[38;5;203m'         # Disk Image Red

    # --- Media (Images, Audio, Video) ---
    ['png']=$'\e[38;5;177m'         # Orchid Purple
    ['jpg']=$'\e[38;5;177m'         # Orchid Purple
    ['jpeg']=$'\e[38;5;177m'        # Orchid Purple
    ['gif']=$'\e[38;5;177m'         # Orchid Purple
    ['webp']=$'\e[38;5;177m'        # Orchid Purple
    ['svg']=$'\e[38;5;214m'         # Vector Orange
    ['mp3']=$'\e[38;5;116m'         # Audio Teal
    ['wav']=$'\e[38;5;116m'         # Audio Teal
    ['flac']=$'\e[38;5;116m'        # Audio Teal
    ['ogg']=$'\e[38;5;116m'         # Audio Teal
    ['mp4']=$'\e[38;5;171m'         # Video Magenta
    ['mkv']=$'\e[38;5;171m'         # Video Magenta
    ['webm']=$'\e[38;5;171m'        # Video Magenta
    ['mov']=$'\e[38;5;171m'         # Video Magenta

    # --- Security, Keys & Databases ---
    ['pem']=$'\e[38;5;214m'         # Key/Cert Gold
    ['pub']=$'\e[38;5;214m'         # Public Key Gold
    ['key']=$'\e[38;5;214m'         # Private Key Gold
    ['crt']=$'\e[38;5;214m'         # Certificate Gold
    ['db']=$'\e[38;5;180m'          # Database Sand
    ['sqlite']=$'\e[38;5;180m'      # SQLite Sand
    ['sqlite3']=$'\e[38;5;180m'     # SQLite3 Sand
)
