# Dusk appearance

Dusk is the palette of Kitty, tmux, Starship, fzf, zsh suggestions and Neovim
(and, on Fedora, of yazi, navi, fastfetch and htop), and of the Plasma desktop
on Linux workstations: lavender and dusk rose, with sage, amber, sky and teal,
on a warm charcoal background, text at 11.9:1 against it. It is the night
half of the Alpenglow & Dusk palette; the day half, Alpenglow (blush stone,
mauve-rose and lavender slate), is its light counterpart. Every text colour
passes WCAG AA in both.

## Day and night

Both halves are installed, and Dusk is the default. Nothing here switches by
the clock: the desktop's colour scheme decides, and the rest follows it.

- Plasma: `Dusk.colors` and `Alpenglow.colors`; choose one in System Settings
  or with `plasma-apply-colorscheme Alpenglow`.
- Kitty reads the desktop's light or dark preference through
  `dark-theme.auto.conf`, `light-theme.auto.conf` and
  `no-preference-theme.auto.conf` (links to `dusk.conf` and `alpenglow.conf`)
  and recolours its open windows at once.
- tmux, Starship, fzf, yazi, fastfetch, bat and delta name the terminal's
  sixteen colours instead of hex values, so they follow Kitty. In both themes
  black is a sunken surface and bright white the strongest text.
- Neovim loads `dusk_palette` or `alpenglow_palette` from its `background`
  option, which it takes from the terminal and updates on a theme change.
- delta's line backgrounds are not terminal colours: `~/.config/git/config`
  includes `delta-dusk`, then `delta-theme` if it exists. A switcher links
  `delta-theme` to `delta-alpenglow` by day.

The Claude Code status line and a Kitty window connected over SSH keep their
Dusk colours.

The palette's source and its generator are kept outside this repository.
Eight files here are the generator's output, committed as they are, and
should not be edited by hand, one per theme:
`home/dot_local/share/color-schemes/{Dusk,Alpenglow}.colors` (Plasma),
`home/dot_config/kitty/{dusk,alpenglow}.conf` (Kitty),
`home/dot_config/nvim/lua/{dusk,alpenglow}_palette.lua` (Neovim's base16
colours) and `home/dot_config/git/delta-{dusk,alpenglow}` (delta). The other
tools name terminal colours; `tests/repo.sh` refuses a hex colour in their
files that is not in the generated Dusk files, apart from the SSH tints it
lists. bat and delta highlight syntax with the
terminal's ANSI colours (their `ansi` theme), so they follow Dusk too. VS Code
keeps Gruvbox Material.

## Plasma

`~/.local/share/color-schemes/Dusk.colors` is a KDE colour scheme in the same
palette: charcoal windows and lists, slightly lighter titlebars and toolbars,
a darker panel, and lavender for selection and focus. Plasma passes it on to
GTK applications. On a Linux workstation, `chezmoi apply` applies it to the
running Plasma session the first time and again whenever the file changes.
If apply ran outside Plasma, for example over SSH, choose Dusk in System
Settings > Colours & Themes > Colours. Choosing another scheme there is kept
until the managed scheme changes.

## Boot splash (Plymouth)

On the Fedora workstation the boot splash is Dusk Ridge: a plum-to-peach dusk
sky behind two ridges, a glow that rises as the system boots, a thin progress
line and twinkling stars. The script draws the scene once per monitor, each at
its own size, and updates every third frame to stay smooth without a GPU.

The sources are in `scripts/boot-art/` (`sky.svg`, `ridges.svg`, `glow.svg`);
`scripts/boot-art/build.sh` renders them at twice the design size to the PNGs
under `home/dot_local/share/boot-theme/plymouth/`, which are committed, so
`chezmoi apply` needs no image tools. Colours are the Dusk values carried by
hand, plus the sunset gradient. `chezmoi apply` deploys the files to
`~/.local/share/boot-theme/`, then
`run_onchange_after_65-plymouth-theme.sh.tmpl` installs the theme into
`/usr/share/plymouth/themes/dusk-ridge` with sudo, makes it the default and
rebuilds the initramfs (about a minute), then checks the theme is inside it.
It needs `plymouth-plugin-script`, which the package script installs. The
splash shows at the next boot. To go back to the stock splash, run
`sudo plymouth-set-default-theme -R bgrt`.

