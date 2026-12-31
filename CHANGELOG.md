# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.2.0] - 2026-12-30

### Added
- Strip elements marked `aria-hidden="true"`, including their contents, before conversion (`strip_aria_hidden`, default `true`).
- Skip redirect pages that use `<meta http-equiv="refresh">` (`skip_redirects`, default `true`).
- Copy output files verbatim to one or more additional paths after the build (`copy_files`), e.g. `llms.txt` to `agents.md`.

### Fixed
- Add a space between an inline element and a link that directly follows it, so the Markdown no longer runs them together as `)[`.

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
