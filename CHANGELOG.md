# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.1.0] - 2026-09-07

### Added
- Automated generation of `.md` Markdown files for every rendered `.html` file upon site build.
- Dual file generation for nested pages (e.g. `categories/index.md` and `categories.md`).
- HTML cleanup pipeline before conversion:
  - Custom regex and string pattern replacements.
  - Dialog stripping with configurable selector preservation (`exclude_dialogs`, `preserve_dialog_selectors`).
  - SVG label extraction (`aria-label`, `alt`, `<title>`) and inline SVG stripping (`extract_svg_labels`).
  - Spacing cleanup between inline tags and adjacent links (`clean_spacing`).
- File inclusion and exclusion filters (`include_files`, `exclude_files`).
- Explicit UTF-8 encoding for file operations and registration of `text/markdown; charset=utf-8` MIME type for Rack servers.
