# Act I website

The home page of https://vanhyprarch.it/acti/ — a static page, no build step.

- `index.html`, `assets/site.css` (the Vanilla HyprArch site's stylesheet with the Act I
  colours appended at the end), `assets/act-i-logo.svg` (a copy of `branding/act-i-logo.svg`),
  `assets/screenshots/` (each screenshot in 640, 1280, 1920 and 3840 px WebP).
- The ISO is not here: it lives in `acti/iso/` on the server, next to its `.sha256`
  (the page links to them with relative paths: `iso/…`).

To publish a change, copy the contents of this folder into `acti/` on the server (the
`iso/` folder there stays as it is). With each new release, update the version, the ISO file
name, its size and its SHA-256 in `index.html`, and the `?v=` of the stylesheet link (browsers
keep an old `site.css` otherwise).