GRUB stays stock on purpose: a graphical GRUB theme on a 4K screen is either
soft (1080p mode) or very slow (native mode), a long-standing GRUB limitation
on UEFI, and the native console mode also leaves Plymouth the full 4K
framebuffer.

## Session splash, lock screen and login screen

The same scene carries on after boot. `scripts/boot-art/build.sh` also writes
it at rest as one image, `~/.local/share/boot-theme/dusk-ridge.jpg`.

- Session splash: the `dusk-ridge` look-and-feel package
  (`~/.local/share/plasma/look-and-feel/dusk-ridge`) holds only a splash,
  the still with the boot splash's progress line.
- Lock screen: the still as its wallpaper.
  `run_onchange_after_66-plasma-session-look.sh.tmpl` sets both with
  `kwriteconfig6`. To go back, choose another splash and lock screen
  wallpaper in System Settings.
- Login screen (Plasma Login Manager): it runs as its own user and cannot
  read the home directory, so this step is manual and needs sudo:

  ```sh
  sudo install -m 644 ~/.local/share/boot-theme/dusk-ridge.jpg /usr/share/backgrounds/dusk-ridge.jpg
  printf '[Greeter][Wallpaper][org.kde.image][General]\nImage=file:///usr/share/backgrounds/dusk-ridge.jpg\nPreviewImage=file:///usr/share/backgrounds/dusk-ridge.jpg\n' |
    sudo tee /etc/plasmalogin.conf.d/10-dusk-ridge.conf
  ```

## Neovim

Neovim draws its colours with `mini.base16` from the sixteen base16 slots in
`lua/dusk_palette.lua`, so the editor matches the terminal around it.

## Claude Code status line

`~/.claude/statusline.sh` draws two lines under Claude Code's input box, in the
separators and colours of the Starship prompt:

```text
Fable 5.2 · ▰▰▰▰▰ high  │  status line redesign  │  main ●3 ↑1  │  +412 −87  │  1h12
ctx ━━━───── 42% · 184k  │  5h ━━────── 31% ↻ 2h10  │  7d ━──── 18%  │  $4.21 · $3.51/h  │  cache 91%
```

The first line says who is working and where: the model in lavender, a
five-cell effort meter (one cell per level, low to max, warming from teal to
red) with the level beside it, the session name (the project folder, dimmed,
until the session has one), the Git branch with its changed files and the
commits ahead and behind, the lines the session added and removed, and how
long it has run.

The second line says what it costs: the context window (share used before
auto-compact, and its size in tokens), the 5-hour limit with the time to its
reset, the weekly limit, the session cost with its average per hour, and the
share of input tokens read from the prompt cache. The cost is Claude Code's
estimate at API prices. The limits appear after a session's first reply, and
only on a subscription.

Context and limits are teal under 50%, sand from 50%, rose from 75% and red
from 90%. A limit used faster than its window allows turns rose whatever its
share, and red once it would run out within the hour; the 5-hour one then
says `full in 43m`. That projection takes the window's average pace so far
and stays silent under 10% used.

Claude Code gives the pane's width in `COLUMNS`. A line that would not fit
leaves out its least important segments: duration, then lines, then the
branch on the first; cache, then the weekly limit, then the cost on the
second. `refreshInterval` in the settings runs the script every minute, so
the countdowns move while a session is idle. `tests/claude-statusline.sh`
checks the text it prints.

## Fonts

Fira Code is the font everywhere. Nerd Font symbols come from the font bundled
with Kitty, shared with other applications through fontconfig; see [Kitty and tmux](TERMINALS.md). SSH
servers need no fonts.

## htop

htop uses its built-in Black Night scheme, a compact process list sorted by
CPU, CPU, memory and swap meters, and a 500 ms refresh. chezmoi deploys
`htoprc` once and never overwrites it, so settings saved with F2 stay on that
machine.
